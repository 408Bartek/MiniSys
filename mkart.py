# Draws MiniSys's own artwork and turns it into assembler data (bit 1 = white)
from PIL import Image, ImageDraw, ImageFont
def rows(im):
    w,h=im.size; p=im.load(); out=[]
    for y in range(h):
        out.append([sum(0x80>>b for b in range(8) if p[x+b,y]) for x in range(0,w,8)])
    return out
def db(f,name,data):
    f.write(name+':\n')
    for r in data: f.write('        db '+','.join(str(v) for v in r)+'\n')
# ---- boot logo 400x56: a stack of little windows + wordmark; 1 = logo ink
L=Image.new('1',(328,56),0); d=ImageDraw.Draw(L)
for i,(x,y) in enumerate([(4,4),(16,12),(28,20)]):
    d.rectangle([x,y,x+52,y+32],fill=0,outline=1,width=2)
    d.rectangle([x,y,x+52,y+8],fill=1)
    d.rectangle([x+4,y+2,x+8,y+6],fill=0)
for y in range(34,50,5): d.line([34,y,72,y],fill=1,width=2)
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-BoldItalic.ttf',52)
T=Image.new('L',(330,70),0); ImageDraw.Draw(T).text((4,0),'MiniSys',font=font,fill=255)
T=T.crop(T.getbbox()); T=T.resize((min(T.width,304),48))
L.paste(1,(92,4),T.point(lambda v:255 if v>110 else 0,'1'))
with open('logo.inc','w') as f: db(f,'logo',rows(L))
L.resize((656,224),0).save('/tmp/logo.png')
# ---- 16x16 icons, black on white
def icon(fn):
    im=Image.new('1',(16,16),1); fn(ImageDraw.Draw(im)); return im
I={}
I['folder']=icon(lambda d:(d.polygon([(1,4),(2,2),(6,2),(7,4)],outline=0),d.rectangle([1,4,14,13],outline=0),d.line([1,6,14,6],fill=0)))
I['doc']=icon(lambda d:(d.polygon([(3,1),(10,1),(13,4),(13,14),(3,14)],outline=0),d.line([10,1,10,4,13,4],fill=0),[d.line([5,y,11,y],fill=0) for y in (6,10)]))
I['app']=icon(lambda d:(d.rectangle([1,2,14,13],outline=0),d.rectangle([1,2,14,5],fill=0),d.rectangle([3,8,8,11],outline=0)))
I['disk']=icon(lambda d:(d.polygon([(1,1),(12,1),(14,3),(14,14),(1,14)],outline=0),d.rectangle([4,1,11,6],outline=0),d.rectangle([8,2,9,4],fill=0),d.rectangle([3,9,12,14],outline=0),d.line([5,11,10,11],fill=0)))
I['pencil']=icon(lambda d:(d.polygon([(2,14),(3,10),(11,2),(14,5),(6,13)],outline=0),d.line([3,10,6,13],fill=0),d.line([9,4,12,7],fill=0)))
I['brush']=icon(lambda d:(d.line([14,1,8,7],fill=0,width=2),d.polygon([(6,7),(9,10),(5,14),(1,14),(3,11)],fill=0)))
I['line']=icon(lambda d:d.line([2,13,13,2],fill=0,width=1))
I['eraser']=icon(lambda d:(d.polygon([(1,10),(7,4),(14,4),(14,8),(8,14),(1,14)],outline=0),d.line([1,10,8,10,8,14],fill=0),d.line([8,10,14,4],fill=0)))
I['rect']=icon(lambda d:d.rectangle([2,3,13,12],outline=0))
I['block']=icon(lambda d:d.rectangle([2,3,13,12],fill=0))
I['bucket']=icon(lambda d:(d.polygon([(7,3),(13,9),(7,14),(2,9)],outline=0),d.line([7,8,7,1],fill=0),d.polygon([(13,9),(15,12),(14,14),(13,12)],fill=0)))
I['spray']=icon(lambda d:(d.rectangle([8,6,13,14],outline=0),d.rectangle([9,3,11,6],outline=0),[d.point(p,fill=0) for p in [(6,3),(4,2),(2,1),(5,5),(3,4),(1,5),(4,7),(2,8),(6,1)]]))
I['up']=icon(lambda d:d.polygon([(7,3),(8,3),(13,10),(2,10)],outline=0,fill=0))
I['down']=icon(lambda d:d.polygon([(2,5),(13,5),(8,12),(7,12)],outline=0,fill=0))
I['caution']=icon(lambda d:(d.polygon([(7,1),(8,1),(15,14),(0,14)],outline=0),d.line([7,5,7,10],fill=0),d.line([8,5,8,10],fill=0),d.rectangle([7,12,8,12],fill=0)))
with open('icons.inc','w') as f:
    for n,im in I.items(): db(f,'ic_'+n,rows(im))
# the kernel only needs two of them
with open('kicons.inc','w') as f:
    for n in ('disk','caution'): db(f,'ic_'+n,rows(I[n]))
