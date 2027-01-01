"""Build the 360K FAT12 boot floppy. KERNEL.SYS goes first, unfragmented."""
boot=open('boot.bin','rb').read()
img=bytearray(368640); img[:512]=boot
fat={0:0xFFD,1:0xFFF}; nxt=2; root=bytearray()
def put(data):
    global nxt
    n=max(1,(len(data)+1023)//1024); first=nxt
    for i in range(n):
        fat[nxt]=nxt+1 if i<n-1 else 0xFFF
        off=(12+(nxt-2)*2)*512
        img[off:off+1024]=data[i*1024:(i+1)*1024].ljust(1024,b'\0'); nxt+=1
    return first
def ent(name,attr,clus=0,size=0):
    e=bytearray(32); e[:11]=name.encode(); e[11]=attr
    date=((1986-1980)<<9)|(12<<5)|30
    e[24:26]=date.to_bytes(2,'little'); e[26:28]=clus.to_bytes(2,'little'); e[28:32]=size.to_bytes(4,'little')
    return e
root+=ent('MINISYS    ',8)
for src,name,attr in [('kernel.bin','KERNEL  SYS',7),('fman.app','FMAN    APP',0x20),('memuse.app','MEMUSE  APP',0x20),('swrite.app','SWRITE  APP',0x20),('brush.app','BRUSH   APP',0x20),('calc.app','CALC    APP',0x20),('clock.app','CLOCK   APP',0x20),('calendar.app','CALENDARAPP',0x20),('puzzle.app','PUZZLE  APP',0x20),('reversi.app','REVERSI APP',0x20),('README.txt','README  TXT',0x20)]:
    d=open(src,'rb').read(); root+=ent(name,attr,put(d),len(d))
note=b'MiniSys notes.\r\n'
n=put(note); d=nxt
sub=ent('.          ',0x10,d)+ent('..         ',0x10,0)+ent('NOTES   TXT',0x20,n,len(note))
put(sub); root+=ent('DOCS       ',0x10,d)
fb=bytearray(1024)
for c,v in fat.items():
    o=c+c//2
    if c&1: fb[o]|=(v<<4)&0xF0; fb[o+1]=v>>4
    else: fb[o]=v&0xFF; fb[o+1]|=v>>8
img[512:1536]=fb; img[1536:2560]=fb
img[2560:2560+len(root)]=root
open('minisys.img','wb').write(img)
