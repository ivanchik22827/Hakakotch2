"""ОНА • seven approval pages. Real PowerPoint objects and media."""
from office import *
import sys,re
from prepare import still
from PIL import Image
import subprocess
from contextlib import suppress

REV='a736cdf'
AS=A/'chapters'; PU=A/'puzzles';B=A/'before/village.png'
# Text, diagram, and navigation remain editable. Crops are native picture frames.
def crop(s,path,x,y,w,h,fx=.5,fy=.5,name=None):
    with Image.open(path) as im: iw,ih=im.size
    scale=max(w/iw,h/ih);pw=iw*scale;ph=ih*scale
    sh=picture(s,path,x,y,w,h,name)
    sh.LockAspectRatio=0
    cr=sh.PictureFormat.Crop
    cr.ShapeWidth=w;cr.ShapeHeight=h;cr.PictureWidth=pw;cr.PictureHeight=ph
    cr.PictureOffsetX=(pw-w)*(.5-fx);cr.PictureOffsetY=(ph-h)*(.5-fy)
    cr.ShapeLeft=x;cr.ShapeTop=y
    return sh
def mono(s,t,x,y,w,c,pt=11,h=21,align=1):
    return text(s,t,x,y,w,h,pt,c,font=MONO,align=align)
def head(d,s,i,section,light=False,end=920):
    color=RUST if light else RED;body=INK if light else LINEN
    mono(s,'%02d'%i,38,22,28,color,12)
    mono(s,section,78,22,480,body,12)
    link(mono(s,'К ОГЛАВЛЕНИЮ',end-128,22,128,body,11.5,20,3),d.Slides(2))
def title(s,t,y=52,x=38,pt=35,c=INK,w=885):
    return text(s,t,x,y,w,pt*1.36,pt,c,True,name='Title')
def notes(s,src):
    n=s.NotesPage.Shapes.Placeholders(2).TextFrame.TextRange
    n.Text='Источники\r'+'\r'.join(src);n.Paragraphs(1,1).Font.Bold=-1
    n.Paragraphs(2,len(src)).ParagraphFormat.Bullet.Visible=-1
def cover(d,s):
    bg(s,'080D0C')
    # Native art contains the in-game red thread, solar disk and the stork.
    picture(s,A/'cover.png',960-540*682/588,0,540*682/588,540,'Аист и солнце из меню')
    logo=picture(s,A/'mark.png',29,115,337,None,'ОНА')
    link(logo,d.Slides(2))
    mono(s,'ЦИФРОВОЕ ПРОТОТИПИРОВАНИЕ',40,33,354,LINEN,13)
    text(s,'Игра о белорусских\nженщинах',40,290,342,88,26,LINEN,True,name='Subtitle')
    mono(s,'ХАКАТОН  2026',40,435,265,FAINT,11.5)
    text(s,'«Шустрый хог 2.6»',39,458,325,42,22,LINEN,True)
    notes(s,['Menu/menu.tscn, Menu/letters.gdshader, Menu/memory.gdshader и Menu/print.gd. Кадр главного меню, фрагменты исходной композиции.','Menu/credits/credits_text.gd, OPENING и SECTIONS.','Задание на хакатон, раздел «Цифровое прототипирование».'])
def index(d,s):
    bg(s,LINEN)
    crop(s,A/'linen.png',0,0,284,540,.425,.5,'Рушник из Неглюбки')
    x=324
    link(mono(s,'ОНА   /   НА ОБЛОЖКУ',x,24,276,RUST,11.5),d.Slides(1))
    title(s,'Оглавление',52,x,40,INK,570)
    for i,label in enumerate(['Три истории в одной игре','Послание с орбиты','Настройка приёмника','Как менялся двор в Сельце','Код аварийного щита'],3):
        y=137+(i-3)*51
        link(mono(s,f'{i:02}',x,y+6,42,RUST,14),d.Slides(i))
        link(text(s,label,x+53,y,543,39,22.5,INK,True),d.Slides(i))
    media(s,M/'MENU.mp3',x,404,37,37,R/'Menu/stork_sun.png',key='MENU')
    text(s,'Послушать музыку меню',x+50,409,383,29,16.5,INK,True)
    mono(s,'00:22',834,411,82,RUST,13,22,3)
    text(s,'Для видео и звука откройте файл в настольном PowerPoint.\nВ режиме показа нажмите на раздел, кадр или аиста.',x,461,602,56,14,GRAY)
    notes(s,['Музыка меню, music/main_final.wav, отрывок с 00:38 до 01:00, с плавным началом и затуханием.',credit('ornament')])
def concept(d,s):
    bg(s,LINEN);head(d,s,3,'КОНЦЕПЦИЯ   /   ПРИКЛЮЧЕНИЕ ДЛЯ ОДНОГО ИГРОКА НА ПК',True)
    title(s,'Три истории в одной игре',49,38,35.5)
    text(s,'Девушке из будущего снятся незнакомые люди. Система «НИТЬ» даёт ей доступ\nк общей памяти, и игрок проживает эпизоды из жизни трёх белорусских женщин.',39,106,891,60,17,INK)
    rows=[('euphrosyne','СЕЛЬЦО   /   XII ВЕК','Евфросиния Полоцкая','Помогите Ивасю выучить\nпервую букву. Передайте ему\nдощечку другой ученицы.',.55,.60),('vera','ВИТЕБСК   /   1942','Вера Хоружая','Передайте сведения связному.\nНа допросе двигайте мышью,\nчтобы Вера покачала головой.',.44,.60),('marina','ОРБИТА   /   2024','Марина Василевская','В невесомости доберитесь\nдо пульта, настройте связь\nи передайте послание детям.',.50,.53)]
    for j,(file,when,who,what,fx,fy) in enumerate(rows):
        x=j*321
        crop(s,A/(file+'-scene.png'),x,173,318,177,fx,fy,who)
        xx=x+22
        mono(s,when,xx,366,289,RUST,11.5)
        text(s,who,xx,391,298,36,19.5,INK,True,name='Panel heading')
        text(s,what,xx,431,296,84,15.5,INK)
    notes(s,['Сюжетные эпизоды являются художественной интерпретацией. Эпохи и имена сверены с Menu/credits/credits_text.gd.','chapters/intro/intro.gd, chapters/euphrosyne/euphrosyne_chapter.gd, characters/interrogation/game/interrogation.gd, chapters/marina/standalone/contact_bridge.gd.','Три кадра штатных сцен Godot. Для сопоставления обрезаны полосы игрового интерфейса.'])
def credit(key):
    lines=(R/'chapters/transitions/clips/CREDITS.md').read_text('utf8').splitlines()
    return next(l[2:] for l in lines if l.startswith('* '+key+'.ogv'))
def story(d,s):
    head(d,s,4,'СЮЖЕТ   /   МАРИНА ВАСИЛЕВСКАЯ')
    title(s,'«Подвиньте к себе ещё один стул»',53,37,34,LINEN)
    media(s,M/'RETURN.mp4',38,132,552,310.5,A/'return.png','RETURN')
    mono(s,'00:10',38,460,78,RED,13)
    mono(s,'ВОЗВРАЩЕНИЕ ИЗ ПАМЯТИ',115,461,412,LINEN,12)
    text(s,'Нажмите на кадр, чтобы посмотреть видеоряд без звука.',38,490,570,29,13,FAINT)
    x=620
    mono(s,'ПОСЛАНИЕ С ОРБИТЫ',x,132,310,RED,12)
    text(s,'В детстве Марина спросила,\nпочему Луна едет за автобусом.\nМама подвинула к ней стул.\n«Не знаю. Давай выясним вместе».',x,168,320,125,16,LINEN)
    text(s,'С орбиты Марина обращается\nк детям своих внуков. Игрок\nудерживает сигнал 5,4 секунды,\nчтобы она договорила.',x,298,315,111,16,LINEN)
    text(s,'После слов «Конец связи!..»\nНИТЬ возвращает героиню\nиз воспоминания в клинику.',x,420,317,88,15.5,FAINT)
    notes(s,['Игровая реплика Марины, художественная сцена. chapters/marina/standalone/contact_bridge.gd, последний HOLD.','earth_contact.gd, HOLD_TIME и _return_cut(). Показан видеослой contact_return.ogv до наложения шейдера и звука. Перекодирован в H.264, без изменения длительности.','Авторы фрагментов и условия распространения адаптаций, включая перекодирование в MP4:',*[credit(key) for key in ('flax','loom','storks_sky','rakov_fire','bison','ornament')]])
def receiver(d,s):
    bg(s,DARK);head(d,s,5,'ИГРОВОЙ ПРОЦЕСС   /   ОРБИТАЛЬНАЯ СТАНЦИЯ')
    title(s,'Как поймать сигнал Земли',49,38,35,LINEN)
    picture(s,A/'radio.png',0,121,654,None,'Радиоприёмник в корпусе')
    x=679
    for y,key,body in [(125,'01   КАНАЛ','Клавишами 1, 2 и 3\nвыберите несущую,\nголос или данные.'),(247,'02   НАСТРОЙКА','Меняйте поворот,\nнаклон и глубину.\nПомехи на графике\nдолжны исчезнуть.'),(395,'03   СВЯЗЬ','Удержите три чистых\nсигнала 0,65 секунды.\nМарине откроются\nобе лаборатории.')]:
        mono(s,key,x,y,252,RED,12);text(s,body,x,y+28,265,107,16.5,LINEN)
    notes(s,['Кадр chapters/marina/framed/signal_framed.tscn, исходный размер рамки 1591 × 989.','Режимы и пороги в chapters/marina/puzzles/signal/signal_puzzle.gd и channel.gd, органы управления в standalone/signal/receiver_strip.gd.','Доступ к обеим лабораториям после SIGNAL в chapters/marina/scripts/station_progress.gd.'])
def compare(d,s):
    bg(s,LINEN);head(d,s,6,'ХУДОЖЕСТВЕННАЯ РАБОТА   /   ОКРУЖЕНИЕ',True)
    title(s,'Как менялся двор в Сельце',49,38,36)
    for j,(source,caption,name) in enumerate([(A/'early.png','ДО   /   БЛОКИНГ ДВОРА','Ранняя сцена Сельца'),(A/'late.png','ПОСЛЕ   /   ИГРОВАЯ СЦЕНА','Сельцо в текущей версии')]):
        x=j*482
        mono(s,caption,x+37,119,427,RUST,12)
        crop(s,source,x,152,478,253,.5,.55,name)
    text(s,'В блокинге сплошная стена отделяла двор от соседних домов. Теперь их видно\nсквозь частокол. Трава и тени от деревянного навеса подчёркивают глубину двора.',38,437,893,76,17,INK)
    notes(s,['chapters/euphrosyne/euphrosyne.tscn в двух версиях. Первые игровые виды от третьего лица, с разной позицией камеры.','Ранний кадр из изолированной копии Git 2355405, текущий из '+REV+'. См. сведения о кадрах в каталоге assets/before.'])
def matrix(s,x,y,bits,key):
    # Editable 3 × 3 signal matrices, reading order matches the index of the switches.
    mono(s,key,x,y,93,FAINT,11)
    for i in range(9):
        v=(bits>>i)&1
        text(s,str(v),x+(i%3)*27,y+22+(i//3)*23,23,27,17,LINEN if v else '98A59C',False,MONO,2,name=f'{key} {i+1}')
def circuit(d,s):
    bg(s,DARK);head(d,s,7,'ЛИСТИНГ КОДА   /   ЭЛЕКТРОЩИТ',end=640)
    picture(s,A/'board.png',668,0,292,540,'Электрощит, первый этап')
    title(s,'Один ход на электрощите',51,38,32,LINEN,617)
    text(s,'На каждом этапе нужно включить девять линий за 14 ходов.\nТумблер переключает свою линию и соседние по вертикали\nи горизонтали. Повторное нажатие вернёт прежнее состояние,\nно на это уйдёт ещё один ход.',38,108,618,98,16,LINEN)
    f=R/'chapters/marina/standalone/electricity.gd';source=f.read_text('utf8')
    snippet=source.split('# Одна маска')[1].splitlines()[1:10]
    assert snippet[-1].strip()=='return mask'
    mono(s,'electricity.gd    /    91–99',38,220,344,RED,11.5)
    code='\n'.join(snippet).replace('\t','  ')
    text(s,code,38,254,309,215,14,LINEN,False,MONO,name='affected(i)')
    mono(s,'ЦЕНТРАЛЬНЫЙ ТУМБЛЕР',352,220,305,RED,11.5)
    init=511 ^ sum(1<<(i-1) for i in [1,2,3,5,8]);mask=sum(1<<i for i in [1,3,4,5,7])
    for j,(v,k) in enumerate([(init,'ДО'),(mask,'МАСКА'),(init^mask,'ПОСЛЕ')]):matrix(s,352+103*j,257,v,k)
    for x,op in [(428,'^'),(531,'=')]:mono(s,op,x,299,25,RED,18,32)
    text(s,'1 означает, что линия включена.\nXOR меняет пять линий, которые\nмаска отмечает единицами.',352,368,309,58,14,LINEN)
    mono(s,'powered ^= affected(i)',352,437,306,RED,14,30)
    mono(s,'chapters/marina/standalone/electricity.gd',38,494,612,FAINT,11)
    notes(s,['Листинг GDScript, '+REV+', chapters/marina/standalone/electricity.gd, строки 91–99 и 105. Изменены только отступы.','Пример первого этапа, i = 4. Единица означает питание, нуль означает отключённую линию. В маске единица означает смену состояния. Двоичные разряды идут слева направо, сверху вниз с младшего бита.','Изображение прибора из chapters/marina/standalone/electricity.tscn.'])
def evidence():
    for f in ['euphrosyne','vera','marina']:
        path=AS/(f+'.png')
        with Image.open(path) as im:w,h=im.size
        still(path,f+'-scene.png',f'crop=iw:{int(h*.635)}:0:{int(h*.21)}')
    still(PU/'signal_framed.png','radio.png','crop=round(iw*0.9):ih:(iw-ow)/2:0')
    still(PU/'electricity.png','board.png','crop=round(ih*292/540):ih:(iw-ow)/2:0')
    still(AS/'euphrosyne.png','late.png','crop=812:430:340:82')
    still(B,'early.png','crop=866:458:236:43')
def contact():
    # QA only, keep the panels in reading order at a constant scale.
    sheet=Image.new('RGB',(1456,4*405+5*12),'#37403E')
    for i in range(7):
        with Image.open(RE/f'ONA-{i+1:02}.png') as f:
            f.thumbnail((716,403),Image.Resampling.LANCZOS)
            sheet.paste(f,((370 if i==0 else 8+724*((i-1)%2)),12+(i+1)//2*417))
            f.save(Q/f'preview-{i+1}.png')
    sheet.save(RE/'ONA-contact.png')
def build():
    evidence()
    path=OUT/'ONA-07.pptx'
    with session() as app:
        d=deck(app,7)
        try:
            for i,fn in enumerate([cover,index,concept,story,receiver,compare,circuit],1):
                print(fn.__name__,flush=True);fn(d,d.Slides(i))
            save(d,path)
        except Exception:
            with suppress(Exception):d.Saved=-1;d.Close()
            raise
        report=reopen(app,path,'ONA-',[(2,'MENU'),(4,'RETURN')] if '--play' in sys.argv else [])
    contact()
if __name__=='__main__':build()

