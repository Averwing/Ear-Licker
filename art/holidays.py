# Holiday costumes. Writes Textures/Holiday.tga: 8 x 4 cells of 128, one column for each holiday.
# Row 1: Waypoint in full costume. Row 2: hats. Row 3: neckwear. Row 4: the hats tilted, for lockpicking Waypoint.
# Order of the columns: newyear, lunar, love, easter, summer, harvest, hallow, winter (the same as in Holiday.lua)
import math, struct, os, sys, numpy as np
from PIL import Image
from mascots import P, H, OUT, W, critter, mix
GOLD, RED = H('f2c13c'), H('c4242f')
class at: # draw in a shape's own little space: origin moved, scaled and turned
    def __init__(s, p, x, y, k=1, rot=0): s.p, s.a = p, (x, y, k, rot)
    def __enter__(s): c=s.p.c; c.save(); x,y,k,r=s.a; c.translate(x,y); c.rotate(math.radians(r)); c.scale(k,k); return s.p
    def __exit__(s,*a): s.p.c.restore()
def heart(p,x,y,r,f,lw=2.2): p.cur((x,y+r),[(x-r*1.7,y-r*.1,x-r*.9,y-r*1.25,x,y-r*.45),(x+r*.9,y-r*1.25,x+r*1.7,y-r*.1,x,y+r)],f,lw)
def flower(p,x,y,r,f,mid=GOLD,n=5,lw=1.5):
    pts=[(x+r*.62*math.sin(i*2*math.pi/n),y-r*.62*math.cos(i*2*math.pi/n)) for i in range(n)]
    for a,b in pts: p.el(a,b,r*.5,r*.5,f,lw*1.6)
    for a,b in pts: p.el(a,b,r*.5,r*.5,f,0,shade=False)
    p.el(x,y,r*.34,r*.34,mid,lw*.7)
def leaf(p,x,y,r,f,rot=0): 
    with at(p,x,y,1,rot): p.cur((0,-r),[(r*.9,-r*.5,r*.7,r*.6,0,r),(-r*.7,r*.6,-r*.9,-r*.5,0,-r)],f,1.7); p.line([(0,-r*.5),(0,r*.6)],mix(f,(0,0,0),.4),1.1)
def arcband(p,f,w=5,rise=9): p.tube((-23,3),[(-14,-rise,14,-rise,23,3)],f,w)
def onband(t,rise=9): # a point along that band, t from 0 to 1
    f=lambda a,b,c,d:(1-t)**3*a+3*(1-t)**2*t*b+3*(1-t)*t*t*c+t**3*d
    return f(-23,-14,14,23), f(3,-rise,-rise,3)
# hats: the middle of the brim is at 0, 0 and the brim is about 50 wide
def h_newyear(p):
    p.poly([(-17,1),(1,-38),(17,1)],H('6a3fb5')); 
    for a,b in (((-13.2,-7),(14.2,-4)),((-7.6,-19),(9.5,-16.5)),): p.line([a,b],GOLD,4)
    for x,y in ((-4,-12),(6,-10),(0,-25)): p.el(x,y,1.7,1.7,H('7fe3ff'),0)
    p.poly([(-17,1),(1,-38),(17,1)],None); p.tube((-18,1),[(-9,4,9,4,18,1)],GOLD,4)
    for i in range(7): a=i*math.pi*2/7; p.line([(1,-39),(1+8*math.cos(a),-39+8*math.sin(a))],OUT,4.4)
    for i in range(7): a=i*math.pi*2/7; p.line([(1,-39),(1+8*math.cos(a),-39+8*math.sin(a))],GOLD if i%2 else H('ff7ab0'),2.4)
def h_lunar(p): # red and gold band with plum blossoms and tassels
    for s in (-1,1):
        p.line([(s*23,2),(s*26,15)],OUT,3.6); p.line([(s*23,2),(s*26,15)],GOLD,1.8); p.poly([(s*26-3.4,15),(s*26+3.4,15),(s*26+4,27),(s*26-4,27)],RED,2); p.line([(s*26-3.4,16),(s*26+3.4,16)],GOLD,2)
    arcband(p,RED,7); p.tube((-22,3),[(-14,-9,14,-9,22,3)],RED,7)
    p.c.move_to(-22,3); p.c.curve_to(-14,-9,14,-9,22,3); p.c.set_source_rgb(*GOLD); p.c.set_line_width(2); p.c.stroke()
    for x,y,r in ((-16,-4,8),(16,-4,8),(0,-10,11)): flower(p,x,y,r,H('ff8fab'),GOLD)
def h_love(p):
    arcband(p,H('ff8fb6'),4)
    for s in (-1,1): p.line([(s*9,-6),(s*13,-20)],OUT,3.6); p.line([(s*9,-6),(s*13,-20)],H('ffd0e0'),1.6); heart(p,s*14,-25,9,H('ee3d68')); p.el(s*14-4,-28.5,1.7,1.4,W,0,shade=False)
def h_easter(p):
    f=H('fdf6f0'); i=H('ffb3c6')
    with at(p,-10,-3,1,-9): p.el(0,-19,7,18,f); p.el(0,-18,3.6,13,i,0)
    with at(p,10,-3,1,10):
        p.cur((-7,0),[(-9,-22,-6,-32,1,-32),(10,-33,20,-24,21,-14),(15,-15,10,-18,8,-17),(8,-10,8,-5,6,0)],f); p.cur((-3,-3),[(-4,-20,-2,-27,2,-27),(5,-25,4,-12,3,-3)],i,0)
    arcband(p,H('b9a3e8'),5)
    for t,c in ((.16,'ffe27a'),(.5,'ffb3c6'),(.84,'9fe0c8')): x,y=onband(t); flower(p,x,y,7.5,H(c),W if c=='ffe27a' else GOLD)
def h_summer(p):
    for t,r in ((.03,-60),(.27,-35),(.73,35),(.97,60),(.4,-10),(.6,10)): x,y=onband(t); leaf(p,x,y-5,7,H('5aa845'),r)
    arcband(p,H('4c8f3c'),3)
    for t,r in ((.1,8),(.9,8),(.3,9),(.7,9),(.5,12)): x,y=onband(t); flower(p,x,y-1,r,H('ffb02e') if t!=.5 else H('ffd23f'),H('7a3d16'),9 if t==.5 else 7,1.3)
def h_harvest(p):
    s=H('e6bd62'); p.el(0,0,31,7,s); p.cur((-17,-1),[(-18,-26,18,-26,17,-1),(8,3,-8,3,-17,-1)],s)
    p.cur((-17.4,-7),[(-8,-3,8,-3,17.4,-7),(17.6,-4,17.4,-2,17,-1),(8,3,-8,3,-17,-1),(-17.4,-2,-17.6,-4,-17.4,-7)],H('a8431f'),1.8)
    for x in (-9,0,9): p.line([(x,-18),(x*1.15,-10)],H('b98b35'),1.5)
    leaf(p,14,-12,8,H('d9501e'),35); leaf(p,20,-7,7,H('f09a2a'),75); p.el(14,-3,2.6,2.6,RED,1.4)
def h_hallow(p):
    b=H('473a63'); p.el(0,1,31,6.5,b); p.cur((-18,0),[(-13,-14,-10,-26,0,-36),(6,-41,14,-39,20,-31),(13,-33,10,-30,11,-24),(12,-14,15,-8,18,0),(8,5,-8,5,-18,0)],b)
    p.cur((-15.8,-8),[(-7,-4,7,-4,15.2,-8),(16,-5,17,-3,18,0),(8,5,-8,5,-18,0),(-17,-3,-16.5,-5,-15.8,-8)],H('f07f1e'),1.8); p.poly([(-5,-7),(5,-7),(5,2),(-5,2)],GOLD,1.8); p.poly([(-2,-4),(2,-4),(2,-1),(-2,-1)],b,0)
def h_winter(p):
    p.cur((-21,-2),[(-19,-22,-8,-37,8,-37),(21,-37,29,-27,31,-13),(25,-21,20,-22,16,-19),(20,-12,21,-7,21,-2)],H('d42a34')); p.arc(8,-24,11,200,290,mix(H('d42a34'),(0,0,0),.35),1.6)
    p.el(31,-10,6.5,6.5,H('fbfbff')); p.tube((-22,0),[(-10,5,10,5,22,0)],H('fbfbff'),8)
HATS=[h_newyear,h_lunar,h_love,h_easter,h_summer,h_harvest,h_hallow,h_winter]
# neckwear: the middle is at 0, 0 and it is about 44 wide
def bow(p,f,knot=None,k=1):
    for s in (-1,1): p.cur((0,0),[(s*6*k,-9*k,s*15*k,-11*k,s*17*k,-7*k),(s*18*k,-2*k,s*18*k,3*k,s*17*k,8*k),(s*14*k,11*k,s*6*k,8*k,0,0)],f,2.2); p.line([(s*5*k,0),(s*11*k,-1)],mix(f,(0,0,0),.35),1.5)
    p.el(0,0,4.6*k,5*k,knot or f,2)
def scarf(p,f,stripe,tail=True):
    if tail:
        with at(p,9,4,1,-8): p.poly([(-5,-2),(5,-2),(6,20),(-6,20)],f,2.2); [p.line([(-5.2,y),(5.2,y)],stripe,2.6) for y in (8,14)]; [p.line([(x,20),(x,23)],OUT,1.5) for x in (-4,0,4)]
    p.tube((-19,-3),[(-10,6,10,6,19,-3)],f,8); [p.line([(x,y-3),(x*1.04,y+3)],stripe,2.8) for x,y in ((-13,1.2),(-4,3.6),(5,3.5),(14,.8))]
def n_newyear(p): bow(p,GOLD,H('6a3fb5'),.95)
def n_lunar(p): scarf(p,RED,GOLD)
def n_love(p): bow(p,H('f0527c'),None,.95); heart(p,0,0,5.5,H('fff0f5'),1.8)
def n_easter(p): bow(p,H('b9a3e8'),H('ffe27a'))
def n_summer(p):
    for i,c in enumerate(('ff6f91','ffd23f','ff9a3c','ffffff','ff6f91','ffd23f','ff9a3c')): t=i/6; x=-20+40*t; flower(p,x,-4+13*math.sin(math.pi*t),8,H(c),H('c9541c') if c!='ffffff' else GOLD)
def n_harvest(p): scarf(p,H('c8642c'),H('ffe0a0'))
def n_hallow(p):
    for i in range(7): t=i/6; p.el(-18+36*t,-3+6*math.sin(math.pi*t),5,6,H('5b3f86') if i%2 else H('473a63'),2)
    p.el(0,9,8,7,H('f07f1e'),2); p.line([(0,2),(1,-1)],H('4c8f3c'),2.6); [p.poly([(s*3-1.6,8.6),(s*3+1.6,8.6),(s*3,5.6)],OUT,0) for s in (-1,1)]; p.arc(0,9.5,3.8,20,160,lw=1.7)
def n_winter(p): scarf(p,H('2f8f4e'),W)
NECKS=[n_newyear,n_lunar,n_love,n_easter,n_summer,n_harvest,n_hallow,n_winter]
# Waypoint, dressed up from ears to paws
FUR=H('e8742c')
def coat(p,f,trim=None,open_=None):
    p.cur((35,66),[(42,70,58,70,65,66),(70,74,71,84,69,91),(58,96,42,96,31,91),(29,84,30,74,35,66)],f)
    if open_: p.poly([(44,68),(56,68),(53,93),(47,93)],open_,0)
    if trim: p.tube((31.5,90),[(42,95,58,95,68.5,90)],trim,4)
    for s in (-1,1):
        p.el(50+s*18,75,5.6,8,f,rot=-s*24)
        if trim: p.line([(50+s*17,82),(50+s*24,79.5)],OUT,6.4); p.line([(50+s*17,82),(50+s*24,79.5)],trim,3.4)
def fox(p,i,back=None,body=None,held=None,face=None):
    if back: back(p)
    critter(p,'e8742c','fff0d8',ears='pointy',inner='3a241a',tail='bush',mz='fff0d8'); p.el(90,60,5,7,H('fff0d8'),1.8,rot=20)
    if body: body(p)
    with at(p,50,68.5,.8): NECKS[i](p)
    if held: held(p)
    if face: face(p)
    with at(p,50,29 if i not in (1,2,3,4) else 28,.64 if i==0 else .74): HATS[i](p)
def stick(p): p.line([(26,72),(16,64)],OUT,4); p.line([(26,72),(16,64)],H('a06a34'),1.8)
def w_newyear(p):
    def held(p):
        p.line([(27,76),(14,58)],OUT,3.4); p.line([(27,76),(14,58)],H('c9ced6'),1.6)
        for r,c,l in ((11,'ffb02e',2.6),(7,'fff3b8',2.4)): [p.line([(13,56),(13+r*math.cos(a),56+r*math.sin(a))],H(c),l) for a in [j*math.pi/5+.2 for j in range(10)]]
        p.el(13,56,2.6,2.6,W,0,shade=False)
    fox(p,0,None,lambda p:(coat(p,H('3b3560'),None,W),[p.el(50,y,1.5,1.5,GOLD,0) for y in (80,87)]),held)
def w_lunar(p):
    def held(p):
        stick(p); p.el(15,77,10.5,9,RED); [p.cur((15,68.5),[(15+d,71,15+d,83,15,85.5)],None,1.3,False) for d in (-7,7)]; [p.poly([(10,y-1.6),(20,y-1.6),(20,y+1.6),(10,y+1.6)],GOLD,1.5) for y in (68,86)]; p.line([(15,88),(15,95)],GOLD,3)
    fox(p,1,None,lambda p:(coat(p,RED,GOLD),[p.line([(46,y),(54,y)],GOLD,2.4) for y in (80,86)]),held)
def w_love(p):
    def back(p): [p.cur((50+s*14,74),[(50+s*24,50,50+s*40,52,50+s*46,58),(50+s*44,64,50+s*42,66,50+s*41,67),(50+s*40,73,50+s*36,74,50+s*34,75),(50+s*30,82,50+s*20,82,50+s*14,74)],W) for s in (-1,1)]
    def held(p): stick(p); heart(p,15,77,11,H('f0527c')); p.el(11,73,2.4,1.8,W,0,shade=False)
    fox(p,2,back,None,held)
def w_easter(p):
    def held(p):
        [p.el(x,y,4.2,5.4,H(c),1.8) for x,y,c in ((9,77,'9fe0c8'),(21,77,'ffe27a'),(15,75,'ffb3c6'))]; p.line([(11.5,75),(18.5,75)],W,1.5); p.arc(15,80,12,180,360,OUT,4.4); p.arc(15,80,12,180,360,H('b9803f'),2); p.poly([(3,80),(27,80),(24,93),(6,93)],H('d9a45c')); p.line([(5,86.5),(25,86.5)],H('9a6a30'),1.8)
    fox(p,3,None,lambda p:coat(p,H('9fd8ee'),None,W),held)
def w_summer(p):
    def held(p): p.poly([(12,70),(20,70),(18,94),(14,94)],H('a06a34')); p.poly([(9,66),(23,66),(20,73),(12,73)],GOLD,2); p.flame(16,62,21)
    def shades(p):
        p.line([(25,40),(75,40)],OUT,3)
        for s in (-1,1): p.cur((50+s*3,39),[(50+s*9,37,50+s*18,37,50+s*22,39),(50+s*22,49,50+s*17,51.5,50+s*12,51.5),(50+s*6,51,50+s*3,46,50+s*3,39)],H('2b3a55'),2.2); p.line([(50+s*12-3,42),(50+s*12+1,41.5)],H('bfe3ff'),2)
    fox(p,4,None,None,held,shades)
def w_harvest(p):
    def held(p): [p.el(15+d,82,w,9.5,H('f08a24'),2) for d,w in ((-6,6),(6,6),(0,6.5))]; p.line([(15,73),(17,67)],OUT,5); p.line([(15,73),(17,67)],H('5aa845'),2.4); leaf(p,22,70,5,H('5aa845'),70)
    def body(p): coat(p,H('8a4a2a'),None,H('fff0d8')); [p.line([(50+s*4,79),(50+s*4,79.1)],GOLD,3) for s in (-1,1)]
    fox(p,5,None,body,held)
def w_hallow(p):
    def back(p): p.cur((34,62),[(22,74,14,88,10,98),(18,93,24,97,30,98),(40,93,60,93,70,98),(76,97,82,93,90,98),(86,88,78,74,66,62)],H('4b2f78')); 
    def held(p): stick(p); [p.el(15+d,80,w,9.5,H('f08a24'),2) for d,w in ((-5.5,6),(5.5,6),(0,7.5))]; p.line([(15,71),(16,66)],H('4c8f3c'),3); [p.poly([(15+s*4.4-2.4,79),(15+s*4.4+2.4,79),(15+s*4.4,74.5)],H('ffe98a'),0) for s in (-1,1)]; p.poly([(8,82),(22,82),(18,87),(12,87)],H('ffe98a'),0); p.poly([(13.6,82),(16.4,82),(15,84.5)],H('f08a24'),0)
    fox(p,6,back,None,held)
def w_winter(p):
    def held(p): p.poly([(3,74),(27,74),(27,94),(3,94)],H('2f8f4e')); p.line([(15,75),(15,93)],GOLD,4); p.line([(4,83),(26,83)],GOLD,3.4); [p.el(15+s*5,70.5,5,3.4,GOLD,1.8,rot=s*-20) for s in (-1,1)]; p.el(15,72,2.4,2.4,GOLD,1.4)
    fox(p,7,None,lambda p:(coat(p,H('d42a34'),H('fbfbff')),p.line([(33,83),(67,83)],OUT,5),p.poly([(46,79.5),(54,79.5),(54,86.5),(46,86.5)],GOLD,1.6)),held)
FOX=[w_newyear,w_lunar,w_love,w_easter,w_summer,w_harvest,w_hallow,w_winter]
def cell(draw):
    p=P(); draw(p); a=np.ndarray((512,512,4),np.uint8,bytes(p.sf.get_data())).astype(float); al=a[...,3:]/255; rgb=np.where(al>0,a[...,:3]/np.maximum(al,1e-6),0)[...,::-1]
    return Image.fromarray(np.dstack([rgb.clip(0,255),a[...,3]]).astype('uint8'),'RGBA').convert('RGBa').resize((124,124),Image.LANCZOS).convert('RGBA')
def own(f,x,y,rot=0):
    def g(p):
        with at(p,x,y,1,rot): f(p)
    return g
def build():
    sheet=Image.new('RGBA',(1024,512))
    for i in range(8):
        # the brim sits at 50, 70 in a hat's cell, and neckwear is centred
        for row,d in enumerate((FOX[i],own(HATS[i],50,70),own(NECKS[i],50,50),own(HATS[i],45,67,16))): sheet.paste(cell(d),(i*128+2,row*128+2))
    return sheet
def tga(im,path): # clear pixels get their neighbours' colour, so edges don't go dark
    a=np.array(im).astype(np.float32); m=a[...,3]>0; rgb=a[...,:3].copy()
    for _ in range(4):
        s=np.zeros_like(rgb); c=np.zeros(m.shape,np.float32)
        for d in ((0,1),(0,-1),(1,0),(-1,0)): s+=np.roll(rgb*m[...,None],d,(0,1)); c+=np.roll(m,d,(0,1))
        n=(~m)&(c>0); rgb[n]=s[n]/c[n][:,None]; m=m|n
    a[...,:3]=rgb; a=a.astype(np.uint8)[::-1]; h,w=a.shape[:2]
    open(path,'wb').write(struct.pack('<BBBHHBHHHHBB',0,0,2,0,0,0,0,0,w,h,32,8)+a[:,:,[2,1,0,3]].tobytes())
if __name__=='__main__':
    sheet=build(); tga(sheet,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','Textures','Holiday.tga'))
    if len(sys.argv)>1: sheet.save(sys.argv[1])
