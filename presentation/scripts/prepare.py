"""Extract supplied game assets. No rendering or game code changes."""
from pathlib import Path
from subprocess import run
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
import shutil
P=Path(__file__).resolve().parents[1]; R=P.parent; A=P/'assets'; M=P/'media'
def ff(src,out,*args,ss=0):
    run(['ffmpeg','-v','error','-y','-ss',str(ss),'-i',str(src),*args,str(out)],check=True)
def still(src,out,filt='null',ss=0):
    ff(src,A/out,'-vf',filt,'-frames:v','1',ss=ss)
if __name__=='__main__':
    source=R/'chapters/marina/standalone/contact_return.ogv'
    ff(source,M/'RETURN.mp4','-an','-c:v','libx264','-crf','16','-pix_fmt','yuv420p','-movflags','+faststart')
    still(M/'RETURN.mp4','return.png',ss=5.25)
    ff(R/'music/main_final.wav',M/'MENU.mp3','-t','22','-af','afade=t=in:d=0.45,afade=t=out:st=19:d=3','-b:a','192k',ss=38)
    menu=A/'menu00000015.png'
    still(menu,'mark.png','crop=356:156:119:90,format=rgba,colorkey=0x080d0c:0.062:0.08')
    still(menu,'cover.png',"crop=682:588:470:60,format=gbrap,geq=r='r(X,Y)':g='g(X,Y)':b='b(X,Y)':a='255*max(min(1,X/85),min(1,max(0,(r(X,Y)-55)/55)))'")
    still(R/'chapters/transitions/clips/ornament.ogv','linen.png',ss=.7)
    fonts=R/'chapters/intro/fonts'
    for weight,style in [(400,'Regular'),(700,'Bold')]:
        f=TTFont(fonts/'GolosText-Variable.ttf')
        instantiateVariableFont(f,{'wght':weight},inplace=True,updateFontNames=True)
        f.save(A/('GolosText-'+style+'.ttf'))
        print(f['name'].getDebugName(1),f['name'].getDebugName(2),f['OS/2'].fsType)
    shutil.copyfile(fonts/'JetBrainsMono-Regular.ttf',A/'JetBrainsMono-Regular.ttf')

