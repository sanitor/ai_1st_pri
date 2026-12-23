"""Draw the bilingual support chart using the desktop source catalog."""
from pathlib import Path
import json
from html import escape

ROOT = Path(__file__).resolve().parents[2]
SOURCES = json.loads((ROOT / 'apps/desktop/sources/catalog.json').read_text())
ICONS = {
    'macOS': '<rect x="3" y="5" width="34" height="24" rx="4"/><path d="M14 35h12m-6-6v6M11 14v1m18-1v1m-14 6q5 4 10 0"/>',
    'Windows': '<path fill="currentColor" stroke="none" d="M4 4h15v15H4zm17 0h15v15H21zM4 21h15v15H4zm17 0h15v15H21z"/>',
    'Ubuntu': '<circle cx="20" cy="20" r="11" stroke-dasharray="17 6" stroke-width="4"/><g fill="currentColor"><circle cx="4" cy="20" r="2"/><circle cx="28" cy="6" r="2"/><circle cx="28" cy="34" r="2"/></g>',
    'orca': '<path d="M3 25Q12 9 19 14Q19 8 14 5Q24 5 27 15Q30 18 37 16Q32 21 35 26L29 23Q16 35 3 25Z"/><circle cx="12" cy="22" r="1"/>',
    'codex': '<path d="M12 10 3 20l9 10m16-20 9 10-9 10M24 5l-8 30"/>',
    'thinkrail': '<path d="M9 5v30M31 5v30M5 10h30M5 20h30M5 30h30"/>',
    't3code': '<path d="M3 9h15m-7.5 0v22M23 9h7q10 4 0 11h-5 5q11 6 0 11h-7"/>',
    'Copilot': '<path d="M3 15Q3 5 13 5h14q10 0 10 10v6q0 9-10 9H17L8 36v-7q-5-1-5-8zM12 18h1m6 0h1m6 0h1"/>'
}
def chart(zh,mobile=False):
    width,height=(460,918) if mobile else (960,396)
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}" font-family="system-ui, sans-serif">',
           f'<rect width="{width}" height="{height}" rx="24" fill="#f5f3e9"/>']
    def text(x,y,s,size=22,color='#183e39',bold=650):
        out.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" font-weight="{bold}">{escape(s)}</text>')
    def tile(index,key,title,sub,status=0,app=False):
        if mobile:
            x,y=28,(411 if app else 65)+index*98
        else:
            x,y=28+index%3*311,(217 if app else 65)+index//3*92
        color=['#0c6958','#365e9e','#9b4b1d'][status]
        bg=['#d5efe1','#dfeafa','#ffead3'][status]
        out.append(f'<rect x="{x}" y="{y}" width="56" height="56" rx="16" fill="{bg}"/><g transform="translate({x+8} {y+8})" color="{color}" stroke="currentColor" fill="none" stroke-width="2.7" stroke-linecap="round" stroke-linejoin="round">{ICONS[key]}</g>')
        text(x+71,y+23,title)
        text(x+71,y+49,sub,18,color,520)
    text(28,41,'桌面系统' if zh else 'Desktop platforms',24)
    tile(0,'macOS','macOS 14+', 'Apple Silicon')
    tile(1,'Windows','Windows','x64')
    tile(2,'Ubuntu','Ubuntu Linux','计划支持' if zh else 'Planned',2)
    out.append('<path stroke="#d1d8cd" d="M28 340H432"/>' if mobile else '<path stroke="#d1d8cd" d="M28 150H932"/>')
    text(28,378 if mobile else 190,'AI 应用' if zh else 'AI apps',24)
    text((421 if mobile else 925)-(157 if zh else 174),378 if mobile else 190,'每次连接一个来源' if zh else 'One app at a time',18,'#496659',500)
    for i,src in enumerate(SOURCES):
        exp=src.get('experimental',False)
        title='Codex · ChatGPT' if src['id']=='codex' else src['label']
        tile(i,src['id'],title,('实验接入' if zh else 'Experimental') if exp else ('默认来源' if zh else 'Default'),int(exp),app=True)
    tile(len(SOURCES),'Copilot','Microsoft Copilot','桌面版预研' if zh else 'Desktop · exploring',2,app=True)
    return '\n'.join(out+['</svg>',''])

if __name__=='__main__':
    for zh in [True,False]:
        name='support-zh.svg' if zh else 'support.svg'
        (ROOT/'docs/screenshots'/name).write_text(chart(zh))
