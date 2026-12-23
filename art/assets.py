import re,json,struct,asyncio,base64,glob
exec(open('gen2.py').read())
from lands import *
from PIL import Image
import io,numpy as np
from playwright.async_api import async_playwright
S=2
ff=''
for n,w in (('marcellus',400),('almendra',700)):
    g=glob.glob(f'f/fontsource-{n}*/package/files/{n}-latin-{w}-normal.woff2')[0]
    ff+=f"@font-face{{font-family:{n.capitalize()};font-weight:{w};src:url(data:font/woff2;base64,{base64.b64encode(open(g,'rb').read()).decode()})}}"
svg=lambda w,h,vb,b: f'<svg width="{w}" height="{h}" viewBox="{vb}" style="display:block">{b}</svg>'
def nb(w,h,st): return f'<div style="width:{w}px;height:{h}px;box-sizing:border-box;{st}"></div>'
def pad(w,h,p,st): return f'<div style="width:{w}px;height:{h}px;box-sizing:border-box;padding:{p}px"><div style="width:100%;height:100%;box-sizing:border-box;{st}"></div></div>'
q=lambda c,g: f'<rect x="3" y="3" width="18" height="18" rx="3" fill="#1D1209" stroke="{c}" stroke-width="2.5"/><g transform="translate(12 12) scale(1.15)">{g}</g>'
sk='<path d="M-3.7 -1a3.7 3.7 0 0 1 7.4 0c0 1.5-.7 2.2-1.5 2.9v2.3h-4.4v-2.3c-.8-.7-1.5-1.4-1.5-2.9z" fill="#EADFC6"/>'
fl='<path d="M0 -5c.8 3 4 4 4 7a4 4 0 0 1-8 0c0-2 1.5-3 2-4.5.8.8 1.5.8 2-2.5z" fill="#FF7A2A"/>'
fg='<path d="M-3 5v-10l7 2.5-7 3" fill="#E9483A" stroke="#F3D9B0" stroke-width="1"/>'
crown='<path d="M7 16v-6h2v2h2v-3h2v3h2v-2h2v6z" fill="#F7E8BE"/>'
wood='<filter id="wr" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.012 0.18" numOctaves="4" seed="3"/><feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 1.3 -0.45"/><feComposite in2="SourceGraphic" operator="in"/></filter>'
P={}
P['btn']=(100,48,pad(100,48,2,'border:2px solid #C79A45;border-radius:6px;background:linear-gradient(#A3241B,#5E0E0A);box-shadow:inset 0 1px 0 #E0705F,0 0 0 2px #1A0C06'))
P['lite']=(100,48,nb(100,48,'border:2px solid #7A5426;border-radius:6px;background:#E3CB95'))
P['lite_on']=(100,48,nb(100,48,'border:3px solid #7A1610;border-radius:6px;background:#F7E8BE'))
P['offer_on']=(100,48,nb(100,48,'border:3px solid #7A1FBF;border-radius:6px;background:#F7E8BE'))
P['input']=(60,44,nb(60,44,'border:2px solid #7A5426;border-radius:5px;background:#F7E8BE'))
P['box']=(80,60,nb(80,60,'border:2px solid #6E4E22;border-radius:6px;background:#1B120B'))
P['bar']=(40,14,nb(40,14,'border:2px solid #5A3A18;border-radius:6px;background:#B9995F'))
P['sheet']=(200,200,pad(200,200,3,'border:3px solid #A87C34;box-shadow:0 0 0 3px #1A0C06;background:radial-gradient(circle at 50% 45%,#EFDFB6,#D2B67E)'))
P['panel']=(220,160,svg(220,160,'0 0 220 160',f'<defs>{wood}<linearGradient id="g2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE9A8"/><stop offset=".35" stop-color="#C9953C"/><stop offset=".65" stop-color="#7C5118"/><stop offset="1" stop-color="#E0B45C"/></linearGradient></defs><rect x="1" y="1" width="218" height="158" rx="7" fill="#0F0804"/><rect x="4" y="4" width="212" height="152" rx="5" fill="#33261B"/><rect x="4" y="4" width="212" height="152" rx="5" fill="#000" filter="url(#wr)"/><rect x="4" y="4" width="212" height="152" rx="5" fill="none" stroke="url(#g2)" stroke-width="3"/><rect x="9" y="9" width="202" height="142" rx="3" fill="none" stroke="#7C5118" stroke-width="1"/>'))
for k in ('water','food','port','summon'): P['med_'+k]=(74,74,icon(k,74).replace('@@',f'<circle cx="26" cy="26" r="24" fill="url(#ic{k}74)" stroke="#8A5F2A" stroke-width="3"/>'))
P['med_ring']=(82,82,svg(82,82,'0 0 82 82','<circle cx="41" cy="41" r="36.500" fill="none" stroke="#fff" stroke-width="5"/>'))
for k in ('port','water','food'): P['sq_'+k]=(46,46,sq(k,46))
P['sq_star']=(46,46,STARBIG)
P['bag']=(32,32,icon('bag',32).replace('@@','<circle cx="26" cy="26" r="24" fill="url(#icbag32)" stroke="#8A5F2A" stroke-width="3"/>'))
P['coin_g']=(20,20,coin('g',20)); P['coin_s']=(20,20,coin('s',20))
P['star_on']=(16,16,STAR%('#F5B82E','#6E4706')); P['star_off']=(16,16,STAR%('#CDB98A','#8F7748'))
P['mk_city']=(26,26,svg(26,26,'0 0 24 24','<circle cx="12" cy="12" r="9.800" fill="#1B4F8A" stroke="#E2B65A" stroke-width="2.500"/>'+crown))
P['mk_dungeon']=(24,24,svg(24,24,'0 0 24 24',q('#4FA657',sk))); P['mk_raid']=(24,24,svg(24,24,'0 0 24 24',q('#E0A21C',fl))); P['mk_bg']=(24,24,svg(24,24,'0 0 24 24',q('#C9281C',fg)))
P['mk_fly']=(24,24,svg(24,24,'0 0 24 24','<path d="M12 4l8 8-8 8-8-8z" fill="#F6E7BF" stroke="#2B1707" stroke-width="2.600"/>'))
P['mk_sel']=(44,44,svg(44,44,'0 0 44 44','<circle cx="22" cy="22" r="18" fill="none" stroke="#fff" stroke-width="3.500" stroke-dasharray="6 5.300"/>'))
key_html=re.sub(r'position: absolute; left: \d+px; top: \d+px; ','',key(0,0,144)).replace('box-shadow: 2px 3px 6px #4A2C10; ','').replace('\\n','')
P['key']=(144,198,f'<div style="font-family:Marcellus">{key_html}</div>')
rb=lambda c: svg(78,60,'0 0 78 60',f'<path d="M0 1h76l-12 29 12 29H0z" fill="{c}" stroke="#1A0C06" stroke-width="2"/><path d="M0 5h69l-10.500 25L69 55H0" fill="none" stroke="#E2B65A" stroke-width="1.200" opacity=".7"/>')
P['rib_on']=(78,60,rb('#A3241B')); P['rib_off']=(78,60,rb('#2F4F7E'))
P['tab_on']=(120,46,nb(120,46,'border:3px solid #A87C34;border-top:0;border-radius:0 0 10px 10px;background:#5E1610')); P['tab_off']=(120,46,nb(120,46,'border:3px solid #A87C34;border-top:0;border-radius:0 0 10px 10px;background:#2A1C11'))
ck=lambda on: svg(30,30,'0 0 30 30','<rect x="3" y="3" width="24" height="24" rx="4" fill="#120B06" stroke="#C79A45" stroke-width="3"/>'+('<path d="M8 15l5 6L24 5" fill="none" stroke="#FFD23F" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>' if on else ''))
P['check_on']=(30,30,ck(1)); P['check_off']=(30,30,ck(0))
P['mini']=(64,64,svg(64,64,'0 0 64 64','<defs><linearGradient id="mg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE9A8"/><stop offset=".4" stop-color="#C9953C"/><stop offset=".75" stop-color="#7C5118"/><stop offset="1" stop-color="#E0B45C"/></linearGradient><radialGradient id="mb"><stop offset="0" stop-color="#5B3A8F"/><stop offset="1" stop-color="#160C26"/></radialGradient><radialGradient id="mp"><stop offset="0" stop-color="#E8FBFF"/><stop offset=".5" stop-color="#58B9F2"/><stop offset="1" stop-color="#2B2FA0"/></radialGradient></defs><circle cx="32" cy="32" r="31" fill="#140A04"/><circle cx="32" cy="32" r="28" fill="url(#mb)" stroke="url(#mg)" stroke-width="4.500"/><path d="M8.500 43V25q12-5 23.500 1 11.500-6 23.500-1v18q-12-5-23.500 2-11.500-7-23.500-2z" fill="#6B2E1B" stroke="#1A0C06" stroke-width="2" stroke-linejoin="round"/><path d="M12 39.500V24q11-4 20 2 9-6 20-2v15.500q-11-4-20 2.500-9-6.500-20-2.500z" fill="#EFDFB6" stroke="#5A3A18" stroke-width="1.200"/><path d="M32 26v16" stroke="#8A6530" stroke-width="1.500"/><path d="M16 30q6-2 12 1M16 34q6-2 12 1M48 30q-6-2-12 1M48 34q-6-2-12 1" stroke="#9A7442" stroke-width="1.300" fill="none"/><ellipse cx="32" cy="24" rx="9" ry="12" fill="url(#mp)" stroke="#D8F4FF" stroke-width="1.800"/><path d="M32 16c5 2.500 6 8.500 2.500 12s-7 1-6-2.500 4.500-3.500 5-.5" fill="none" stroke="#fff" stroke-width="1.800" stroke-linecap="round"/>'))
def tga(im,path):
    a=np.array(im.convert('RGBA'))[::-1]; h,w=a.shape[:2]
    open(path,'wb').write(struct.pack('<BBBHHBHHHHBB',0,0,2,0,0,0,0,0,w,h,32,8)+a[:,:,[2,1,0,3]].tobytes())
def bleed(im): # give clear pixels the colour of their neighbours so edges do not go dark
    a=np.array(im.convert('RGBA')).astype(np.float32); m=(a[...,3]>0); rgb=a[...,:3].copy(); 
    for _ in range(4):
        if m.all(): break
        s=np.zeros_like(rgb); c=np.zeros(m.shape,np.float32)
        for dy,dx in ((0,1),(0,-1),(1,0),(-1,0)):
            s+=np.roll(rgb*m[...,None],(dy,dx),(0,1)); c+=np.roll(m,(dy,dx),(0,1))
        n=(~m)&(c>0); rgb[n]=s[n]/c[n][:,None]; m=m|n
    a[...,:3]=rgb; return Image.fromarray(a.astype(np.uint8))
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch()
        async def shot(html,w,h,scale):
            pg=await b.new_page(viewport={'width':int(w+.999),'height':int(h+.999)},device_scale_factor=scale)
            await pg.set_content(f'<!doctype html><style>body{{margin:0;background:transparent}}{ff}</style>{html}'); await pg.wait_for_timeout(120)
            d=await pg.screenshot(omit_background=True); await pg.close(); return Image.open(io.BytesIO(d)).convert('RGBA')
        # atlas
        items=sorted(P.items(),key=lambda k:-k[1][1]); A=Image.new('RGBA',(1024,1024)); x=y=2; rowh=0; R={}
        for k,(w,h,html) in items:
            im=await shot(html,w,h,{'sheet':1,'panel':1.25,'key':1.75}.get(k,S)); W,H=im.size
            if x+W+2>1024: x=2;y+=rowh+4;rowh=0
            assert y+H<=1022,(k,y,H)
            A.paste(im,(x,y)); R[k]=(x,y,W,H,w,h); x+=W+4; rowh=max(rowh,H)
        tga(bleed(A),'out/Atlas.tga'); A.save('atlas.png'); print('atlas used rows',y+rowh)
        # pages
        for nm,file,cut,(X,Y,W0,H0) in (('Book','Spellbook','<svg x="84" y="116"',(38,26,1036,700)),('Frame','Main','<g><rect x="88" y="104"',(50,22,940,704))):
            m=open(f'project/{file}.dc.html').read(); i=m.index('<svg width="1'); s=m[i:m.index('</x-dc>')]; s=s[:s.index(cut)]
            if nm=='Book': s+='<path d="M598 220h416" stroke="#6B4520" stroke-width="2"/><path d="M806 212l8 8-8 8-8-8z" fill="#8E1B13" stroke="#3E2510" stroke-width="1.5"/>'
            s+='</svg>'; f=1024/W0
            im=await shot(f'<div style="width:{W0}px;height:{H0}px;overflow:hidden;position:relative"><div style="position:absolute;left:{-X}px;top:{-Y}px">{s}</div></div>',W0,H0,f*2)
            im=im.resize((1024,round(H0*f)),Image.LANCZOS); c=Image.new('RGBA',(1024,1024)); c.paste(im,(0,0)); tga(bleed(c),f'out/{nm}.tga'); c.save(nm+'.png'); R[nm]=(0,0,1024,round(H0*f),W0,H0)
        # maps: 787 x 522 is the whole continent; the picture holds x 120..696
        for nm,L,off,ex in (('Kalimdor',KAL,(1,1),waves([(215,250),(590,215),(560,480),(230,380),(650,380)])+compass(640,455)+name(600,146,'Kalimdor',31)),('Eastern',EK,(2,3),waves([(215,250),(240,120),(560,190),(585,320),(470,470)])+compass(236,345)+name(276,42,'Eastern',29)+name(276,71,'Kingdoms',29))):
            L2=dict(L); 
            for k in ('cities','dung','raids','bg','fly'): L2[k]=[]
            L2.pop('sel',None)
            im=await shot(f'<svg width="576" height="522" viewBox="120 0 576 522" style="display:block"><g transform="translate({off[0]} {off[1]})">{ex}{art(L2,"mm")}</g></svg>',576,522,2)
            im=im.resize((1024,1024),Image.LANCZOS); tga(bleed(im),f'out/{nm}.tga'); im.save(nm+'.png')
        await b.close(); json.dump(R,open('regions.json','w'))
asyncio.run(main())
