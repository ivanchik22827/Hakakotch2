from evidence import *
import clips
sources={r[0]:r for r in data}
sources['57'][3]='Сначала культура'
sources['57'][5]='Сепаратор первым'
sources['57'][7]='Общий финал'
def custom(d,s,i,k):
 if evidence(d,s,i,k):return
 def exhibit(cat,t,img,subt,copy,ref,flip=False):panel(d,s,i,cat,t,img,subt,copy,ref,flip)
 if k=='17':return trip(d,s,i)
 if k=='04':return exhibit('ОБ ИГРЕ   /   ПК','Девушка из будущего входит в общую память',A/'city1.png','Сюжетное приключение для одного игрока','В городе будущего людям больше не нужно встречаться. Одной девушке снятся незнакомые лица.\n\nДоктор К. предлагает ей войти в общую память. Вернуться из неё удавалось ещё не всем.'.replace('Вернуться из неё удавалось ещё не всем.','Сможет ли она вернуться, он не знает.'),'chapters/intro/intro.gd')
 if k=='07':return exhibit('КОНЦЕПЦИЯ   /   ЦЕЛЕВАЯ АУДИТОРИЯ','Кому адресована «ОНА»',A/'city2.png','Тем, кто любит сюжетные приключения','Игра рассчитана и на тех, кто интересуется историей Беларуси, и на тех, кто впервые услышит имена героинь.\n\nПостановочные сцены дают прожить историю. После финала можно прочитать биографии всех трёх женщин.','Menu/credits/credits_text.gd',True)
 if k=='23':return exhibit('СЮЖЕТ   /   ПРОЛОГ','Решение героини',extra/'intro.png','«Понимаю. Я всё равно пойду».','В городской сводке звучит обещание хранить память вместо людей. Доктор предлагает девушке проверить, осталась ли у неё живая связь с прошлым.\n\nОна закрывает глаза. НИТЬ сообщает, что точка входа неизвестна.','chapters/intro/intro.gd, LINES',True)
 if k=='35':return exhibit('СЕЛЬЦО   /   ПЛОЩАДЬ','Первая буква Ивася',A/'late.png','«Аз. С неё всё начинается».','Улита запомнила букву и приносит дощечку. Игрок кладёт её на лавку перед Ивасем. Теперь нужно дождаться, пока мальчик сам решится прочитать букву.\n\nПозже здесь откроется школа.','chapters/euphrosyne/euphrosyne_chapter.gd',True)
 if k=='41':return exhibit('ВИТЕБСК   /   СОПРОВОЖДЕНИЕ','Дорога к связному',actors/'courier.png','Встреча в тестовой сцене','Сначала Вера держит путь к железной дороге. Там ей помогает партизан. Дальше важно сохранить контакт с людьми, которых она сопровождает.\n\nУ связного Вера передаёт сведения. Теперь ей предстоит обратная дорога.','characters/courier/courier_preview.tscn. Тестовый кадр. chapters/vera/vera.gd',True)
 if k=='42':return exhibit('ВИТЕБСК   /   ОБРАТНЫЙ ПУТЬ','От проспекта до допроса',A/'hands.png','Вера приходит в себя','На обратном пути меняются свет и расположение завалов. У машины городской интерфейс исчезает.\n\nВ следующем кадре игрок смотрит на собственные руки глазами Веры. Теперь всё его внимание сосредоточено на голосе напротив.','characters/interrogation/interrogation_game.tscn, кадр 23')
 if k=='45':return exhibit('ВИТЕБСК   /   ПОСТАНОВКА','По разные стороны стола',clean/'interrogation.png','Репетиция в Godot','В тестовой сцене режиссёр видит обоих персонажей и может проверить жесты и паузы. В самой игре камера занимает место Веры.\n\nПоворот головы становится ответом на вопрос Краузе.','characters/interrogation/interrogation_preview.tscn. Кадр постановочного предпросмотра.',True)
 if k=='49':return exhibit('ОРБИТА   /   УПРАВЛЕНИЕ','Как остановиться у терминала',actors/'marina.png','Тестовая сцена движения','Если отпустить клавишу, Марина продолжит плыть. У поручня сопротивление возрастает, чтобы её не унесло от прибора.\n\nКонтроллер передаёт скорость движения в анимацию. Поза плавания постепенно сменяется зависанием.','chapters/marina/scripts/float_player.gd, characters/marina/marina_preview.tscn.',True)
 if k=='59':return exhibit('ФИНАЛ   /   КЛИНИКА','Когда она открывает глаза',extra/'outro.png','«Слышишь меня? С возвращением».','За время погружения доктор успел постареть. Теперь он предлагает посмотреть телевизор вместе.\n\nТолько что Марина просила детей оставить за столом место для другого человека. Доктор уже нашёл такое место рядом с собой.','chapters/outro/outro.gd')
 if k=='60':return exhibit('ФИНАЛ   /   РЕПОРТАЖ','Что означает «ОНА»',extra/'report.png','Общество наследия и антропологии','Ведущие поздравляют институт с двадцатилетием. Корреспонденты ездят по Беларуси и собирают истории женщин.\n\nВ прологе система объявляла встречи ненужными. Теперь люди сами приходят друг к другу, чтобы слушать и рассказывать.','chapters/outro/report.gd, DIALOGUE',True)
 if k=='65':return cast(d,s,i)
 if k=='67':return compare2(d,s,i)
 if k=='69':return exhibit('ШЕЙДЕРЫ   /   МЕНЮ','Как перья превращаются в буквы',A/'feather.png','Крупный план крыла','Шейдер разбивает изображение на 115 × 77 ячеек. Для каждой он считывает цвет из центра и подбирает букву по яркости.\n\nСлучайное смещение разрывает ровную сетку. На концах крыльев штрихи гравюры распадаются на отдельные знаки.','Menu/memory.gdshader')
 if k=='MAP':return maps(d,s,i)
 if k=='70':return codepage(d,s,i,'ИНСТРУМЕНТЫ   /   GODOT','VFX Forge в главе Веры','chapters/vera/vera.gd',1866,1872,'В редакторе команда собирает эффект из слоёв и проверяет его в окне предпросмотра. В игре сцена передаёт эффекту размер, длительность и радиус волны.','Взрыв использует VFX Forge. Для огня в бочках команда подключила отдельный набор Emberset.')
 if k=='73':return layers(d,s,i)
 if k=='76':return profile(d,s,i)
 if k=='75':return codepage(d,s,i,'АРХИТЕКТУРА   /   ЗАГРУЗКА','Как игра готовит следующую главу','chapters/transitions/chapter_handoff.gd',22,32,'Игра запрашивает ресурсы по группам и сохраняет ссылки на них до создания сцены. Если работа заняла 1,5 мс, загрузчик уступает кадр рендеру.','Порог 1,5 мс определяет момент проверки. Одна тяжёлая операция может занять больше времени.')
 if k=='78':return codepage(d,s,i,'АНИМАЦИЯ   /   ВИТЕБСК','Почему шаг не начинается заново','chapters/vera/scripts/locomotion.gd',32,40,'Контроллер подбирает клип по состоянию персонажа. Если этот клип уже идёт, он продолжает проигрываться. Для перехода к новому движению отведено 0,2 секунды.','Скорость клипа зависит от фактической скорости персонажа. Коэффициент ограничен диапазоном от 0,6 до 1,6.')
 if k=='AI':return exhibit('ТЕХНОЛОГИИ   /   ВИТЕБСК','Поведение персонажей в городе',A/'vera-scene.png','Четыре состояния противника','Персонаж ждёт активации, перемещается к укрытию и меняет позу на месте. При переходе к следующей точке контроллер заново строит маршрут.\n\nЧетвёртое состояние завершает поведение персонажа и включает финальную анимацию.','chapters/vera/scripts/enemy.gd',True)
 if k=='END':return end(d,s,i)
 return layout(d,s,i,sources[k])
def make():
 keys='01 03 04 05 07 08 11 17 23 24 26 32 35 38 RX01 39 RX02 41 42 45 44 48 49 50 51 52 53 57 55 59 60 62 65 68 67 69 MAP FORGE 70 72 THEME 73 74 SAVE 75 76 77 AI 78 79 80 81 82 83 END'.split()
 sections=[('04','Игра и аудитория'),('11','Механики и мир'),('24','Меню и настройки'),('32','Евфросиния Полоцкая'),('39','Вера Хоружая'),('48','Марина Василевская'),('59','Возвращение и финал'),('65','Искусство и звук'),('74','Технологии и код'),('81','Производство и команда')]
 if '--separator' in sys.argv:
  a,b=keys.index('51'),keys.index('53')
  keys[a],keys[b]=keys[b],keys[a]
  clips.slots['W11']['after']='53'
  clips.slots['W13']['after']='51'
 staged=clips.stage(keys) if '--clips' in sys.argv else {}
 if '--clips' in sys.argv and not staged:raise ValueError('Нет утверждённых видео в media/approved')
 path=OUT/('ONA-media.pptx' if staged else 'ONA-showcase.pptx')
 if staged:sections=[(k,t) for k,t in [('T01','Трейлер')] if k in staged]+sections+([('FULL','Полное прохождение')] if 'FULL' in staged else [])
 with session() as app:
  d=deck(app,len(keys))
  try:
   for i,k in enumerate(keys,1):
    s=d.Slides(i);s.Name='ONA_'+k
    if k in staged:clips.clip(d,s,i,k,staged[k]);continue
    if k!='03':custom(d,s,i,k);continue
    bg(s,LINEN);crop(s,A/'cover.png',0,0,308,540,.52,.5)
    title(s,'Оглавление',28,346,37,INK,560)
    for j,(dest,label) in enumerate(sections):
     n=keys.index(dest)+1;y=97+j*(346/len(sections))
     link(mono(s,str(n).zfill(2),347,y+3,38,RUST,13),d.Slides(n))
     link(text(s,label,395,y,532,32,18,INK,True),d.Slides(n))
    media(s,M/'MENU.mp3',344,456,43,43,R/'Menu/stork_sun.png',key='MENU')
    text(s,'Нажмите на аиста в режиме показа, чтобы услышать тему меню.',398,464,536,39,14,INK)
    notes(s,['music/main_final.wav, отрывок 00:38–01:00.'])
   save(d,path)
  except Exception:
   print('failed',i,k);d.Saved=-1;d.Close();raise
  items=[(2,'MENU'),(keys.index('THEME')+1,'THEME')]+[(keys.index('17')+1,'CITY'+str(j)) for j in (1,2,3)]+[(keys.index('73')+1,k) for k in ['air','pad','pulse','melody']]
  if staged:
   (Q/'media-order.json').write_text(json.dumps(keys))
   reopen(app,path,'media-',items+[(keys.index(n)+1,n) for n in staged] if '--play' in sys.argv else [])
   return
  reopen(app,path,'work-',items if '--play' in sys.argv else [])
 sheet=Image.new('RGB',(4*364,((len(keys)+3)//4)*207),'#34403b')
 for i in range(len(keys)):
  im=Image.open(RE/f'work-{i+1:02}.png');im.thumbnail((360,203),Image.Resampling.LANCZOS);sheet.paste(im,(i%4*364,i//4*207))
 sheet.save(RE/'showcase.jpg',quality=93)
 (Q/'order.json').write_text(json.dumps(keys))
if __name__=='__main__':make()


