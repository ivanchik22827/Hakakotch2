from clips import slots
from office import *
import subprocess
def read(f):return json.loads(f.read_text('utf-8-sig'))
def write(f,v):f.write_text(json.dumps(v,ensure_ascii=False,indent=2),'utf8')
sf=P/'slide_manifest.json';mf=P/'media_manifest.json'
s,m=read(sf),read(mf)
doc=OUT/'ONA-showcase.pptx'
keys=read(Q/'order.json')
report=read(Q/'work-report.json')
assert digest(doc)==report['sha256'] and len(keys)==report['slides']
ids={'67':'ART03','69':'TX07','MAP':'TX08','75':'TX04','80':'TX09','SAVE':'S75','55':'S54','45':'S46','END':'S64','THEME':'AUDIO','AI':'AI','FORGE':'FORGE'}
mediaids={'THEME':'A01'}
items={a['id']:a for a in m['items'] if a['id'] not in ['LINEN','RETURN','POSTER']}
slides={a['id']:a for a in s['slides']}
for a in slides.values():
 a.update(review_page=None,status='planned',media=[n for n in a['media'] if n in items],slots=[])
 if a['id']=='S55':a.update(text='',thesis='Полный финальный сеанс с Землёй')
for n,v in slots.items():
 items[n]['integration']=v
 for sid in items[n]['slides']:
  slides[sid]['slots'].append(dict(id=n,**v))
actual=[]
with zipfile.ZipFile(doc) as z,tempfile.TemporaryDirectory() as temp:
 decoded={}
 for f in z.namelist():
  if f.endswith(('.mp4','.mp3','.m4a','.wav')):
   file=z.extract(f,temp)
   subprocess.run(['ffmpeg','-nostdin','-xerror','-v','error','-i',file,'-f','null','-'],check=True)
   decoded[digest(Path(file))]=f
 for i,k in enumerate(keys,1):
  sid=ids.get(k,'S'+k if k.isdigit() else k)
  def xml(section,part):return ET.fromstring(z.read(f'ppt/{section}/{part}{i}.xml'))
  page=xml('slides','slide')
  txt='\n'.join(x.text for x in page.findall('.//{*}t') if x.text)
  refs=[x.text for x in xml('notesSlides','notesSlide').findall('.//{*}t') if x.text and not x.text.isdigit() and x.text!='Источники']
  entry=dict(id=sid,page=i,key=k,text=txt,notes=refs,players=[])
  for sh in page.findall('.//{*}pic'):
   if sh.find('.//{*}media') is None:continue
   name=sh.find('.//{*}cNvPr').get('name')
   n=mediaids.get(name,name.upper())
   f=M/(name+('.mp4' if name.startswith('CITY') else '.mp3'))
   sha=digest(f)
   geom=sh.find('.//{*}xfrm')
   box=[round(int(geom.find('{*}'+a).get(b))/12700,3) for a,b in [('off','x'),('off','y'),('ext','cx'),('ext','cy')]]
   sec=float(subprocess.check_output(['ffprobe','-v','error','-show_entries','format=duration','-of','csv=p=0',str(f)]))
   asset=dict(path=f.relative_to(R).as_posix(),sha256=sha,package=decoded[sha],seconds=sec)
   item=items.setdefault(n,dict(id=n,description='Анимация городской сводки из пролога',required=False))
   item.update(status='embedded',slides=[sid],file=asset['path'],assets=[asset])
   entry['players'].append(dict(id=n,box_pt=box,start='manual'))
  actual.append(entry)
  if sid in slides:
   a=slides[sid];a.update(text=txt,review_page=i,status='working')
   a['slots']+=entry['players']
   a['media']=list(dict.fromkeys(a['media']+[e['id'] for e in entry['players']]))
 assert len(decoded)==sum(len(a['players']) for a in actual)==9
for a in slides.values():a['missing']=[x for x in a['media'] if items[x]['status']=='missing']
s.update(stage='working',working_deck=dict(file=doc.relative_to(R).as_posix(),sha256=digest(doc),bytes=doc.stat().st_size,pages=actual))
m.update(items=list(items.values()),decoded=list(decoded.values()))
write(sf,s);write(mf,m)
print('work',len(actual),'media',len(decoded),'bytes',doc.stat().st_size)

