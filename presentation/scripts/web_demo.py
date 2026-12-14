from pathlib import Path
import re,json,base64,html
p=Path(__file__).resolve().parents[1]
s=(p/'scripts/cover.html').read_text('utf-8-sig')
tech=(p/'scripts/demo.html').read_text('utf-8-sig')
s=s.replace('<title>','<meta name="theme-color" content="#080d0c"><title>').replace('</p></div>\n</section>','</p><button class="primary" onclick="go(5)">Как устроена глава на орбите　→</button></div>\n</section>')
s=s.replace('@@scene0@@','').replace('@@scene1@@','').replace('@@scene2@@','').replace('<img src="" alt="">','<img alt="">')
s=re.sub(r"const frames=.*?;",'const frames=[assets.euphrosyne,assets.vera,assets.marina];shots.forEach((e,i)=>e.querySelector("img").src=frames[i]);',s)
s=s.replace('<script>',tech+'\n<script>')
assets={}
def data(f):
 mime={'.mp3':'audio/mpeg','.webp':'image/webp','.ttf':'font/ttf'}[f.suffix]
 return 'data:'+mime+';base64,'+base64.b64encode(f.read_bytes()).decode()
for f in (p/'assets/hd').glob('*'):
 if f.suffix in ['.webp','.mp3']:assets[f.stem]=data(f)
for n,t in [('regular','GolosText-Regular'),('bold','GolosText-Bold'),('mono','JetBrainsMono-Regular')]:
 s=s.replace('@@'+n+'@@',data(p/'assets'/(t+'.ttf')))
s=s.replace('@@music@@',data(p/'media/MENU.mp3'))
for n in ['art','logo']:s=s.replace('@@'+n+'@@',assets.pop(n))
src=(p.parent/'chapters/marina/standalone/electricity.gd').read_text('utf8')
for k in ['OFF','SOLUTIONS','LIMIT','SYSTEMS']:
 s=s.replace('@@'+k+'@@',re.search('const '+k+r' := (.*)',src)[1])
lines=src.splitlines()
def code(a,b):
 return '\n'.join('<span data-line="'+str(i)+'">'+re.sub(r'\b(func|var|if|return|int|void)\b',r'<em>\1</em>',html.escape(lines[i-1].expandtabs(2)))+'</span>' for i in range(a,b+1))
assert 'func affected' in lines[90] and 'powered ^=' in lines[104]
s=s.replace('@@CODE@@',code(91,99)+'\n\n'+code(102,105)).replace('@@ASSETS@@',json.dumps(assets,separators=(',',':')))
assert '@@' not in s
dest=p/'slides/ONA-tech.html'
dest.write_text(s,encoding='utf8')
(p/'slides/ONA-preview.html').write_bytes(dest.read_bytes())
print(dest.name,dest.stat().st_size)

