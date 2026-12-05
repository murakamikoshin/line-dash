// node store/compose.mjs <lang> [iphone|ipad]  -> store/out/<device>/<lang>/<n>.png  (1290x2796 or 2048x2732)
import {createRequire} from 'module';const require=createRequire((process.env.PW_DIR||process.env.HOME+'/.local/playwright')+'/');
const {chromium}=require('playwright');import path from 'path';import {execFileSync} from 'child_process';import fs from 'fs';import {fileURLToPath} from 'url';
const here=path.dirname(fileURLToPath(import.meta.url));const lang=process.argv[2]||'ja',dev=process.argv[3]||'iphone';
const vp=dev==='ipad'?{width:683,height:911}:{width:430,height:932};
const out=path.join(here,'out',dev,lang);fs.mkdirSync(out,{recursive:true});
const b=await chromium.launch({channel:'chrome',headless:true,args:['--allow-file-access-from-files']});
const pg=await b.newPage({viewport:vp,deviceScaleFactor:3});
const errs=[];pg.on('pageerror',e=>errs.push(String(e)));
for(let n=1;n<=6;n++){
 await pg.goto('file://'+path.join(here,'slides.html')+`?slide=${n}&lang=${lang}`);
 await pg.waitForFunction(()=>document.body.dataset.ready==='1',null,{timeout:20000});
 const f=path.join(out,`${n}.png`);
 await pg.screenshot({path:f});
 // iPad 13": the page is 683x911 at 3x = 2049x2733; App Store needs exactly 2048x2732
 if(dev==='ipad') execFileSync('sips',['-c','2732','2048',f,'--out',f],{stdio:'ignore'});
}
if(errs.length)console.log('ERR',errs);console.log('done',out);await b.close();process.exit(0);
