// Extract paths only from the latest original assistant message, never a
// title, tool input or terminal transcript. Never enumerate the worktree.
const fs=require('node:fs')
const path=require('node:path')
const {key}=require('./shared.cjs')

const extensions=/\.(png|jpe?g|webp|gif|bmp|pdf|mp4|mov|webm|wav|mp3|txt|md)$/i
const invalid=/[\p{C}<>|"?*]|(?:^|[\\/])\.|[. ](?:[\\/]|$)/u

function local(root,raw) {
  raw=raw.replace(/^\.[\\/]/,'')
  if (invalid.test(raw) || raw.length>500 || !extensions.test(raw) ||
      /^(?:[\\/]{2}|\\)/.test(raw) || raw.replace(/^[a-z]:[\\/]/i,'').includes(':')) return
  if (process.platform!=='win32' && raw.includes('\\')) return
  const file=path.resolve(root,raw)
  const relative=path.relative(root,file)
  if (!relative || relative.startsWith('..') || path.isAbsolute(relative) || invalid.test(relative)) return
  let current=root
  for(const part of relative.split(path.sep)) {
    if (/^(?:con|prn|aux|nul|com\d|lpt\d)(?:\.|$)/i.test(part)) return
    current=path.join(current,part)
    if (fs.lstatSync(current).isSymbolicLink()) return
  }
  const stat=fs.statSync(file,{bigint:true})
  if (!stat.isFile() || stat.nlink!==1n || (process.platform!=='win32' && (stat.mode&0o111n)) ||
      fs.realpathSync(file)!==path.join(fs.realpathSync(root),relative)) return
  return {file,name:relative,stamp:[stat.dev,stat.ino,stat.size,stat.mtimeNs,stat.ctimeNs].map(String)}
}

function artifacts(row) {
  const {root,lastAssistantMessage:reply}=row
  if (!row.linked || !['idle','done'].includes(row.mode) || typeof root!=='string' ||
      !path.isAbsolute(root) || /[\p{C}]/u.test(root) || /^[\\/]{2}/.test(root) || path.parse(root).root===root ||
      typeof reply!=='string' || !reply || reply.length>65536) return []
  const items=new Map()
  const pattern=/\]\(([^)\n]+)\)|`([^`\n]+)`|(?:^|\s)([^\s`()[\]]+\.[a-zA-Z0-9]{2,5})(?=[。，,;\s]|$)/gu
  let budget=24
  for(const match of reply.replace(/```[\s\S]*?(?:```|$)/g,' ').matchAll(pattern)){
    try {
      const raw=match[1]?decodeURIComponent(match[1]):match[2]||match[3]
      if (!extensions.test(raw)) continue
      if (--budget<0) break
      const item=local(root,raw)
      if (item) items.set(item.file,{...item,token:key(row.id,row.eventId,reply,item)})
      if (items.size===3) break
    } catch { /* Absent, malformed or inaccessible. */ }
  }
  return [...items.values()]
}
module.exports={artifacts}
