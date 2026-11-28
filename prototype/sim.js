// Headless simulation: human-like bots play the game engine.
const LD=require('./engine.js');
const {SECTIONS,clamp}=LD;

const ARCH={
 beginner:{name:'初心者',    vision:260,replan:20,lead:140,finger:20,wob:9, wobF:.22,liftP:.004,liftDur:[6,16],margin:6, marginSd:10,slopeUse:.55,inkW:.2,upW:.3,downW:0,  coinW:15, fadeAware:0,  mistake:.004,gapSkill:.2,react:20,landErr:30},
 careful: {name:'慎重派',    vision:380,replan:10,lead:200,finger:28,wob:5, wobF:.2, liftP:.001,liftDur:[4,8], margin:20,marginSd:5, slopeUse:.45,inkW:.6,upW:.2,downW:0,  coinW:40, fadeAware:.6, mistake:.001,gapSkill:.6,react:10,landErr:12},
 speedy:  {name:'スピード狂',vision:340,replan:8, lead:260,finger:36,wob:6, wobF:.3, liftP:.002,liftDur:[3,8], margin:8, marginSd:6, slopeUse:.7, inkW:.4,upW:1.2,downW:.8,coinW:20, fadeAware:.5, mistake:.002,gapSkill:.9,react:8, landErr:15},
 thrifty: {name:'ケチ',      vision:380,replan:10,lead:220,finger:30,wob:4, wobF:.2, liftP:.001,liftDur:[3,6], margin:13,marginSd:5, slopeUse:.5, inkW:2.5,upW:.2,downW:0, coinW:120,fadeAware:.6, mistake:.0015,gapSkill:.6,react:10,landErr:12},
 sloppy:  {name:'うねうね',  vision:320,replan:12,lead:170,finger:26,wob:12,wobF:.3,liftP:.003,liftDur:[4,12],margin:14,marginSd:8, slopeUse:.5, inkW:.3,upW:.3,downW:0,  coinW:30, fadeAware:.4, mistake:.002,gapSkill:.5,react:12,landErr:20},
 expert:  {name:'上級者',    vision:400,replan:6, lead:320,finger:42,wob:4, wobF:.2, liftP:.0005,liftDur:[3,5],margin:15,marginSd:3, slopeUse:.6, inkW:.8,upW:.4,downW:.2,coinW:60, fadeAware:.7, mistake:.0005,gapSkill:.95,react:5,landErr:6},
};
// the rival plays like a person saving ink: it lifts the pen on safe stretches and lets the runner fly a short gap
ARCH.rival=Object.assign({},ARCH.expert,{name:'ライバル',gapP:.03});
function gauss(r){return Math.sqrt(-2*Math.log(r()+1e-9))*Math.cos(2*Math.PI*r());}

function plan(g,a,ax,ay,margin,maxX,vision){
 const dx=16,dy=8,L=55,NL=2*L+1;
 const N=Math.max(1,Math.min(Math.ceil(vision/dx),Math.floor((maxX-ax)/dx)));
 const sp=g.c.spikes,coins=g.c.coins,lowInk=g.ink<g.cfg.inkMax*.35;
 let cost=new Float64Array(NL).fill(Infinity);cost[L]=0;const back=[];
 const clr=LD.HIT+22+margin;
 let si=0;while(si<sp.length&&sp[si].x<ax-60)si++;
 for(let i=1;i<=N;i++){
  const x=ax+i*dx,fi=Math.max(LD.zoneAt(g.c,x),g.startZone),f=g.c.secs[fi];
  const k=Math.max(1,Math.floor(Math.tan(f.planSteep||f.steep)*a.slopeUse*dx/dy));
  const W=LD.waterAt(g.c,x),inW=!!W,H=f.hop?f.hop.vy*f.hop.vy/(2*f.g):0,fl=LD.floorAt(g.c,x,g.cfg);
  const tp=g.t+(x-g.R.x)/(Math.max(2,g.R.sp*Math.cos(g.R.a||0))*60);
  const nextPit=g.c.pits.find(p=>p.x0>x&&p.x0-x<900);
  const near=[];for(let j=si;j<sp.length&&sp[j].x<x+clr+8;j++)if(sp[j].x>x-clr-8)near.push(sp[j]);
  const nc=[];for(let j=0;j<coins.length;j++){const c=coins[j];if(!g.coinsTaken.has(j)&&Math.abs(c.x-x)<20)nc.push(c);}
  const cell=new Float64Array(NL);
  for(let b=0;b<NL;b++){const y=ay+(b-L)*dy,cy=y-LD.BODY;let c=0;
   for(const s of near){const sy=f.move?LD.spikeY(g.c,s,tp):s.y,yy=clamp(sy,cy-H,cy);const d=Math.hypot(s.x-x,sy-yy);if(d<clr)c+=1e6;else if(d<clr+18)c+=40;}
   if(inW&&(y<W.surface+30||y>W.floor-50))c+=1e6;
   if(y>fl-60)c+=1e6;
   if(nextPit&&y>nextPit.y+10)c+=(y-nextPit.y-10)*.6;   // a pit is coming: get up to its level so there is room for the run-up
   if(y-50-H<LD.ceilAt(g.c,x,g.cfg)+30)c+=1e6;
   for(const cn of nc)if(Math.hypot(cn.x-x,cn.y-cy)<28)c-=a.coinW*(lowInk?3:1);
   cell[b]=c;}
  const nb=new Float64Array(NL).fill(Infinity),bk=new Int16Array(NL);
  for(let b=0;b<NL;b++){let best=Infinity,bi=-1;
   for(let d=-k;d<=k;d++){const p=b-d;if(p<0||p>=NL||cost[p]===Infinity)continue;
    const vy=d*dy,t=cost[p]+a.inkW*Math.hypot(dx,vy)+(vy<0?-vy*a.upW:0)-(vy>0?vy*a.downW:0)+Math.abs(d)*.5;
    if(t<best){best=t;bi=p;}}
   nb[b]=best+cell[b];bk[b]=bi;}
  cost=nb;back.push(bk);
 }
 let b=0,bv=Infinity;for(let j=0;j<NL;j++)if(cost[j]<bv){bv=cost[j];b=j;}
 const ys=new Array(N+1);ys[N]=b;for(let i=N;i>=1;i--){b=back[i-1][b];ys[i-1]=b;}
 let pts=ys.map((lv,i)=>({x:ax+i*dx,y:ay+(lv-L)*dy}));
 for(let pass=0;pass<2;pass++){const q=pts.map(p=>({...p}));for(let i=1;i<pts.length-1;i++)q[i].y=(pts[i-1].y+pts[i].y*2+pts[i+1].y)/4;pts=q;}
 return{pts};
}
function planY(pl,x){const p=pl.pts;if(!p.length)return 0;if(x<=p[0].x)return p[0].y;for(let i=1;i<p.length;i++)if(x<=p[i].x){const t=(x-p[i-1].x)/((p[i].x-p[i-1].x)||1);return p[i-1].y+(p[i].y-p[i-1].y)*t;}return p[p.length-1].y;}
function line(x0,y0,x1,slope){const pts=[];for(let x=x0;x<=x1+.1;x+=8)pts.push({x,y:y0+(x-x0)*slope});if(pts.length<2)pts.push({x:x1+1,y:y0});return{pts};}
function approach(g,a,f,ax,ay,x0){
 if(x0-ax<16)return line(ax,ay,ax+16,0);
 const P=g.c.pits.find(p=>p.x0>=x0-5),yt=P?P.y+P.dp-150:ay;
 if(P&&P.big&&!f.hop){ // long steep run-up, then a kicker
  const D=x0-ax,Lr=Math.min(120,D*.3),xr=x0-Lr,su=-.62,yr=Math.min(ay+1.0*(xr-ax),yt-su*Lr+120);const pts=[];
  for(let x=ax;x<=x0;x+=8)pts.push({x,y:x<xr?ay+(yr-ay)*((x-ax)/((xr-ax)||1)):yr+su*(x-xr)});return{pts};}
 if(f.hop){const sd=Math.min(P&&P.big?1.1:.8,Math.tan(f.planSteep||f.steep)*a.slopeUse*.7);return line(ax,ay,x0,Math.min(sd,Math.max(0,(yt-ay)/((x0-ax)||1))+.2));}
 const D=x0-ax,Lr=Math.min(110,D*.4),ms=Math.tan(f.planSteep||f.steep)*a.slopeUse,sd=Math.min(1,ms*.9),su=-Math.tan(Math.min(f.steep*.55,.6));
 const xr=x0-Lr;let yr=Math.min(ay+sd*(xr-ax),yt-su*Lr);
 yr=Math.max(yr,ay-ms*(xr-ax));
 const pts=[];for(let x=ax;x<=x0;x+=8)pts.push({x,y:x<xr?ay+(yr-ay)*((x-ax)/((xr-ax)||1)):yr+su*(x-xr)});
 return{pts};
}
function makeBot(a,r){return{a,r,pen:null,lift:0,plan:null,next:0,t:0,p1:r()*6,p2:r()*6,margin:a.margin,pit:null,mode:null,seen:0};}
function botFrame(bot,g){
 const a=bot.a,r=bot.r,R=g.R,fi=Math.max(LD.zoneAt(g.c,R.x),g.startZone),f=g.c.secs[fi];bot.t++;
 const vision=f.dark?Math.min(a.vision,f.dark+30):a.vision;
 let lead=Math.min(a.lead,LD.reachOf(g)-15,vision);
 if(f.fade&&a.fadeAware>0)lead=Math.min(lead,Math.max(70,R.sp*Math.cos(R.a||0)*f.fade*60*a.fadeAware));
 if(g.cfg.inkCool>0&&g.ink<LD.inkCap(g)*.3)lead=Math.min(lead,90+R.sp*6);   // low on ink: draw only just ahead, waste nothing
 const tx=R.x+lead;
 const P=g.c.pits.find(p=>p.x1>R.x-5);
 let limitX=Infinity;
 if(P&&P.x0-R.x<700){
  if(bot.pit!==P){bot.pit=P;bot.mode=null;}
  if(R.x<P.x0){limitX=P.x0-3;}
  else if(bot.mode!=='land'&&bot.mode!=='done'){
   if(bot.mode!=='fly'){bot.mode='fly';bot.seen=bot.t;}
   if(bot.t-bot.seen<a.react)return null;
   let x=R.x,y=R.y,vx=R.vx,vy=R.vy,n=0;
   while(x<P.x1+6&&n<400){vy=Math.min(22,vy+f.g);x+=Math.max(vx,.1);y+=vy;n++;}
   const yl=y+14+Math.abs(gauss(r))*a.landErr*.5+gauss(r)*a.landErr*.3,sl=Math.min(vy/Math.max(vx,.1),Math.tan(f.planSteep||f.steep)*a.slopeUse);
   bot.plan=line(P.x1+6,yl,P.x1+120,Math.max(0,sl*.7));bot.next=bot.t+999;bot.mode='land';
   bot.pen={x:P.x1+6,y:yl};return{x:bot.pen.x,y:bot.pen.y};
  }
 }
 if(R.blocked>(bot.seenBonk||0)){bot.seenBonk=R.blocked;bot.bonkAt=bot.t;}
 if(bot.bonkAt&&bot.t-bot.bonkAt===a.react&&bot.mode!=='unstuck'){bot.mode='unstuck';bot.plan=line(R.x-35,R.y+4,R.x+220,-Math.min(.7,Math.tan(f.planSteep||f.steep)*.5));bot.next=bot.t+9999;bot.pen={x:R.x-35,y:R.y+4};return{x:bot.pen.x,y:bot.pen.y};}
 if(bot.mode==='unstuck'&&(!bot.plan||bot.pen.x>=bot.plan.pts[bot.plan.pts.length-1].x-10)){bot.mode=null;bot.plan=null;}
 if(bot.lift>0){bot.lift--;if(bot.lift===0&&bot.pen){bot.pen.x=Math.min(bot.pen.x-15+gauss(r)*a.landErr*.5,limitX);bot.pen.y+=gauss(r)*a.landErr*.25;bot.retouch=true;}return null;}
 if(a.gapP&&!bot.mode&&R.seg&&!f.hop&&!f.fade&&bot.pen&&g.last&&r()<a.gapP){
  const px=bot.pen.x,clear=!g.c.spikes.some(q=>q.x>px-40&&q.x<px+330)&&!g.c.pits.some(q=>q.x0>px-50&&q.x0<px+600);
  if(clear){const gap=60+r()*50,fr=gap/Math.max(3,R.sp),drop=.5*f.g*fr*fr;bot.pen={x:px+gap+15,y:bot.pen.y+drop+8};bot.plan=null;bot.lift=2;return null;}
 }
 if(bot.mode!=='appr'&&r()<a.liftP){bot.lift=Math.round(a.liftDur[0]+r()*(a.liftDur[1]-a.liftDur[0]));return null;}
 if(!bot.pen||bot.pen.x<R.x-30){
  bot.pen={x:Math.max(R.x+25,bot.pen?bot.pen.x:-1e9),y:R.seg?R.y:R.y+Math.max(0,R.vy)*4+10};if(bot.mode!=='land')bot.plan=null;
 }
 if(bot.retouch){bot.retouch=false;if(bot.mode!=='land'&&bot.mode!=='appr')bot.plan=null;return{x:bot.pen.x,y:bot.pen.y};}
 const ax=g.last?g.last.x:bot.pen.x,ay=g.last?g.last.y:bot.pen.y;
 if(bot.mode==='land'&&bot.plan&&bot.pen.x>=bot.plan.pts[bot.plan.pts.length-1].x-10){bot.mode='done';bot.next=0;}
 if(limitX<Infinity&&bot.mode!=='appr'&&limitX-ax<(P&&P.big?560:260)){
  bot.mode='appr';bot.plan=r()<a.gapSkill?approach(g,a,f,ax,ay,limitX):line(ax,ay,limitX,0);bot.next=bot.t+9999;
 }
 if((!bot.plan)||bot.mode!=='appr'&&bot.mode!=='land'&&bot.mode!=='unstuck'&&(bot.t>=bot.next||bot.pen.x>bot.plan.pts[bot.plan.pts.length-1].x-20)){
  bot.margin=Math.max(0,a.margin+gauss(r)*a.marginSd);
  if(r()<a.mistake*a.replan)bot.margin=-10;
  bot.plan=plan(g,a,ax,ay,bot.margin,limitX,vision);bot.next=bot.t+a.replan;
 }
 const nx=Math.min(bot.pen.x+clamp(tx-bot.pen.x,0,a.finger),limitX);
 let ny=(bot.plan.pts.length?planY(bot.plan,nx):bot.pen.y)+a.wob*(Math.sin(bot.t*a.wobF+bot.p1)*.6+Math.sin(bot.t*a.wobF*2.3+bot.p2)*.4);
 const dyMax=a.finger*1.2;ny=clamp(ny,bot.pen.y-dyMax,bot.pen.y+dyMax);
 bot.pen.x=nx;bot.pen.y=ny;
 return{x:nx,y:ny};
}
function run(archKey,seedRun,cfg,zone,sectionOnly){
 const a=ARCH[archKey],r=LD.rng(seedRun*7919+archKey.length*31+(zone||0)*101);
 const g=LD.newGame(cfg,zone),bot=makeBot(a,r);let inkOut=0;
 for(let i=0;i<60*300&&!g.over;i++){
  const pen=botFrame(bot,g);if(pen&&g.ink<3)inkOut++;
  LD.step(g,pen);
  if(sectionOnly&&g.zone>zone)return{win:true,zone,t:g.t,inkOut};
 }
 if(!g.over)g.over={win:false,why:'時間切れ',zone:LD.zoneAt(g.c,g.R.x)};
 return{win:g.over.win,why:g.over.why,zone:g.over.zone,x:g.R.x,t:g.t,inkOut};
}
function report(cfg,N,keys,full){
 const out={};
 for(const k of keys){
  const sec=[],why={};
  for(let z=0;z<SECTIONS.length;z++){let w=0,io=0;
   for(let s=0;s<N;s++){const res=run(k,s+1000,Object.assign({},cfg,{seed:(cfg.seed||7)+s%10}),z,true);if(res.win)w++;else{const key=SECTIONS[z].label+':'+res.why;why[key]=(why[key]||0)+1;}if(res.inkOut>0)io++;}
   sec.push({clear:w/N,inkOut:io/N});}
  let fw=null;if(full){fw=0;for(let s=0;s<full;s++)if(run(k,s,cfg,0,false).win)fw++;fw/=full;}
  out[k]={name:ARCH[k].name,sec,why,full:fw,est:sec.reduce((p,s)=>p*s.clear,1)};
 }
 return out;
}
module.exports={ARCH,run,report,makeBot,botFrame};
if(require.main===module){
 const cfg=JSON.parse(process.argv[2]||'{}'),N=+process.argv[3]||100,keys=(process.argv[4]||Object.keys(ARCH).join(',')).split(','),full=+process.argv[5]||0;
 const rep=report(cfg,N,keys,full);
 if(process.argv[6]==='json'){console.log(JSON.stringify(rep));}
 else for(const k in rep){const o=rep[k];
  console.log(`${o.name.padEnd(6)} 区間: ${o.sec.map((s,i)=>SECTIONS[i].label+(s.clear*100).toFixed(0)+'%'+(s.inkOut>.05?'(ｲﾝｸ切れ'+(s.inkOut*100).toFixed(0)+'%)':'')).join(' ')}  通し推定${(o.est*100).toFixed(1)}%${o.full!==null?' 通し実測'+(o.full*100).toFixed(0)+'%':''}`);
  console.log('   死因:',JSON.stringify(o.why));}
}
