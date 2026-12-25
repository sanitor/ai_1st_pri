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
  if (!row.linked || !['idle','done','write','wait','error'].includes(row.mode) ||
      typeof reply!=='string' || !reply || reply.length>65536) return []
  const project=typeof root==='string' && path.isAbsolute(root) && !/[\p{C}]/u.test(root) &&
    !/^[\\/]{2}/.test(root) && path.parse(root).root!==root
  const items=new Map()
  const pattern=/(?:(!?)\[[^\]\n]{0,512})?\]\(([^)\n]+)\)|`([^`\n]+)`|(?:^|\s)([^\s`()[\]]+\.[a-zA-Z0-9]{2,5})(?=[。，,;\s]|$)/gu
  let budget=24
  for(const match of reply.replace(/```[\s\S]*?(?:```|$)/g,' ').matchAll(pattern)){
    try {
      const link=match[2]?.trim().replace(/^<(.+)>$/,'$1')
      const image=match[1]==='!'
      // Only explicit Markdown image references. Never fetch on hover.
      if (link && /^https:\/\//i.test(link)) {
        if (link.length>2048 || /[\s\\\p{C}]/u.test(link)) continue
        const url=new URL(link)
        if (url.username || url.password || (!image && !/\.(png|jpe?g|webp|gif|bmp|avif)$/i.test(url.pathname))) continue
        const name=url.host+' · '+(url.pathname.split('/').pop()||'▧')
        items.set(url.href,{imageUrl:url.href,name,token:key(row.id,row.eventId,reply,url.href)})
        if(items.size===3) break
        continue
      }
      if (!project || (!image && !['idle','done'].includes(row.mode))) continue
      const raw=link?decodeURIComponent(link):match[3]||match[4]
      if (image && !/\.(png|jpe?g|webp|gif|bmp)$/i.test(raw)) continue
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
