"""Generate original, small pixel study diagrams (no external assets or dependencies)."""
import struct, zlib
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1] / "data" / "study_icons"
ROOT.mkdir(parents=True, exist_ok=True)
N = 32
def rgb(h): return tuple(bytes.fromhex(h)) + (255,)
def make(name, paint):
    pix = [[(0,0,0,0) for _ in range(N)] for _ in range(N)]
    def rect(x,y,w,h,c):
        for yy in range(max(0,y), min(N,y+h)):
            for xx in range(max(0,x),min(N,x+w)): pix[yy][xx]=rgb(c)
    def ellipse(cx,cy,rx,ry,c):
        for y in range(N):
            for x in range(N):
                if ((x-cx)/rx)**2+((y-cy)/ry)**2<=1: pix[y][x]=rgb(c)
    def poly(points,c):
        for y in range(N):
            for x in range(N):
                inside=False
                for i,(ax,ay) in enumerate(points):
                    bx,by=points[(i+1)%len(points)]
                    if (ay>y)!=(by>y) and x < (bx-ax)*(y-ay)/(by-ay)+ax: inside=not inside
                if inside: pix[y][x]=rgb(c)
    paint(rect,ellipse,poly)
    raw=b"".join(b"\0"+b"".join(bytes(p) for p in row) for row in pix)
    def chunk(t,d): return struct.pack(">I",len(d))+t+d+struct.pack(">I",zlib.crc32(t+d)&0xffffffff)
    (ROOT/(name+".png")).write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",N,N,8,6,0,0,0))+chunk(b"IDAT",zlib.compress(raw))+chunk(b"IEND",b""))

def apple(r,e,p):
    r(15,3,3,7,"80532c");p([(17,7),(22,2),(27,4),(22,9)],"65b94b");e(11,17,9,10,"c83744");e(20,17,9,10,"ec5257");e(11,13,3,4,"ff9b91")
def banana(r,e,p):
    p([(4,8),(8,12),(12,18),(19,19),(25,14),(27,7),(29,8),(29,18),(24,25),(12,27),(5,22),(2,15)],"e6ab35")
    p([(5,10),(9,16),(14,21),(21,21),(26,17),(24,23),(14,25),(6,21)],"ffdb59");r(25,5,4,4,"79532d");r(2,7,4,4,"79532d")
def cat(r,e,p):
    p([(5,14),(5,3),(13,10),(19,10),(27,3),(27,14)],"eab184");e(16,18,13,10,"eab184")
    p([(7,7),(8,13),(12,11)],"ed8291");p([(24,7),(23,13),(20,11)],"ed8291");r(10,16,3,3,"343b4d");r(20,16,3,3,"343b4d");r(15,20,3,2,"c66c79");r(3,21,7,1,"faf1dc");r(23,21,6,1,"faf1dc")
def dog(r,e,p):
    e(16,16,10,12,"dbab72");e(5,14,4,10,"865535");e(27,14,4,10,"865535");e(16,23,7,5,"f2d2a9");r(10,13,3,3,"343b4d");r(20,13,3,3,"343b4d");r(14,20,5,3,"343b4d")
def fish(r,e,p):
    p([(21,16),(30,6),(30,26)],"e5a241");e(13,16,11,8,"529ee9");p([(11,10),(15,3),(20,10)],"78bcea");r(5,13,3,3,"26384c");r(8,21,8,2,"3073b8")
def bird(r,e,p):
    e(13,20,11,7,"6dbfe4");e(19,11,7,7,"9bdaf0");p([(25,10),(31,13),(25,15)],"f2b63e");p([(3,18),(0,12),(11,17)],"5899c8");r(21,9,2,2,"29394b");r(13,26,2,4,"e8bc70");r(19,26,2,4,"e8bc70")
def book(r,e,p):
    r(4,6,24,23,"386e83");r(6,5,20,21,"6ec4ba");r(8,8,16,14,"f4e8c8");r(9,12,13,2,"b4b29b");r(9,17,13,2,"b4b29b");r(4,26,24,3,"2c5367")
def pencil(r,e,p):
    p([(4,23),(23,4),(28,9),(9,28)],"f0c34e");p([(4,23),(9,28),(2,30)],"f7dca3");p([(2,30),(3,26),(6,29)],"3a4051");p([(23,4),(26,1),(31,6),(28,9)],"e591a0")
def umbrella(r,e,p):
    p([(2,15),(4,10),(8,6),(14,3),(19,3),(25,6),(29,10),(30,15)],"e66d81");r(15,15,3,13,"d3ccd0");r(18,27,6,3,"e5bc76");r(23,24,2,5,"e5bc76")
def cup(r,e,p):
    e(25,17,6,7,"d8dce5");e(25,17,3,4,"203044");r(4,9,20,17,"d4e9ed");r(6,19,16,7,"a1c7d4");e(14,9,10,4,"eff7f5");e(14,9,7,2,"9f674b")
def ball(r,e,p):
    e(16,16,13,13,"e66c61");p([(6,7),(12,4),(25,24),(20,28)],"f7c450");e(11,9,3,3,"f9e8b9")
def flower(r,e,p):
    r(15,14,3,15,"76bd77");p([(15,23),(6,20),(8,27),(15,27)],"76bd77");p([(18,22),(27,18),(25,25)],"66a367")
    for x,y in [(16,6),(9,11),(23,11),(11,17),(21,17)]: e(x,y,5,5,"ee94b4")
    e(16,12,4,4,"fac94b")
def circle(r,e,p): e(16,16,11,11,"f6ce64")
def square(r,e,p): r(5,5,22,22,"6dcdd1")
def triangle(r,e,p): p([(16,3),(29,28),(3,28)],"ea8779")
def dots(n):
    def draw(r,e,p):
        for i in range(n): e(6+(i%3)*10,7+(i//3)*9,3,3,"f6ce64")
    return draw
for name, fn in {"apple":apple,"banana":banana,"cat":cat,"dog":dog,"fish":fish,"bird":bird,"book":book,"pencil":pencil,"umbrella":umbrella,"cup":cup,"ball":ball,"flower":flower,"circle":circle,"square":square,"triangle":triangle,**{f"dots_{i}":dots(i) for i in [3,5,7,9]}}.items(): make(name,fn)
print("Generated 19 original 32x32 icons")
