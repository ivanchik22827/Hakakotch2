from clips import *
from prepare import ff
with tempfile.TemporaryDirectory(dir=Q) as temp:
 folder=Path(temp)
 ff(M/'CITY1.mp4',folder/'T01.mp4','-i',M/'MENU.mp3','-vf','scale=1920:1080','-r','30','-t','3','-c:v','libx264','-preset','veryfast','-pix_fmt','yuv420p','-c:a','aac')
 shutil.copyfile(folder/'T01.mp4',folder/'FULL.mp4')
 keys=['01','03','END']
 # Exercise the full insertion sequence using disposable fixtures.
 slots['T01']['title']='Техническая проверка плеера'
 slots['FULL']['title']='Проверка в конце показа'
 incoming=stage(keys,folder)
 assert keys==['01','03','T01','END','FULL']
 with session() as app:
  d=deck(app,len(keys))
  for n in incoming:
   j=keys.index(n)+1
   clip(d,d.Slides(j),j,n,incoming[n])
  path=folder/'player-check.pptx'
  save(d,path)
  for f in folder.glob('*.mp4'):f.unlink()
  check=scan(path)
  assert not check['missing'] and not check['external']
  d=app.Presentations.Open(str(path),-1,0,0)
  try:
   print('embedded',[(n,d.Slides(keys.index(n)+1).Shapes(n).MediaFormat.Length) for n in incoming])
   d.Slides(3).Export(str(Q/'player-test.png'),'PNG',960,540)
  finally:d.Close()

