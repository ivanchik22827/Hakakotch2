"""Opt-in delivery staging only. Never scan other folders for approved material."""
from edition import *
from fractions import Fraction
from prepare import still
records="""T01 03 Кинематографический трейлер
W00 24 Главное меню
M02 24 Аист и нить в трёх режимах графики
M01 26 Настройки, пауза и продолжение игры
W01 23 Сводка дня и разговор с доктором
W02 23 Погружение в общую память
W03 32 Три встречи в Сельце
W04 35 Ивась на площади
W05 38 Школа и речь Евфросинии
F01 RX01 Пауза в речи Евфросинии
W06 39 Витебск и дорога к железной дороге
F04 39 Движение по городу
F02 RX02 Гибель и возврат к контрольной точке
F06 RX02 Повторное прохождение участка
W07 41 Путь со спутниками
F05 41 Что происходит, если отстать
W08 42 Возвращение через город
W09 44 Допрос Веры
F03 44 Ошибка во время допроса
W10 50 Первый выход на связь
F07 50 Как исправить настройку канала
W11 51 Первый опыт
F08 51 Ошибка в биолаборатории
W12 52 Восстановление питания
W13 53 Второй опыт
F09 53 Ошибка при работе с прибором
F09A 53 Повторная попытка в лаборатории
F09B 53 Повторная попытка на станции
F11 57 Другой порядок опытов
W14 55 Сеанс связи с Землёй
F10 55 Ошибка в отчёте
W15 59 Встреча с доктором
W16 60 Репортаж об обществе «ОНА»
W17 62 Истории героинь и титры
FULL END Полное прохождение"""
slots={n:dict(after=k,title=t,box_pt=[48,47,864,486],start='manual',expected_file=n+'.mp4') for n,k,t in (x.split(' ',2) for x in records.splitlines())}
def stage(keys,folder=M/'approved',test=False):
 out={}
 for n,slot in slots.items():
  f=folder/slot['expected_file']
  if not f.is_file():continue
  data=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-show_format','-of','json',str(f)]))
  video=next(s for s in data['streams'] if s['codec_type']=='video')
  if not test and (video['codec_name']!='h264' or not any(s['codec_name']=='aac' for s in data['streams']) or (n!='T01' and (video['width']!=1920 or video['height']!=1080 or abs(float(Fraction(video['avg_frame_rate']))-30)>.1))):raise ValueError(f'{f}: check delivery format')
  dur=float(data['format']['duration'])
  poster=f.with_suffix('.png')
  if not poster.exists():
   poster=Q/(n+'-poster.png') if folder==M/'approved' else folder/(n+'-poster.png')
   still(f,poster,ss=min(6,dur*.25))
  out[n]=(f,poster,round(dur))
 for n in reversed(out):keys.insert(keys.index(slots[n]['after'])+1,n)
 return out
def clip(d,s,i,k,detail):
 f,poster,dur=detail
 bg(s,DARK)
 mono(s,f'{i:02}',25,14,34,RED,12)
 text(s,slots[k]['title'],70,8,638,36,18,LINEN,True)
 mono(s,f'{dur//60:02}:{dur%60:02}',719,14,70,RED,12)
 link(mono(s,'К ОГЛАВЛЕНИЮ',805,14,133,LINEN,11.5),d.Slides(2))
 media(s,f,*slots[k]['box_pt'],poster,k)
 notes(s,[f.name, 'Ручной запуск.'])

