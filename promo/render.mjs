// Renders the promo timeline (timeline.json) frame by frame with the HTML compositor.
// node promo/render.mjs [from] [to] [--preview t1,t2,...]   -> work/frames/%05d.jpg  (or work/prev_<t>.jpg)
import {createRequire} from 'module';const require=createRequire(process.env.HOME+'/.local/playwright/');
const {chromium}=require('playwright');import path from 'path';import fs from 'fs';import {fileURLToPath} from 'url';
const here=path.dirname(fileURLToPath(import.meta.url));
const TL=JSON.parse(fs.readFileSync(path.join(here,'timeline.json'),'utf8'));const FPS=TL.fps||60;
const META={};for(const c of TL.cuts)if(c.take&&!META[c.take]){const m=JSON.parse(fs.readFileSync(path.join(here,'takes',c.take,'meta.json'),'utf8'));META[c.take]={frames:m.frames};}
const b=await chromium.launch({channel:'chrome',headless:true});
const pg=await b.newPage({viewport:{width:1080,height:1920},deviceScaleFactor:1});
await pg.goto('file://'+path.join(here,'edit/index.html'));await pg.evaluate(()=>document.fonts.ready);
await pg.evaluate(([tl,meta])=>{window.TL=tl;window.META=meta;},[TL,META]);
const args=process.argv.slice(2);const pi=args.indexOf('--preview');
if(pi>=0){for(const t of args[pi+1].split(',').map(Number)){await pg.evaluate(t=>window.render(t),t);await pg.waitForTimeout(50);await pg.screenshot({path:path.join(here,'work',`prev_${t}.jpg`),type:'jpeg',quality:85});}}
else{const out=path.join(here,'work/frames');fs.mkdirSync(out,{recursive:true});
 const from=+(args[0]||0),to=+(args[1]||TL.duration);const n0=Math.round(from*FPS),n1=Math.round(to*FPS);
 for(let n=n0;n<n1;n++){await pg.evaluate(t=>window.render(t),n/FPS);await pg.screenshot({path:path.join(out,String(n).padStart(5,'0')+'.jpg'),type:'jpeg',quality:95});if(n%120==0)console.log('frame',n);}}
await b.close();process.exit(0);
