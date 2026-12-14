from pathlib import Path
from subprocess import run
p=Path(__file__).resolve().parents[1]
hd=p/'assets/hd'
def img(src,f,filter='null'):
 run(['ffmpeg','-nostdin','-v','error','-y','-i',hd/(src+'.png'),'-vf',filter,'-c:v','libwebp','-quality','96','-compression_level','5',hd/(f+'.webp')],check=True)
for k in ['signal','bio','sep','earth','euphrosyne','vera','marina']:img(k,k)
for k in ['board','reverse']:img(k,k,'crop=702:936:929:233')
img('panel','panel','crop=1536:1440:512:0')
img('menu','art',"crop=2046:1764:1410:180,format=gbrap,geq=r='r(X,Y)':g='g(X,Y)':b='b(X,Y)':a='255*max(min(1,X/180),min(1,max(0,(r(X,Y)-50)/55)))'")
img('menu','logo',"crop=1068:468:357:270,format=rgba,colorkey=0x080d0c:0.078:0.08")
for k in ['switch_1.wav','channel_lock.ogg','solved.ogg','breaker_trip.ogg','reset_crank.wav']:
 run(['ffmpeg','-nostdin','-v','error','-y','-i',p.parent/'chapters/marina/sounds'/k,'-b:a','160k',hd/(k.split('.')[0]+'.mp3')],check=True)

