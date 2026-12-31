"""Build the standalone GitHub Pages artifact with Python's standard library."""
from pathlib import Path
import re
from shutil import copyfile
from support import ROOT, chart

HERE=Path(__file__).parent
OUT=ROOT/'dist/pages'
OUT.mkdir(exist_ok=True,parents=True)
SHOTS=ROOT/'docs/screenshots'
VERSION=(ROOT/'VERSION').read_text().strip()
repo='https://github.com/sanitor/ai_1st_pri'
for asset in ['hero.webp','slow.webp','editor.webp','uniform.webp']:
    copyfile(SHOTS/asset,OUT/Path(asset).name)
for asset in ['settings-app.png','settings-app-en.png','minimized.png']:
    copyfile(SHOTS/'classroom'/asset,OUT/asset)
for state in ['waiting-desktop.webp','done-desktop.webp']:
    copyfile(SHOTS/'states'/state,OUT/state)
(OUT/'.nojekyll').touch()
copyfile(ROOT/'apps/desktop/classroom.svg',OUT/'icon.svg')
copyfile(HERE/'desks.png',OUT/'desks.png')
copyfile(HERE/'style.css',OUT/'style.css')
for zh in [False,True]:
    def tr(en,cn):
        return cn if zh else en
    graph=tr('support.svg','support-zh.svg')
    if (SHOTS/graph).read_text()!=chart(zh):
        raise ValueError('Regenerate the compatibility chart with python3 marketing/site/support.py')
    copyfile(SHOTS/graph,OUT/graph)
    (OUT/graph.replace('support','mobile')).write_text(chart(zh,True))
    html=(HERE/'page.html').read_text()
    html=re.sub(r'\[\[(.*?)\|(.*?)\]\]',lambda m:tr(*m.groups()),html)
    html=html.replace('@repo',repo).replace('@version',VERSION)
    (OUT/tr('index.html','zh.html')).write_text(html)
