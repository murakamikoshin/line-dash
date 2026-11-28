import os
PAGE='file://'+os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','index.html'))   # the built page next to this folder
import asyncio
from playwright.async_api import async_playwright
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
        pg=await b.new_page(viewport={'width':390,'height':760},device_scale_factor=2)
        errs=[];pg.on('pageerror',lambda e: errs.append(str(e)));pg.on('console',lambda m: errs.append(m.text) if m.type=='error' else None)
        await pg.add_init_script("localStorage.setItem('ld3-cleared',JSON.stringify(Object.fromEntries([...Array(30).keys()].map(i=>[i,30]))));window.__LD_TEST={pen:null};")
        await pg.goto(PAGE);await pg.wait_for_timeout(500)

        await pg.evaluate("""window.__mk=()=>{let bot=null,gg=null;window.__LD_TEST.pen=(g)=>{if(g!==gg){gg=g;bot=makeBot(ARCH.expert,LD.rng(3));}return botFrame(bot,g);};}""")
        for z,name,waits in [(0,"s1",[2500]),(40,"s41",[2500])]:
            await pg.evaluate("document.getElementById('goSolo').click();document.querySelectorAll('.grid button')[%d].click();window.__mk();"%z)
            await pg.wait_for_timeout(200)
            await pg.mouse.move(200,400);await pg.mouse.down();await pg.mouse.up()
            t=0
            for i,w in enumerate(waits):
                await pg.wait_for_timeout(w-t);t=w
                st=await pg.evaluate("window.__LD_TEST.api.state")
                await pg.screenshot(path=f'/tmp/b_{name}_{i}.png');print(name,i,st)
            await pg.evaluate("document.getElementById('quit').click()")
        print('ERRORS',errs[:10])
        await b.close()
asyncio.run(main())
