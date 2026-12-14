from production import *
from collections import OrderedDict
extra=A/'extra'; actors=A/'clean'
def sub(s,t,x,y,w,h,size,c):
 sh=body(s,t,x,y,w,h,size,c);sh.TextFrame2.TextRange.Font.Bold=-1;return sh
def h(d,s,i,cat,t,light=False):
 bg(s,LINEN if light else DARK);head(d,s,i,cat,light);title(s,t,53,38,32,INK if light else LINEN)
def trip(d,s,i):
 h(d,s,i,'СЕТТИНГ   /   ПРОЛОГ','Город, в котором больше не встречаются')
 for j,(name,txt) in enumerate([('Улица','Система выбирает каждому жителю персональный маршрут.'),('Дом','Даже круг общения теперь можно заказать вместе с другими услугами.'),('Площадь','Общие встречи признаны неэффективными. Площади переходят в режим тишины.')]):
  x=j*321
  media(s,M/f'CITY{j+1}.mp4',x,137,318,178.875,A/f'city{j+1}.png',f'CITY{j+1}')
  mono(s,'0'+str(j+1)+'   /   00:03',x+21,332,245,RED,11)
  sub(s,name,x+21,357,280,38,21,LINEN)
  body(s,txt,x+21,402,279,90,15.5,LINEN)
 mono(s,'НАЖМИТЕ НА ЛЮБОЙ КАДР   /   АНИМАЦИИ ДЛЯ ГОРОДСКОЙ СВОДКИ БЕЗ ЗВУКА',22,502,900,FAINT,11)
 notes(s,['chapters/intro/gifs/1.gif, 2.gif, 3.gif. Исходники анимаций, конвертация в H.264.','chapters/intro/intro.gd, LINES и BROADCAST_IMAGES.'])
def panel(d,s,i,cat,t,img,subtitle,copy,ref,flipped=False):
 h(d,s,i,cat,t,flipped)
 x=38 if flipped else 617
 crop(s,img,365 if flipped else 0,128,595,363,.50,.40)
 sub(s,subtitle,x,134,314,100,21,RUST if flipped else RED)
 body(s,copy,x,235,313,259,17,INK if flipped else LINEN)
 notes(s,[ref])
def compare2(d,s,i):
 h(d,s,i,'ХУДОЖЕСТВЕННАЯ РАБОТА   /   СТАНЦИЯ','Из чего складывается ощущение полёта',True)
 for x,f,label in [(0,A/'before/station.png','БЛОКИНГ   /   РУБКА'),(482,AS/'marina.png','ФИНАЛ   /   РУБКА')]:
  mono(s,label,x+32,118,425,RUST,12)
  crop(s,f,x,150,478,243,.5,.6)
 body(s,'В обеих версиях курс задаёт круглая антенна в центре окна. В финале у пульта появился световой контур, а Марина вытянулась в полёте. Теперь по позе видно, что в рубке нет привычной опоры под ногами.',38,417,883,104,17,INK)
 notes(s,['Стартовые кадры chapters/marina/marina.tscn, f35ff8d и a736cdf. Ранний вид из изолированной копии Git.'])
def maps(d,s,i):
 h(d,s,i,'ГРАФИКА   /   ШЕЙДЕРЫ','Как за иллюминатором появляется Земля')
 for j,(key,label,info) in enumerate([('albedo','Цвет поверхности','Контуры материков и шум задают форму побережья.'),('normal','Рельеф','Карта нормалей меняет то, как поверхность отражает свет.'),('orm','Блеск воды','Зелёный канал хранит шероховатость. По ней шейдер выделяет моря.'),('emission','Ночные города','На тёмной стороне планеты проступают огни городов.')]):
  x=38+449*(j%2);y=135+183*(j//2)
  picture(s,A/(key+'.png'),x,y,218)
  mono(s,key.upper(),x+232,y,198,RED,11.5)
  sub(s,label,x+232,y+26,205,35,16,LINEN)
  body(s,info,x+232,y+60,197,106,14,LINEN)
 mono(s,'chapters/marina/tools/make_earth.py     /     chapters/marina/materials/earth.gdshader',38,495,890,FAINT,10.5)
 notes(s,['chapters/marina/textures/earth_*.png. Стилизованные карты игровой станции.','chapters/marina/materials/earth.gdshader, fragment() и light().'])
def layers(d,s,i):
 h(d,s,i,'ЗВУК   /   ПОСЛАНИЕ ЗЕМЛЕ','Четыре голоса одной композиции')
 body(s,'В начале сеанса все дорожки запускаются одновременно. Когда Марина переходит к следующей части рассказа, игра за 0,8 секунды открывает новый слой музыки.',38,118,867,86,18,LINEN)
 for j,(key,label) in enumerate([('air','Воздух'),('pad','Гармония'),('pulse','Пульс'),('melody','Мелодия')]):
  x=38+225*j
  mono(s,'0'+str(j+1)+'   /   '+key.upper(),x,240,205,RED,12)
  media(s,M/(key+'.mp3'),x,279,55,55,R/'Menu/stork_sun.png',key)
  sub(s,label,x,353,214,42,20,LINEN)
  mono(s,'00:16',x,399,144,FAINT,12)
 body(s,'Нажмите на аиста, чтобы услышать отдельную дорожку. Повторный щелчок ставит её на паузу.',38,466,885,63,15,FAINT)
 notes(s,['chapters/marina/standalone/earth_audio.gd, mix_stage(). Отдельные дорожки contact_air, contact_pad, contact_pulse, contact_melody. Перекодированы из Ogg в MP3.'])
def profile(d,s,i):
 h(d,s,i,'ТЕХНОЛОГИИ   /   ОПТИМИЗАЦИЯ','Что меняют три режима графики',True)
 for j,(v,t,detail) in enumerate([('100%','Качество','Полное разрешение, сглаживание MSAA 2×. Допустимая ошибка детализации составляет один пиксель.'),('77%','Баланс','FSR увеличивает изображение до размера экрана. Сглаживание остаётся, порог детализации растёт до двух пикселей.'),('55%','Производительность','Сглаживание MSAA выключено. Игра упрощает эффекты окружения и повышает порог до четырёх пикселей.')]):
  x=38+j*301
  text(s,v,x,147,275,93,56,RUST,True)
  sub(s,t,x,252,286,40,19,INK)
  body(s,detail,x,310,268,149,16,INK)
 body(s,'Проценты показывают масштаб рендера по каждой оси. Частота кадров зависит от компьютера и сцены.',38,474,884,55,14,GRAY)
 notes(s,['core/graphics_settings.gd, PRESETS. Значения конфигурации, не замеры частоты кадров.'])
def cast(d,s,i):
 h(d,s,i,'АНИМАЦИЯ   /   ПЕРСОНАЖИ','Как проверить движение до сборки уровня')
 for j,(k,label,why) in enumerate([('partizan','Партизан','Поза за укрытием и переход к жесту.'),('vera','Вера','Поворот корпуса и направление взгляда.'),('marina','Марина','Наклон корпуса при переходе от зависания к полёту.')]):
  x=321*j
  crop(s,actors/(k+'.png'),x,132,318,202,.5,.56)
  sub(s,label,x+23,353,281,35,19,LINEN)
  body(s,why,x+23,399,269,77,16,LINEN)
 mono(s,'ТЕСТОВЫЕ СЦЕНЫ ПЕРСОНАЖЕЙ В GODOT',23,493,875,FAINT,11)
 notes(s,['characters/partizan/partizan_preview.tscn, characters/vera/vera_preview.tscn, characters/marina/marina_preview.tscn. Кадры тестовых сцен.'])
def codepage(d,s,i,cat,t,path,lo,hi,desc,bottom):
 h(d,s,i,cat,t)
 code=(R/path).read_text('utf8').splitlines()[lo-1:hi]
 import textwrap
 code=textwrap.dedent('\n'.join(code)).replace('\t','  ')
 if 'fx.setup(' in code:
  code=code.replace('(pos: Vector3, size: float, duration: float, wave := 0.0)', '(\n    pos: Vector3, size: float,\n    duration: float, wave := 0.0\n)').replace('{"scale": size, "duration": duration, "shockwave_radius": maxf(0.1, wave)}})','{\n    "scale": size, "duration": duration,\n    "shockwave_radius": maxf(0.1, wave)\n  }})')
 if 'GROUP_BUDGET' in code:
  code='\n'.join(l for l in code.splitlines() if not l.strip().startswith('#'))
 widest=max(map(len,code.splitlines()))
 mono(s,path+'    /    '+str(lo)+'–'+str(hi),38,136,892,RED,12)
 text(s,code,38,175,535,270,min(13.5 if code.count("\n")>10 else 15,int(535/.61/widest*2)/2),LINEN,font=MONO)
 body(s,desc,601,187,316,244,17,LINEN)
 body(s,bottom,38,453,876,75,15,FAINT)
 notes(s,[path+' L'+str(lo)+'–'+str(hi)+'. Изменены переносы и отступы, комментарии опущены.'])
def end(d,s,i):
 bg(s,DARK);head(d,s,i,'ОНА   /   ЭПИЛОГ')
 crop(s,extra/'report.png',380,82,580,420,.54,.3)
 sub(s,'Кому вы расскажете эту историю?',38,116,322,153,31,LINEN)
 body(s,'Улита передаёт свою дощечку Ивасю. Вера называет имя, которое обещали забыть. Марина оставляет место за столом для следующего ребёнка.',38,276,308,178,17,LINEN)
 link(mono(s,'ВЕРНУТЬСЯ К НАЧАЛУ',38,480,305,RED,13),d.Slides(1))
 notes(s,['Сюжетный итог. chapters/outro/report.gd, chapters/marina/standalone/contact_bridge.gd, characters/interrogation/game/lines_ru.gd.'])

