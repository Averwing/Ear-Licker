# Original little mascots, one for each dungeon and raid. Writes out/Mascots.tga (8 x 8 cells of 128) and mascots.json
import cairocffi as cairo, math, json, numpy as np
from PIL import Image, ImageDraw
S=4.8; OUT=(.17,.10,.06)
def H(h): return tuple(int(h[i:i+2],16)/255 for i in (0,2,4))
def mix(a,b,t): return tuple(x*(1-t)+y*t for x,y in zip(a,b))
W=(1,1,1); K=(0,0,0)
class P:
    def __init__(s): s.sf=cairo.ImageSurface(cairo.FORMAT_ARGB32,512,512); c=s.c=cairo.Context(s.sf); c.translate(16,16); c.scale(S,S); c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_cap(cairo.LINE_CAP_ROUND)
    def fin(s,f,lw=2.6,shade=True):
        c=s.c
        if f:
            x0,y0,x1,y1=c.path_extents(); g=cairo.LinearGradient(0,y0,0,y1); top=mix(f,W,.16) if shade else f; bot=mix(f,K,.22) if shade else f
            g.add_color_stop_rgb(0,*top); g.add_color_stop_rgb(.5,*f); g.add_color_stop_rgb(1,*bot); c.set_source(g); c.fill_preserve()
        if lw: c.set_source_rgb(*OUT); c.set_line_width(lw); c.stroke()
        else: c.new_path()
    def el(s,x,y,rx,ry,f,lw=2.6,rot=0,shade=True):
        c=s.c; c.save(); c.translate(x,y); c.rotate(math.radians(rot)); c.scale(rx,ry); c.new_sub_path(); c.arc(0,0,1,0,7); c.restore(); s.fin(f,lw,shade)
    def poly(s,pts,f,lw=2.6,close=True,shade=True):
        s.c.move_to(*pts[0]); [s.c.line_to(*p) for p in pts[1:]]; close and s.c.close_path(); s.fin(f,lw,shade)
    def cur(s,st,segs,f,lw=2.6,close=True):
        s.c.move_to(*st); [s.c.curve_to(*g) for g in segs]; close and s.c.close_path(); s.fin(f,lw)
    def line(s,pts,col=OUT,lw=2.2): s.c.move_to(*pts[0]); [s.c.line_to(*p) for p in pts[1:]]; s.c.set_source_rgb(*col); s.c.set_line_width(lw); s.c.stroke()
    def arc(s,x,y,r,a,b,col=OUT,lw=2.2): s.c.new_sub_path(); s.c.arc(x,y,r,math.radians(a),math.radians(b)); s.c.set_source_rgb(*col); s.c.set_line_width(lw); s.c.stroke()
    def tube(s,st,segs,f,w):
        for col,ww in ((OUT,w+5),(f,w)): s.c.move_to(*st); [s.c.curve_to(*g) for g in segs]; s.c.set_source_rgb(*col); s.c.set_line_width(ww); s.c.stroke()
    def eyes(s,y=46,dx=10,r=5,kind='open',iris=(.12,.07,.05),x=50):
        for sx in (-1,1):
            X=x+sx*dx
            if kind=='sleepy': s.arc(X,y-1,r*.9,20,160)
            elif kind=='happy': s.arc(X,y+2,r*.9,200,340)
            elif kind=='glow': s.el(X,y,r,r,iris,1.6,shade=False); s.el(X,y,r*.45,r*.45,mix(iris,W,.75),0,shade=False)
            else:
                s.el(X,y,r*.92,r*1.08,iris,0,shade=False); s.el(X-1.4,y-1.9,r*.38,r*.38,W,0,shade=False); s.el(X+1.6,y+2,r*.18,r*.18,W,0,shade=False)
    def smile(s,y=57,r=4,x=50): s.arc(x-r,y,r,10,150,lw=1.9); s.arc(x+r,y,r,30,170,lw=1.9)
    def cheeks(s,y=54,dx=17,col=(.95,.5,.45),x=50):
        for sx in (-1,1): s.c.save(); s.c.set_source_rgba(*col,.55); s.c.translate(x+sx*dx,y); s.c.scale(3.6,2.3); s.c.arc(0,0,1,0,7); s.c.fill(); s.c.restore()
    def flame(s,x,y,h,a='ff8a1e',b='ffd84a'):
        for f,k in ((a,1),(b,.52)): 
            q=h*k; s.cur((x,y-q),[(x+q*.12,y-q*.6,x+q*.45,y-q*.5,x+q*.38,y-q*.12),(x+q*.3,y+q*.12,x-q*.3,y+q*.12,x-q*.38,y-q*.12),(x-q*.42,y-q*.45,x-q*.1,y-q*.55,x,y-q)],H(f),2.2 if k==1 else 0)
def critter(p,c,belly=None,ears='round',inner=None,muzzle='snout',mz=None,eyes='open',iris=(.12,.07,.05),wings=None,wc=None,tail=None,nose=(.2,.1,.1),head=(26,22),cheeks=True,back=None,arms=True):
    c=H(c); belly=H(belly) if belly else mix(c,W,.45); inner=H(inner) if inner else mix(c,(1,.6,.55),.5); wc=H(wc) if wc else mix(c,K,.2); mz=H(mz) if mz else mix(c,W,.5)
    if back: back(p)
    if wings=='bat':
        for s in (-1,1): p.poly([(50+s*12,70),(50+s*26,50),(50+s*46,46),(50+s*43,60),(50+s*46,72),(50+s*34,69),(50+s*28,80)],wc)
    if wings=='bird':
        for s in (-1,1): p.el(50+s*23,74,8,15,wc,rot=-s*18)
    if tail=='puff': p.el(73,80,8,8,belly)
    if tail=='bush': p.cur((62,86),[(80,94,98,78,88,56),(80,66,74,68,64,74)],c)
    if tail=='thin': p.tube((64,86),[(82,92,92,78,84,66)],c,3.4)
    p.el(41,94,8,4.6,c); p.el(59,94,8,4.6,c); p.el(50,78,19,17,c); p.el(50,81,11.5,12,belly,0)
    if arms: p.el(32,76,5,8,c,rot=24); p.el(68,76,5,8,c,rot=-24)
    hx,hy=head
    for s in (-1,1):
        if ears=='round': p.el(50+s*21,25,9,9,c); p.el(50+s*21,26,5,5,inner,0)
        if ears=='big': p.el(50+s*24,27,13,14,c); p.el(50+s*24,28,8,9,inner,0)
        if ears=='pointy': p.poly([(50+s*7,28),(50+s*25,6),(50+s*28,36)],c); p.poly([(50+s*13,27),(50+s*23,14),(50+s*25,31)],inner,0)
        if ears=='bat': p.poly([(50+s*6,28),(50+s*32,2),(50+s*30,38)],c); p.poly([(50+s*12,28),(50+s*28,11),(50+s*27,33)],inner,0)
        if ears=='flop': p.el(50+s*25,38,7,14,mix(c,K,.18),rot=-s*14)
        if ears=='side': p.el(50+s*29,34,10,6,c,rot=s*16); p.el(50+s*29,34,6,3,inner,0,rot=s*16)
    p.el(50,44,hx,hy,c)
    if muzzle=='snout': p.el(50,54,11,8,mz,0); p.el(50,50,3.6,2.6,nose,0,shade=False); p.smile(55,3.4)
    if muzzle=='pig': p.el(50,54,9.5,7,mix(c,(1,.65,.6),.55),2.2); p.el(46.5,54,1.7,2.3,OUT,0,shade=False); p.el(53.5,54,1.7,2.3,OUT,0,shade=False)
    if muzzle=='beak': p.poly([(43,49),(57,49),(50,61)],mz,2.3)
    if muzzle=='wide': p.arc(50,45,14,35,145,lw=2.4); p.el(46,46,1,1,OUT,0); p.el(54,46,1,1,OUT,0)
    p.eyes(43,11,5.2,eyes,iris)
    if cheeks: p.cheeks()
def band(p,col,y=30): p.cur((25,y+4),[(34,y-14,66,y-14,75,y+4),(62,y-3,38,y-3,25,y+4)],H(col))
def dragon(c,b,**k):
    def f(p):
        def back(p):
            for s in (-1,1): p.cur((50+s*14,30),[(50+s*18,16,50+s*24,8,50+s*32,6),(50+s*32,18,50+s*30,26,50+s*24,34)],H(k.get('horn','e9dcb8')))
        critter(p,c,b,ears='none',muzzle='wide',wings='bat',wc=k.get('wc'),tail='thin',back=back,eyes=k.get('eyes','open'),iris=H(k['iris']) if 'iris' in k else (.12,.07,.05))
        for i,x in enumerate((42,50,58)): p.poly([(x-4,25),(x,15 if i==1 else 18),(x+4,25)],H(k.get('sp',[b]*3)[i]),2)
        if 'x' in k: k['x'](p)
    return f
M=[]
def m(key): return lambda f: M.append((key,f)) or f
@m('cave')  # Lantern Lou, the book's mascot (also any other dungeon): a fox with a lantern
def _(p): critter(p,'e8742c','fff0d8',ears='pointy',inner='3a241a',tail='bush',mz='fff0d8'); p.el(90,60,5,7,H('fff0d8'),1.8,rot=20); p.line([(26,70),(16,64)],H('7a4b22'),3); p.el(16,76,8,9,H('ffd765')); p.poly([(9,67),(23,67),(16,61)],H('8a5a2b'),2.2)
@m('banner')  # any other raid: a lion cub with a crown
def _(p):
    critter(p,'e8b65a','fbe7b8',back=lambda p:[p.el(50+30*math.cos(a/12*6.283),44+27*math.sin(a/12*6.283),9,9,H('a65a22')) for a in range(12)]); p.poly([(37,24),(35,9),(43,16),(50,6),(57,16),(65,9),(63,24)],H('ffd24a'))
@m('ragefire')  # fire newt
def _(p): critter(p,'f0702c','ffd28a',ears='none',muzzle='wide',tail='thin',back=lambda p:p.flame(86,72,26)); [p.flame(x,y,h) for x,y,h in ((40,27,15),(60,27,15),(50,25,22))]
@m('wailing')  # sleepy leaf snake
def _(p):
    g=H('5fae5a'); p.el(50,86,34,10,g); p.el(50,75,26,9.5,g); p.el(50,65,18,9,g); [p.el(x,86,3,3,H('d7e98a'),0) for x in (28,42,58,72)]; p.el(50,42,25,20,g); p.eyes(41,12,5,'sleepy'); p.arc(50,40,13,40,140); p.cheeks(48); p.line([(50,54),(50,61),(47,64)],H('d8334a'),2.2); p.line([(50,61),(53,64)],H('d8334a'),2.2); p.cur((50,23),[(42,14,46,4,58,4),(62,14,58,20,50,23)],H('3f8a45'))
@m('deadmines')  # pirate rat
def _(p):
    critter(p,'9a8f86','ddd3c6',ears='big',inner='e8a79c',tail='thin'); p.el(61,43,7.2,7.6,H('2a2320'),1.5,shade=False); p.line([(37,30),(74,48)],lw=2); p.cur((20,29),[(30,24,34,4,50,8),(66,4,70,24,80,29),(62,20,38,20,20,29)],H('33302f')); p.el(50,17,3.6,3.4,W,0,shade=False); p.line([(45,23),(55,20)],W,1.6); p.line([(45,20),(55,23)],W,1.6)
def moon(p):
    X,Y,R=25,25,23; p.el(X,Y,R,R,H('cfdcec'))
    c=p.c; c.save(); c.new_sub_path(); c.arc(X,Y,R-1.3,0,7); c.clip()
    p.el(X+7,Y+8,R,R,H('b4c4da'),0,shade=False); p.el(X-2.5,Y-2.5,R-2,R-2,H('dfe9f5'),0,shade=False)  # shaded lower edge
    for x,y,r in ((-10,-8,5.2),(-13,6,3.6),(1,-15,3.4),(-3,3,2.6),(-6,14,4.2),(-18,-2,1.8),(-3,-6,1.5),(5,-7,2.2)):
        p.el(X+x,Y+y,r,r*.92,H('8fa3bf'),0,shade=False); p.el(X+x+r*.18,Y+y+r*.22,r*.8,r*.72,H('b3c3d9'),0,shade=False)
    c.restore()
@m('shadowfang')  # wolf pup and a full moon
def _(p): critter(p,'7d8596','dfe3ea',ears='pointy',tail='bush',iris=H('e0a020'),eyes='glow',back=moon); 
@m('blackfathom')  # little turtle
def _(p):
    p.el(50,74,33,22,H('3c7a6d')); [p.el(x,y,6.5,5.5,H('66b09a'),1.6) for x,y in ((28,76),(72,76),(38,88),(62,88))]; p.el(26,92,8,5,H('8fd0a5')); p.el(74,92,8,5,H('8fd0a5')); p.el(50,46,24,21,H('8fd0a5')); p.eyes(44,11,5.4); p.smile(53,3.6); p.cheeks(51); [p.el(x,y,r,r,H('bfe9ff'),1.6) for x,y,r in ((82,40,5),(89,26,3.5),(79,19,2.6))]
@m('stockade')  # raccoon in stripes
def _(p):
    critter(p,'8d8a88','e8e4de',ears='round',tail='bush'); [p.line([(50-w,y),(50+w,y)],H('3a3a44'),4) for y,w in ((70,15),(79,17),(88,14))]; [p.el(50+s*11,43,9,7,H('3f3a3a'),0,rot=s*15,shade=False) for s in(-1,1)]; p.eyes(43,11,4.6,'glow',H('f4e9c9')); [p.el(50+s*11,43,2.4,2.8,OUT,0,shade=False) for s in (-1,1)]
@m('gnomeregan')  # wind-up robot
def _(p):
    b=H('c98d3f'); p.line([(50,24),(50,10)],lw=3); p.el(50,9,4.5,4.5,H('57e06a')); p.poly([(80,68),(92,60),(92,82),(80,76)],H('9aa3ab')); p.poly([(33,62),(67,62),(71,90),(29,90)],H('9aa3ab')); p.el(38,94,8,4,H('6f757c')); p.el(62,94,8,4,H('6f757c')); p.poly([(24,24),(76,24),(79,60),(21,60)],b); [p.el(50+s*13,41,9.5,9.5,H('dffcff'),2.6) for s in(-1,1)]; [p.el(50+s*13,41,4,4,H('1b6b7d'),0,shade=False) for s in(-1,1)]; p.line([(40,54),(60,54)],lw=2.4); [p.line([(x,52),(x,56)],lw=1.6) for x in(45,50,55)]; p.el(50,77,6.5,6.5,H('e8b93e'),2.2); [p.el(x,y,1.5,1.5,OUT,0) for x,y in ((27,28),(73,28),(25,56),(75,56))]
@m('kraul')  # hedgehog in thorns
def _(p):
    def back(p):
        n=15; pts=[]
        for i in range(n*2+1):
            a=math.pi*(1+.16)-(math.pi*1.32)*i/(n*2)+math.pi*0; r=39 if i%2 else 28; a=math.radians(195)+math.radians(150)*i/(n*2)*1.0; pts.append((50+r*1.05*math.cos(a),50+r*1.05*math.sin(a)))
        p.poly(pts+[(76,84),(24,84)],H('6b4a2e'))
    critter(p,'d9b48a','f6e4c8',ears='round',back=back,head=(24,20)); p.tube((18,94),[(34,84,66,104,84,92)],H('5b7a34'),3); [p.poly([(x,y),(x+3,y-6),(x+5,y+1)],H('8aa84a'),1.5) for x,y in ((28,90),(66,94))]
@m('downs')  # bone piglet
def _(p):
    critter(p,'e9e1cd','cfc4a8',ears='side',muzzle='pig',eyes='glow',iris=H('5fb8e8'),cheeks=False); [p.line([(42,y),(58,y)],H('8a7d62'),2.2) for y in (74,80,86)]; [p.cur((50+s*10,58),[(50+s*14,60,50+s*17,56,50+s*16,49),(50+s*13,53,50+s*11,54,50+s*10,58)],W,1.8) for s in(-1,1)]; p.line([(60,24),(56,30),(61,34)],H('8a7d62'),1.8)
@m('scarlet')  # mouse in a red hood
def _(p):
    critter(p,'cbb8a2','f3e8d8',ears='none',back=lambda p:(p.el(50,40,34,33,H('b3222b')),p.poly([(28,70),(72,70),(80,96),(20,96)],H('b3222b')))); p.poly([(33,66),(67,66),(74,95),(26,95)],H('c92f38')); p.poly([(46,72),(54,72),(54,90),(46,90)],H('f4e3b4'),0); p.line([(41,79),(59,79)],H('f4e3b4'),5); p.cur((20,44),[(18,4,82,4,80,44),(70,20,30,20,20,44)],H('c92f38'))
@m('uldaman')  # stone golem
def _(p):
    s=H('a89a86'); p.poly([(30,64),(70,64),(74,92),(26,92)],s); p.poly([(12,64),(26,60),(28,84),(14,86)],s); p.poly([(88,64),(74,60),(72,84),(86,86)],s); p.poly([(28,18),(66,14),(78,30),(74,60),(28,62),(20,36)],s); p.eyes(41,12,6,'glow',H('49c4f0')); p.line([(42,53),(58,53)],lw=2.4); p.poly([(50,19),(56,26),(50,33),(44,26)],H('49c4f0'),1.8); p.line([(50,71),(43,79),(57,79),(50,87)],H('2f9ccc'),2.6); p.line([(68,20),(63,28),(68,33)],lw=1.7)
@m('farrak')  # scorpion
def _(p):
    c=H('d9a13f'); p.tube((66,80),[(98,84,98,40,76,24)],c,8); p.poly([(80,29),(62,22),(76,14)],H('8a3a1e')); [p.line([(50+s*18,80),(50+s*31,86),(50+s*34,94)],lw=3) for s in(-1,1)]; [p.line([(50+s*14,86),(50+s*23,92),(50+s*24,97)],lw=3) for s in(-1,1)]; [(p.el(50+s*32,60,10,8,c,rot=s*30),p.poly([(50+s*32,53),(50+s*39,46),(50+s*37,59)],H('fff0c0'),1.4)) for s in(-1,1)]; p.el(48,68,25,23,c); p.eyes(63,10,5.4,x=48); p.smile(73,3.6,48); p.cheeks(71,17,x=48); p.poly([(38,49),(58,49),(48,42)],H('3fa7a0'),2)
@m('maraudon')  # crystal snail
def _(p):
    b=H('9fd08a'); p.cur((12,92),[(20,78,60,80,90,92)],b); p.poly([(60,48),(66,26),(74,46)],H('c58af0')); p.poly([(72,50),(86,34),(84,58)],H('a566dc')); p.poly([(46,52),(48,34),(58,48)],H('a566dc')); p.el(64,70,23,21,H('8b55c7')); p.arc(64,70,13,-60,230,H('d9b8f7'),3.2); p.arc(65,70,6,-30,230,H('d9b8f7'),3); [(p.line([(28+s*6,56),(28+s*11,38)],lw=5),p.line([(28+s*6,56),(28+s*11,38)],b,2),p.el(28+s*11,37,4,4,b,2)) for s in(-1,1)]; p.el(28,66,17,16,b); p.eyes(64,7,4.4,x=28); p.smile(71,3,28)
@m('sunken')  # sleepy green dragon
def _(p): dragon('4f9e6a','c9ecb0',eyes='sleepy')(p); p.line([(76,22),(84,22),(76,31),(84,31)],W,2.6); p.line([(87,8),(93,8),(87,15),(93,15)],W,2.2)
@m('depths')  # mole with a lamp
def _(p): critter(p,'5b4a48','a08a80',ears='none',muzzle='snout',mz='e6a59a',nose=H('d4546a')); [p.el(50+s*28,82,8,6,H('e6a59a'),2.2) for s in(-1,1)]; p.cur((22,34),[(24,6,76,6,78,34)],H('e2a92e')); p.line([(18,34),(82,34)],lw=5); p.line([(19,34),(81,34)],H('e2a92e'),2); p.el(50,22,8,8,H('fff6c2')); 
@m('spire')  # black dragon with embers
def _(p): dragon('4a4550','e07a3a',wc='7a2f22',eyes='glow',iris='ff9a2a',sp=['ff9a2a','ffd04a','ff9a2a'])(p)
@m('diremaul')  # reading owl with ivy
def _(p):
    critter(p,'8a6a48','e8d3ac',ears='pointy',inner='6a4e32',muzzle='beak',mz='f0a92c',wings='bird',cheeks=False,arms=False); [p.el(50+s*11,43,10,10,H('f6ead0'),2.2) for s in(-1,1)]; p.eyes(43,11,6); p.poly([(43,50),(57,50),(50,61)],H('f0a92c'),2.2); p.poly([(28,76),(50,80),(72,76),(72,92),(50,96),(28,92)],H('3f7a4a')); p.poly([(31,75),(50,79),(69,75),(69,89),(50,93),(31,89)],H('fbf2da'),1.6); p.line([(50,79),(50,93)],lw=1.6); [p.el(x,y,4,2.6,H('5a9a44'),1.6,rot=r) for x,y,r in ((30,24,40),(37,20,10),(64,20,-10),(71,24,-40))]
@m('scholo')  # bat with a graduation cap
def _(p): critter(p,'6d5a86','c9b8dc',ears='bat',wings='bat',iris=H('b8e04a'),eyes='glow'); [p.poly([(50+s*5,58),(50+s*8,58),(50+s*6.5,64)],W,1.2) for s in(-1,1)]; p.poly([(34,20),(66,20),(64,29),(36,29)],H('2c2a38')); p.poly([(50,6),(80,16),(50,26),(20,16)],H('3a3750')); p.line([(50,16),(75,20),(75,30)],H('f0c23a'),2.4); p.el(75,32,2.6,3.6,H('f0c23a'),1.4)
def ghost(p,c,e='open'):
    p.cur((22,92),[(18,30,30,12,50,12),(70,12,82,30,78,92),(74,84,70,84,66,92),(62,84,56,84,50,92),(44,84,38,84,34,92),(30,84,26,84,22,92)],H(c)); p.eyes(42,11,6,e); p.el(50,56,4,5,H('5a6f86'),0); p.cheeks(52)
@m('stratholme')  # ghost with a candle
def _(p): ghost(p,'e3f0f6'); p.poly([(72,68),(84,68),(84,88),(72,88)],H('f6ecd2')); p.flame(78,66,16); p.el(70,80,6,5,H('e3f0f6'))
@m('onyxia')  # hatchling in its egg
def _(p):
    dragon('3f3a52','b89be0',wc='5b3f86',iris='c58af0',eyes='glow',sp=['b89be0']*3)(p); p.cur((20,72),[(20,104,80,104,80,72)],H('f2e6c9')); p.poly([(19,74),(27,66),(35,75),(43,66),(50,75),(57,66),(65,75),(73,66),(81,74),(78,82),(22,82)],H('f2e6c9'),0); p.line([(19,74),(27,66),(35,75),(43,66),(50,75),(57,66),(65,75),(73,66),(81,74)],lw=2.6); [p.el(x,y,r,r,H('b07ad0'),0) for x,y,r in ((34,85,4),(58,89,3),(68,82,3.4))]
@m('molten')  # magma slime
def _(p):
    p.cur((12,92),[(8,40,34,26,50,22),(66,26,92,40,88,92),(70,98,30,98,12,92)],H('e8481c')); [p.cur((x,y),[(x+3,y-10,x+16,y-10,x+18,y),(x+14,y+5,x+4,y+5,x,y)],H('5a2a20'),1.8) for x,y in ((17,78),(66,82),(60,40))]; p.eyes(58,13,6.5,'glow',H('ffe25a')); p.arc(50,64,9,25,155,H('ffe25a'),3); p.flame(50,26,22)
@m('blackwing')  # many-coloured dragon
def _(p): dragon('8a4fb0','f2d6ea',wc='3f8ad0',sp=['e8483a','f0c23a','4fb05a'],horn='ffe9a8')(p); p.el(33,53,3,3,H('4fb05a'),0); p.el(67,53,3,3,H('3f8ad0'),0)
@m('gurub')  # tiger cub
def _(p):
    critter(p,'f09a3a','fdebc8',ears='round',tail='thin'); [p.line([(x,23),(x2,31)],lw=3) for x,x2 in ((42,43),(50,50),(58,57))]; [p.line([(50+s*25,y),(50+s*18,y+1)],lw=2.6) for s in(-1,1) for y in(40,47)]; [p.el(50+s*11,43,0.1,0.1,OUT,0) for s in(-1,1)]; p.poly([(30,24),(20,10),(34,16)],H('3fa85a'),2); p.poly([(33,22),(29,5),(39,16)],H('e2483a'),2)
@m('ruins')  # golden scarab
def _(p):
    [p.line([(50+s*22,y),(50+s*36,y-4),(50+s*41,y+6)],lw=3.4) for s in(-1,1) for y in(64,76,88)]; p.el(50,68,28,27,H('d8a62c')); p.line([(50,48),(50,94)],lw=2.4); [p.el(50+s*13,74,4.5,6,H('2f8fb0'),1.8) for s in(-1,1)]; p.el(50,38,22,17,H('2f8fb0')); p.eyes(37,10,5); p.smile(45,3.2); [p.tube((50+s*8,24),[(50+s*10,14,50+s*18,12,50+s*20,6)],H('d8a62c'),2) for s in(-1,1)]
@m('ahnqiraj')  # one-eyed bug
def _(p):
    [p.tube((50+s*18,84),[(50+s*32,80,50+s*38,90,50+s*42,96)],H('7a3f9a'),5) for s in(-1,1)]; [p.tube((50+s*14,28),[(50+s*18,14,50+s*30,16,50+s*32,8)],H('7a3f9a'),3.4) for s in(-1,1)]; p.el(50,56,33,36,H('8f4fb5')); p.el(50,48,18,18,H('fbf3da')); p.el(50,49,10,10,H('58c04a'),2); p.el(50,49,4,7.5,OUT,0,shade=False); p.el(46,44,3,3,W,0,shade=False); p.arc(50,68,10,25,155); [p.poly([(x,76),(x+4,76),(x+2,81)],W,1.2) for x in (43,53)]
@m('naxx')  # frost spider
def _(p):
    [p.line([(50+s*20,58+i*7),(50+s*(34+i*3),42+i*13),(50+s*(42+i*2),62+i*11)],lw=3.6) for s in(-1,1) for i in(0,1,2)]; p.el(50,62,28,27,H('56627e')); p.eyes(56,11,6.6,'glow',H('8fe4ff')); [p.el(50+s*7,43,3,3,H('8fe4ff'),1.4) for s in(-1,1)]; p.smile(68,4); [p.poly([(50+s*3,72),(50+s*7,72),(50+s*5,78)],W,1.2) for s in(-1,1)]; [p.line([(50+9*math.cos(a),22+9*math.sin(a)),(50-9*math.cos(a),22-9*math.sin(a))],H('cdf3ff'),2.6) for a in (0,1.047,2.094)]
@m('thanes')  # bearded badger
def _(p):
    critter(p,'6f6a6c','d8d2ca',ears='round',muzzle='none'); p.poly([(43,24),(57,24),(55,52),(45,52)],H('f2ede2'),0); p.cur((27,50),[(30,60,42,54,50,56),(58,54,70,60,73,50),(76,74,62,84,50,92),(38,84,24,74,27,50)],H('c8642c')); p.el(50,51,4,3,(.2,.1,.1),0); p.eyes(42,12,5); p.cur((25,31),[(26,4,74,4,75,31)],H('b9bec6')); p.line([(24,31),(76,31)],lw=6); p.line([(25,31),(75,31)],H('e2b93e'),3); [p.cur((50+s*24,24),[(50+s*36,24,50+s*40,14,50+s*38,6),(50+s*34,14,50+s*30,16,50+s*23,17)],H('f2e6c9'),2.2) for s in(-1,1)]
@m('lordaeron')  # crow with a dented crown
def _(p): critter(p,'3f4152','6a6d84',ears='none',muzzle='beak',mz='e8b13a',wings='bird',wc='2f3040',cheeks=False,eyes='glow',iris=H('c8e85a'),arms=False); p.poly([(34,28),(30,12),(41,19),(48,6),(56,19),(68,14),(65,28)],H('b8a24a')); p.el(49,22,3,3,H('7a3f9a'),1.4)
@m('excavation')  # frog explorer
def _(p):
    g=H('7fbf4f'); [p.el(50+s*24,86,13,9,g) for s in(-1,1)]; p.el(50,78,22,18,g); p.el(50,82,14,12,H('e3f2b8'),0); p.el(50,52,30,20,g); [p.el(50+s*17,36,10,10,g) for s in(-1,1)]; [p.el(50+s*17,36,6,6.6,W,0,shade=False) for s in(-1,1)]; [p.el(50+s*16,37,3.6,4.4,OUT,0,shade=False) for s in(-1,1)]; p.arc(50,44,18,30,150,lw=2.5); p.cheeks(54,22); p.cur((30,27),[(32,4,68,4,70,27)],H('d9c08a')); p.el(50,27,28,4.6,H('d9c08a')); p.line([(32,22),(68,22)],H('7a4b22'),3)
@m('dalaran')  # wizard cat
def _(p): critter(p,'8f86a8','ece6f4',ears='pointy',tail='thin',iris=H('b06af0'),eyes='glow'); p.poly([(26,28),(44,14),(60,-1),(66,14),(74,28)],H('5b3fae')); p.el(50,28,31,5,H('6d50c4')); [p.el(x,y,1.8,1.8,H('ffe27a'),0) for x,y in ((46,20),(57,13),(60,21))]
@m('drowned')  # octopus
def _(p):
    c=H('e0708a'); [p.tube((50+x*.5,66),[(50+x*.8,82,50+x*1.1,80,50+x*1.15,92)],c,7) for x in(-32,-14,14,32)]; p.el(50,44,30,30,c); p.eyes(46,12,6.4); p.el(50,58,3.4,4,H('8a2f48'),0); p.cheeks(56,20); [p.el(x,y,r,r,H('f6a8b8'),0) for x,y,r in ((36,24,4),(46,19,2.6),(62,25,3.2))]; [p.el(x,y,r,r,H('bfe9ff'),1.6) for x,y,r in ((88,30,4.5),(93,18,3))]
@m('krolok')  # bulldog with a spiked helmet
def _(p): critter(p,'c79a6a','f3e2c8',ears='flop',head=(27,21)); [p.poly([(50+s*4,60),(50+s*9,60),(50+s*6.5,53)],W,1.4) for s in(-1,1)]; p.cur((23,33),[(25,8,75,8,77,33)],H('8b9199')); p.line([(22,33),(78,33)],lw=5.4); p.line([(23,33),(77,33)],H('6a4a2c'),2.6); p.poly([(44,14),(50,-1),(56,14)],H('d5dae0'),2.2)
@m('alcaz')  # crab with a key
def _(p):
    c=H('d8553a'); [p.line([(50+s*20,y),(50+s*38,y+4),(50+s*41,y+12)],lw=4) for s in(-1,1) for y in(74,82)]; [p.tube((50+s*22,62),[(50+s*32,58,50+s*34,50,50+s*34,44)],c,6) for s in(-1,1)]; [(p.el(50+s*35,32,11,12,c),p.poly([(50+s*35,18),(50+s*31,32),(50+s*41,22)],(.95,.9,.8),0)) for s in(-1,1)]; [(p.line([(50+s*9,50),(50+s*10,36)],lw=6),p.line([(50+s*9,50),(50+s*10,36)],c,3),p.el(50+s*10,34,7,7,W),p.el(50+s*10,35,3,3.6,OUT,0,shade=False)) for s in(-1,1)]; p.el(50,70,30,21,c); p.smile(68,4.5); p.cheeks(68,19); p.arc(50,84,5,0,360,H('f0c23a'),3); p.line([(50,89),(50,98),(54,98)],H('f0c23a'),3)
@m('blackmaw')  # bear cub
def _(p): critter(p,'7a5236','c9a27a',ears='round'); p.poly([(64,18),(80,4),(78,20)],H('e8e0cc'),2); p.poly([(60,20),(66,1),(72,18)],H('4f9ac0'),2); p.line([(28,30),(72,24)],H('b8402e'),4)
@m('shaper')  # little dinosaur
def _(p):
    c=H('5fb0a0'); p.cur((62,90),[(84,96,96,84,94,66),(84,78,74,76,62,70)],c); p.el(48,78,20,17,c); p.el(46,82,12,12,H('f0eab8'),0); p.el(38,94,9,4.6,c); p.el(58,94,9,4.6,c); [p.poly(q,H('f08a4a'),2) for q in ([(66,22),(82,18),(74,34)],[(72,38),(90,38),(76,50)],[(70,56),(86,60),(70,66)])]; p.el(46,42,29,24,c); p.eyes(38,12,5.4,x=42); p.arc(42,42,17,30,150,lw=2.4); p.cheeks(48,20,x=42); [p.poly([(x,57),(x+4.5,57),(x+2,62)],W,1.2) for x in (32,46)]; p.el(32,74,4,6,c,rot=30)
@m('barrow')  # sleepy owlet with a moon
def _(p):
    critter(p,'5a6fa8','cdd8f4',ears='pointy',inner='3f4f80',muzzle='beak',mz='f0c25a',wings='bird',cheeks=False,arms=False,eyes='none'); [p.el(50+s*11,42,10.5,10.5,H('e6ecfb'),2.2) for s in(-1,1)]; p.eyes(41,11,6,'sleepy'); p.poly([(44,49),(56,49),(50,59)],H('f0c25a'),2.2); p.arc(50,24,6,60,300,H('fff3b8'),3.6)
@m('hyjal')  # fawn with leafy antlers
def _(p):
    def back(p): [(p.line([(50+s*10,26),(50+s*18,10),(50+s*30,3)],lw=6),p.line([(50+s*17,12),(50+s*12,2)],lw=6),p.line([(50+s*10,26),(50+s*18,10),(50+s*30,3)],H('b88a56'),3),p.line([(50+s*17,12),(50+s*12,2)],H('b88a56'),3),p.el(50+s*31,5,5,3.4,H('6ab04a'),1.6,rot=-s*30),p.el(50+s*22,14,4.4,3,H('6ab04a'),1.6,rot=s*30)) for s in(-1,1)]
    critter(p,'c98a54','f6e3c6',ears='side',back=back,tail='puff',iris=(.2,.1,.05)); [p.el(x,y,2,2,H('fbeed6'),0) for x,y in ((42,27),(50,25),(58,27),(36,70),(64,70))]
if __name__=='__main__':
    sheet=Image.new('RGBA',(1024,1024)); reg={}
    for i,(k,f) in enumerate(M):
        p=P(); f(p); a=np.ndarray((512,512,4),np.uint8,bytes(p.sf.get_data())).astype(float); al=a[...,3:]/255; rgb=np.where(al>0,a[...,:3]/np.maximum(al,1e-6),0)[...,::-1]
        im=Image.fromarray(np.dstack([rgb.clip(0,255),a[...,3]]).astype('uint8'),'RGBA').convert('RGBa').resize((124,124),Image.LANCZOS).convert('RGBA'); x,y=i%8*128,i//8*128; sheet.paste(im,(x+2,y+2)); reg[k]=(x,y)
    p=P(); p.el(50,50,47,47,H('7c5118')); p.el(50,50,43,43,H('e8b85a'),1.4); p.el(50,50,38,38,H('f0dfb4'),1.6)
    a=np.ndarray((512,512,4),np.uint8,bytes(p.sf.get_data())).astype(float); al=a[...,3:]/255; rgb=np.where(al>0,a[...,:3]/np.maximum(al,1e-6),0)[...,::-1]
    sheet.paste(Image.fromarray(np.dstack([rgb.clip(0,255),a[...,3]]).astype('uint8'),'RGBA').resize((256,256),Image.LANCZOS),(768,768))
    json.dump(reg,open('/home/claude/art/mascots.json','w')); sheet.save('/home/claude/art/mascots.png')
    import re,struct; t=open('/home/claude/art/assets.py').read(); g={'np':np,'struct':struct,'Image':Image}; exec(t[t.index('def tga('):t.index('# give' ) if '# give' in t[:t.index('def bleed')] else t.index('def bleed')],g); exec(re.search(r'def bleed\(im\):.*?(?=\n\S)',t,re.S).group(0),g); g['tga'](g['bleed'](sheet),'/home/claude/art/out/Mascots.tga')
    v=Image.new('RGB',(1024,128*((len(M)+7)//8)),(46,32,24)); v.paste(sheet.crop(v.getbbox() and (0,0,1024,v.height)),(0,0),sheet.crop((0,0,1024,v.height))); v=v.resize((1536,v.height*3//2),Image.LANCZOS); d=ImageDraw.Draw(v); [d.text((reg[k][0]*1.5+4,reg[k][1]*1.5+178),k,fill=(255,230,150)) for k,_ in M]; v.save('/home/claude/art/mascots_view.png'); print(len(M),'mascots')
