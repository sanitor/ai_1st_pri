const path = require('node:path')
const {homedir} = require('node:os')
const {existsSync} = require('node:fs')
const {promisify} = require('node:util')
const exec = promisify(require('node:child_process').execFile)

// The signed bundle keeps executables outside the Godot resource tree.
const helper = path.basename(path.resolve(__dirname,'../..')) === 'Resources'
  ? path.resolve(__dirname,'../../../MacOS/Desktop') : path.resolve(__dirname,'../.godot/Desktop')

function appRoots(home) {
  return ['/Applications',path.join(home,'Applications')]
}

function orcaCli(env=process.env,home=homedir(),exists=existsSync) {
  const dirs = [...appRoots(home).map(root=>path.join(root,'Orca.app/Contents/Resources/bin')),
    ...(env.PATH||'').split(':'),'/opt/homebrew/bin','/usr/local/bin']
  for (const dir of dirs) {
    const file = path.join(dir,'orca')
    if (path.isAbsolute(dir) && exists(file)) return file
  }
  throw Object.assign(Error('Orca CLI not found'),{code:'ORCA_CLI_MISSING'})
}

function t3Bundle(env,home,exists) {
  for (const root of appRoots(home)) {
    for (const name of ['T3 Code (Beta)','T3 Code']) {
      const contents = path.join(root,name+'.app','Contents')
      const file = path.join(contents,'MacOS',name)
      const archive = path.join(contents,'Resources','app.asar')
      if (exists(file) && exists(archive)) {
        return {file,args:[path.join(archive,'apps/server/dist/bin.mjs')],
          env:{...env,ELECTRON_RUN_AS_NODE:'1',T3CODE_DESKTOP_CLI_LAUNCHER:'1'}}
      }
    }
  }
}

async function verifyPort(pid,port,signal) {
  const endpoint = '127.0.0.1:'+port
  const {stdout} = await exec('/usr/sbin/lsof',['-nP','-a','-p',String(pid),'-iTCP@'+endpoint,'-sTCP:LISTEN','-Fn'],
    {timeout:2000,signal})
  if (!stdout.split('\n').includes('n'+endpoint)) throw Error('Invalid desktop listener')
}

module.exports = {helper,orcaCli,t3Bundle,verifyPort}
