import os
PAGE='file://'+os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','index.html'))   # the built page next to this folder
import asyncio
from playwright.async_api import async_playwright
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
        pg=await b.new_page(viewport={'width':390,'height':760},device_scale_factor=2)
        errs=[];pg.on('pageerror',lambda e: errs.append(str(e)))
        await pg.add_init_script("window.__LD_TEST={}")
        await pg.goto(PAGE);await pg.wait_for_timeout(500)
        r=await pg.evaluate("""()=>{const out=[];for(let i=LD.NORMAL;i<LD.SECTIONS.length;i++){const rv=LD.SECTIONS[i].rival;if(!rv)continue;const g=LD.newGame({stage:i},0),bot=makeBot(ARCH[rv.k],LD.rng(rv.s*7919+rv.k.length*31));
          for(let k=0;k<60*300&&!g.over;k++)LD.step(g,botFrame(bot,g));out.push([rv.t,g.over.win,+g.over.t.toFixed(2)]);}return out;}""")
        print('rival replay in browser:',r)
        await pg.click('#goEx');await pg.wait_for_timeout(200);await pg.click('.grid button');await pg.wait_for_timeout(300)
        await pg.evaluate("()=>{let bot=null;window.__LD_TEST.pen=g=>{bot=bot||makeBot(ARCH.expert,LD.rng(3));return botFrame(bot,g);};}")
        await pg.mouse.move(200,400);await pg.mouse.down();await pg.mouse.up()
        await pg.wait_for_timeout(3500);await pg.screenshot(path='/tmp/rv.png')
        print('ERR',errs);await b.close()
asyncio.run(main())
