// One short-lived worker per operation. No session, CLI path or agent data enters this process.
const fs = require('node:fs')
const path = require('node:path')
const crypto = require('node:crypto')
const { spawn, execFileSync } = require('node:child_process')
const { pipeline } = require('node:stream/promises')
const { Transform } = require('node:stream')
const { once } = require('node:events')

const repository = 'sanitor/ai_1st_pri'
const api = 'https://api.github.com/repos/' + repository + '/releases?per_page=100'
const downloads = 'https://github.com/' + repository + '/releases/download/'
const versionPattern = /^(0|[1-9]\d{0,7})\.(0|[1-9]\d{0,7})\.(0|[1-9]\d{0,7})$/
function requireValid(ok) {
  if (!ok) throw new Error('Invalid update')
}

function compare(a, b) {
  requireValid(versionPattern.test(a) && versionPattern.test(b))
  const right = b.split('.')
  for (const [i, item] of a.split('.').entries()) {
    if (+item !== +right[i]) return +item - right[i]
  }
  return 0
}

function select(releases, channel) {
  requireValid(['beta', 'stable'].includes(channel))
  return releases.filter(r => !r.draft && (channel === 'beta' || !r.prerelease) &&
    r.tag_name?.startsWith('v') && versionPattern.test(r.tag_name.slice(1)))
    .sort((a,b) => compare(b.tag_name.slice(1), a.tag_name.slice(1)))[0]
}

function platform() {
  const target = { 'darwin-arm64':'macos-arm64', 'win32-x64':'windows-x64', 'linux-x64':'linux-x64' }[process.platform + '-' + process.arch]
  requireValid(target)
  return target
}

function install(runtime = path.resolve(__dirname, '..')) {
  const base = path.dirname(runtime)
  if (process.platform === 'darwin') {
    const root = path.resolve(base, '../..')
    if (!root.endsWith('.app') || root.startsWith('/Volumes/') || root.includes('/AppTranslocation/')) return
    return { root, exe: path.join(root, 'Contents/MacOS/UpdateMac') }
  }
  if (process.platform === 'win32' && path.basename(base).toLowerCase() === 'current') {
    return { root: path.dirname(base), exe: path.resolve(base, '../Update.exe') }
  }
  if (process.platform === 'linux' && process.env.APPIMAGE && process.env.APPDIR &&
      fs.realpathSync(base) === fs.realpathSync(path.join(process.env.APPDIR,'usr/bin'))) {
    return { root: process.env.APPIMAGE, exe: path.join(base,'UpdateNix') }
  }
}

function validHash(value) {
  return typeof value === 'string' && /^[0-9a-f]{64}$/.test(value)
}

function assetName(version, target, kind='full') {
  return 'AIFirstPri-' + version + '-' + target + '-' + kind + '.nupkg'
}

function verify(envelope, key, version, target, channel) {
  requireValid(['stable','beta'].includes(channel))
  const data = Buffer.from(envelope.payload, 'base64')
  requireValid(crypto.verify(null, data, key, Buffer.from(envelope.signature, 'base64')))
  const m = JSON.parse(data)
  requireValid(m.schema === 1 && m.app === 'AIFirstPri' && m.version === version &&
    versionPattern.test(version) && m.target === target && m.channel === channel)
  for (const file of [m.full, ...(m.delta ? [m.delta] : [])]) {
    requireValid(Number.isSafeInteger(file.size) && file.size > 0 && file.size < 512*1024*1024 && validHash(file.sha256))
  }
  if (m.delta) requireValid(compare(m.base, version) < 0 && validHash(m.baseHash))
  return m
}

async function request(url, signal) {
  const response = await fetch(url, { signal, headers: { 'User-Agent':'AI-First-Pri-Updater' } })
  if (!response.ok || !response.url.startsWith('https://')) throw new Error('Download failed')
  return response.body
}

async function json(url) {
  const data = []
  let size = 0
  for await (const chunk of await request(url, AbortSignal.timeout(20000))) {
    size += chunk.length
    requireValid(size <= 8*1024*1024)
    data.push(chunk)
  }
  return JSON.parse(Buffer.concat(data))
}

async function hash(file) {
  const digest = crypto.createHash('sha256')
  for await (const chunk of fs.createReadStream(file)) digest.update(chunk)
  return digest.digest('hex')
}

async function matches(file, spec) {
  return fs.existsSync(file) && fs.lstatSync(file).isFile() && fs.statSync(file).size === spec.size &&
    await hash(file) === spec.sha256
}

async function download(url, file, spec, progress, get = request) {
  let size = 0, percent = -1
  const meter = new Transform({ transform(chunk, _, next) {
    size += chunk.length
    if (size > spec.size) return next(new Error('Unexpected size'))
    const n = Math.floor(size * 100 / spec.size)
    if (n !== percent) progress(percent = n)
    next(null,chunk)
  }})
  await pipeline(await get(url, AbortSignal.timeout(600000)), meter, fs.createWriteStream(file,{ flags:'wx',mode:0o600 }))
  requireValid(await matches(file, spec))
}

function patch(exe, base, delta, output) {
  execFileSync(exe,['patch','--old',base,'--delta',delta,'--output',output],
    { timeout:120000, windowsHide:true, stdio:'ignore' })
}

async function stage(m, cache, current, exe, progress, get, patcher = patch) {
  fs.mkdirSync(cache,{recursive:true,mode:0o700})
  const file = path.join(cache,assetName(m.version,m.target))
  const url = downloads + 'v' + m.version + '/'
  // Interrupted downloads never have the final filename. Reclaim abandoned staging
  // directories after the worker timeout without touching another active instance.
  for (const name of fs.readdirSync(cache)) {
    if (!/^stage-[a-zA-Z0-9]{6}$/.test(name)) continue
    const item = path.join(cache,name)
    if (Date.now()-fs.lstatSync(item).mtimeMs > 86400000) fs.rmSync(item,{recursive:true,force:true})
  }
  const temp = fs.mkdtempSync(path.join(cache,'stage-'))
  const output = path.join(temp,'full.nupkg')
  try {
    const base = path.join(cache,assetName(current,m.target))
    if (m.delta && current === m.base && fs.existsSync(base) && await hash(base) === m.baseHash) {
      try {
        const delta = path.join(temp,'delta.nupkg')
        await download(url+assetName(m.version,m.target,'delta'),delta,m.delta,progress,get)
        patcher(exe,base,delta,output)
        requireValid(await matches(output,m.full))
        fs.renameSync(output,file)
        return file
      } catch {
        // Never install a partially reconstructed archive.
        fs.rmSync(output,{force:true})
      }
    }
    await download(url+path.basename(file),output,m.full,progress,get)
    fs.renameSync(output,file)
    return file
  } finally {
    fs.rmSync(temp,{recursive:true,force:true})
  }
}

async function apply(location, cache, file, pid, args = []) {
  requireValid(Number.isSafeInteger(pid) && pid > 0)
  const child = spawn(location.exe,['apply','--package',file,'--waitPid',String(pid),
    '--root',location.root,'--packageDir',cache,...(args.length ? ['--', ...args] : [])],
    { detached:true, windowsHide:true, stdio:'ignore', cwd:path.dirname(location.exe) })
  await once(child,'spawn')
  child.unref()
}

async function run(job, report, options = {}) {
  const { operation, channel, current, expected, cache } = job
  const getJson = options.json || json
  const target = options.target || platform()
  const key = options.key || path.join(__dirname,'public.pem')
  const location = options.location || install()
  requireValid(['check','download','apply','resume'].includes(operation) && versionPattern.test(current) &&
    ['stable','beta'].includes(channel) && path.isAbsolute(cache))
  const canInstall = location && fs.existsSync(location.exe) && fs.existsSync(key)
  const result = (state, version='') => report({state,version})
  // On restart the previously signed manifest is enough to install offline.
  const receipt = path.join(cache,channel+'.json')
  if (operation === 'apply' || operation === 'resume') {
    requireValid(canInstall && compare(expected,current) > 0)
    const signed = JSON.parse(fs.readFileSync(receipt))
    const m = verify(signed,fs.readFileSync(key),expected,target,channel === 'stable' ? 'stable' : signed.channel)
    const file = path.join(cache,assetName(expected,target))
    requireValid(await matches(file,m.full))
    if (operation === 'apply') await (options.apply || apply)(location,cache,file,job.pid)
    return result(operation === 'apply' ? 'installing' : 'ready',expected)
  }
  const release = select(await getJson(api),channel)
  if (!release || compare(release.tag_name.slice(1),current) <= 0) return result('current')
  const version = release.tag_name.slice(1)
  if (!canInstall) return result('manual',version)
  const envelope = await getJson(downloads+release.tag_name+'/update-'+target+'.json')
  const track = release.prerelease ? 'beta' : 'stable'
  const m = verify(envelope,fs.readFileSync(key),version,target,track)
  if (operation === 'check' || (expected && version !== expected)) return result('available',version)
  await stage(m,cache,current,location.exe,percent=>report({state:'downloading',version,percent}),options.get)
  const temp = receipt+'.'+process.pid
  fs.writeFileSync(temp,JSON.stringify({...envelope,channel:track}),{mode:0o600,flag:'wx'})
  fs.renameSync(temp,receipt)
  for (const name of fs.readdirSync(cache)) {
    const match = /^AIFirstPri-([0-9.]+)-/.exec(name)
    if (match && versionPattern.test(match[1]) && compare(match[1],current)<0 &&
        name === assetName(match[1],target)) fs.rmSync(path.join(cache,name),{force:true})
  }
  return result('ready',version)
}

module.exports = {download, run, apply, stage, verify, select, compare, hash, assetName, json, downloads, api, matches}
if (require.main === module) {
  const output = message => process.stdout.write(JSON.stringify(message)+'\n')
  const input = require('node:readline').createInterface({input:process.stdin})
  input.once('line',line=>{
    input.close()
    process.stdin.unref()
    Promise.resolve().then(()=>run(JSON.parse(line),output)).catch(()=>output({state:'error'}))
  })
}
