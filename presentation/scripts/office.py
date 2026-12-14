"""Local Desktop PowerPoint backend. All layout units are PowerPoint points."""
from pathlib import Path
import ctypes, time, json, shutil, zipfile, posixpath, tempfile, hashlib, contextlib
import win32com.client as win
from lxml import etree as ET
from PIL import Image
from prepare import P,R,A,M
Q=P/'qa';OUT=P/'slides';RE=P/'renders'
DARK='0A100F'; INK='151D1A'; RED='F14939'; LINEN='F5EACE'; FAINT='A6A897'; RUST='AA2C20'; GRAY='49534B'
BODY='Golos Text'; MONO='JetBrains Mono'
def col(s):return int.from_bytes(bytes.fromhex(s),'little')
@contextlib.contextmanager
def session():
    # Only temporarily publish project fonts to this logon session. Never install in the registry.
    gdi=ctypes.windll.gdi32
    paths=[str(f) for f in A.glob('*.ttf')]
    added=[x for x in paths if gdi.AddFontResourceExW(x,0,0)]
    try:
        app=win.Dispatch('PowerPoint.Application')
        print('Desktop PowerPoint',app.Version,'fonts',len(added),flush=True)
        yield app
    finally:
        for name in added:gdi.RemoveFontResourceExW(name,0,0)
def deck(app,n):
    d=app.Presentations.Add(0); d.PageSetup.SlideWidth=960;d.PageSetup.SlideHeight=540
    for i in range(1,n+1):
        s=d.Slides.Add(i,12);s.Name='ONA%02d'%i
        s.SlideShowTransition.AdvanceOnClick=-1;s.SlideShowTransition.AdvanceOnTime=0
        if i>1:s.SlideShowTransition.EntryEffect=1793;s.SlideShowTransition.Duration=.28
        bg(s,DARK)
    return d
def bg(s,c):
    s.FollowMasterBackground=0;s.Background.Fill.Solid();s.Background.Fill.ForeColor.RGB=col(c)
def text(s,t,x,y,w,h,pt,c=LINEN,b=False,font=BODY,align=1,name=None,spacing=0):
    assert pt*2==int(pt*2)
    if name in ['Title','Subtitle','Panel heading']:assert not t.endswith('.')
    sh=s.Shapes.AddTextbox(1,x,y,w,h)
    sh.Name=name or t.split('\n')[0][:42]
    frame=sh.TextFrame2
    frame.AutoSize=0;frame.WordWrap=0;frame.VerticalAnchor=1
    frame.MarginLeft=frame.MarginRight=frame.MarginTop=frame.MarginBottom=0
    tr=frame.TextRange;tr.Text=t.replace('\n','\r')
    tr.Font.Name=font;tr.Font.Size=pt;tr.Font.Bold=-1 if b else 0
    tr.Font.Fill.ForeColor.RGB=col(c)
    if spacing:tr.Font.Spacing=spacing
    p=tr.ParagraphFormat;p.Alignment=align;p.SpaceBefore=p.SpaceAfter=0
    p.LineRuleWithin=-1;p.SpaceWithin=1
    return sh
def picture(s,path,x,y,w,h=None,name=None):
    if h is None:
        with Image.open(path) as im:h=w*im.height/im.width
    sh=s.Shapes.AddPicture(str(path),0,-1,x,y,w,h);sh.Name=name or path.stem
    return sh
def link(sh,to):
    click=sh.ActionSettings(1);click.Action=7
    click.Hyperlink.Address='';click.Hyperlink.SubAddress=f'{to.SlideID},{to.SlideIndex},{to.Name}'
    click.Hyperlink.ScreenTip='Перейти к слайду '+str(to.SlideIndex)
def media(s,path,x,y,w,h,poster=None,key=None):
    sh=s.Shapes.AddMediaObject2(str(path),0,-1,x,y,w,h)
    sh.Name=key or path.stem
    if poster:sh.MediaFormat.SetDisplayPictureFromFile(str(poster))
    sh.LockAspectRatio=0;sh.Width=w;sh.Height=h;sh.Left=x;sh.Top=y
    sh.AnimationSettings.PlaySettings.PlayOnEntry=0
    sh.AnimationSettings.PlaySettings.LoopUntilStopped=0
    sh.AnimationSettings.PlaySettings.StopAfterSlides=1
    # Retain the native ppaction://media click trigger.
    return sh
def save(d,path):
    d.SaveAs(str(path),24,-1);d.Close()
def digest(path):
    with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
def scan(path):
    with zipfile.ZipFile(path) as z:
        names=set(z.namelist());missing=[];external=[];links=[];media=[];fonts=[]
        for n in sorted(names):
            if n.startswith('ppt/media/'):media.append((n,z.getinfo(n).file_size))
            if n.startswith('ppt/fonts/'):fonts.append(n)
            if not n.endswith('.rels'):continue
            for rel in ET.fromstring(z.read(n)):
                target=rel.get('Target')
                if rel.get('TargetMode')=='External':external.append((n,target));continue
                dst=posixpath.normpath(posixpath.join(posixpath.dirname(posixpath.dirname(n)),target)).lstrip('/')
                if dst not in names:missing.append((n,dst))
                if n.startswith('ppt/slides/') and rel.get('Type').endswith('/slide'):links.append([n,dst])
        return dict(bytes=path.stat().st_size,missing=missing,external=external,links=links,media=media,fonts=fonts,macros=any(n.endswith('vbaProject.bin') for n in names),sha256=digest(path))
def playback(d,items):
    cfg=d.SlideShowSettings;cfg.ShowType=2;cfg.AdvanceMode=1;cfg.ShowWithAnimation=-1
    show=cfg.Run();view=show.View;results=[]
    try:
        for i,key in items:
            view.GotoSlide(i);time.sleep(.52)
            sh=d.Slides(i).Shapes(key); pl=view.Player(sh.Id)
            pl.Play();time.sleep(1.15)
            a=pl.CurrentPosition;pl.Pause();time.sleep(.24);b=pl.CurrentPosition
            time.sleep(.22);c=pl.CurrentPosition;target=1200 if key.startswith('CITY') else 2400;pl.CurrentPosition=target;time.sleep(.32)
            seek=pl.CurrentPosition;pl.Play();time.sleep(.62)
            resume=pl.CurrentPosition
            stat=dict(slide=i,key=key,play_ms=a,pause_ms=[b,c],seek_ms=seek,resume_ms=resume)
            print(stat,flush=True);results.append(stat)
            view.GotoSlide(1 if i>1 else 2);time.sleep(.24)
            stat['left_for']=view.Slide.SlideIndex
            stat['passed']=a>0 and abs(b-c)<100 and abs(seek-target)<300 and resume>seek and stat['left_for']!=i
    finally:view.Exit()
    return results
def reopen(app,path,prefix,items=()):
    folder=Q/'transfer';folder.mkdir(exist_ok=True)
    dest=folder/path.name;shutil.copyfile(path,dest)
    report=scan(dest);print('package:',report['fonts'],report['missing'],report['external'],flush=True)
    d=app.Presentations.Open(str(dest),-1,0,0)
    try:
        report['font_status']={f.Name:bool(f.Embedded) for f in d.Fonts};report['slides']=d.Slides.Count;report['bounds']=[];report['actions']=[]
        for s in d.Slides:
            s.Export(str(RE/(prefix+'%02d.png'%s.SlideIndex)),'PNG',1920,1080)
            for sh in s.Shapes:
                if sh.ActionSettings(1).Action==7:report['actions'].append([s.SlideIndex,sh.Name,sh.ActionSettings(1).Hyperlink.SubAddress])
                if sh.HasTextFrame and sh.TextFrame2.HasText:
                    t=sh.TextFrame2.TextRange
                    if t.BoundWidth>sh.Width+1 or t.BoundHeight>sh.Height+2 or t.BoundLeft+t.BoundWidth>960.5 or t.BoundTop+t.BoundHeight>540.5:
                        report['bounds'].append([s.SlideIndex,sh.Name,round(t.BoundWidth-sh.Width),round(t.BoundHeight-sh.Height)])
        print('bounds',report['bounds'],flush=True)
        if items:report['playback']=playback(d,items)
    finally:
        (Q/(prefix+'report.json')).write_text(json.dumps(report,ensure_ascii=False,indent=2),'utf8')
        if any(opened.FullName==str(dest) for opened in app.Presentations):d.Close()
    return report
def probe():
    # Only the disposable source copies are passed to PowerPoint. Remove before reopening.
    with session() as app:
        with tempfile.TemporaryDirectory() as temp:
            tmp=Path(temp);d=deck(app,2);s=d.Slides(1);t=d.Slides(2)
            for path in [M/'RETURN.mp4',M/'MENU.mp3',A/'return.png']:shutil.copy(path,tmp)
            text(s,'ОНА   /   НІЦЬ   /   Ў',44,30,810,64,36,b=True,name='Title')
            media(s,tmp/'RETURN.mp4',44,98,666,374.625,tmp/'return.png')
            link(text(s,'Музыка',740,232,195,45,23,LINEN,True),t)
            text(t,'Музыка меню',44,48,820,70,36,b=True,name='Title')
            media(t,tmp/'MENU.mp3',44,156,60,60)
            link(text(t,'Назад к видео',44,310,590,50,20,font=MONO),s)
            save(d,Q/'test.pptx')
        reopen(app,Q/'test.pptx','test',[(1,'RETURN'),(2,'MENU')])
if __name__=='__main__':probe()


