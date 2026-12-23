LAND="M0 0"
def icon(kind,s=52):
    bg={'water':('#8FD8FF','#0E3B66'),'food':('#FFD48A','#6B3410'),'port':('#A5E6FF','#1B2C7A'),'summon':('#E0A6FF','#3A0F5C'),'bag':('#7C8FC4','#1B2148')}[kind]
    g={'water':'<path d="M26 9c9 12 13 18 13 24a13 13 0 0 1-26 0c0-6 4-12 13-24z" fill="#D9F3FF" stroke="#0B2A4A" stroke-width="2"></path><path d="M19 33a7 7 0 0 0 6 7" fill="none" stroke="#4FA8DC" stroke-width="3" stroke-linecap="round"></path>',
     'food':'<path d="M9 31c0-11 8-17 17-17s17 6 17 17c0 5-3 7-7 7H16c-4 0-7-2-7-7z" fill="#E9A54A" stroke="#4A220A" stroke-width="2"></path><path d="M18 20l4 8M26 18l4 9M34 21l3 7" stroke="#FFE3AE" stroke-width="3" stroke-linecap="round"></path>',
     'port':'<ellipse cx="26" cy="26" rx="13" ry="19" fill="#0C1550" stroke="#DDF6FF" stroke-width="3"></ellipse><path d="M26 12c8 4 9 14 4 20s-11 2-10-4 7-6 8-1" fill="none" stroke="#7FD4FF" stroke-width="3" stroke-linecap="round"></path>',
     'summon':'<circle cx="26" cy="26" r="18" fill="none" stroke="#F3D3FF" stroke-width="2.500" stroke-dasharray="8 4"></circle><path d="M26 11c2 7 10 9 10 18a10 10 0 0 1-20 0c0-5 3-7 4-10 2 2 3 3 3 5 3-3 4-8 3-13z" fill="#B45CFF" stroke="#F3D3FF" stroke-width="2" stroke-linejoin="round"></path><path d="M26 24c1 4 4 5 4 8a4 4 0 0 1-8 0c0-3 3-4 4-8z" fill="#C8FF7A"></path>',
     'bag':'<g transform="rotate(-24 26 26)"><rect x="14" y="7" width="24" height="39" rx="10" fill="#3F7A46" stroke="#16280F" stroke-width="2"></rect><rect x="17" y="9" width="18" height="11" rx="5" fill="#F4E8C8" stroke="#16280F" stroke-width="1.500"></rect><path d="M14 22c6 4 18 4 24 0v7c-6 4-18 4-24 0z" fill="#C8552B" stroke="#16280F" stroke-width="1.700"></path><path d="M15 35c6 3 16 3 22 0M17 41c5 2 13 2 18 0" fill="none" stroke="#8FC58A" stroke-width="2" stroke-linecap="round"></path></g><path d="M38 8h7l-7 8h7" fill="none" stroke="#FFF3CF" stroke-width="2.500" stroke-linecap="round" stroke-linejoin="round"></path>'}[kind]
    return f'<svg width="{s}" height="{s}" viewBox="0 0 52 52" aria-hidden="true" style="display: block; flex: 0 0 auto"><defs><radialGradient id="ic{kind}{s}" cx="40%" cy="35%" r="75%"><stop offset="0" stop-color="{bg[0]}"></stop><stop offset="1" stop-color="{bg[1]}"></stop></radialGradient></defs>'+'@@'+f'{g}</svg>'
def sq(kind,s=52,rim='#C79A45'):
    return icon(kind,s).replace('@@',f'<rect x="2" y="2" width="48" height="48" rx="5" fill="url(#ic{kind}{s})" stroke="{rim}" stroke-width="3"></rect><rect x="4.500" y="4.500" width="43" height="43" rx="3" fill="none" stroke="#1A0F06" stroke-width="1.500"></rect>')
def coin(c,s=18):
    a,b,d={'g':('#FFE58A','#D59B22','#6E4706'),'s':('#F4F7FA','#A3AFBA','#4B5662')}[c]
    return f'<svg width="{s}" height="{s}" viewBox="0 0 18 18" aria-hidden="true" style="flex: 0 0 auto"><circle cx="9" cy="9" r="7.500" fill="{b}" stroke="{d}" stroke-width="1.500"></circle><circle cx="7.500" cy="7.500" r="3.500" fill="{a}"></circle></svg>'
DEFS='''<defs>
<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE9A8"></stop><stop offset="0.35" stop-color="#C9953C"></stop><stop offset="0.65" stop-color="#7C5118"></stop><stop offset="1" stop-color="#E0B45C"></stop></linearGradient>
<radialGradient id="paper" cx="50%" cy="45%" r="75%"><stop offset="0" stop-color="#EBD9AE"></stop><stop offset="0.7" stop-color="#D3B881"></stop><stop offset="1" stop-color="#9A7442"></stop></radialGradient>
<filter id="grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.035 0.05" numOctaves="4" seed="7"></feTurbulence><feColorMatrix values="0 0 0 0 0.25  0 0 0 0 0.14  0 0 0 0 0.04  0 0 0 0.9 -0.32"></feColorMatrix><feComposite in2="SourceGraphic" operator="in"></feComposite></filter>
<filter id="rough" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.012 0.18" numOctaves="4" seed="3"></feTurbulence><feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 1.300 -0.45"></feColorMatrix><feComposite in2="SourceGraphic" operator="in"></feComposite></filter>
<filter id="hide" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.09" numOctaves="3" seed="12"></feTurbulence><feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 1.400 -0.5"></feColorMatrix><feComposite in2="SourceGraphic" operator="in"></feComposite></filter>
</defs>'''
import random
from lands import *
def land(seed,ox,oy,sx,sy):
    pts=[(90,10),(150,2),(214,26),(236,70),(222,104),(262,128),(280,176),(246,214),(256,262),(222,300),(228,346),(178,392),(120,378),(92,330),(46,306),(58,250),(18,214),(42,166),(28,112),(66,78)]
    r=random.Random(seed); out=[]
    n=len(pts)
    for i in range(n):
        a,b=pts[i],pts[(i+1)%n]
        for k in range(5):
            t=k/5; j=0 if k==0 else 5
            out.append((ox+(a[0]+(b[0]-a[0])*t+r.uniform(-j,j))*sx, oy+(a[1]+(b[1]-a[1])*t+r.uniform(-j,j))*sy))
    return 'M'+' '.join(f'{x:.0f} {y:.0f}' for x,y in out)+'z'
def mapart(ox,oy,sx,sy,cid,sel='#8E2BD0'):
    P=lambda x,y:(ox+x*sx,oy+y*sy)
    p=land(4,ox,oy,sx,sy)
    s=f'<defs><clipPath id="{cid}"><path d="{p}"></path></clipPath></defs>'
    for w,o in ((22,0.10),(13,0.16),(6,0.25)): s+=f'<path d="{p}" fill="none" stroke="#5A3A18" stroke-width="{w}" opacity="{o}"></path>'
    s+=f'<path d="{p}" fill="#C79A55" stroke="#3E2510" stroke-width="2.500" stroke-linejoin="round"></path><g clip-path="url(#{cid})">'
    for (x,y,rx,ry,c) in ((120,60,90,60,'#A9A25A'),(230,170,70,60,'#B9763A'),(70,220,80,60,'#8E9A56'),(180,300,80,70,'#A8703A'),(130,360,70,40,'#8B9650')):
        a=P(x,y); s+=f'<ellipse cx="{a[0]:.0f}" cy="{a[1]:.0f}" rx="{rx*sx:.0f}" ry="{ry*sy:.0f}" fill="{c}" opacity="0.55"></ellipse>'
    b=[[(30,120),(90,130),(150,108),(240,110)],[(40,200),(110,190),(170,204),(280,180)],[(50,270),(120,262),(190,276),(260,258)],[(150,0),(144,108),(160,204),(140,262),(156,392)]]
    for l in b: s+='<path d="M'+' '.join('%.0f %.0f'%P(*q) for q in l)+'" fill="none" stroke="#3E2510" stroke-width="1.500" stroke-dasharray="5 4" opacity="0.7"></path>'
    for x,y in ((196,60),(210,72),(182,70),(80,170),(94,180),(200,236),(214,246),(110,310)):
        a=P(x,y); s+=f'<path d="M{a[0]-9:.0f} {a[1]+7:.0f}l9 -16 9 16" fill="#8A5F30" stroke="#3E2510" stroke-width="1.500" stroke-linejoin="round"></path>'
    s+='</g>'
    for x,y in ((112,44),(178,30),(66,140),(196,150),(118,236),(232,200),(188,330)):
        a=P(x,y); s+=f'<path d="M{a[0]:.0f} {a[1]-7:.0f}l7 7-7 7-7-7z" fill="#F6E7BF" stroke="#2B1707" stroke-width="2"></path>'
    for x,y,c in ((150,150,'#3E8E45'),(90,96,'#3E8E45'),(206,280,'#3E8E45'),(140,340,'#C28A12')):
        a=P(x,y); s+=f'<g transform="translate({a[0]:.0f} {a[1]:.0f})"><rect x="-11" y="-11" width="22" height="22" rx="3" fill="#1D1209" stroke="{c}" stroke-width="3"></rect><path d="M-5 -1a5 5 0 0 1 10 0c0 2-1 3-2 4v3h-6v-3c-1-1-2-2-2-4z" fill="#EADFC6"></path></g>'
    for x,y in ((150,20),(222,124)):
        a=P(x,y); s+=f'<g transform="translate({a[0]:.0f} {a[1]:.0f})"><circle r="13" fill="#10275E" stroke="#E2B65A" stroke-width="3"></circle><circle r="6" fill="#8FDCFF"></circle></g>'
    a=P(62,290); s+=f'<g transform="translate({a[0]:.0f} {a[1]:.0f})"><circle r="24" fill="none" stroke="{sel}" stroke-width="3" stroke-dasharray="4 5"></circle><circle r="14" fill="{sel}" stroke="#FFF1C9" stroke-width="3"></circle><circle r="5" fill="#FFF1C9"></circle></g>'
    return s
def corner(x,y,fx,fy):
    return f'<g transform="translate({x} {y}) scale({fx} {fy})"><path d="M-8 -8H86l-12 14H34c-16 0-28 12-28 28v40L-8 86z" fill="url(#gold)" stroke="#2A1807" stroke-width="2"></path><path d="M4 4h58M4 4v58" stroke="#5B3A10" stroke-width="2" opacity="0.7"></path><circle cx="13" cy="13" r="5" fill="#8A5F22" stroke="#3A230B" stroke-width="1.500"></circle><circle cx="11.500" cy="11.500" r="2" fill="#FFE9A8"></circle></g>'
F="Marcellus, Georgia, serif"
def key(x,y,w):
    q=lambda c,g: f'<rect x="3" y="3" width="18" height="18" rx="3" fill="#1D1209" stroke="{c}" stroke-width="2.500"></rect><g transform="translate(12 12) scale(1.150)">{g}</g>'
    sk='<path d="M-3.700 -1a3.700 3.700 0 0 1 7.400 0c0 1.500-.700 2.200-1.500 2.900v2.300h-4.400v-2.300c-.800-.700-1.500-1.400-1.500-2.900z" fill="#EADFC6"></path>'
    fl='<path d="M0 -5c.8 3 4 4 4 7a4 4 0 0 1-8 0c0-2 1.500-3 2-4.500.8.800 1.500.8 2-2.500z" fill="#FF7A2A"></path>'
    fg='<path d="M-3 5v-10l7 2.500-7 3" fill="#E9483A" stroke="#F3D9B0" stroke-width="1"></path>'
    rows=[('City','<circle cx="12" cy="12" r="9.500" fill="#1B4F8A" stroke="#C08F35" stroke-width="2.500"></circle><path d="M7 16v-6h2v2h2v-3h2v3h2v-2h2v6z" fill="#F7E8BE"></path>'),('Dungeon',q('#4FA657',sk)),('Raid',q('#E0A21C',fl)),('Battleground',q('#C9281C',fg)),('Flight stop','<path d="M12 4l8 8-8 8-8-8z" fill="#F6E7BF" stroke="#2B1707" stroke-width="2.500"></path>')]
    li=''.join(f'<div style="display: flex; align-items: center; gap: 8px; font-size: 15px; color: #2B1707"><svg width="24" height="24" viewBox="0 0 24 24" aria-hidden="true" style="flex: 0 0 auto">{i}</svg>{n}</div>' for n,i in rows)
    return f'<div style="position: absolute; left: {x}px; top: {y}px; width: {w}px; box-sizing: border-box; padding: 8px 8px 10px; background: #EEDDB0; border: 2px solid #5A3A18; outline: 1px solid #A87C34; outline-offset: -6px; box-shadow: 2px 3px 6px #4A2C10; display: flex; flex-direction: column; gap: 6px"><div style="font: 700 19px Almendra, serif; color: #6E120C; text-align: center">Map key</div>{li}</div>\n'
BTN=f"border: 2px solid #C79A45; border-radius: 6px; background: linear-gradient(#A3241B, #5E0E0A); box-shadow: inset 0 1px 0 #E0705F, 0 0 0 2px #1A0C06; color: #FFE08A; font: 400 %dpx {F}; text-shadow: 0 1px 2px #000000"
def page(title,w,h,inner,extra=''):
    return f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Marcellus&family=Almendra:wght@700&display=swap">
<style>
body{{margin:0}}
a{{color:#FFE08A}}a:hover{{color:#FFF1C9}}
</style>
</helmet>
<div style="width: {w}px; height: {h}px; position: relative; overflow: hidden; background: radial-gradient(circle at 50% 40%, #52604A, #1C2622); font-family: {F}">
{inner}
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{w},"height":{h}}}}}'>
class Component extends DCLogic {{
renderVals() {{
return {{}};
}}
}}
</script>
</body>
</html>
'''
def box(x,y,w,h,style,c): return f'<div style="position: absolute; left: {x}px; top: {y}px; width: {w}px; height: {h}px; box-sizing: border-box; {style}">{c}</div>\n'

# ---------- look 1: forged frame
W,H=1040,790
svg=f'<svg width="{W}" height="{H}" viewBox="0 0 {W} {H}" aria-hidden="true" style="position: absolute; left: 0; top: 0">{DEFS}'
svg+='<rect x="54" y="50" width="932" height="672" rx="14" fill="#0A0705" opacity="0.6"></rect>'
svg+='<rect x="60" y="48" width="920" height="664" rx="10" fill="#33261B"></rect><rect x="60" y="48" width="920" height="664" rx="10" fill="#000" filter="url(#rough)"></rect>'
svg+='<rect x="60" y="48" width="920" height="664" rx="10" fill="none" stroke="#1A0F07" stroke-width="16"></rect><rect x="60" y="48" width="920" height="664" rx="10" fill="none" stroke="url(#gold)" stroke-width="5"></rect><rect x="71" y="59" width="898" height="642" rx="6" fill="none" stroke="url(#gold)" stroke-width="2"></rect>'
svg+=corner(60,48,1,1)+corner(980,48,-1,1)+corner(60,712,1,-1)+corner(980,712,-1,-1)
svg+='<path d="M318 26h404l30 28-30 30H318l-30-30z" fill="#4A120D" stroke="url(#gold)" stroke-width="5" stroke-linejoin="round"></path><path d="M326 34h388l21 20-21 22H326l-21-22z" fill="none" stroke="#C79A45" stroke-width="1.500"></path>'
svg+='<g><rect x="88" y="104" width="540" height="444" fill="url(#paper)"></rect><rect x="88" y="104" width="540" height="444" fill="#000" filter="url(#grain)"></rect><svg x="88" y="104" width="540" height="444" viewBox="88 4 635 522">'+waves([(150,235),(205,400),(560,110),(590,320),(660,270),(180,420),(520,470)])+compass(176,360)+name(618,205,'Kalimdor',36)+art(KAL,'m1',(363,296),'#0F5FA8')+'</svg><rect x="88" y="104" width="540" height="444" fill="none" stroke="#1A0F07" stroke-width="10"></rect><rect x="88" y="104" width="540" height="444" fill="none" stroke="url(#gold)" stroke-width="4"></rect></g>'
svg+='<rect x="646" y="104" width="308" height="444" rx="4" fill="#120C08" opacity="0.72"></rect><rect x="646" y="104" width="308" height="444" rx="4" fill="none" stroke="#6E4E22" stroke-width="2"></rect></svg>'
c=svg+box(288,34,464,40,'display: grid; place-items: center','<h1 style="margin: 0; font: 700 28px Almendra, serif; color: #FFE08A; text-shadow: 0 2px 3px #000000">Ear Licker Services</h1>')
c+=f'<button aria-label="Close" style="position: absolute; left: 902px; top: 56px; width: 44px; height: 44px; {BTN%20}">&#215;</button>\n'
def tile(k,n,cl,col,on):
    st='background: #123A5C; border: 2px solid #8ADCFF; box-shadow: 0 0 12px #2E8FD0' if on else 'background: #241910; border: 2px solid #5E431F'
    return f'<button style="height: 68px; padding: 0 8px; display: flex; align-items: center; gap: 9px; text-align: left; border-radius: 6px; {st}; color: #FFF1C9; font: 400 17px {F}">{sq(k,50)}<span>{n}<span style="display: block; font-size: 13px; color: {col}">{cl}</span></span></button>'
def offer(g,n,on):
    st='background: #4B3108; border: 2px solid #FFD15A' if on else 'background: #241910; border: 2px solid #5E431F'
    return f'<button style="height: 50px; border-radius: 6px; {st}; color: #FFF1C9; font: 400 18px {F}"><span style="display: flex; align-items: center; justify-content: center; gap: 5px">{g}{coin("g")}</span><span style="display: block; font-size: 13px; color: #E5CC98">{n}</span></button>'
INP=f'width: 54px; height: 44px; box-sizing: border-box; padding: 0 8px; background: #0B0704; border: 2px solid #7A5A2A; border-radius: 5px; color: #FFFFFF; font: 400 17px {F}'
r='<div style="display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 8px">'+tile('water','Water','Mage','#8ADCFF',0)+tile('food','Food','Mage','#8ADCFF',0)+tile('port','Portal','Mage','#BFEBFF',1)+tile('summon','Summon','Warlock','#E3B5FF',0)+'</div>'
r+='<div><div style="font-size: 14px; color: #E5CC98">Destination</div><div style="font-size: 23px; line-height: 1.2; color: #FFD76A">Thunder Bluff</div></div>'
r+='<div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 6px">'+offer(1,'Normal',1)+offer(3,'High',0)+offer(5,'Urgent',0)+'</div>'
r+=f'<div style="display: flex; align-items: center; gap: 7px; font-size: 15px; color: #E5CC98"><span style="flex-grow: 1">Your own offer</span><input aria-label="Gold" value="1" style="{INP}">{coin("g",20)}<input aria-label="Silver" value="0" style="{INP}">{coin("s",20)}</div>'
r+='<div style="font-size: 14px; line-height: 1.3; color: #E5CC98">No rush. You are happy to wait a few minutes for whoever is free.</div>'
r+=f'<div style="display: flex; gap: 8px"><button style="flex-grow: 1; height: 46px; {BTN%19}">Whisper a mage</button><button style="width: 72px; height: 46px; {BTN%17}">Stop</button></div>'
c+=box(646,104,308,444,'padding: 12px; display: flex; flex-direction: column; justify-content: space-between',r)
c+=f'<button style="position: absolute; left: 100px; top: 116px; height: 44px; padding: 0 14px; {BTN%16}; border-color: #FFE9A8; color: #FFFFFF">Kalimdor</button><button style="position: absolute; left: 100px; top: 166px; height: 44px; padding: 0 14px; {BTN%16}">Eastern Kingdoms</button><button style="position: absolute; left: 100px; top: 492px; height: 44px; padding: 0 14px 0 7px; display: flex; align-items: center; gap: 8px; {BTN%16}">{sq("bag",30)}Sleeping Bag</button>\n'
c+=f'<button aria-label="Zoom in" style="position: absolute; left: 572px; top: 116px; width: 44px; height: 44px; {BTN%22}">+</button><button aria-label="Zoom out" style="position: absolute; left: 572px; top: 166px; width: 44px; height: 44px; {BTN%22}">&#8722;</button>\n'
def cast(k,name,t,pct,a,b):
    return f'<div style="display: flex; align-items: center; gap: 10px">{sq(k,52)}<div style="flex-grow: 1"><div style="display: flex; justify-content: space-between; font-size: 16px; color: #FFF1C9; padding-bottom: 5px"><span>{name}</span><span>{t}</span></div><div style="height: 20px; box-sizing: border-box; border: 2px solid #C79A45; border-radius: 4px; background: #0B0704; box-shadow: 0 0 0 2px #1A0C06"><div style="width: {pct}%; height: 16px; background: linear-gradient({a}, {b}); border-right: 3px solid #FFFFFF; box-sizing: border-box"></div></div></div></div>'
c+=box(88,568,866,28,'font-size: 16px; color: #FFD76A; text-align: center','Waiting for a reply')
c+=box(92,602,858,70,'display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 32px',cast('port','Portal from a mage','1:35',79,'#8FE0FF','#1D6FB4')+cast('summon','Summon from a warlock','0:48',40,'#D89BFF','#6A1FA8'))
def tab(x,n,on,w=116): return f'<button style="position: absolute; left: {x}px; top: 716px; width: {w}px; height: 46px; border: 3px solid #A87C34; border-top: 0; border-radius: 0 0 10px 10px; background: {"#5E1610" if on else "#2A1C11"}; color: {"#FFE08A" if on else "#D9C08F"}; font: 400 17px {F}">{n}</button>'
c+=tab(150,'Map',1)+tab(274,'Ratings/Settings',0,160)
c+=box(820,682,96,18,'font-size: 13px; color: #D9C08F; text-align: right','v1.1.9')
c+=key(478,318,142)
open('project/Main.dc.html','w').write(page('Look 1: Forged frame',W,H,c))

# ---------- look 2: spellbook
W,H=1120,760
svg=f'<svg width="{W}" height="{H}" viewBox="0 0 {W} {H}" aria-hidden="true" style="position: absolute; left: 0; top: 0">{DEFS}<defs><linearGradient id="fold" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="#2B1707" stop-opacity="0"></stop><stop offset="0.5" stop-color="#2B1707" stop-opacity="0.75"></stop><stop offset="1" stop-color="#2B1707" stop-opacity="0"></stop></linearGradient></defs>'
svg+='<rect x="40" y="44" width="1030" height="682" rx="22" fill="#000" opacity="0.5"></rect><rect x="46" y="38" width="1018" height="676" rx="18" fill="#5B2B1B"></rect><rect x="46" y="38" width="1018" height="676" rx="18" fill="#000" filter="url(#hide)"></rect><rect x="46" y="38" width="1018" height="676" rx="18" fill="none" stroke="#1F0D06" stroke-width="5"></rect><rect x="56" y="48" width="998" height="656" rx="12" fill="none" stroke="#C79A45" stroke-width="2" stroke-dasharray="9 6"></rect>'
for i in (3,2,1,0):
    svg+=f'<path d="M{76-i*3} {70+i*2}Q320 {54+i*2} 555 {78+i*2}Q790 {54+i*2} {1034+i*3} {70+i*2}V{676+i*3}Q790 {660+i*3} 555 {686+i*3}Q320 {660+i*3} {76-i*3} {676+i*3}z" fill="{"url(#paper)" if i==0 else "#B99862"}" stroke="#5A3A18" stroke-width="1"></path>'
svg+='<path d="M76 70Q320 54 555 78Q790 54 1034 70V676Q790 660 555 686Q320 660 76 676z" fill="#000" filter="url(#grain)"></path><rect x="505" y="64" width="100" height="620" fill="url(#fold)"></rect>'
svg+=corner(46,38,1,1)+corner(1064,38,-1,1)+corner(46,714,1,-1)+corner(1064,714,-1,-1)
svg+='<svg x="84" y="116" width="424" height="482" viewBox="190 -2 440 500">'+waves([(215,250),(240,120),(530,190),(545,330),(470,470)])+compass(236,345)+name(256,40,'Eastern',30)+name(256,70,'Kingdoms',30)+art(EK,'m2')+'</svg><path d="M598 224h416" stroke="#6B4520" stroke-width="2"></path><path d="M806 216l8 8-8 8-8-8z" fill="#8E1B13" stroke="#3E2510" stroke-width="1.500"></path></svg>'
c=svg
INK='#2B1707'
def med(k,n,on):
    ring='#7A1FBF' if on else '#8A5F2A'
    m=icon(k,74).replace('@@',f'<circle cx="26" cy="26" r="24" fill="url(#ic{k}74)" stroke="{ring}" stroke-width="{4 if on else 3}"></circle>')
    return f'<button style="height: 104px; padding: 0; border: 0; background: none; display: flex; flex-direction: column; align-items: center; gap: 4px; color: {"#5E1296" if on else INK}; font: 400 17px {F}">{m}<span style="{"text-decoration: underline; text-underline-offset: 4px" if on else ""}">{n}</span></button>'
c+=box(596,92,420,40,'text-align: center','<h1 style="margin: 0; font: 700 31px Almendra, serif; color: #7A1610">Ear Licker Services</h1>') if False else ''
c+=box(120,76,400,40,'text-align: center','<h1 style="margin: 0; font: 700 31px Almendra, serif; color: #6E120C">Ear Licker Services</h1>')
r='<div style="display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 6px">'+med('water','Water',0)+med('food','Food',0)+med('port','Portal',0)+med('summon','Summon',1)+'</div>'
r+=f'<div style="padding-top: 16px"><div style="font-size: 16px; color: #4A2C10">Summon me to</div><div style="font: 700 31px Almendra, serif; line-height: 1.15; color: {INK}">Deadmines entrance</div></div>'
def of2(g,n,on): 
    st='background: #F7E8BE; border: 3px solid #7A1FBF' if on else 'background: #E3CB95; border: 2px solid #7A5426'
    return f'<button style="height: 56px; border-radius: 6px; {st}; color: {INK}; font: 400 20px {F}"><span style="display: flex; align-items: center; justify-content: center; gap: 5px">{g}{coin("g",20)}</span><span style="display: block; font-size: 14px; color: #4A2C10">{n}</span></button>'
r+='<div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 8px">'+of2(2,'Normal',1)+of2(4,'High',0)+of2(6,'Urgent',0)+'</div>'
IN2=f'width: 58px; height: 44px; box-sizing: border-box; padding: 0 8px; background: #F7E8BE; border: 2px solid #7A5426; border-radius: 5px; color: {INK}; font: 400 18px {F}'
r+=f'<div style="display: flex; align-items: center; gap: 8px; font-size: 16px; color: #4A2C10"><span style="flex-grow: 1">Or write your own offer</span><input aria-label="Gold" value="2" style="{IN2}">{coin("g",20)}<input aria-label="Silver" value="0" style="{IN2}">{coin("s",20)}</div>'
r+='<div style="font-size: 15px; line-height: 1.35; color: #7A1610">Summons start at 2g because the warlock has to find extra people to help.</div>'
r+=f'<div style="display: flex; gap: 10px"><button style="flex-grow: 1; height: 50px; {BTN%20}">Whisper a warlock</button><button style="width: 86px; height: 50px; {BTN%18}">Stop</button></div>'
def ink(n,t,p,col): return f'<div><div style="display: flex; justify-content: space-between; font-size: 16px; color: {INK}; padding-bottom: 4px"><span>{n}</span><span>{t}</span></div><div style="height: 12px; box-sizing: border-box; border: 2px solid #5A3A18; border-radius: 6px; background: #B9995F; overflow: hidden"><div style="width: {p}%; height: 8px; background: {col}"></div></div></div>'
r+='<div style="display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 18px">'+ink('Water','1:35',79,'#1D5F9E')+ink('Warlock summon','0:48',40,'#7A1FBF')+'</div>'
c+=box(602,104,408,548,'display: flex; flex-direction: column; justify-content: space-between',r)
MED=lambda k,z: icon(k,z).replace('@@',f'<circle cx="26" cy="26" r="24" fill="url(#ic{k}{z})" stroke="#8A5F2A" stroke-width="3"></circle>')
B2=f"border: 2px solid #7A5426; border-radius: 6px; background: #E3CB95; color: {INK}; font: 400 16px {F}"
c+=f'<button style="position: absolute; left: 96px; top: 606px; height: 44px; padding: 0 10px; {B2}">Kalimdor</button><button style="position: absolute; left: 186px; top: 606px; height: 44px; padding: 0 10px; {B2}; background: #F7E8BE; border: 3px solid #7A1610">Eastern Kingdoms</button><button style="position: absolute; left: 340px; top: 606px; height: 44px; padding: 0 10px 0 6px; display: flex; align-items: center; gap: 8px; {B2}">{MED("bag",30)}Sleeping Bag</button><button aria-label="Zoom in" style="position: absolute; left: 468px; top: 122px; width: 44px; height: 44px; {B2}; font-size: 22px">+</button><button aria-label="Zoom out" style="position: absolute; left: 468px; top: 172px; width: 44px; height: 44px; {B2}; font-size: 22px">&#8722;</button>\n'
def rib(y,n,on,h=50): return f'<button style="position: absolute; left: 1036px; top: {y}px; width: 78px; height: {h}px; border: 0; background: {"#A3241B" if on else "#2F4F7E"}; clip-path: polygon(0 0, 100% 0, 84% 50%, 100% 100%, 0 100%); color: #FFF1C9; font: 400 16px {F}; padding: 0 12px 0 0; line-height: 1.15">{n}</button>'
c+=rib(150,'Map',1)+rib(210,'Ratings/<br>Settings',0,60)
c+=f'<button aria-label="Close" style="position: absolute; left: 920px; top: 28px; width: 44px; height: 44px; {BTN%20}">&#215;</button>'
c+=box(118,656,120,18,'font-size: 13px; color: #4A2C10','v1.1.9')
c+=key(370,318,144)
open('project/Spellbook.dc.html','w').write(page('Look 2: Spellbook',W,H,c))
