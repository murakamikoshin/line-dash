// Captures real gameplay frames from the prototype page (same drawing as the app) at 1290x2796 for store art.
// node store/capture.mjs  -> store/raw/<name>_<sec>.png
import {createRequire} from 'module';const require=createRequire((process.env.PW_DIR||process.env.HOME+'/.local/playwright')+'/');
const {chromium}=require('playwright');import path from 'path';import {fileURLToPath} from 'url';
const here=path.dirname(fileURLToPath(import.meta.url));const PAGE='file://'+path.join(here,'../prototype/index.html');
const W=+(process.env.W||430),H=+(process.env.H||932),OUT=process.env.OUT||path.join(here,'raw');
const shots=JSON.parse(process.argv[2]||'[]');  // [{name,stage|endless,secs:[..],bot,seed}]
const b=await chromium.launch({channel:'chrome',headless:true});
const pg=await b.newPage({viewport:{width:W,height:H},deviceScaleFactor:+(process.env.DPR||3)});
await pg.addInitScript("localStorage.setItem('ld3-cleared',JSON.stringify(Object.fromEntries([...Array(80).keys()].map(i=>[i,30]))));localStorage.setItem('ld3-sound','false');window.__LD_TEST={pen:null};"+
 // store shots are shared by every language: drop Japanese words drawn in the world and hide the HUD bar
 "const _ft=CanvasRenderingContext2D.prototype.fillText;CanvasRenderingContext2D.prototype.fillText=function(t,...a){if(/[\\u3040-\\u30ff\\u4e00-\\u9fff]/.test(String(t)))return;return _ft.call(this,t,...a);};"+
 "addEventListener('DOMContentLoaded',()=>{const st=document.createElement('style');st.textContent='.hud,.hint{display:none!important}';document.head.appendChild(st);});");
await pg.goto(PAGE);await pg.waitForTimeout(800);
for(const s of shots){
 await pg.evaluate(([k,seed])=>{let bot=null,gg=null;window.__LD_TEST.pen=(g)=>{if(g!==gg){gg=g;bot=makeBot(ARCH[k],LD.rng(seed));}return botFrame(bot,g);};},[s.bot||'expert',s.seed||3]);
 if(s.endless){await pg.evaluate(()=>{document.getElementById('goEndless').click();});await pg.waitForTimeout(300);await pg.evaluate(()=>document.getElementById('endlGo').click());}
 else await pg.evaluate(n=>{document.getElementById(n>=60?'goEx':'goSolo').click();const bs=[...document.querySelectorAll('.grid button')];bs[n>=60?n-60:n%30<n?n:n].click();},s.stage);
 await pg.waitForTimeout(300);await pg.mouse.move(W/2,H/2);await pg.mouse.down();await pg.mouse.up();
 let t=0;for(const sec of s.secs){await pg.waitForTimeout(sec*1000-t);t=sec*1000;const st=await pg.evaluate(()=>window.__LD_TEST.api.state);
  const meta=await pg.evaluate(()=>{const A=window.__LD_TEST.api,g=A.g,c=A.cam,z=A.zoom();const L=g.last;return {x:(g.R.x-c.x)*z,y:(g.R.y-c.y)*z,zoom:z,lx:L?(L.x-c.x)*z:null,ly:L?(L.y-c.y)*z:null};});
  await pg.screenshot({path:path.join(OUT,`${s.name}_${sec}.png`)});console.log(JSON.stringify({file:`${s.name}_${sec}.png`,st,...meta}));}
 await pg.evaluate(()=>{const q=document.getElementById('quit');if(q)q.click();});await pg.waitForTimeout(300);
 await pg.evaluate(()=>{for(const id of['title','select','result','endl'])document.getElementById(id).hidden=true;});
}
await b.close();process.exit(0);
