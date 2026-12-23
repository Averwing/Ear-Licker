# Halo.tga (256 x 128): a glowing golden ring, seen from slightly above
import cairocffi as cairo, numpy as np, re, struct
from PIL import Image, ImageFilter
S=4; W,H=256*S,128*S
def ring(width,col,a):
    s=cairo.ImageSurface(cairo.FORMAT_ARGB32,W,H); c=cairo.Context(s); c.scale(S,S); c.save(); c.translate(128,64); c.scale(1,.36); c.new_sub_path(); c.arc(0,0,84,0,7); c.restore(); c.set_source_rgba(*col,a); c.set_line_width(width); c.stroke()
    x=np.ndarray((H,W,4),np.uint8,bytes(s.get_data())).astype(float); al=x[...,3:]/255; rgb=np.where(al>0,x[...,:3]/np.maximum(al,1e-6),0)[...,::-1]; rgb=np.where(al>0,rgb,np.array(col)*255); return Image.fromarray(np.dstack([rgb.clip(0,255),x[...,3]]).astype('uint8'),'RGBA')
glow=ring(26,(1,.78,.25),.75).filter(ImageFilter.GaussianBlur(9*S)); im=Image.new('RGBA',(W,H),(255,200,64,0)); im=Image.alpha_composite(im,glow)
for w,col,a in ((17,(.42,.24,.03),1),(12,(1,.74,.2),1),(6,(1,.95,.68),1)): im=Image.alpha_composite(im,ring(w,col,a))
im=im.convert('RGBa').resize((256,128),Image.LANCZOS).convert('RGBA'); im.save('/home/claude/art/Halo.png')
t=open('/home/claude/art/assets.py').read(); G={'np':np,'struct':struct,'Image':Image}; exec(re.search(r'def tga\(.*?(?=\n\S)',t,re.S).group(0),G); exec(re.search(r'def bleed\(im\):.*?(?=\n\S)',t,re.S).group(0),G); G['tga'](G['bleed'](im),'/home/claude/art/out/Halo.tga')
