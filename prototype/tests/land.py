import os
PAGE='file://'+os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','index.html'))   # the built page next to this folder
import asyncio
from playwright.async_api import async_playwright
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
        for W,H in [(844,390),(667,375)]:
            pg=await b.new_page(viewport={'width':W,'height':H},device_scale_factor=1)
            errs=[];pg.on('pageerror',lambda e: errs.append(str(e)))
            await pg.add_init_script("localStorage.setItem('ld3-cleared',JSON.stringify(Object.fromEntries([...Array(33).keys()].map(i=>[i,30]))));window.__LD_TEST={pen:null};")
            await pg.goto(PAGE);await pg.wait_for_timeout(700);await pg.screenshot(path=f'/tmp/l{W}_title.png')
            await pg.click('#goSolo');await pg.wait_for_timeout(500);await pg.screenshot(path=f'/tmp/l{W}_sel.png')
            await pg.click('#selBack');await pg.click('#goEx');await pg.wait_for_timeout(400);await pg.screenshot(path=f'/tmp/l{W}_ex.png')
            await pg.evaluate("""(()=>{let bot=null,gg=null;window.__LD_TEST.pen=(g)=>{if(g!==gg){gg=g;bot=makeBot(ARCH.expert,LD.rng(3));}return botFrame(bot,g);};})()""")
            await pg.click('.grid button');await pg.wait_for_timeout(200);await pg.mouse.move(300,200);await pg.mouse.down();await pg.mouse.up()
            await pg.wait_for_timeout(3500);await pg.screenshot(path=f'/tmp/l{W}_play.png');print(W,await pg.evaluate("window.__LD_TEST.api.state"))
            await pg.evaluate("window.__LD_TEST.pen=()=>null");await pg.wait_for_timeout(4000);await pg.screenshot(path=f'/tmp/l{W}_res.png');print(W,await pg.evaluate("window.__LD_TEST.api.state"),errs)
        await b.close()
asyncio.run(main())
