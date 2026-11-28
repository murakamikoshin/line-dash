import os
PAGE='file://'+os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','index.html'))   # the built page next to this folder
import asyncio
from playwright.async_api import async_playwright
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
        pg=await b.new_page(viewport={'width':390,'height':760},device_scale_factor=2)
        errs=[];pg.on('pageerror',lambda e: errs.append(str(e)))
        await pg.add_init_script("localStorage.setItem('ld3-cleared',JSON.stringify(Object.fromEntries([...Array(33).keys()].map(i=>[i,30]))))")
        await pg.goto(PAGE);await pg.wait_for_timeout(600)
        await pg.click('#goSolo');await pg.wait_for_timeout(500);await pg.screenshot(path='/tmp/p2.png')
        await pg.click('#dots button');await pg.wait_for_timeout(700);await pg.screenshot(path='/tmp/p1.png')
        await pg.click('#selBack');await pg.click('#goEx');await pg.wait_for_timeout(400);await pg.screenshot(path='/tmp/pex.png')
        print('ERR',errs);await b.close()
asyncio.run(main())
