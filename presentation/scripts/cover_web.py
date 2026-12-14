from pathlib import Path
from base64 import b64encode
import re
p=Path(__file__).resolve().parents[1]
files={'art':'assets/cover.png','logo':'assets/mark.png','music':'media/MENU.mp3','regular':'assets/GolosText-Regular.ttf','bold':'assets/GolosText-Bold.ttf','mono':'assets/JetBrainsMono-Regular.ttf'}
for i,k in enumerate(['euphrosyne','vera','marina']):
 files['scene'+str(i)]='assets/'+k+'-scene.png'
 files['game'+str(i)]='assets/chapters/'+k+'.png'
def embed(m):
 f=p/files[m[1]]
 mime={'.png':'image/png','.mp3':'audio/mpeg','.ttf':'font/ttf'}[f.suffix]
 return 'data:'+mime+';base64,'+b64encode(f.read_bytes()).decode()
html=re.sub(r'@@(\w+)@@',embed,(p/'scripts/cover.html').read_text('utf-8-sig'))
dest=p/'slides/ONA-preview.html'
dest.write_text(html,encoding='utf8')
print(dest.name,dest.stat().st_size)

