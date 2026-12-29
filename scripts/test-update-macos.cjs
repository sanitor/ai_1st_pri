// Isolated local smoke test. No real GitHub release, repository key or user preferences.
const fs = require('node:fs')
const os = require('node:os')
const path = require('node:path')
const {execFileSync} = require('node:child_process')
const {generateKeyPairSync} = require('node:crypto')
const {setTimeout:delay} = require('node:timers/promises')
const assert = require('node:assert/strict')
const {sign} = require('./update-release.cjs')

const name = 'AI First Pri.app'
const script = path.join(__dirname,'package-updates.py')
const source = path.resolve(process.argv[2] || path.join(__dirname,'../dist',name))
const run = (exe,...args)=>execFileSync(exe,args,{stdio:'inherit'})
const target = 'macos-arm64'
const current = '0.7.0'
const version = '0.7.1'

async function smoke(dir) {
  assert.equal(process.platform,'darwin')
  assert(!fs.existsSync(path.join(source,'Contents/MacOS/UpdateMac')), 'Start with the plain application bundle')
  const {publicKey,privateKey} = generateKeyPairSync('ed25519')
  const old = path.join(dir,current,'update-app',name)
  const runtime = path.join(old,'Contents/Resources/runtime')
  const cache = path.join(dir,'cache')
  fs.mkdirSync(cache)
  const base = 'AIFirstPri-'+current+'-'+target+'-full.nupkg'
  const prior = path.join(dir,current,'updates',base)
  for(const v of [current,version]){
    const dist = path.join(dir,v)
    const app = path.join(dist,name)
    run('ditto',source,app)
    for(const key of ['CFBundleVersion','CFBundleShortVersionString']){
      run('plutil','-replace',key,'-string',v,path.join(app,'Contents/Info.plist'))
    }
    fs.writeFileSync(path.join(app,'Contents/Resources/runtime/VERSION'),v)
    fs.writeFileSync(path.join(app,'Contents/Resources/runtime/updates/public.pem'),publicKey.export({type:'spki',format:'pem'}))
    run('python3',script,'--dist',dist,'--version',v,...(v===current?[]:['--base',prior]))
  }
  const client = require(path.join(runtime,'updates/client.cjs'))
  const feed = path.join(dir,version,'updates')
  const manifest = JSON.parse(fs.readFileSync(path.join(feed,'update-'+target+'.json')))
  const envelope = sign(manifest,privateKey)
  const job = {current,expected:version,channel:'beta',cache,pid:process.pid}
  // The child exits after scheduling. UpdateMac must wait for it and restart in check mode.
  const opts = {
    json: async url=>url===client.api ? [{tag_name:'v'+version,prerelease:true}] : envelope,
    get: async url=>{
      assert.equal(path.basename(url),client.assetName(version,target,'delta'))
      return fs.createReadStream(path.join(feed,path.basename(url)))
    },
    apply: (location,folder,file)=>{
      const {spawn} = require('node:child_process')
      const child = spawn(process.execPath,['-e','setTimeout(()=>{},1000)'],{stdio:'ignore'})
      return client.apply(location,folder,file,child.pid,['--check'])
    }
  }
  fs.copyFileSync(prior,path.join(cache,base))
  for (const [operation,state] of Object.entries({check:'available',download:'ready',resume:'ready',apply:'installing'})) {
    let last
    await client.run({...job,operation},msg=>{last=msg},opts)
    assert.equal(last.state,state)
  }
  const installed = path.join(runtime,'VERSION')
  for(let i=0;i<120;i++){
    if(fs.existsSync(installed) && fs.readFileSync(installed,'utf8')===version) break
    await delay(500)
  }
  assert.equal(fs.readFileSync(installed,'utf8'),version)
  run('codesign','--verify','--deep','--strict',old)
  run(path.join(old,'Contents/MacOS/AI First Pri'),'--check')
  console.log('PASS signed macOS upgrade',current,'->',version,manifest.delta.size,'bytes')
}

const dir = fs.mkdtempSync(path.join(os.tmpdir(),'pri-upgrade-'))
smoke(dir).catch(e=>{console.error(e);process.exitCode=1})
  .finally(()=>fs.rmSync(dir,{recursive:true,force:true}))
