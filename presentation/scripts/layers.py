from prepare import *
from PIL import Image
for i in range(1,4):
 src=R/f'chapters/intro/gifs/{i}.gif'
 ff(src,M/f'CITY{i}.mp4','-vf','scale=trunc(iw/2)*2:trunc(ih/2)*2','-an','-pix_fmt','yuv420p','-c:v','libx264','-crf','16','-r','30')
 still(M/f'CITY{i}.mp4',f'city{i}.png',ss=1.2)
for k in ('air','pad','pulse','melody'):
 ff(R/f'chapters/marina/sounds/contact_{k}.ogg',M/f'{k}.mp3','-b:a','192k')
for k in ('albedo','normal','orm','emission'):
 still(R/f'chapters/marina/textures/earth_{k}.png',f'{k}.png','scale=900:-1')
still(A/'menu00000015.png','feather.png','crop=277:232:777:67')

