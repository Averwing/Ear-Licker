# The tracker's compass: Dial.tga and Arrow.tga (256 x 256). The arrow is pale so the addon can tint it, and fits inside a circle so it can turn.
import cairocffi as cairo, math, numpy as np, re, struct
from PIL import Image
S=1024
def surf(): s=cairo.ImageSurface(cairo.FORMAT_ARGB32,S,S); c=cairo.Context(s); c.scale(S/256,S/256); c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_cap(cairo.LINE_CAP_ROUND); return s,c
def img(s):
    a=np.ndarray((S,S,4),np.uint8,bytes(s.get_data())).astype(float); al=a[...,3:]/255; rgb=np.where(al>0,a[...,:3]/np.maximum(al,1e-6),0)[...,::-1]
    return Image.fromarray(np.dstack([rgb.clip(0,255),a[...,3]]).astype('uint8'),'RGBA').convert('RGBa').resize((256,256),Image.LANCZOS).convert('RGBA')
def h(x): return tuple(int(x[i:i+2],16)/255 for i in (0,2,4))
def ring(c,r,stops,vertical=True):
    g=cairo.LinearGradient(0,128-r,0,128+r); [g.add_color_stop_rgb(p,*h(k)) for p,k in stops]; c.arc(128,128,r,0,7); c.set_source(g); c.fill()
s,c=surf()
c.arc(128,128,125,0,7); c.set_source_rgb(*h('1a0c06')); c.fill()
ring(c,121,((0,'ffe9a8'),(.4,'c9953c'),(.75,'7c5118'),(1,'e0b45c'))); ring(c,109,((0,'5a3a14'),(1,'c99a45'))); c.arc(128,128,104,0,7); c.set_source_rgb(*h('1a0c06')); c.fill()
g=cairo.RadialGradient(128,110,10,128,128,102); g.add_color_stop_rgb(0,*h('3c4f74')); g.add_color_stop_rgb(.6,*h('22304e')); g.add_color_stop_rgb(1,*h('0f1628')); c.arc(128,128,101,0,7); c.set_source(g); c.fill()
for i in range(32):
    a=i*math.pi/16; big=i%8==0; mid=i%4==0; r1=80 if big else 87 if mid else 91
    c.move_to(128+97*math.sin(a),128-97*math.cos(a)); c.line_to(128+r1*math.sin(a),128-r1*math.cos(a)); c.set_source_rgba(*h('f0cf86'),1 if big else .75 if mid else .4); c.set_line_width(5 if big else 3 if mid else 2); c.stroke()
c.arc(128,128,74,0,7); c.set_source_rgba(*h('f0cf86'),.28); c.set_line_width(1.6); c.stroke()
c.move_to(128,2); c.line_to(141,24); c.line_to(115,24); c.close_path(); c.set_source_rgb(*h('b3261d')); c.fill_preserve(); c.set_source_rgb(*h('1a0c06')); c.set_line_width(4); c.stroke()  # straight ahead
dial=img(s)
s,c=surf()
P=[(128,38),(163,180),(128,160),(93,180)]
c.move_to(*P[0]); [c.line_to(*p) for p in P[1:]]; c.close_path(); c.set_source_rgb(*h('140a05')); c.set_line_width(15); c.stroke_preserve(); c.fill()
for pts,a,b in (((P[0],P[2],P[3]),'ffffff','e2e2e2'),((P[0],P[1],P[2]),'c4c4c4','969696')):
    g=cairo.LinearGradient(0,38,0,180); g.add_color_stop_rgb(0,*h(a)); g.add_color_stop_rgb(1,*h(b)); c.move_to(*pts[0]); [c.line_to(*p) for p in pts[1:]]; c.close_path(); c.set_source(g); c.fill()
arrow=img(s)
t=open('/home/claude/art/assets.py').read(); G={'np':np,'struct':struct,'Image':Image}; exec(re.search(r'def tga\(.*?(?=\n\S)',t,re.S).group(0),G); exec(re.search(r'def bleed\(im\):.*?(?=\n\S)',t,re.S).group(0),G)
for n,i in (('Dial',dial),('Arrow',arrow)): i.save(f'/home/claude/art/{n}.png'); G['tga'](G['bleed'](i),f'/home/claude/art/out/{n}.tga')
