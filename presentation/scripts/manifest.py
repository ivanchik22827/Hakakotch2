"""Join the production plan, verified source paths, capture contract and actual local files.
Run with --deliver <capture/deliver> and --first separator if required by the recording.
"""
import json,re,argparse,subprocess,zipfile
from pathlib import Path
from lxml import etree as ET
from PIL import Image
P=Path(__file__).resolve().parents[1]; R=P.parent;Q=P/'qa';A=P/'assets'
arg=argparse.ArgumentParser();arg.add_argument('--deliver',type=Path,default=P/'capture/deliver');arg.add_argument('--first',choices=['biology','separator'],default='biology');args=arg.parse_args()
def read(n):return json.loads((Q/(n+'.json')).read_text('utf-8-sig'))
def dump(n,o):(P/(n+'.json')).write_text(json.dumps(o,ensure_ascii=False,indent=2),'utf8')
def desc(f):
    a={'path':f.relative_to(R).as_posix() if f.is_relative_to(R) else str(f),'bytes':f.stat().st_size,'format':f.suffix[1:],'duration_s':None}
    if f.suffix.lower() in ['.mp3','.wav','.ogg','.mp4','.ogv','.mov','.m4a']:
        v=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries','stream=codec_name,width,height,r_frame_rate:format=duration','-of','json',str(f)]))
        a.update(duration_s=float(v['format']['duration']),streams=v['streams'])
    elif f.suffix.lower() in ['.jpg','.png','.webp']:
        with Image.open(f) as im:a['pixels']=list(im.size)
    return a
def extract(p):
    with zipfile.ZipFile(p) as z:
        return ['\n'.join(ET.fromstring(z.read(f'ppt/slides/slide{i}.xml')).xpath('//*[local-name()="t"]/text()')) for i in range(1,8)]
plan=read('plan_rows');e=read('evidence');records=read('capture_rows')
deck=P/'slides/ONA-07.pptx'
reference=extract(deck) if deck.exists() else []
# The review deck has its own reading order. Numbers in the production deck are derived below.
ref={'S01':1,'S03':2,'S05':3,'S55':4,'S50':5,'S68':6,'TX09':7}
extras={
37:[('RX01','Если Евфросиния не успевает закончить речь','Показать пропущенное действие и реакцию сцены без склейки.',['F01'])],
40:[('RX02','Что происходит после гибели Веры','Показать штатное восстановление и сохранение состояния города.',['F02','F06'])],
45:[('RX03','Ошибка на допросе','Сопоставить преждевременное действие и успешный жест.',['F03'])],
68:[('ART02','Как менялся Витебск','Сравнить блокинг улицы и итоговый маршрут.',['E01','B06']),('ART03','Как менялась станция','Показать переход от объёмов модулей к окружению с цветовыми ориентирами.',['E01','B10'])],
69:[('TX07','Как крыло аиста распадается на буквы','Рассмотреть выбор глифа в ячейке и смешивание с исходной гравюрой.',['S01','B01']),('TX08','Карты поверхности Земли','Показать, как генератор создаёт карты для освещения планеты.',['S02'])],
75:[('TX04','Подготовка следующей главы','Показать жизненный цикл загрузки и момент смены сцены. Не приводить несопоставимые замеры.',[])],
78:[('TX01','Как движение переходит в жест','Реальное дерево анимаций и связанный с ним клип.',['C02'])],
79:[('TX09','Один ход на электрощите','XOR для центрального переключателя и четырёх соседей.',['PANEL'])]}
sources={'ART02':['chapters/vera/vera.tscn'],'ART03':['chapters/marina/marina.tscn'],'TX07':['Menu/memory.gdshader','Menu/menu.gd'],'TX08':['chapters/marina/tools/make_earth.py'],'TX04':['chapters/transitions/chapter_handoff.gd'],'TX01':['chapters/vera/scripts/locomotion.gd'],'TX09':['chapters/marina/standalone/electricity.gd']}
add={1:['MARK','COVER'],3:['LINEN','MENU'],5:['VILLAGE','CITY','ORBIT'],8:['VILLAGE','CITY','ORBIT'],13:['F04','F05'],18:['B03'],24:['W00'],38:['B04'],42:['B08'],48:['B12'],50:['F07','RADIO'],51:['F08','CULTURE'],52:['F09','PANEL'],53:['F09','SEP'],54:['F10','EARTH'],55:['RETURN'],57:['F11'],68:['EARLY','VILLAGE'],72:['TRACK'],73:['AIR','PAD','PULSE','MELODY'],81:['G01']}
series=[]
def push(id,row,title,brief,layout,ids,priority,sources):
    j=ref.get(id); review=reference[j-1] if j and reference else None
    series.append(dict(id=id,number=len(series)+1,section=row['section'],thesis=title,text=review,brief=brief,layout=layout,priority=priority,sources=sources,media=list(dict.fromkeys(ids)),status='reference_for_approval' if review else 'planned',review_page=j))
if args.first=='separator':plan[50],plan[52]=plan[52],plan[50]
for r in plan:
    n=r['number'];ids=[i for i in r['media'] if i not in ['W11','W13','E03','G01']]+add.get(n,[])
    if n in (51,53):ids.insert(0,'W11' if (n==51)==(args.first=='biology') else 'W13')
    if n==54:ids=[x for x in ids if x!='W14']
    match=re.search(r'\b(COVER|INDEX|EDITORIAL|GRID|VIDEO|STORY|MECHANIC|COMPARISON|TECH|DATA|CREDITS)\b',r['content'])
    layout=match.group(1) if match else 'TECH'
    push(f'S{n:02}',r,'Как менялся двор в Сельце' if n==68 else r['title'],r['content'],layout,ids,r['priority'],e[str(n)])
    for id,title,brief,ids in extras.get(n,[]):
        push(id,r,title,brief,'VIDEO' if id.startswith('RX') else ('COMPARISON' if id.startswith('ART') else 'TECH'),ids,'P0' if id.startswith('RX') else 'P1',sources.get(id,e[str(n)]))
assert len(series)==94 and series[-1]['id']=='S84'
files={'MARK':'assets/mark.png','COVER':'assets/cover.png','LINEN':'assets/linen.png','MENU':'media/MENU.mp3','RETURN':'media/RETURN.mp4','POSTER':'assets/return.png','EARLY':'assets/before/village.png','RADIO':'assets/puzzles/signal_framed.png','PANEL':'assets/puzzles/electricity.png','CULTURE':'assets/puzzles/biology.png','SEP':'assets/puzzles/separator.png','EARTH':'assets/puzzles/earth_contact.png','VILLAGE':'assets/chapters/euphrosyne.png','CITY':'assets/chapters/vera.png','ORBIT':'assets/chapters/marina.png','TRACK':'../music/main_final.wav','G01':'qa/inventory.json'}
for k in ['air','pad','pulse','melody']:files[k.upper()]='../chapters/marina/sounds/contact_'+k+'.ogg'
info={r['id']:r for r in records}
for k,v in files.items():info[k]={'id':k,'description':{'RETURN':'Видеослой из contact_return.ogv, без игровых шейдеров и звука. Только для эталона.','MENU':'22 секунды из main_final.wav, только по клику.','TRACK':'Тема меню. Отождествление с «Заревом» не подтверждено по имени файла.','EARLY':'Вид из раннего блокинга, Git 2355405.','G01':'Инвентаризация Git на a736cdf.'}.get(k,v),'required':False}
found=[f for f in args.deliver.rglob('*') if f.is_file()] if args.deliver.exists() else []
for k,v in info.items():
    v.pop('slide_numbers',None);v['slides']=[s['id'] for s in series if k in s['media']]
    if k=='POSTER':v['slides']=['S55']
    if k in ['F09A','F09B']:v['alternative_for']='F09';v['slides']=['S52','S53']
    if k in files:paths=[(P/files[k]).resolve()]
    else:paths=[f.resolve() for f in found if re.match(re.escape(k)+r'(?:$|[_. -])',f.stem,re.I)]
    paths=[f for f in paths if f.exists()]
    v['assets']=[desc(f) for f in paths];v['status']=('local' if k in files else 'received_unverified') if paths else 'missing'
    if k.startswith('W') or k in ('T01','FULL','M01','M02') or k.startswith('F0') or k in ('F10','F11'):
        v['expected_file']=k+'.mp4'
    v['file']=v['assets'][0]['path'] if len(paths)==1 else None
    if k=='RETURN':v['poster']='POSTER'
    if k=='B04':v['aliases']=['E03']
    if k=='P01':v['note']='Интеграция прибора. Чистые скриншоты соответствуют B11.'
for s in series:
    assert all((R/f).exists() for f in s['sources']),s
    s['missing']=[k for k in s['media'] if info[k]['status']=='missing']
    s['slots']=[]
    for k in s['media']:
        if 'expected_file' not in info[k] and k not in ('RETURN','MENU','A01','A02'):continue
        rect=[38,132,552,310.5] if k=='RETURN' else ([324,404,37,37] if k=='MENU' else ([38,362,44,44] if k in ('A01','A02') else [38,105,672,378]))
        s['slots'].append(dict(id=k,box_pt=rect,start='manual',poster=info[k].get('poster','frame_from_source'),mode='approval_only' if k in ['RETURN','MENU'] else ('evidence' if k.startswith('F') and s['layout']!='VIDEO' else 'primary')))
dump('slide_manifest',{'revision':'a736cdf','stage':'approval','order_of_labs':args.first,'canvas_pt':[960,540],'slides':series})
dump('media_manifest',{'revision':'a736cdf','capture_contract':'presentation/ONA_CAPTURE_AGENT_PROMPTS.md','base':'repository root','items':list(info.values()),'handoff':{k:next((desc(f.resolve()) for f in found if f.name==k),None) for k in ['MANIFEST.csv','WALKTHROUGH_TIMECODES.csv','COVERAGE.md']}})
print(len(series),'slides',len(info),'media IDs',len([x for x in info.values() if x['assets']]),'local or received')

