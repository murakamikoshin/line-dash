import os
PAGE='file://'+os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','index.html'))   # the built page next to this folder
import asyncio,re
from playwright.async_api import async_playwright
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'mp.py')).read();MOCK=re.search(r'MOCK="""(.*?)"""',src,re.S).group(1);BOT=re.search(r'BOT="""(.*?)"""',src,re.S).group(1)
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox']);pg=await b.new_page(viewport={'width':390,'height':760});errs=[];pg.on('pageerror',lambda e: errs.append(str(e)))
        await pg.add_init_script(MOCK+"localStorage.setItem('ld3-cleared',JSON.stringify(Object.fromEntries([...Array(40).keys()].map(i=>[i,30]))));")
        await pg.goto(PAGE);await pg.wait_for_timeout(400)
        await pg.click('#goMulti');await pg.click('#mpBody button');await pg.wait_for_timeout(300);await pg.select_option('#mpBody select','19');await pg.evaluate(BOT+"('beginner')");await pg.click('#mpBody button')
        S="window.__LD_TEST.api.state";X="Math.round(window.__LD_TEST.api.g.R.x)";log=[];shot=False
        for t in range(120):
            await pg.wait_for_timeout(500);s=await pg.evaluate(S);x=await pg.evaluate(X)
            if s=='mpwait' and t>8 and not shot: shot=True;await pg.screenshot(path='/tmp/mp_dead.png')
            if s=='ready':
                log.append(x);
                if len(log)==1: await pg.screenshot(path='/tmp/mp_resp.png')
                await pg.evaluate("window.__re=1");await pg.mouse.move(200,400);await pg.mouse.down();await pg.mouse.up()
            if s=='mpdone':break
        print('final',s,x,'respawn x:',log,errs[:5]);await b.close()
asyncio.run(main())
