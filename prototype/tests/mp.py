import os
PAGE='file://'+os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','index.html'))   # the built page next to this folder
import asyncio
from playwright.async_api import async_playwright
MOCK="""(()=>{const id=Math.random().toString(36).slice(2);
 function mk(name){const bc=new BroadcastChannel('room-'+name),peers={},mine={},fns=[];
  const snap=()=>[{peer:id,isMe:true,sameTab:true,kind:'viewer',presence:{...mine}},...Object.entries(peers).map(([k,v])=>({peer:k,isMe:false,sameTab:false,kind:'viewer',presence:v}))];
  const fire=()=>fns.forEach(f=>f({peers:snap()}));
  bc.onmessage=e=>{const m=e.data;if(m.t==='p'){const isNew=!peers[m.id];peers[m.id]=m.p;if(isNew)bc.postMessage({t:'p',id,p:mine});fire();}else if(m.t==='l'){delete peers[m.id];fire();}};
  return{name,presence:async p=>{Object.assign(mine,p);bc.postMessage({t:'p',id,p:mine});fire();},peers:snap,onPeers:f=>{fns.push(f);setTimeout(fire,0);return()=>{};},leave:async()=>{bc.postMessage({t:'l',id});bc.close();}};}
 window.claude={use:async n=>n==='room'?{join:async name=>mk(name)}:null};})();
window.__LD_TEST={pen:null};"""
BOT="""(k=>{let bot=null,gg=null;window.__LD_TEST.pen=(g)=>{if(g!==gg||g.over===null&&window.__re){window.__re=0;gg=g;bot=makeBot(ARCH[k],LD.rng(3));}return botFrame(bot,g);};})"""
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox']);cx=await b.new_context(viewport={'width':390,'height':760})
        errs=[]
        async def mk(nick):
            pg=await cx.new_page();pg.on('pageerror',lambda e: errs.append(nick+': '+str(e)));pg.on('console',lambda m: errs.append(nick+': '+m.text) if m.type=='error' else None)
            await pg.add_init_script(MOCK+"localStorage.setItem('ld3-cleared',JSON.stringify(Object.fromEntries([...Array(12).keys()].map(i=>[i,30]))));")
            await pg.goto(PAGE);await pg.wait_for_timeout(500);return pg
        A=await mk('A');Bp=await mk('B')
        await A.screenshot(path='/tmp/mp_title.png')
        await A.click('#goCfg');await A.wait_for_timeout(200);await A.click('#skins button:nth-child(2)');await A.screenshot(path='/tmp/mp_cfg.png');await A.click('#cfgBack')
        await A.click('#goEndless');await A.wait_for_timeout(300);await A.screenshot(path='/tmp/mp_endl.png');await A.click('#endlBack')
        await A.click('#goMulti');await A.fill('#mpBody input','ホスト君');await A.click('#mpBody button');await A.wait_for_timeout(400)
        code=await A.inner_text('.code');print('code',code)
        await Bp.click('#goMulti');await Bp.fill('#mpBody input','ゲスト');await Bp.fill('#mpBody .row input',code);await Bp.click('#mpBody .row button');await Bp.wait_for_timeout(600)
        await A.select_option('#mpBody select','3');await A.wait_for_timeout(300)
        await A.screenshot(path='/tmp/mp_lobbyA.png');await Bp.screenshot(path='/tmp/mp_lobbyB.png')
        await A.evaluate(BOT+"('expert')");await Bp.evaluate(BOT+"('beginner')")
        await A.click('#mpBody button');await A.wait_for_timeout(1500);await A.screenshot(path='/tmp/mp_count.png')
        S="window.__LD_TEST.api.state"
        for t in range(40):
            await A.wait_for_timeout(1000)
            for pg in (A,Bp):
                if await pg.evaluate(S)=='ready':
                    await pg.evaluate("window.__re=1");await pg.mouse.move(200,400);await pg.mouse.down();await pg.mouse.up()
            if t==4: await A.screenshot(path='/tmp/mp_raceA.png');await Bp.screenshot(path='/tmp/mp_raceB.png')
            sa,sb=await A.evaluate(S),await Bp.evaluate(S)
            if t%5==0: print(t,sa,sb,await A.evaluate("Math.round(window.__LD_TEST.api.g.R.x)"),await Bp.evaluate("Math.round(window.__LD_TEST.api.g.R.x)"))
            if sa=='mpdone' and sb=='mpdone':break
        await A.screenshot(path='/tmp/mp_resA.png');await Bp.screenshot(path='/tmp/mp_resB.png')
        print('A res:',(await A.inner_text('#mpBody')).replace('\n',' | '));print('B res:',(await Bp.inner_text('#mpBody')).replace('\n',' | '))
        print('cleared after multi:',await A.evaluate("localStorage.getItem('ld3-cleared').length"))
        await A.click('#mpBody button.plain');await A.wait_for_timeout(500);print('B back in lobby:',(await Bp.inner_text('#mpTitle')))
        await A.click('#mpBack');await A.wait_for_timeout(400);print('B after host left:',(await Bp.inner_text('#mpBody')).replace('\n',' | '))
        print('ERR',errs[:8]);await b.close()
asyncio.run(main())
