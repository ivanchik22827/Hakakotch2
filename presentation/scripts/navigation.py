"""Exercise native internal Hyperlink.Follow after saving and reopening a copy."""
from office import *
import sys
def check(file):
    app=win.Dispatch('PowerPoint.Application')
    d=app.Presentations.Open(str(file),-1,0,-1)
    log=[]
    try:
        for s in d.Slides:
            for sh in s.Shapes:
                act=sh.ActionSettings(1)
                if act.Action!=7:continue
                d.Windows(1).View.GotoSlide(s.SlideIndex)
                hl=act.Hyperlink;idx=int(hl.SubAddress.split(',')[1])
                hl.Follow();time.sleep(.13)
                got=d.Windows(1).View.Slide.SlideIndex
                log.append([s.SlideIndex,sh.Name,idx,got,idx==got])
    finally:
        d.Close()
        (Q/(file.stem+'-links.json')).write_text(json.dumps(log,ensure_ascii=False,indent=2),'utf8')
        print('follow',len(log),'failed',[l for l in log if not l[-1]])
if __name__=='__main__':check(Q/'transfer'/sys.argv[1])

