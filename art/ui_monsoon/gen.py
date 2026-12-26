import re,sys,json,os
S='/private/tmp/claude-501/s/475392478730/scratchpad/'; U=json.load(open(S+'v2/urls.json')) if os.path.exists(S+'v2/urls.json') else {}
u=lambda k:U.get(k,'file://'+S+'up2/'+k)
N='#070B1A'; IV='#FFF6E9'; CY='#3BE3E8'; PK='#FF2F7D'; SF='#FFB338'; DM='#B7C6DC'
F="'Saira Condensed',sans-serif"; T="'Anton',sans-serif"
FONT='<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Anton&family=Saira+Condensed:wght@500;600;700;800&display=swap">'
def ic(d,s,c,w=2): return f'<svg aria-hidden="true" width="{s}" height="{s}" viewBox="0 0 24 24" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" style="flex: none">{d}</svg>'
g={}; exec(re.search(r"^I=dict\(.*?\)$",open(S+'dz/gen.py').read(),re.M).group(0),g); I=g['I']
def logo(w,id):   # chiselled letters, side depth, three claw cuts, crown on the R
    ext=''.join(f'<use href="#{id}t" x="{i*.9:.1f}" y="{i*1.5:.1f}" fill="{"#5E0B33" if i<9 else "#2A0418"}"/>' for i in range(11,0,-1))
    return f'''<svg role="img" aria-label="Sheru: Khoon Ka Taaj" width="{w}" height="{w*.56:.0f}" viewBox="0 0 640 358" style="display: block; overflow: visible">
<defs>
<linearGradient id="{id}g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset=".46" stop-color="#FFEBD0"/><stop offset=".5" stop-color="#FFB46A"/><stop offset="1" stop-color="#FF4F7A"/></linearGradient>
<linearGradient id="{id}b" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#FF2F7D"/><stop offset="1" stop-color="#C4104F"/></linearGradient>
<text id="{id}t" x="14" y="238" font-family="Anton, sans-serif" font-size="236" textLength="596" lengthAdjust="spacingAndGlyphs">SHERU</text>
<mask id="{id}m"><rect x="-20" y="-40" width="700" height="420" fill="#fff"/><g fill="#000"><path d="M548 20 L554 18 L478 252 L473 250z"/><path d="M572 16 L580 14 L498 262 L492 259z"/><path d="M600 22 L606 20 L528 254 L523 252z"/></g></mask>
</defs>
<g transform="skewX(-8) translate(30 0)"><g mask="url(#{id}m)">{ext}<use href="#{id}t" fill="url(#{id}g)" stroke="#FFF9F0" stroke-width="1.5"/></g>
<path d="M20 268 L618 258 L604 330 L4 334z" fill="url(#{id}b)"/><path d="M20 268 L618 258 L617 263 L19 273z" fill="#FF9DC0"/>
<text x="36" y="321" font-family="Anton, sans-serif" font-size="54" textLength="548" lengthAdjust="spacingAndGlyphs" fill="#FFF6E9">KHOON KA TAAJ</text></g>
<path d="M36 34 L44 -8 L64 14 L82 -20 L100 14 L120 -8 L128 34z" transform="rotate(-9 82 20) translate(4 2)" fill="{SF}" stroke="#7A3A00" stroke-width="3"/>
</svg>'''
RAIN=f'<div style="position: absolute; inset: 0; pointer-events: none; opacity: .2; background: repeating-linear-gradient(101deg, transparent 0 37px, rgba(190,235,255,.55) 37px 38px, transparent 38px 91px, rgba(190,235,255,.35) 91px 92px, transparent 92px 133px); -webkit-mask-image: linear-gradient(180deg, #000, transparent 85%); mask-image: linear-gradient(180deg, #000, transparent 85%)"></div>'
def page(title,body,bgk='bg.jpg'):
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
{FONT}
<style>
body{{margin:0}}
a{{color:{IV}}}a:hover{{color:{CY}}}
button{{font:inherit;cursor:pointer}}
</style>
</helmet>
<div style="position: relative; width: 1280px; height: 720px; overflow: hidden; background: {N}; color: {IV}; font-family: {F}">
<img src="{u(bgk)}" alt="" style="position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover">
{body}
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1280,"height":720}}}}'>
class Component extends DCLogic {{
renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
'''
GL='background: rgba(9,15,34,.78); box-shadow: inset 0 1px 0 rgba(255,255,255,.22), inset 0 0 0 1px rgba(120,190,230,.28)'
CUT=lambda c=18:f'clip-path: polygon({c}px 0, 100% 0, 100% calc(100% - {c}px), calc(100% - {c}px) 100%, 0 100%, 0 {c}px)'
def plate(img,pos,t,s,h,col,k,fs):
    return f'''<div style="filter: drop-shadow(0 10px 16px rgba(0,0,0,.55)) drop-shadow(0 0 14px {col}66)"><button style="position: relative; display: block; width: 100%; height: {h}px; border: 0; padding: 0; background: {col}; {CUT(20)}; text-align: left; color: {IV}">
<span style="position: absolute; inset: 3px; {CUT(19)}; overflow: hidden; background: {N}"><img src="{u(img)}" alt="" style="position: absolute; right: 0; top: 0; width: 74%; height: 100%; object-fit: cover; object-position: {pos}"><span style="position: absolute; inset: 0; background: linear-gradient(90deg, {col} 0%, {col} 34%, {col}CC 48%, {col}00 78%)"></span><span style="position: absolute; left: 0; right: 0; top: 0; height: 46%; background: linear-gradient(180deg, rgba(255,255,255,.26), rgba(255,255,255,.03))"></span></span>
<span style="position: absolute; left: 30px; top: 0; bottom: 0; display: flex; flex-direction: column; justify-content: center"><span style="font-family: {T}; font-size: {fs}px; line-height: 1.12; letter-spacing: .5px; text-shadow: 0 3px 0 rgba(0,0,0,.32)">{t}</span><span style="font-size: 20px; font-weight: 700; line-height: 1.2; text-shadow: 0 1px 3px rgba(0,0,0,.6)">{s}</span></span></button></div>'''
def chip(x): return f'<div style="height: 48px; padding: 0 20px; display: flex; align-items: center; gap: 10px; {GL}; {CUT(12)}; font-size: 27px; font-weight: 800">{x}</div>'
ST=[('car','GARAGE','4/45'),('heart','ZARA','–'),('flag','HIDEOUTS','0/5'),('map','MISSIONS','0')]
def lobby():
    st=''.join(f'<div style="flex: 1; display: flex; align-items: center; gap: 9px; padding-left: 14px; {GL}; {CUT(10)}">{ic(I[k],26,CY)}<div style="line-height: 1.05"><div style="font-size: 15px; font-weight: 600; color: {DM}">{n}</div><div style="font-size: 24px; font-weight: 800">{v}</div></div></div>' for k,n,v in ST)
    sm=lambda t,k:f'<button style="flex: 1; height: 50px; border: 0; {GL}; {CUT(12)}; color: {IV}; font-size: 22px; font-weight: 700; display: flex; align-items: center; justify-content: center; gap: 10px">{ic(I[k],20,CY)}{t}</button>'
    return page('Lobby, Monsoon night',f'''<div style="position: absolute; inset: 0; background: linear-gradient(90deg, rgba(7,11,26,.25) 0%, rgba(7,11,26,0) 22%, rgba(7,11,26,0) 44%, rgba(7,11,26,.82) 64%, rgba(7,11,26,.9) 100%), linear-gradient(0deg, rgba(7,11,26,.75) 0%, rgba(7,11,26,0) 24%)"></div>{RAIN}
<div style="position: absolute; left: 64px; top: 26px; display: flex; gap: 10px">{chip(f'<span style="width: 28px; height: 28px; border-radius: 50%; background: {SF}; color: #3A1A00; font-size: 20px; line-height: 28px; text-align: center">₹</span>3 LAKH')}{chip('LVL 1')}</div>
<div style="position: absolute; left: 700px; top: 34px; width: 516px">{logo(446,'a')}
<div style="font-size: 21px; font-weight: 600; margin: 2px 0 16px">Raised under one roof... but only one can wear the crown.</div>
<div style="display: flex; flex-direction: column; gap: 14px">{plate('street.jpg','50% 40%','OPEN WORLD','The Singh family life, never ends',112,'#E3216B','play',46)}{plate('eye.jpg','50% 30%','FIGHT MODE','Start the story',88,'#0E7C8C','fist',36)}
<div style="display: flex; gap: 12px">{sm('WATCH STORY','play')}{sm('NEW GAME','flag')}</div></div></div>
<div style="position: absolute; left: 700px; width: 516px; bottom: 26px; height: 58px; display: flex; gap: 8px">{st}</div>
<div style="position: absolute; left: 64px; bottom: 26px; display: flex; gap: 22px; font-size: 18px; font-weight: 600"><span>v0.37.0</span><a href="#privacy">PRIVACY POLICY</a></div>''')
def loading():
    return page('Loading, Monsoon night',f'''<div style="position: absolute; inset: 0; background: linear-gradient(0deg, rgba(7,11,26,.96) 0%, rgba(7,11,26,.7) 18%, rgba(7,11,26,0) 42%), linear-gradient(270deg, rgba(7,11,26,.62) 0%, rgba(7,11,26,0) 52%)"></div>{RAIN}
<div style="position: absolute; right: 80px; top: 150px">{logo(560,'b')}</div>
<div style="position: absolute; left: 72px; right: 72px; bottom: 36px"><div style="display: flex; align-items: flex-end; justify-content: space-between; margin-bottom: 8px"><div style="font-size: 25px; font-weight: 600">Tip: hold BLOCK when the enemy attacks, then hit back with a combo.</div><div style="font-family: {T}; font-size: 46px; line-height: 1">64%</div></div>
<div style="height: 16px; transform: skewX(-24deg); background: rgba(255,255,255,.16); box-shadow: inset 0 0 0 1px rgba(255,255,255,.25)"><div style="width: 64%; height: 16px; background: linear-gradient(90deg, #0E9FB0, {PK} 70%, {SF}); box-shadow: 0 0 18px {PK}"></div></div></div>''')
def kit():
    A=[('cam','SHERGRAM','0 fans','#FF2F7D','#A80F55'),('auto','AUTO','Set a waypoint','#FFB338','#D9620F'),('bank','BANK','₹3 lakh','#24C6A2','#0A6E6A'),('bag','BAG','Your items','#8E6BFF','#4A2BB8'),('car','GARAGE','4/45','#35B8FF','#1457C7'),('map','MISSIONS','0','#FF6A4D','#B5202E')]
    ap=''.join(f'<button style="border: 0; background: transparent; padding: 0; color: {IV}; display: flex; flex-direction: column; align-items: center"><span style="width: 86px; height: 86px; border-radius: 24px; display: flex; align-items: center; justify-content: center; background: linear-gradient(160deg, {a}, {b}); box-shadow: inset 0 2px 0 rgba(255,255,255,.5), inset 0 -4px 8px rgba(0,0,0,.25), 0 8px 16px rgba(0,0,0,.45)">{ic(I[k],46,"#FFFFFF",2.1)}</span><span style="font-size: 20px; font-weight: 800; margin-top: 7px; line-height: 1.15">{n}</span><span style="font-size: 16px; font-weight: 600; color: {DM}; line-height: 1.2">{s}</span></button>' for k,n,s,a,b in A)
    Wp=[('w1','KABAAD TOP',7,'45m','₹2 CR','#E08A2C','BUY'),('w2','BRAHMASTRA',10,'60m','₹10 LAKH','#FF2F7D','+3 AMMO'),('w3','PAISA TOP',2,'30m','₹20 CR','#22C98B','BUY'),('w4','DAHAAD CANNON',1,'45m','₹50 CR','#2FB6FF','BUY')]
    cd=''.join(f'''<div style="position: relative; height: 270px; {CUT(18)}; background: radial-gradient(90% 70% at 50% 36%, {c}B8 0%, {c}38 48%, rgba(9,15,34,.92) 82%), #0A1024"><div style="position: absolute; left: 0; right: 0; bottom: 0; height: 5px; background: {c}"></div><img src="{u(k+'.png')}" alt="{n}" style="position: absolute; left: 50%; top: 10px; height: 148px; max-width: 94%; object-fit: contain; transform: translateX(-50%) rotate(-5deg); filter: drop-shadow(0 12px 10px rgba(0,0,0,.6))">
<div style="position: absolute; left: 20px; right: 20px; bottom: 74px; display: flex; align-items: baseline; justify-content: space-between"><span style="font-family: {T}; font-size: 28px; line-height: 1.1">{n}</span><span style="font-size: 19px; font-weight: 700; color: {IV}">DMG {d} &nbsp; {r}</span></div>
<button style="position: absolute; left: 20px; right: 20px; bottom: 18px; height: 48px; border: 0; {CUT(10)}; background: linear-gradient(180deg, #FFD27A, {SF} 45%, #F08A1E); color: #2B1200; font-size: 25px; font-weight: 800; box-shadow: inset 0 2px 0 rgba(255,255,255,.6)">{b} &nbsp;{p}</button></div>''' for k,n,d,r,p,c,b in Wp)
    tb=lambda t,on:f'<button style="height: 46px; padding: 0 24px; border: 0; {CUT(11)}; font-size: 22px; font-weight: 800; '+(f'background: {PK}; color: #26000F' if on else f'{GL}; color: {IV}')+f'">{t}</button>'
    return page('Phone and weapon shop, Monsoon night',f'''<div style="position: absolute; inset: 0; background: rgba(7,11,26,.62)"></div>
<div style="position: absolute; left: 64px; top: 34px; width: 338px; height: 652px; box-sizing: border-box; border-radius: 48px; padding: 9px; background: linear-gradient(150deg, #E9EEF6, #7D8AA0 30%, #2C3548 60%, #B9C4D6); box-shadow: 0 24px 50px rgba(0,0,0,.6)"><div style="position: relative; width: 100%; height: 100%; border-radius: 40px; overflow: hidden; background: {N}"><img src="{u('bg.jpg')}" alt="" style="position: absolute; left: -90px; top: 0; height: 100%; width: auto; max-width: none"><div style="position: absolute; inset: 0; background: linear-gradient(180deg, rgba(7,11,26,.35), rgba(7,11,26,.82) 36%)"></div>
<div style="position: absolute; left: 24px; right: 24px; top: 20px"><div style="font-family: {T}; font-size: 52px; line-height: 1.1">09:15</div><div style="font-size: 21px; font-weight: 700">SHER PHONE</div></div>
<div style="position: absolute; left: 20px; right: 20px; top: 138px; display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 22px 6px">{ap}</div></div></div>
<div style="position: absolute; left: 446px; right: 64px; top: 34px"><div style="display: flex; align-items: center; justify-content: space-between; height: 62px"><h1 style="margin: 0; font-family: {T}; font-weight: 400; font-size: 50px; transform: skewX(-6deg)">BANDOOK GHAR</h1><div style="display: flex; gap: 8px">{tb('GUNS',0)}{tb('LAUNCHERS',1)}{tb('BOMBS',0)}</div></div>
<div style="display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 14px; margin-top: 20px">{cd}</div></div>''','blur.jpg')
P=S+'dz/project/'; R={'MonsoonLobby':lobby(),'MonsoonLoading':loading(),'MonsoonPhone':kit()}
for k,h in R.items(): open(P+k+'.dc.html','w').write(h)
if not U:
    o=''.join(re.search(r'</helmet>(.*?)</x-dc>',h,re.S).group(1) for h in R.values())
    open(S+'look/v2.html','w').write('<!doctype html><meta charset=utf-8>'+FONT+'<style>body{margin:0}button{font:inherit}a{color:#fff}</style>'+o)
