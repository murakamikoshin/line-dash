import os
PAGE='file://'+os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','index.html'))   # the built page next to this folder
import asyncio,base64,io,sys
from playwright.async_api import async_playwright
from PIL import Image
F='/tmp/fnt/node_modules/@fontsource/zen-maru-gothic/files/zen-maru-gothic-%s-%d-normal.woff2'
def face(sub,w,rng):
    d=base64.b64encode(open(F%(sub,w),'rb').read()).decode()
    return "@font-face{font-family:'Zen Maru Gothic';font-weight:%d;src:url(data:font/woff2;base64,%s) format('woff2');unicode-range:%s}"%(w,d,rng)
CSS=''.join(face(s,w,r) for w in(500,900) for s,r in(('latin','U+0000-00FF'),('japanese','U+3000-9FFF,U+FF00-FFEF')))
def off(png,dark_text):
    im=Image.open(io.BytesIO(png)).convert('L');W,H=im.size;px=im.load()
    # background = most common value on the middle row edges; text rows = rows containing the opposite tone
    rows=[y for y in range(14,H-14) if any((px[x,y]<110) if dark_text else (px[x,y]>200) for x in range(int(W*.2),int(W*.8)))]
    if not rows:return None
    top=rows[0];bot=H-1-rows[-1];return round((top-bot)/2/2,1)
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
        pg=await b.new_page(viewport={'width':390,'height':760},device_scale_factor=2)
        errs=[];pg.on('pageerror',lambda e: errs.append(str(e)))
        await pg.add_init_script("localStorage.setItem('ld3-cleared',JSON.stringify(Object.fromEntries([...Array(33).keys()].map(i=>[i,30]))))")
        await pg.goto(PAGE);await pg.add_style_tag(content=CSS);await pg.evaluate("Promise.all([document.fonts.load('900 16px \"Zen Maru Gothic\"','あAインク'),document.fonts.load('500 16px \"Zen Maru Gothic\"','あA')])");await pg.wait_for_timeout(900)
        print('font ok',await pg.evaluate("document.fonts.check('900 16px \"Zen Maru Gothic\"','あA')"))
        async def m(sel,dark,name,nth=0):
            el=pg.locator(sel).nth(nth);print(name.ljust(16),'text is',off(await el.screenshot(),dark),'px below centre')
        await pg.screenshot(path='/tmp/c_title.png')
        await m('#goSolo',True,'ステージ選択へ');await m('#goEndless',True,'エンドレス');await m('#goMulti',True,'みんなで+準備中');await m('#goEx',False,'EXステージ')
        await pg.click('#goSolo');await pg.wait_for_timeout(500);await pg.screenshot(path='/tmp/c_sel.png')
        await m('#selBack',True,'もどる');await m('.grid button',True,'30台の数字',0)
        await pg.click('#selBack');await pg.click('#goEx');await pg.wait_for_timeout(400);await pg.screenshot(path='/tmp/c_ex.png')
        await m('.grid button',False,'EX1+RACE',0);await m('.grid button',False,'EX2',1)
        await pg.click('.grid button');await pg.wait_for_timeout(500)
        await m('#secName',False,'チップEX1');await pg.locator('#hud').screenshot(path='/tmp/c_hud.png')
        im=Image.open('/tmp/c_hud.png').convert('L')
        # ink label vs bar: compare vertical centres
        bb=await pg.evaluate("(()=>{const a=document.querySelector('.meter>span').getBoundingClientRect(),b=document.querySelector('#inkBar').getBoundingClientRect(),h=document.querySelector('#hud').getBoundingClientRect();return [a.left-h.left,a.right-h.left,(b.top+b.bottom)/2-h.top]})()")
        px=im.load();rows=[y for y in range(im.size[1]-12) if any(px[x,y]<110 for x in range(int(bb[0]*2),int(bb[1]*2)))]
        print('インクの文字'.ljust(16),'centre',round((rows[0]+rows[-1])/4-bb[2],1),'px below bar centre')
        print('ERR',errs);await b.close()
asyncio.run(main())
