// Assemble signed metadata only on the tag release runner. Never pass a private key to vpk.
const crypto = require('node:crypto')
const fs = require('node:fs')
const path = require('node:path')
const client = require('../apps/desktop/updates/client.cjs')
const root = path.resolve(__dirname,'..')
const keyFile = path.join(root,'apps/desktop/updates/public.pem')
const version = fs.readFileSync(path.join(root,'VERSION'),'utf8').trim()
const targets = ['macos-arm64','windows-x64','linux-x64']

function sign(manifest, privateKey) {
  const payload = Buffer.from(JSON.stringify(manifest))
  return {payload:payload.toString('base64'),signature:crypto.sign(null,payload,privateKey).toString('base64')}
}

async function base(target) {
  if (!targets.includes(target)) throw Error('Unknown platform')
  const releases = require('node:child_process').execFileSync('gh',
    ['api',new URL(client.api).pathname + new URL(client.api).search],
    {encoding:'utf8',timeout:30000,maxBuffer:8*1024*1024})
  const previous = client.select(JSON.parse(releases).filter(r=>!r.draft &&
    r.assets.some(a=>a.name === 'update-'+target+'.json')), 'beta')
  if (!previous || client.compare(previous.tag_name.slice(1),version) >= 0) return
  const url = client.downloads+previous.tag_name+'/'
  const manifest = client.verify(await client.json(url+'update-'+target+'.json'),fs.readFileSync(keyFile),
    previous.tag_name.slice(1),target,previous.prerelease ? 'beta':'stable')
  const name = client.assetName(manifest.version,target)
  const dir = path.join(root,'dist/base')
  fs.mkdirSync(dir,{recursive:true})
  const file = path.join(dir,name)
  await client.download(url+name,file+'.partial',manifest.full,()=>{})
  fs.renameSync(file+'.partial',file)
}

async function prepare(dir, publish, publicKey, privateKey, releaseVersion = version) {
  const assets = []
  for (const target of targets) {
    const name = 'update-'+target+'.json'
    const file = path.join(dir,name)
    const input = JSON.parse(fs.readFileSync(file))
    const envelope = publish ? input : sign(input,privateKey)
    const manifest = client.verify(envelope,publicKey,releaseVersion,target,'beta')
    for (const kind of manifest.delta ? ['full','delta']:['full']) {
      const archive = client.assetName(releaseVersion,target,kind)
      if (!await client.matches(path.join(dir,archive),manifest[kind])) throw Error('Bad package: '+archive)
      assets.push(archive)
    }
    if (!publish) fs.writeFileSync(file,JSON.stringify(envelope))
    assets.push(name)
  }
  for (const platform of ['Windows-x64-Portable.zip','Linux-x64.AppImage']) {
    const name = 'AI-First-Pri-v'+releaseVersion+'-'+platform
    const digest = await client.hash(path.join(dir,name))
    const check = path.join(dir,name+'.sha256')
    const expected = digest+'  '+name+'\n'
    if (!publish) fs.writeFileSync(check,expected)
    if (fs.readFileSync(check,'utf8') !== expected) throw Error('Invalid digest: '+name)
    assets.push(name,name+'.sha256')
  }
  return assets
}

async function main() {
  if (process.argv[2] === 'base') return base(process.argv[3]).catch(error=>{
    console.warn('::warning::No verified delta baseline, building full package only.',error.message)
  })
  const publish = process.env.PUBLISH_BETA === 'true'
  const files = await prepare(process.cwd(),publish,fs.readFileSync(keyFile),
    publish ? null : crypto.createPrivateKey(process.env.UPDATE_SIGNING_KEY))
  console.log(files.join('\n'))
}

module.exports = {sign,prepare}
if (require.main === module) main().catch(e=>{console.error(e.message);process.exitCode=1})
