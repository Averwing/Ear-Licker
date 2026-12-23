exec(open('gen.py').read())
STAR='<svg width="16" height="16" viewBox="0 0 16 16" aria-hidden="true"><path d="M8 1l2.200 4.700 5 .6-3.700 3.500 1 5L8 12.300 3.500 14.800l1-5L.8 6.300l5-.6z" fill="%s" stroke="%s" stroke-width="1"></path></svg>'
def stars(n): return f'<span role="img" aria-label="{n} of 5 stars" style="display: inline-flex; gap: 1px">'+(STAR%('#F5B82E','#6E4706'))*n+(STAR%('#CDB98A','#8F7748'))*(5-n)+'</span>'
REC=[('Dec 22','Water','Mira Frostvale'),('Dec 21','Portal','Tobin Ashmark'),('Dec 21','Portal','Selka Dawnreed'),('Dec 21','Summon','Orrin Duskweld'),('Dec 20','Water','Pell Winterby')]
RAT=[('Mira Frostvale',5),('Tobin Ashmark',5),('Selka Dawnreed',4),('Orrin Duskweld',5),('Pell Winterby',3)]
CUS=[('Garrick Stonemug',5),('Lenna Reedwick',4)]
def head(t,c='#6E120C',s=21): return f'<div style="font: 700 {s}px Almendra, serif; color: {c}; border-bottom: 1px solid #8A6530; padding-bottom: 4px">{t}</div>'
def line(a,b): return f'<div style="display: flex; justify-content: space-between; align-items: center; gap: 8px; font-size: 15px; color: #2B1707"><span>{a}</span><span>{b}</span></div>'
def lst(t,rows): return f'<div style="display: flex; flex-direction: column; gap: 9px">{head(t)}{"".join(rows)}</div>'
rec=lst('Recent services',[line(f'{k}, {n}',f'<span style="color: #5A3A18">{d}</span>') for d,k,n in REC])
rat=lst("People I've rated",[line(n,stars(s)) for n,s in RAT])
cus=lst('Customers I rated',[line(n,stars(s)) for n,s in CUS])
com=lst('Comments I left',['<div style="font-size: 15px; line-height: 1.35; color: #2B1707">Pell Winterby: "Never showed up"</div>'])
def check(t,sub,on,col,sc): return f'<label style="display: flex; align-items: center; gap: 10px; min-height: 44px; font-size: 17px; color: {col}"><svg width="30" height="30" viewBox="0 0 30 30" aria-hidden="true" style="flex: 0 0 auto"><rect x="3" y="3" width="24" height="24" rx="4" fill="#120B06" stroke="#C79A45" stroke-width="3"></rect>'+('<path d="M8 15l5 6L24 5" fill="none" stroke="#FFD23F" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"></path>' if on else '')+f'</svg><span>{t}<span style="display: block; font-size: 14px; color: {sc}">{sub}</span></span></label>'
# --- forged frame page 2
W,H=1040,790
m=open('project/Main.dc.html').read(); inner=m[m.index('<svg width="1040"'):m.index('</x-dc>')]
fr=inner[:inner.index('<g><rect x="88" y="104"')]+'</svg>'
c=fr+box(288,34,464,40,'display: grid; place-items: center','<h1 style="margin: 0; font: 700 28px Almendra, serif; color: #FFE08A; text-shadow: 0 2px 3px #000000">Ear Licker Services</h1>')+f'<button aria-label="Close" style="position: absolute; left: 902px; top: 56px; width: 44px; height: 44px; {BTN%20}">&#215;</button>'
def stat(k,n,t): return f'<div style="display: flex; align-items: center; gap: 12px; padding: 0 12px; background: #1B120B; border: 2px solid #6E4E22; border-radius: 6px">{sq(k,46) if k else STARBIG}<div><div style="font-size: 26px; line-height: 1; color: #FFD76A">{n}</div><div style="font-size: 14px; color: #E5CC98">{t}</div></div></div>'
STARBIG='<svg width="46" height="46" viewBox="0 0 52 52" aria-hidden="true"><rect x="2" y="2" width="48" height="48" rx="5" fill="#5A2A08" stroke="#C79A45" stroke-width="3"></rect><path d="M26 9l5.300 11.200 12.200 1.500-9 8.400 2.400 12.100L26 36.200 15.100 42.200l2.400-12.100-9-8.400 12.200-1.500z" fill="#FFD23F" stroke="#6E4706" stroke-width="2"></path></svg>'
c+=box(88,112,864,76,'display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 12px',stat('port',3,'Rides taken')+stat('water',3,'Water')+stat('food',0,'Food')+stat('',5,'Rated me'))
par='background: radial-gradient(circle at 50% 40%, #EFDFB6, #D2B67E); border: 3px solid #A87C34; box-shadow: 0 0 0 3px #1A0C06; padding: 14px 16px'
c+=box(91,206,274,288,par,rec)+box(383,206,274,288,par,rat)+box(675,206,274,288,par+'; display: flex; flex-direction: column; gap: 20px',cus+com)
c+=box(88,512,864,174,'background: #1B120B; border: 2px solid #6E4E22; border-radius: 6px; padding: 12px 18px','<div style="font: 700 21px Almendra, serif; color: #FFD76A; padding-bottom: 6px">Settings</div><div style="display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 4px 24px"><div>'+check('Taking requests','Off means nobody can whisper you through the addon',1,'#FFF1C9','#D9C08F')+check('Helper tracker','Shows an arrow to the mage you asked',1,'#FFF1C9','#D9C08F')+f'</div><div style="display: flex; flex-direction: column; gap: 10px; align-items: flex-end"><button style="width: 250px; height: 44px; {BTN%17}">Call for portal help</button><button style="width: 250px; height: 44px; {BTN%17}">Clear my comments</button></div></div>')
c+=tab(150,'Map',0)+tab(274,'Ratings/Settings',1,160)
open('project/MainRatings.dc.html','w').write(page('Forged frame: Ratings and settings',W,H,c))
# --- spellbook page 2
W,H=1120,760
m=open('project/Spellbook.dc.html').read(); inner=m[m.index('<svg width="1120"'):m.index('</x-dc>')]
fr=inner[:inner.index('<svg x="84" y="116"')]+'</svg>'
c=fr+box(100,76,420,40,'text-align: center','<h1 style="margin: 0; font: 700 31px Almendra, serif; color: #6E120C">Ratings</h1>')+box(602,76,408,40,'text-align: center','<h2 style="margin: 0; font: 700 31px Almendra, serif; color: #6E120C">Settings</h2>')
def st2(k,n,t):
    i=MED(k,50) if k else STARBIG.replace('<rect x="2" y="2" width="48" height="48" rx="5" fill="#5A2A08" stroke="#C79A45" stroke-width="3"></rect>','<circle cx="26" cy="26" r="24" fill="#5A2A08" stroke="#8A5F2A" stroke-width="3"></circle>').replace('width="46" height="46"','width="50" height="50"')
    return f'<div style="display: flex; flex-direction: column; align-items: center; gap: 2px; color: #2B1707">{i}<div style="font-size: 24px; line-height: 1.1">{n}</div><div style="font-size: 14px; color: #4A2C10">{t}</div></div>'
c+=box(110,124,392,104,'display: grid; grid-template-columns: repeat(4, minmax(0, 1fr))',st2('port',3,'Rides')+st2('water',3,'Water')+st2('food',0,'Food')+st2('',5,'Rated me'))
c+=box(110,246,388,400,'display: flex; flex-direction: column; gap: 24px',rat+rec)
c+=box(602,126,408,520,'display: flex; flex-direction: column; gap: 20px','<div>'+check('Taking requests','Off means nobody can whisper you through the addon',1,'#2B1707','#4A2C10')+'<div style="height: 8px"></div>'+check('Helper tracker','Shows an arrow to the mage you asked',1,'#2B1707','#4A2C10')+f'</div><div style="display: flex; gap: 10px"><button style="flex: 1 1 0; height: 46px; {BTN%17}">Call for portal help</button><button style="flex: 1 1 0; height: 46px; {BTN%17}">Clear my comments</button></div><div style="height: 4px"></div>'+cus+com)
c+=f'<button aria-label="Close" style="position: absolute; left: 920px; top: 28px; width: 44px; height: 44px; {BTN%20}">&#215;</button>'+rib(150,'Map',0)+rib(210,'Ratings/<br>Settings',1,60)
open('project/SpellbookRatings.dc.html','w').write(page('Spellbook: Ratings and settings',W,H,c))
