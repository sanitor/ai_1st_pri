const test = require('node:test')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const os = require('node:os')
const path = require('node:path')
const crypto = require('node:crypto')
const {Readable} = require('node:stream')
const c = require('../updates/client.cjs')
const {sign,prepare} = require('../../../scripts/update-release.cjs')

const {privateKey, publicKey} = crypto.generateKeyPairSync('ed25519')
const target = 'macos-arm64'
const version = '0.10.0'
const current = '0.9.0'
const spec = value=>({sha256:crypto.createHash('sha256').update(value).digest('hex'),size:value.length})
const metadata = {schema:1,app:'AIFirstPri',channel:'beta',target,version,full:spec('good')}
const releases = [{tag_name:'v0.9.9',prerelease:false},{tag_name:'v1.2.0',draft:true},
  {tag_name:'v0.10.0',prerelease:true},{tag_name:'v1.2.0/other'}]
function fixture(t) {
  const cache = fs.mkdtempSync(path.join(os.tmpdir(),'pri-test-'))
  t.after(()=>fs.rmSync(cache,{recursive:true,force:true}))
  const key = path.join(cache,'public.pem')
  fs.writeFileSync(key,publicKey.export({format:'pem',type:'spki'}))
  const job = {channel:'beta',expected:version,current,cache,pid:process.pid}
  const options = {target,key,location:{exe:process.execPath},get:async()=>Readable.from([Buffer.from('good')]),
    json:async url=>url===c.api?releases:sign(metadata,privateKey)}
  const messages = []
  const run = op=>c.run({...job,operation:op},msg=>messages.push(msg),options).then(()=>messages.at(-1))
  return {cache,options,job,run,messages}
}

test('channels exclude drafts, malformed tags, downgrades and prereleases on stable',async t=>{
  assert.equal(c.select(releases,'beta').tag_name,'v0.10.0')
  assert.equal(c.select(releases,'stable').tag_name,'v0.9.9')
  const {job,options,run}=fixture(t)
  assert.equal((await run('check')).state,'available')
  options.key += '-missing'
  assert.equal((await run('check')).state,'manual')
  job.current = '1.0.0'
  assert.equal((await run('check')).state,'current')
})

test('signature covers platform, version, channel, size and digest',()=>{
  const envelope=sign(metadata,privateKey)
  assert.deepEqual(c.verify(envelope,publicKey,version,target,'beta'),metadata)
  for(const args of [[current,target,'beta'],[version,'linux-x64','beta'],[version,target,'stable']]) {
    assert.throws(()=>c.verify(envelope,publicKey,...args))
  }
  envelope.payload=Buffer.from(JSON.stringify({...metadata,full:spec('fake')})).toString('base64')
  assert.throws(()=>c.verify(envelope,publicKey,version,target,'beta'))
})

test('background download, progress, offline resume and final revalidation',async t=>{
  const {run,options,cache,messages,job}=fixture(t)
  assert.equal((await run('download')).state,'ready')
  assert(messages.some(m=>m.percent===100))
  options.json=async()=>assert.fail('unexpected network')
  assert.equal((await run('resume')).state,'ready')
  let launched=0
  options.apply=async()=>launched++
  assert.equal((await run('apply')).state,'installing')
  fs.writeFileSync(path.join(cache,c.assetName(version,target)),'fake')
  await assert.rejects(run('apply'))
  job.current=version
  await assert.rejects(run('apply'))
  assert.equal(launched,1)
})

test('a partial, oversized or modified package never becomes ready',async t=>{
  const {run,cache,options}=fixture(t)
  for(const data of ['go','fake','goodx']){
    options.get=async()=>Readable.from([Buffer.from(data)])
    await assert.rejects(run('download'))
    assert.deepEqual(fs.readdirSync(cache),['public.pem'])
  }
})

test('signed delta needs the exact base and falls back to verified full on mismatch',async t=>{
  const {cache}=fixture(t)
  const m={...metadata,base:current,baseHash:spec('base').sha256,delta:spec('d')}
  const urls=[]
  const get=async url=>{urls.push(url);return Readable.from([Buffer.from(url.endsWith('delta.nupkg')?'d':'good')])}
  fs.writeFileSync(path.join(cache,c.assetName(current,target)),'base')
  const stage=content=>c.stage(m,cache,current,'test',()=>{},get,(_,base,delta,output)=>fs.writeFileSync(output,content))
  await stage('good')
  assert.equal(urls.length,1)
  await stage('fake')
  assert.equal(urls.length,3)
  fs.writeFileSync(path.join(cache,c.assetName(current,target)),'bad')
  await stage('fake')
  assert.equal(urls.length,4)
})

test('draft signing and publication verify all platform assets without re-signing',async t=>{
  const {cache}=fixture(t)
  for(const platform of [target,'windows-x64','linux-x64']){
    fs.writeFileSync(path.join(cache,'update-'+platform+'.json'),JSON.stringify({...metadata,target:platform}))
    fs.writeFileSync(path.join(cache,c.assetName(version,platform)),'good')
  }
  for(const suffix of ['Windows-x64-Portable.zip','Linux-x64.AppImage']){
    fs.writeFileSync(path.join(cache,'AI-First-Pri-v'+version+'-'+suffix),'installer')
  }
  const files=await prepare(cache,false,publicKey,privateKey,version)
  assert.equal(files.length,10)
  assert.deepEqual(await prepare(cache,true,publicKey,null,version),files)
  fs.writeFileSync(path.join(cache,c.assetName(version,target)),'fake')
  await assert.rejects(prepare(cache,true,publicKey,null,version))
})
