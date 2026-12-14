from prepare import *
clean=A/'clean'
def build():
 clean.mkdir(exist_ok=True)
 for name,box in [('actors/marina','698:427:227:141'),('actors/courier','696:425:228:126'),('actors/vera','706:430:222:143'),('actors/partizan','736:450:208:89'),('extra/interrogation','900:458:245:52'),('puzzles/earth_contact','1152:512:0:0'),('puzzles/electricity_framed','682:648:234:0')]:
  still(A/(name+'.png'),clean/(name.split('/')[-1]+'.png'),'crop='+box)
 ff(R/'music/main_final.wav',M/'THEME.mp3','-t','25','-af','afade=t=in:d=0.6,afade=t=out:st=22:d=3','-b:a','192k',ss=96)
if __name__=='__main__':build()
