"""Original pixel art for Star Sprout. No external assets, deterministic PNGs."""
from pathlib import Path
import random, struct, zlib
ROOT=Path(__file__).resolve().parents[1]/"data"/"art"
ROOT.mkdir(parents=True,exist_ok=True)
def canvas(w,h):
    px=[[(0,0,0,0) for _ in range(w)] for _ in range(h)]
    def rect(x,y,a,b,c):
        color=tuple(bytes.fromhex(c))+(255,)
        for i in range(max(0,y),min(y+b,h)):
            for j in range(max(0,x),min(x+a,w)): px[i][j]=color
    def ellipse(x,y,a,b,c):
        for i in range(max(0,y-b),min(y+b+1,h)):
            for j in range(max(0,x-a),min(x+a+1,w)):
                if ((j-x)/a)**2+((i-y)/b)**2<=1: rect(j,i,1,1,c)
    def save(name):
        def ch(t,d): return struct.pack(">I",len(d))+t+d+struct.pack(">I",zlib.crc32(t+d)&0xffffffff)
        raw=b"".join(b"\0"+b"".join(map(bytes,row)) for row in px)
        (ROOT/(name+".png")).write_bytes(b"\x89PNG\r\n\x1a\n"+ch(b"IHDR",struct.pack(">IIBBBBB",w,h,8,6,0,0,0))+ch(b"IDAT",zlib.compress(raw))+ch(b"IEND",b""))
    return rect,ellipse,save
def forest():
    r,e,s=canvas(320,70); rng=random.Random(22)
    colors=["29485c","34576a","406b75","527d7e","67918a"]
    for y in range(70): r(0,y,320,1,colors[min(y//13,4)])
    e(254,15,13,13,"b4cba7"); e(254,15,10,10,"dce3b4")
    for x in range(0,320,7):
        height=rng.randrange(8,22); r(x,43-height,9,height+27,"3c6467"); r(x+2,40-height,5,7,"4a7775")
    for x in range(-7,320,28):
        h=rng.randrange(34,57); r(x+10,65-h,7,h,"304e53")
        e(x+12,58-h,17,15,"365d59");e(x+5,54-h,12,12,"426d64");e(x+17,50-h,10,9,"548370")
        r(x+10,65-h,2,h,"486b62")
    for x in range(-10,320,42):
        h=rng.randrange(17,35); r(x+14,65-h,9,h,"304b47")
        e(x+17,56-h,16,15,"365b50");e(x+7,52-h,11,10,"48765b");e(x+17,48-h,13,9,"598863")
        r(x+14,65-h,3,h,"526e54")
    for x in range(0,320,7):
        h=rng.randrange(2,9); e(x,63,9,h,"436e58")
    r(0,62,320,4,"80a66e");r(0,66,320,4,"5c7655")
    for x in range(0,320,4):
        r(x,62+rng.randrange(2),rng.randrange(1,4),1,"acd18a")
        if rng.random()<.15: r(x,59,1,3,"b1cb78"); r(x-1,59,3,1,"f5d184")
    s("forest")
def hero(name,step=0,attack=False):
    r,e,s=canvas(28,30)
    # Hood, golden scarf, little leaf, satchel, wooden star wand.
    e(11,8,8,7,"263d4c"); e(11,7,7,6,"438f84");e(9,5,4,3,"77b7a0")
    r(9,1,2,3,"9fce73");r(11,0,4,2,"c2dc86")
    r(9,7,9,8,"f5cba2");r(9,12,9,3,"e5a577");r(16,9,2,2,"243948");r(16,12,2,1,"bd775d")
    r(6,14,13,3,"203c4b");r(7,14,12,2,"f9cf70");r(5,16,13,9,"355c70");r(7,16,10,6,"619ca0")
    r(9,17,5,5,"f0efca");r(5,19,4,4,"be8857");r(4,16,4,4,"d5a373")
    r(16,17,5,4,"e9b489");r(6,24,5,4-step,"354a64");r(13,24,5,3+step,"354a64")
    r(5,28-step,7,2,"273747");r(13,27+step,7,2,"273747")
    if attack:
        r(19,17,7,2,"ac7950");r(23,15,2,6,"ebc677");r(21,16,6,2,"fff2be");r(23,12,2,3,"fff2be")
    else:
        r(20,9,2,13,"a9784e");r(20,10,1,10,"e6bc76");r(18,7,6,2,"f4d26a");r(20,5,2,6,"fff2b0")
    s(name)
def slime(name,variant=0):
    r,e,s=canvas(26,23)
    e(13,14,11,8,"293d53");e(13,12,10,8,"6c92aa" if variant else "799466")
    e(11,10,7,5,"9db7bf" if variant else "a6c779")
    r(7,11,3,4,"293e4d");r(17,11,3,4,"293e4d");r(8,11,1,1,"f6f5d4");r(18,11,1,1,"f6f5d4")
    r(12,16,4,1,"49615d");r(8,3,3,4,"4c7153");r(10,2,6,3,"a5cf77")
    r(4,20,5,2,"405b64");r(17,20,5,2,"405b64")
    s(name)
def boss():
    r,e,s=canvas(42,43)
    e(21,25,18,17,"3b354e");e(21,23,16,16,"6d628c");e(18,17,13,10,"9685ae")
    r(7,4,5,10,"52435e");r(30,4,5,10,"52435e");r(5,3,9,4,"e2b971");r(28,3,9,4,"e2b971")
    r(15,1,12,4,"e8c87b");r(18,0,6,7,"f5e0a2");r(11,20,5,5,"3c354e");r(26,20,5,5,"3c354e")
    r(12,20,2,2,"f4e1b5");r(27,20,2,2,"f4e1b5");r(17,29,8,2,"4c4461")
    e(21,35,10,5,"525d75");e(21,34,6,5,"83b8b9");r(19,31,4,6,"c5ece0")
    r(7,39,10,4,"3b354e");r(25,39,10,4,"3b354e");s("boss")
forest()
hero("hero_idle");hero("hero_step",1);hero("hero_attack",attack=True)
slime("mossling");slime("dewling",1);boss()
print("7 original pixel assets")
