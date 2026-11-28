var LD=(function(){
// ---- deterministic math: only + - * / and sqrt (IEEE exact), so every JS engine and the Swift port get the same bits.
// fdlibm coefficients; accuracy ~1ulp, which is all the game needs. Never use Math.sin/cos/tan/atan2/log/hypot in the simulation.
const M=(function(){
 const S1=-1.66666666666666324348e-01,S2=8.33333333332248946124e-03,S3=-1.98412698298579493134e-04,S4=2.75573137070700676789e-06,S5=-2.50507602534068634195e-08,S6=1.58969099521155010221e-10;
 const C1=4.16666666666666019037e-02,C2=-1.38888888888741095749e-03,C3=2.48015872894767294178e-05,C4=-2.75573143513906633035e-07,C5=2.08757232129817482790e-09,C6=-1.13596475577881948265e-11;
 const INVPIO2=6.36619772367581382433e-01,P1=1.57079632673412561417e+00,P2=6.07710050630396597660e-11,P3=2.02226624871116645580e-21;
 function ksin(x){const z=x*x,v=z*x,r=S2+z*(S3+z*(S4+z*(S5+z*S6)));return x+v*(S1+z*r);}
 function kcos(x){const z=x*x,r=z*(C1+z*(C2+z*(C3+z*(C4+z*(C5+z*C6))))),hz=.5*z,w=1-hz;return w+(((1-w)-hz)+z*r);}
 function red(x){const k=Math.floor(x*INVPIO2+.5);return{k,r:((x-k*P1)-k*P2)-k*P3};}
 function sin(x){if(x!==x||x===Infinity||x===-Infinity)return NaN;const q=red(x),n=((q.k%4)+4)%4;return n===0?ksin(q.r):n===1?kcos(q.r):n===2?-ksin(q.r):-kcos(q.r);}
 function cos(x){if(x!==x||x===Infinity||x===-Infinity)return NaN;const q=red(x),n=((q.k%4)+4)%4;return n===0?kcos(q.r):n===1?-ksin(q.r):n===2?-kcos(q.r):ksin(q.r);}
 function tan(x){return sin(x)/cos(x);}
 const AH=[4.63647609000806093515e-01,7.85398163397448278999e-01,9.82793723247329054082e-01,1.57079632679489655800e+00],AL=[2.26987774529616870924e-17,3.06161699786838301793e-17,1.39033110312309984516e-17,6.12323399573676603587e-17];
 const T0=3.33333333333329318027e-01,T1=-1.99999999998764832476e-01,T2=1.42857142725034663711e-01,T3=-1.11111104054623557880e-01,T4=9.09088713343650656196e-02,T5=-7.69187620504482999495e-02,T6=6.66107313738753120669e-02,T7=-5.83357013379057348645e-02,T8=4.97687799461593236017e-02,T9=-3.65315727442169155270e-02,T10=1.62858201153657823623e-02;
 function atan(x0){if(x0!==x0)return NaN;const neg=x0<0;let x=neg?-x0:x0,id;
  if(x>=7.378697629483821e19){const z=AH[3]+AL[3];return neg?-z:z;}
  if(x<.4375){if(x<3.725290298461914e-9)return x0;id=-1;}
  else if(x<1.1875){if(x<.6875){id=0;x=(2*x-1)/(2+x);}else{id=1;x=(x-1)/(x+1);}}
  else if(x<2.4375){id=2;x=(x-1.5)/(1+1.5*x);}else{id=3;x=-1/x;}
  const z=x*x,w=z*z,s1=z*(T0+w*(T2+w*(T4+w*(T6+w*(T8+w*T10))))),s2=w*(T1+w*(T3+w*(T5+w*(T7+w*T9))));
  if(id<0){const r=x-x*(s1+s2);return neg?-r:r;}
  const r=AH[id]-((x*(s1+s2)-AL[id])-x);return neg?-r:r;}
 const PI=3.1415926535897931160e+00,PILO=1.2246467991473531772e-16,PIO2=1.5707963267948965580e+00;
 function atan2(y,x){if(x!==x||y!==y)return NaN;
  if(y===0)return x>=0?0:PI;
  if(x===0)return y>0?PIO2:-PIO2;
  const z=atan(Math.abs(y/x));
  if(x>0)return y>0?z:-z;
  return y>0?PI-(z-PILO):(z-PILO)-PI;}
 const LN2H=6.93147180369123816490e-01,LN2L=1.90821492927058770002e-10,L1=6.666666666666735130e-01,L2=3.999999999940941908e-01,L3=2.857142874366239149e-01,L4=2.222219843214978396e-01,L5=1.818357216161805012e-01,L6=1.531383769920937332e-01,L7=1.479819860511658591e-01;
 function log(x){if(x!==x||x<0)return NaN;if(x===0)return -Infinity;if(x===Infinity)return Infinity;
  let k=0;while(x>=1.4142135623730951){x*=.5;k++;}while(x<.7071067811865476){x*=2;k--;}
  const f=x-1,s=f/(2+f),z=s*s,w=z*z,t1=w*(L2+w*(L4+w*L6)),t2=z*(L1+w*(L3+w*(L5+w*L7))),R=t2+t1,hf=.5*f*f;
  return k*LN2H-((hf-(s*(hf+R)+k*LN2L))-f);}
 function hypot(a,b){return Math.sqrt(a*a+b*b);}
 return{sin,cos,tan,atan,atan2,log,hypot};
})();
// ---- forms: only speed / way of moving ----
const FORMS={
 walk:{name:'歩き',  minS:3.0,minS2:3.8,maxS:10,g:.5, steep:1.25,acc:.85,drag:.998},
 run: {name:'走り',  minS:4.8,minS2:6.2,maxS:13,g:.5, steep:1.25,acc:.85,drag:.998},
 pogo:{name:'ホッピング',minS:3,  minS2:3,  maxS:9, g:.5, steep:1.25,acc:0,  drag:1,   hop:{vx:5,vy:8.6}},
 bike:{name:'自転車',minS:6.5,minS2:7.5,maxS:16,g:.55,steep:1.25,acc:.6, drag:.999},
 car: {name:'車',    minS:8.5,minS2:9.5,maxS:19,g:.65,steep:1.25,acc:.8, drag:.999},
 swim:{name:'泳ぎ',  minS:4.8,minS2:5.6,maxS:7.5,g:.12,steep:1.0,acc:.3, drag:.99, sink:3.4},
};
// ---- course gimmicks: independent of the form ----
const GIMMICKS={fade:{label:'消える線',fade:1.3},dark:{label:'暗闇',dark:170},water:{label:'水中',water:true},
 lowg:{label:'低重力',gMul:.45},ice:{label:'氷の線',ice:true},move:{label:'動くトゲ',move:true},jump:{label:'大ジャンプ',jump:true},ink:{label:'インク少なめ',inkMul:.75},
 heavy:{label:'重力強め',gMul:1.6},tight:{label:'狭い通路',tight:true},accel:{label:'加速',accel:1.7}};
// ---- courses: form x gimmick, rising tier ----
const COURSE_PLAN=[
 ['walk',null],['run',null],['pogo',null],['bike',null],['walk','fade'],['run','dark'],['run','fade'],['run','ice'],['pogo','dark'],['car',null],
 ['walk','ice'],['run','jump'],['car','lowg'],['car','ice'],['run','lowg'],['bike','jump'],['car','dark'],['run','move'],['bike','move'],['car','jump'],
 ['run','ink'],['bike','ice'],['bike','tight'],['car','move'],['pogo','ink'],['bike','fade'],['pogo','heavy'],['bike','dark'],['run','accel'],['car','fade'],
 // world 2 (31-60): two gimmicks at once
 ['run','fade+ice'],['bike','dark+fade'],['car','ice+move'],['run','dark+lowg'],['bike','fade+lowg'],['car','dark+fade'],['run','ink+move'],['bike','ice+lowg'],['car','ink+move'],['walk','dark+fade'],
 ['run','fade+move'],['bike','ink+dark'],['car','lowg+move'],['run','ice+lowg'],['bike','fade+move'],['bike','tight+dark'],['pogo','heavy+ink'],['run','jump+dark'],['bike','jump+ice'],['car','jump+fade'],
 ['run','ink+ice'],['bike','lowg+move'],['bike','accel+fade'],['walk','ice+move'],['run','jump+lowg'],['bike','jump+move'],['car','jump+ice'],['run','tight+move'],['bike','ink+ice'],['car','jump+dark'],
];
const FORM_LEN={walk:1500,run:2000,pogo:1800,bike:2600,car:3200};
const PIT_W={walk:[80],run:[95],pogo:[90,320],bike:[130],car:[200,320]};
const BIG={walk:1.3,run:1.55,pogo:1.4,bike:1.6,car:1.4};
const FORM_V={walk:3.4,run:5.5,pogo:5,bike:7,car:9};
// ease 0..8: verified per stage by bots (see verify/tune) so that every stage has a recorded clear
function courseSpec(form,gim,tier,ease){
 const t=tier,e=ease||0,T=t<1?11:14+t,len=Math.round(FORM_V[form]*60*T/20)*20;   // stage length is set in seconds of travel
 const diff={sp:[Math.max(125,215-10*t)*(1+.08*e),Math.max(105,175-8*t)*(1+.08*e)],gate:t<1?0:Math.min(.85,Math.min(.8,.12+.085*t)*(1-.06*e)),
  gap:[Math.max(120,Math.max(150,215-8*t)*(1+.06*e)),Math.max(118,Math.max(132,190-7*t)*(1+.06*e))],coin:Math.max(.3,.42-.012*t)};
 const pw=PIT_W[form],k=Math.max(.65,Math.min(1.15,1-.05*e)),w=pw[0]*(1+.015*t)*k*(t<2?.75:t<3?.9:1),n=t<1||(form==='walk'&&t<3)?0:t<3?1:Math.max(1,Math.round(T/7.5));   // walking gets pits only in later stages (needs a long downhill run-up); first pits are narrow
 let pits=[];for(let i=0;i<n;i++)pits.push([(i+.75)/(n+.45),w*(1+.05*i),pw[1]]);
 // big-jump stages: long no-draw zones that need a long downhill run-up
 const has=x=>!!gim&&gim.split('+').includes(x);
 if(has('heavy'))pits=pits.map(p=>[p[0],p[1]*.7,p[2]]);
 if(has('jump')){pits=pits.map(([fr],i)=>[fr,pw[0]*(1+(BIG[form]-1)*k)*(1+.04*i),340,true]);diff.gate*=.5;}
 // ink: natural refill only just covers a straight line, so slopes and detours need the bottles
 // a pogo hop is tall: gates must leave room for the whole arc
 if(form==='pogo'){const H=74/(has('lowg')?GIMMICKS.lowg.gMul:has('heavy')?GIMMICKS.heavy.gMul:1),m=Math.min(330,165+H*.75);diff.gap=diff.gap.map(g=>Math.max(g,m));diff.sp=diff.sp.map(v=>v*1.25);diff.gate*=.6;}
 // refill never outruns drawing (max 0.85 per unit of line), whatever the stage's ease level
 const cap=1000*(has('ink')?GIMMICKS.ink.inkMul:1),D=5.5*FORM_V[form]*60,regen=t<1||form==='pogo'?.85:Math.min(.85,Math.max(.3,1.22-cap/D));   // D = the longest stretch between two bottles: a full pen must carry across it with ~20% to spare
 if(has('ink'))diff.coin=Math.min(.7,diff.coin+.2);
 return{form,gim,len,regen,diff,pits};
}
const EASE=/*EASE*/[4.5,4.5,-0.66,11.54,4.5,8.72,5.91,4.5,2.63,-2.06,10.84,-0.19,-2.76,4.5,3.56,11.07,-1.83,-2.53,8.25,4.5,-2.76,0.75,-1.13,0.05,9.43,-2.06,10.13,-2.53,-2.76,-1.36,4.5,-1.13,-1.13,4.5,4.5,-1.13,-1.13,10.13,-0.19,8.25,-2.76,-2.06,-2.76,0.75,-1.13,4.5,4.5,-1.13,4.5,4.5,0.75,-1.13,-2.53,1.69,0.75,-0.19,-2.06,7.31,-2.06,4.5]/*EASE*/;
const tierOf=i=>i<30?Math.floor(i/3):6+Math.floor((i-30)/6);
// ORDER: stages sorted by measured bot clear rate (easiest first) inside each world; each keeps its own layout key
const ORDER=/*ORDER*/{"main":[0,1,2,3,8,4,12,5,10,14,15,6,9,20,21,11,18,19,25,16,7,22,17,29,28,23,27,13,24,26,30,41,43,31,42,50,51,33,32,54,52,47,38,45,40,56,44,35,58,39,36,34,57,48,46,49,37,59,53,55],"ex":[10,6,5,18,9,7,0,3,1,16,17,11,4,13,15,19,8,2,12,14]}/*ORDER*/;
const legacyKey=st=>st>=COURSE_PLAN.length?st-COURSE_PLAN.length+30:st>=30?st+100:st;
const COURSES=(ORDER?ORDER.main:COURSE_PLAN.map((_,i)=>i)).map((o,i)=>Object.assign(courseSpec(COURSE_PLAN[o][0],COURSE_PLAN[o][1],tierOf(o),EASE[o]||0),{no:i+1,key:legacyKey(o)}));
const NORMAL=COURSES.length;
// extra stages: race a black stickman that draws its own line. rival = a recorded winning bot run (type + seed);
// a faster recorded bot run exists for each, so the rival is proven beatable
// [form, gimmick(s), race against the red rival?] - doubled gimmicks and races alternate
const EX_PLAN=[['run','dark',1],['run','dark+fade'],['bike','fade',1],['bike','ice+move'],['car','jump',1],['run','tight+fade'],['bike','lowg',1],['car','fade+ice'],
 ['car','move',1],['run','lowg+move'],['run','ice',1],['bike','dark+move'],['pogo','heavy',1],['bike','ink+fade'],['car','dark',1],['run','accel+move'],
 ['bike','jump',1],['run','jump+ice'],['car','lowg+jump'],['bike','jump+dark']];
const TARGET=i=>i<30?1-.75*(i/29):i<NORMAL?.5-.35*((i-30)/29):.28-.18*((i-NORMAL)/(EX_PLAN.length-1));   // intended clear rate for skilled bots, falling stage by stage
const EX=/*EX*/[{"ease":4.5,"rival":{"k":"rival","s":920,"t":18.08}},{"ease":4.5},{"ease":0.75,"rival":{"k":"expert","s":928,"t":21.98}},{"ease":11.07},{"ease":4.5,"rival":{"k":"expert","s":906,"t":20.97}},{"ease":4.5},{"ease":-2.06,"rival":{"k":"rival","s":914,"t":24.58}},{"ease":-1.13},{"ease":0.28,"rival":{"k":"expert","s":907,"t":21.6}},{"ease":-2.53},{"ease":-1.13,"rival":{"k":"rival","s":908,"t":19.97,"slow":1.19}},{"ease":-2.06},{"ease":3.33,"rival":{"k":"expert","s":901,"t":34.07}},{"ease":-2.06},{"ease":-1.83,"rival":{"k":"rival","s":903,"t":21.88}},{"ease":0.75},{"ease":-1.13,"rival":{"k":"rival","s":925,"t":21.93}},{"ease":-2.53},{"ease":4.5},{"ease":-2.06}]/*EX*/;
(ORDER?ORDER.ex:EX_PLAN.map((_,i)=>i)).forEach((o,i)=>{const x=EX[o]||{ease:0};COURSES.push(Object.assign(courseSpec(EX_PLAN[o][0],EX_PLAN[o][1],10,x.ease),{no:NORMAL+i+1,key:legacyKey(NORMAL+o),rival:(EX_PLAN[o][2]&&x.rival)||null,ex:true}));});
// ---- story: each section = form x gimmick + layout ----
const STORY=[
 {form:'walk',len:1800,regen:1.2,diff:{sp:[260,200],gate:0,  gap:[0,0],    coin:.45},pits:[]},
 {form:'run', len:2200,regen:.73,diff:{sp:[230,180],gate:.2, gap:[220,190],coin:.4}, pits:[[.6,95]]},
 {form:'pogo',len:2000,regen:.7, diff:{sp:[220,180],gate:.2, gap:[240,210],coin:.4}, pits:[[.5,90,320]]},
 {form:'bike',len:2600,regen:.79,diff:{sp:[230,180],gate:.4, gap:[200,170],coin:.35},pits:[[.35,130],[.75,160]]},
 {form:'run', gim:'fade',len:2200,regen:.75,diff:{sp:[230,185],gate:.35,gap:[210,180],coin:.35},pits:[[.6,100]]},
 {form:'run', gim:'dark',len:2200,regen:.73,diff:{sp:[210,165],gate:.5, gap:[190,160],coin:.35},pits:[[.55,120]]},
 {form:'car', len:3200,regen:.85,diff:{sp:[220,170],gate:.6, gap:[175,140],coin:.3}, pits:[[.3,200,320],[.7,240,340]]},
 {form:'car', gim:'fade',len:2800,regen:.85,diff:{sp:[200,160],gate:.7, gap:[160,130],coin:.3}, pits:[[.4,240,340],[.8,260,340]]},
];
function makeSec(spec){const f0=FORMS[spec.form],gm=Object.assign({},...(spec.gim?spec.gim.split('+').map(k=>GIMMICKS[k]):[])),f=gm.accel&&!f0.hop?Object.assign({},f0,{minS2:f0.minS*gm.accel}):f0,v=f.hop?5:(f.minS+f.minS2)/2;
 return Object.assign({},f,gm,spec,{g:f.g*(gm.gMul||1),planSteep:({walk:1.25,run:1.15,pogo:1.15,bike:1.05,car:.95})[spec.form],reach:522/Math.max(.76,Math.min(1,1-(v-4)*.048)),speed:v,fade:gm.fade?Math.max(1.1,Math.min(2.4,10/v)):0,dark:gm.dark?160+28*v:0,id:spec.form,gim:spec.gim||null,name:f.name,label:f.name+(spec.gim?' × '+spec.gim.split('+').map(k=>GIMMICKS[k].label).join('＋'):'')});}
const SECTIONS=COURSES.map(makeSec);
const DEF={seed:7,inkMax:1000,coin:320,inkCool:.5,reach:400,refill:true,regenMul:1,diffMul:1,abyss:520,ceil:420,pitDepth:170,endless:false};
const HIT=12,BODY=22,SPR=22,WALL_H=26;
const clamp=(v,a,b)=>v<a?a:v>b?b:v, lerp=(a,b,t)=>a+(b-a)*t;
function rng(seed){return()=>{seed|=0;seed=seed+0x6D2B79F5|0;let t=Math.imul(seed^seed>>>15,1|seed);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296;};}

// section list: story = templates in order; endless = story order once, then shuffled & harder
function sectionList(cfg,r){
 const out=[];let x=0;const push=sp=>{const s=Object.assign(makeSec(sp),{x0:x});out.push(s);x+=s.len;};
 if(cfg.endless){ // only combinations and settings that have a recorded clear as a stage
  let pf=null;for(let k=0;k<100;k++){let i=k;if(k>1)for(let q=0;q<5;q++){i=k<NORMAL?Math.max(0,Math.min(NORMAL-1,Math.round(k*.9+(r()-.35)*7))):NORMAL-20+Math.floor(r()*20);if(COURSES[i].form!==pf)break;}pf=COURSES[i].form;const sp=COURSES[i];
   push(Object.assign({},sp,{len:Math.round(sp.len*.5/20)*20}));}
 }else push(cfg.courseSpec||COURSES[Math.max(0,Math.min(COURSES.length-1,cfg.stage||0))]);
 return out;
}
function buildCourse(cfg){
 const st=cfg.stage||0,sp0=cfg.courseSpec||(cfg.endless?null:COURSES[st]),key=sp0&&sp0.key!=null?sp0.key:legacyKey(st);   // stable layout per stage even when stages are added
 const r=rng(cfg.seed+key*7919),spikes=[],coins=[],cps=[],pits=[],guide=[],waters=[];let gy=0;
 const secs=sectionList(cfg,rng(cfg.seed*31+5));
 const goal=cfg.endless?Infinity:secs[secs.length-1].x0+secs[secs.length-1].len;
 const end=secs[secs.length-1].x0+secs[secs.length-1].len;
 const gate=(x,cy,gap,top,bot)=>{for(let y=cy-gap/2;y>=top;y-=40)spikes.push({x,y,r:SPR});for(let y=cy+gap/2;y<=bot;y+=40)spikes.push({x,y,r:SPR});};
 guide.push({x:-600,y:0});
 for(let z=0;z<secs.length;z++){
  const f=secs[z],d=f.diff,x0=f.x0,x1=x0+f.len;let water=null;
  cps.push({x:x0,y:gy});guide.push({x:x0,y:gy});
  if(f.water){water={x0,x1:z===secs.length-1?end+600:x1,surface:gy-240,floor:gy+400};waters.push(water);}
  const ms=M.tan(f.planSteep)*(f.tight?.15:.3);
  const pp=(f.pits||[]).map(([fr,w,dp,big])=>({at:x0+f.len*fr,w:w*(cfg.pitMul||1),dp:dp||cfg.pitDepth,big:!!big}));
  let x=x0+(z===0?520:Math.max(420,100*(f.hop?5:(f.minS+f.minS2)/2))),lastCoin=x0;const vv=(f.hop?5:(f.minS+f.minS2)/2)*60,COIN_MIN=3.2*vv,COIN_MAX=5.5*vv;   // one bottle every 3-5.5 seconds of travel
  let slot=0;
  while(x<x1-150){
   const t=(x-x0)/f.len,sp=lerp(d.sp[0],d.sp[1],t)/cfg.diffMul;
   const pit=pp.find(p=>!p.done&&x>=p.at-sp*.6);
   if(pit){pit.done=true;const px=Math.max(x,pit.at);
    // no obstacle slots exist around a pit, so make sure a bottle sits at the start of the run-up when one is due
    if(px-lastCoin>COIN_MIN*.6){const bx=px-(pit.big?600:230);if(bx>lastCoin+200){coins.push({x:bx,y:gy});lastCoin=bx;}}
    pits.push({x0:px,x1:px+pit.w,y:gy,dp:pit.dp,big:pit.big});guide.push({x:px,y:gy});gy+=30;guide.push({x:px+pit.w,y:gy});
    x=px+pit.w+260+28*(f.minS+f.minS2)/2;continue;}
   const nextPit=pp.find(p=>!p.done);if(nextPit&&x>nextPit.at-(nextPit.big?600:230)){x=nextPit.at;continue;}
   gy+=clamp((r()-.42)*sp*ms*1.4,-sp*ms,sp*ms);
   gy=water?clamp(gy,water.surface+90,water.floor-90):clamp(gy,-900,2000);
   guide.push({x,y:gy});
   const u0=r(),nth=slot++,u=z>0&&nth<3?1:u0;   // endless: a new section opens with a bottle on the road and no full gate for its first few obstacles
   const since=x-lastCoin,canCoin=since>=COIN_MIN,mustCoin=since>=COIN_MAX,v2=r(),v3=r(),v4=r();
   if(u<d.gate){const gp=lerp(d.gap[0],d.gap[1],t);
    gate(x,gy,gp,water?water.surface-10:gy-700,water?water.floor+10:gy+760);
    if(mustCoin){coins.push({x,y:gy});lastCoin=x;}}
   else if(u<d.gate+(1-d.gate)*(1-d.coin)&&!mustCoin){spikes.push({x,y:gy,r:SPR});if(v2<.5&&canCoin){coins.push({x:x+(v3-.5)*50,y:gy+(v4<.5?-110:115)});lastCoin=x;}}
   else if(canCoin||(z>0&&nth===0)){coins.push({x,y:gy});lastCoin=x;}
   else spikes.push({x,y:gy,r:SPR});
   x+=Math.max(sp,27*(f.hop?5:(f.minS+f.minS2)/2))*(.85+r()*.3);  // never less than ~0.45s of travel between obstacles
  }
 }
 guide.push({x:end+600,y:gy});
 spikes.sort((a,b)=>a.x-b.x);guide.sort((a,b)=>a.x-b.x);
 const step=40,abyss=[];let gi=0;
 const gAt=x=>{while(gi<guide.length-2&&guide[gi+1].x<x)gi++;const p=guide[gi],q=guide[gi+1];if(x<=p.x)return p.y;return p.y+(q.y-p.y)*clamp((x-p.x)/((q.x-p.x)||1),0,1);};
 const raw=[];for(let x=-600-6*step;x<=end+600+6*step;x+=step)raw.push(gAt(x));
 for(let i=6;i<raw.length-6;i++){let s=0;for(let k=-6;k<=6;k++)s+=raw[i+k];abyss.push(s/13);}
 return{secs,goal,end,spikes,coins,waters,cps,pits,guide,abyss,abyssStep:step,abyssX0:-600};
}
// moving spikes bob up and down; each column moves together
function spikeY(c,s,t){const f=c.secs[zoneAt(c,s.x)];return f.move?s.y+M.sin(t*1.3+s.x*.013)*45:s.y;}
function zoneAt(c,x){const s=c.secs;let lo=0,hi=s.length-1;while(lo<hi){const m=(lo+hi+1)>>1;if(s[m].x0<=x)lo=m;else hi=m-1;}return lo;}
function guideAt(G,x){if(x<=G[0].x)return G[0].y;for(let i=1;i<G.length;i++)if(x<=G[i].x){const p=G[i-1],q=G[i];return p.y+(q.y-p.y)*((x-p.x)/((q.x-p.x)||1));}return G[G.length-1].y;}
function pitAt(c,x){for(const p of c.pits)if(x>=p.x0&&x<=p.x1)return p;return null;}
function waterAt(c,x){for(const w of c.waters)if(x>=w.x0&&x<w.x1)return w;return null;}
// narrow-tunnel stages: ceiling and floor close in, easing in over the first stretch of the section
function tightAt(c,x){const z=zoneAt(c,x),f=c.secs[z];if(!f.tight)return 0;if(z>0&&c.secs[z-1].tight)return 1;return clamp((x-f.x0)/420,0,1);}
function floorAt(c,x,cfg){
 const p=pitAt(c,x);if(p)return p.y+p.dp;
 const w=waterAt(c,x);if(w)return w.floor;
 const i=(x-c.abyssX0)/c.abyssStep,i0=clamp(Math.floor(i),0,c.abyss.length-1),i1=Math.min(i0+1,c.abyss.length-1),t=clamp(i-i0,0,1);
 return lerp(c.abyss[i0],c.abyss[i1],t)+lerp(cfg?cfg.abyss:DEF.abyss,270,tightAt(c,x));
}

// y above which the runner's head hits the spiked ceiling
function ceilAt(c,x,cfg){
 const w=waterAt(c,x);if(w)return -Infinity;
 const i=(x-c.abyssX0)/c.abyssStep,i0=clamp(Math.floor(i),0,c.abyss.length-1),i1=Math.min(i0+1,c.abyss.length-1),t=clamp(i-i0,0,1);
 return lerp(c.abyss[i0],c.abyss[i1],t)-lerp(cfg?cfg.ceil:DEF.ceil,230,tightAt(c,x));
}
function addSeg(g,x1,y1,x2,y2){
 const dy=y2-y1,dir=Math.sign(dy);
 if(x2<x1){[x1,x2]=[x2,x1];[y1,y2]=[y2,y1];}
 const a=M.atan2(y2-y1,(x2-x1)||1e-6),f=g.c.secs[zoneAt(g.c,x1)];
 const s={ax:x1,ay:y1,bx:x2,by:y2,a,born:g.t,fade:f.fade||0};
 // a wall = a run of steep pieces going the same vertical way, at least WALL_H tall
 if(Math.abs(a)>1.1){const p=g.prevSeg;s.chain=(p&&p.chain&&p.dir===dir)?p.chain:{h:0};s.chain.h+=Math.abs(dy);s.dir=dir;}
 g.prevSeg=s;g.segs.push(s);return s;}

function newGame(opt,zone){
 const cfg=Object.assign({},DEF,opt||{});zone=zone||0;
 const c=cfg.course||buildCourse(cfg),cp=c.cps[zone];
 const g={cfg,c,segs:[],t:0,frame:0,ink:cfg.inkMax*(c.secs[zone].inkMul||1),inkUsed:0,last:null,over:null,
  startZone:zone,zone,inkLock:0,events:[],coinsTaken:new Set(),
  R:{x:zone?cp.x+40:cp.x-260,y:cp.y,vx:0,vy:0,sp:c.secs[zone].minS,seg:null,ph:0,air:0,blocked:0,a:0}};
 addSeg(g,g.R.x-400,cp.y,g.R.x+140,cp.y);g.segs[0].fade=0;g.R.seg=g.segs[0];g.prevSeg=null;
 return g;
}
const yAt=(s,x)=>s.ay+(s.by-s.ay)*((x-s.ax)/((s.bx-s.ax)||1));
// a line is a wall when it climbs too steeply or is nearly vertical; any downhill can be ridden
const isWall=(s,steep)=>s.a<-steep||Math.abs(s.a)>1.48;
function groundAt(g,x,yRef,up,down,steep){let best=null;
 for(const s of g.segs){if(isWall(s,steep)||x<s.ax||x>s.bx)continue;const y=yAt(s,x);
  if(y>=yRef-up&&y<=yRef+down&&(!best||y<best.y))best={y,s};}return best;}
// any drawn line that crosses the body (above the step-up window) blocks it, whatever its angle
function wallHit(g,ox,nx,y,stepUp,steep,air){
 const top=y-50;let hit=null;
 for(const s of g.segs){if(s.bx<ox+5||s.ax>nx+7)continue;const wall=isWall(s,steep);if(air&&!wall)continue;
  // gentle bumps are climbed up to stepUp; a real wall only needs to be above the ankle
  const bot=y-(wall&&!air?12:stepUp)-2;if(bot<=top)continue;
  const sy0=Math.min(s.ay,s.by),sy1=Math.max(s.ay,s.by),lo=Math.max(sy0,top),hi=Math.min(sy1,bot);if(lo>hi)continue;
  if(wall&&!air&&(!s.chain||s.chain.h<24))continue;   // tiny jitters in a stroke are not walls
  let xm;if(Math.abs(s.by-s.ay)<1e-6)xm=s.ax;else{const xAtY=yy=>s.ax+(s.bx-s.ax)*((yy-s.ay)/(s.by-s.ay));xm=Math.min(xAtY(lo),xAtY(hi));}
  if(xm>ox+6-.01&&xm<=nx+6&&(hit===null||xm<hit))hit=xm;}
 return hit;}
function bonk(g){const R=g.R;R.blocked++;R.bonkT=(R.bonkT||[]).filter(t=>g.t-t<4);R.bonkT.push(g.t);g.events.push({type:'bonk',t:g.t});if(R.bonkT.length>=7)end(g,false,'壁で動けなくなった…');}
function inkCap(g){const f=g.c.secs[form(g)];return g.cfg.inkMax*(f.inkMul||1);}
function form(g){return Math.max(zoneAt(g.c,g.R.x),g.startZone);}
// how far ahead the pen may draw: at least ~1 second of travel
function reachOf(g){return g.c.secs[form(g)].reach||g.cfg.reach;}
function penAllowed(g,x){return x>=g.R.x-40&&x<=g.R.x+reachOf(g)&&!pitAt(g.c,x);}
// pogo bounces off the line: downhill = long, low and fast; uphill = high and slow
function hop(R,f,a){const V0=M.hypot(f.hop.vx,f.hop.vy),phi=clamp(M.atan2(f.hop.vx,f.hop.vy)+a*.9,.14,1.22),V=V0*(1+.25*M.sin(a))*(f.ice?1.15:1);
 R.vx=V*M.sin(phi);R.vy=-V*M.cos(phi);R.seg=null;R.air=0;R.sp=R.vx;}

function step(g,pen){
 if(g.over)return;
 const cfg=g.cfg,R=g.R,fi=form(g),f=g.c.secs[fi];
 if(fi!==g.zone){g.zone=fi;if(cfg.refill)g.ink=cfg.inkMax*(f.inkMul||1);g.events.push({type:'form',z:fi,t:g.t});}
 if(g.inkLock>0)g.inkLock--;
 if(pen){const ok=penAllowed(g,pen.x)&&g.ink>0&&!g.inkLock;pen.ok=ok;
  if(!ok){g.last=null;g.prevSeg=null;}else if(!g.last){g.last={x:pen.x,y:pen.y};g.prevSeg=null;}
  else{const d=M.hypot(pen.x-g.last.x,pen.y-g.last.y);
   if(d>=6){if(g.ink>=d){addSeg(g,g.last.x,g.last.y,pen.x,pen.y);g.ink-=d;g.inkUsed+=d;g.last={x:pen.x,y:pen.y};}
    else if(g.ink>=3){const t=g.ink/d,ex=g.last.x+(pen.x-g.last.x)*t,ey=g.last.y+(pen.y-g.last.y)*t;addSeg(g,g.last.x,g.last.y,ex,ey);g.inkUsed+=g.ink;g.ink=0;g.last={x:ex,y:ey};
     if(cfg.inkCool>0){g.inkLock=Math.round(cfg.inkCool*60);g.events.push({type:'inkout',t:g.t});}}}}}
 else{g.last=null;g.prevSeg=null;}
 if(g.frame%3===0){const t=g.t;let rm=false;for(const s of g.segs)if(s.fade&&t-s.born>s.fade){s.dead=true;rm=true;}
  if(rm){g.segs=g.segs.filter(s=>!s.dead);if(R.seg&&R.seg.dead){R.seg=null;R.vx=R.sp*M.cos(R.a);R.vy=R.sp*M.sin(R.a);R.air=0;}}}
 const tz=clamp((R.x-f.x0)/f.len,0,1),minS=lerp(f.minS,f.minS2,tz),px=R.x;
 const W=waterAt(g.c,R.x),inW=!!W;
 if(R.seg&&f.hop)hop(R,f,R.seg.a);
 if(R.seg){
  const a=R.seg.a;R.a=a;
  // ice: no grip at all - slopes change speed hard and the speed stays; normal lines grip and settle back to cruising speed
  if(f.ice){R.sp+=f.g*M.sin(a)*Math.max(f.acc,.7)*2.4;R.sp=clamp(R.sp,minS*.45,f.maxS*1.5);}
  else{R.sp+=f.g*M.sin(a)*f.acc;R.sp-=(R.sp-minS)*.012;R.sp=clamp(R.sp,minS,f.maxS);}
  let nx=R.x+R.sp*M.cos(a),ny=R.y+R.sp*M.sin(a);const su=28+R.sp*.6;  // bumps up to about waist height are simply climbed
  const w=wallHit(g,R.x,nx,R.y,su,f.steep);
  if(w!==null){R.x=Math.max(R.x,w-7);return end(g,false,'壁に激突…');}
  else{const gr=groundAt(g,nx,ny,su,6+R.sp*.6,f.steep);
   if(gr){R.x=nx;R.y=gr.y;R.seg=gr.s;}
   else{R.vx=R.sp*M.cos(a);R.vy=R.sp*M.sin(a);R.x=nx;R.y=ny;R.seg=null;R.air=0;}}
  R.ph+=R.sp*.11;
 }else{
  if(inW){R.vy=Math.min(f.sink||3,R.vy+(f.water?f.g:.12));R.vx=clamp(R.vx*.97+minS*.03,minS*.6,f.maxS);}
  else{R.vy=Math.min(22,R.vy+f.g);if(!f.hop&&R.vx<minS*.5)R.vx+=.15;}
  const ox=R.x,oy=R.y;let nx=R.x+R.vx;
  const w=wallHit(g,ox,nx,oy,R.vy>0?26+R.vy:14,f.steep,true);
  if(w!==null){R.x=Math.max(ox,w-7);return end(g,false,'壁に激突…');}
  R.x=nx;R.y+=R.vy;R.air++;R.ph+=inW?.18:.05;
  let land=null;
  for(const s of g.segs){if(isWall(s,f.steep)||s.bx<ox||s.ax>R.x)continue;
   const xc=clamp(R.x,s.ax,s.bx),xp=clamp(ox,s.ax,s.bx),yn=yAt(s,xc),yp=yAt(s,xp);
   if(oy<=yp+(R.vy>=0?12:2)&&R.y>=yn&&(!land||yn<land.y))land={y:yn,s};}
  if(land){const a=land.s.a;R.seg=land.s;R.y=land.y;R.a=a;R.sp=clamp(R.vx*M.cos(a)+R.vy*M.sin(a),minS,f.maxS);}
  if(R.air>360)return end(g,false,'落ちた…');
 }
 if(inW&&R.y<W.surface){R.y=W.surface;if(R.seg){R.vx=R.sp;R.seg=null;}R.vy=Math.max(0,R.vy);}
 if(R.y-50<ceilAt(g.c,R.x,cfg))return end(g,false,'天井のトゲに刺さった…');
 if(R.y>floorAt(g.c,R.x,cfg))return end(g,false,inW?'海の底に沈んだ…':pitAt(g.c,R.x)?'トゲの谷に落ちた…':'奈落に落ちた…');
 const cap=cfg.inkMax*(f.inkMul||1);g.ink=Math.min(cap,g.ink+Math.max(0,R.x-px)*f.regen*cfg.regenMul);
 const cx=R.x,cy=R.y-BODY,sp=g.c.spikes;
 let lo=0,hi=sp.length;while(lo<hi){const m=(lo+hi)>>1;if(sp[m].x<cx-40)lo=m+1;else hi=m;}
 for(let i=lo;i<sp.length&&sp[i].x<=cx+40;i++){const s=sp[i];
  if(M.hypot(s.x-cx,spikeY(g.c,s,g.t)-cy)<s.r+HIT)return end(g,false,inW?'ウニに刺さった…':'トゲに刺さった…');}
 const cs=g.c.coins;for(let i=0;i<cs.length;i++){if(g.coinsTaken.has(i))continue;const c=cs[i];
  if(Math.abs(c.x-cx)<34&&M.hypot(c.x-cx,c.y-cy)<34){g.coinsTaken.add(i);g.inkLock=0;g.ink=cap;g.events.push({type:'coin',t:g.t});}}
 if(g.frame%30===0)g.segs=g.segs.filter(s=>s.bx>R.x-1100||s===R.seg);
 g.t+=1/60;g.frame++;
 if(R.x>=g.c.goal)return end(g,true);
}
function end(g,win,why){g.over={win,why,x:g.R.x,zone:form(g),t:g.t};}
return{M,tightAt,tierOf,TARGET,NORMAL,EX_PLAN,reachOf,SECTIONS,COURSES,courseSpec,COURSE_PLAN,FORMS,GIMMICKS,DEF,spikeY,inkCap,newGame,step,zoneAt,buildCourse,yAt,clamp,lerp,rng,HIT,BODY,floorAt,ceilAt,pitAt,waterAt,penAllowed,guideAt,form};
})();
if(typeof module!=='undefined')module.exports=LD;
