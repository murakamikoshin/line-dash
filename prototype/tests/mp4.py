import os
PAGE='file://'+os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','index.html'))   # the built page next to this folder
import asyncio,re
from playwright.async_api import async_playwright
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'mp.py')).read();MOCK=re.search(r'MOCK="""(.*?)"""',src,re.S).group(1);BOT=re.search(r'BOT="""(.*?)"""',src,re.S).group(1)
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox']);errs=[];pages=[]
        cx=await b.new_context(viewport={'width':390,'height':760})
        for i in range(5):
            pg=await cx.new_page();pg.on('pageerror',lambda e,i=i: errs.append(f'{i}: {e}'))
            await pg.add_init_script(MOCK+"localStorage.setItem('ld3-cleared',JSON.stringify({0:5,1:5,2:5}));localStorage.setItem('ld3-skin','1');")
            await pg.goto(PAGE);await pg.wait_for_timeout(300);pages.append(pg)
        A=pages[0];await A.click('#goMulti');await A.fill('#mpBody input','ホスト');await A.click('#mpBody button');await A.wait_for_timeout(300);code=await A.inner_text('.code')
        for i,pg in enumerate(pages[1:],1):
            await pg.click('#goMulti');await pg.fill('#mpBody input','P%d'%i);await pg.fill('#mpBody .row input',code);await pg.click('#mpBody .row button');await pg.wait_for_timeout(500)
        print('5th player:',(await pages[4].inner_text('#mpBody')).replace('\n',' | ')[-40:]);print('host lobby:',(await A.inner_text('#mpList')).replace('\n',' | '))
        for pg,k in zip(pages[:4],['expert','careful','thrifty','expert']): await pg.evaluate(BOT+"('%s')"%k)
        await A.select_option('#mpBody select','1');await A.click('#mpBody button');await A.wait_for_timeout(6500)
        await A.screenshot(path='/tmp/mp4_a.png');await pages[1].screenshot(path='/tmp/mp4_b.png');print('states',[await pg.evaluate("window.__LD_TEST.api.state") for pg in pages[:4]],errs[:5]);await b.close()
asyncio.run(main())
