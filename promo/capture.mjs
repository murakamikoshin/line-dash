// Frame-exact gameplay capture from the prototype (same drawing as the app) for the promo video.
// The page clock is faked: every output frame advances the game by exactly 1/FPS s, so motion is perfectly smooth.
// node promo/capture.mjs '<json takes>' [scout]
//   take: {name, stage, bot:'expert', seed:3, sec:20, hud:false}
//   scout: no frames, just print how the run ends (win / why / time) for each take
import {createRequire} from 'module';const require=createRequire(process.env.HOME+'/.local/playwright/');
const {chromium}=require('playwright');import path from 'path';import fs from 'fs';import {fileURLToPath} from 'url';
const here=path.dirname(fileURLToPath(import.meta.url));
// a copy of the page next to it (same relative paths) that also exposes the sound object for logging
const src=fs.readFileSync(path.join(here,'../prototype/index.html'),'utf8');if(!src.includes('const AU=(()=>{'))throw new Error('AU not found');
const PAGE_FILE=path.join(here,'../prototype/.promo_index.html');fs.writeFileSync(PAGE_FILE,src.replace('const AU=(()=>{','const AU=window.__AU=(()=>{'));
const PAGE='file://'+PAGE_FILE;
const W=405,H=720,DPR=+(process.env.DPR||1080/405),FPS=+(process.env.FPS||60);
const takes=JSON.parse(process.argv[2]);const scout=process.argv[3]==='scout';
const b=await chromium.launch({channel:'chrome',headless:true});
for(const tk of takes){
 const pg=await b.newPage({viewport:{width:W,height:H},deviceScaleFactor:DPR});
 await pg.clock.install({time:new Date('2026-12-01T10:00:00')});
 await pg.addInitScript(`localStorage.setItem('ld3-cleared',JSON.stringify(Object.fromEntries([...Array(80).keys()].map(i=>[i,30]))));localStorage.setItem('ld3-sound','false');window.__LD_TEST={pen:null};window.__LOG=[];window.__PEN=null;
  addEventListener('DOMContentLoaded',()=>{const st=document.createElement('style');st.textContent='.hint{display:none!important}'+(${tk.hud?'false':'true'}?'.hud{display:none!important}':'')+(${tk.noResult?'true':'false'}?'#result{display:none!important}':'');document.head.appendChild(st);});`);
 if(tk.stairs||tk.hand)await pg.addInitScript({path:path.join(here,'tools/stairs.js')});
 await pg.clock.pauseAt(new Date('2026-12-01T10:00:01'));await pg.goto(PAGE);await pg.clock.runFor(800);
 await pg.evaluate(([k,seed,st,hd])=>{
  for(const f of['se','draw','duck','bgm']){const o=__AU[f];__AU[f]=function(...a){window.__LOG.push({t:performance.now(),f,a});return o.apply(this,a);};}
  let bot=null,gg=null,sp=null;window.__LD_TEST.pen=(g)=>{if(g!==gg){gg=g;bot=makeBot(ARCH[k],LD.rng(seed));const bf=(g)=>botFrame(bot,g),hb=hd?handify(hd,bf):bf;sp=st?makeStairs(st,hb):(hd?hb:null);}const p=sp?sp(g,bot):botFrame(bot,g);window.__PEN=p?{x:p.x,y:p.y,ok:p.ok!==false}:null;return p;};
 },[tk.bot||'expert',tk.seed||3,tk.stairs||null,tk.hand||null]);
 const n=tk.stage;
 await pg.evaluate(n=>{document.getElementById(n>=60?'goEx':'goSolo').click();const bs=[...document.querySelectorAll('.grid button')];bs[n>=60?n-60:n].click();},n);
 await pg.clock.runFor(300);
 await pg.mouse.move(W/2,H/2);await pg.mouse.down();await pg.mouse.up();
 const t0=await pg.evaluate(()=>performance.now());
 const dir=path.join(here,'takes',tk.name);if(!scout){fs.rmSync(dir,{recursive:true,force:true});fs.mkdirSync(dir,{recursive:true});}
 const frames=[];const total=Math.round((tk.sec||20)*FPS);let endAt=null;
 for(let i=0;i<total;i++){
  await pg.clock.runFor(1000/FPS);
  const m=await pg.evaluate(()=>{const A=window.__LD_TEST.api,g=A.g,c=A.cam,z=A.zoom(),P=window.__PEN;
   return {st:A.state,x:g.R.x,px:P?(P.x-c.x)*z:null,py:P?(P.y-c.y)*z:null,rx:(g.R.x-c.x)*z,ry:(g.R.y-c.y)*z,z,over:g.over?{win:g.over.win,why:g.over.why||''}:null,t:g.t,sp:+g.R.sp.toFixed(2),air:!g.R.seg,ry0:g.R.y};});
  frames.push(m);
  if(!scout&&i>=(tk.from||0))await pg.screenshot({path:path.join(dir,String(i).padStart(5,'0')+'.jpg'),type:'jpeg',quality:93});
  if(m.over&&endAt===null)endAt=i;
  if(endAt!==null&&i-endAt>FPS*(tk.tail??1.2))break;
 }
 const log=await pg.evaluate(()=>window.__LOG);const last=frames[frames.length-1];
 // flights: frames off the line, with the speed at take-off and the drop/rise (for picking jump shots)
 const jumps=[];for(let i=0,s=-1;i<frames.length;i++){const a=frames[i].air&&frames[i].st==='run';if(a&&s<0)s=i;if((!a||i===frames.length-1)&&s>=0){if(i-s>=(+process.env.JMIN||20))jumps.push({f:s,len:i-s,sp:frames[Math.max(0,s-1)].sp,dx:Math.round(frames[i-1].x-frames[s].x),acc:+(frames[Math.max(0,s-1)].sp-frames[Math.max(0,s-90)].sp).toFixed(1)});s=-1;}}
 const label=await pg.evaluate(()=>window.__LD_TEST.api.g.c.secs.map(q=>q.label).join(' / '));
 const res={name:tk.name,stage:n,label,bot:tk.bot,seed:tk.seed,frames:frames.length,endFrame:endAt,over:last.over,dist:Math.round(last.x/10),jumps};
 console.log(JSON.stringify(res));
 if(!scout)fs.writeFileSync(path.join(dir,'meta.json'),JSON.stringify({...res,fps:FPS,t0,frames,log:log.map(e=>({...e,fr:(e.t-t0)/1000*FPS}))}));
 await pg.close();
}
await b.close();process.exit(0);
