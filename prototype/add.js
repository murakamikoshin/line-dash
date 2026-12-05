// Line Dash add-on: endless lobby + daily ranking, effects, settings, revive, multiplayer (prototype). Loaded before the page script; the page calls __LD_ADD(bridge).
window.__LD_ADD=function(S){with(S){
document.getElementById('result').insertAdjacentHTML('beforebegin',"<div class=\"ov\" id=\"endl\" hidden>\n  <div class=\"card\">\n    <div class=\"row\" style=\"align-items:center\"><h2 style=\"margin:0\">エンドレス</h2><button id=\"endlBack\" class=\"plain\" style=\"flex:0 0 96px;margin:0\">もどる</button></div>\n    <p class=\"sub\" id=\"endlBest\" style=\"margin:6px 0 0\"></p>\n    <button id=\"endlGo\">スタート</button>\n    <div class=\"sub\" style=\"margin-top:12px\">世界ランキング</div>\n    <div id=\"endlTabs\"></div>\n    <div class=\"sub\" id=\"endlMsg\"></div>\n    <ol id=\"endlList\"></ol>\n  </div>\n</div>\n<div class=\"ov\" id=\"mp\" hidden>\n  <div class=\"card\">\n    <div class=\"row\" style=\"align-items:center\"><h2 style=\"margin:0\" id=\"mpTitle\">みんなで遊ぶ</h2><button id=\"mpBack\" class=\"plain\" style=\"flex:0 0 96px;margin:0\">もどる</button></div>\n    <div id=\"mpBody\"></div>\n  </div>\n</div>\n<div class=\"mpc\" id=\"mpc\" hidden></div>\n<div class=\"ov\" id=\"cfg\" hidden>\n  <div class=\"card\">\n    <div class=\"row\" style=\"align-items:center\"><h2 style=\"margin:0\">設定</h2><button id=\"cfgBack\" class=\"plain\" style=\"flex:0 0 96px;margin:0\">もどる</button></div>\n    <div class=\"sub\" style=\"margin-top:10px\">キャラの色</div>\n    <div class=\"sw\" id=\"skins\"></div>\n    <div class=\"sub\" style=\"margin-top:14px\">振動</div>\n    <div class=\"sw\" id=\"vibs\"></div>\n    <div class=\"sub\" style=\"margin-top:14px\">ショップ（アプリ版で買えるようになる）</div>\n    <div class=\"row\"><button class=\"plain\" disabled>広告を消す</button><button class=\"plain\" disabled>EXパック</button></div>\n  </div>\n</div>\n\n");
// ================= endless lobby / settings / multiplayer (prototype) =================
const el=(t,c,x)=>{const e=document.createElement(t);if(c)e.className=c;if(x!=null)e.textContent=x;return e;};
{const h0=hideAll;hideAll=function(){h0();for(const id of['endl','mp','cfg'])$(id).hidden=true;$('mpc').hidden=true;};}

// ---- endless: a new course every day (5:00 JST); ranking has a "today" tab and an "all time" tab ----
const DAY=(()=>{const d=new Date(Date.now()+4*3600e3);return d.getUTCFullYear()*10000+(d.getUTCMonth()+1)*100+d.getUTCDate();})();
let rankTab='day',lastM=0,dayBest=store.get('day',{k:0,m:0});if(dayBest.k!==DAY)dayBest={k:DAY,m:0};
async function rankInto(list,msg){list.innerHTML='';msg.textContent='読み込み中…';const tab=rankTab;
 const timer=setTimeout(()=>{msg.textContent='ランキングにつながらない';},10000);
 try{const [db,user]=await getDb();if(!db){clearTimeout(timer);msg.textContent='ランキングはサインインしているときだけ見られる';return;}
  const me=user?await user.id():null,col=db.collection('endless');let rows;
  if(tab==='day'){let snap;try{snap=await col.where('day','==',DAY).limit(300).get();}catch(e){snap=await col.orderBy('m','desc').limit(300).get();}
   rows=snap.docs.map(d=>({id:d.id,v:d.data()||{}})).filter(r=>r.v.day===DAY).map(r=>({id:r.id,name:r.v.name,m:Number(r.v.dm)||0})).sort((a,b)=>b.m-a.m);}
  else{const snap=await col.orderBy('m','desc').limit(20).get();rows=snap.docs.map(d=>{const v=d.data()||{};return{id:d.id,name:v.name,m:Number(v.m)||0};});}
  clearTimeout(timer);if(tab!==rankTab)return;
  const at=rows.findIndex(r=>r.id===me);msg.textContent=!rows.length?(tab==='day'?'今日はまだ誰も登録してない':'まだ誰も登録してない'):tab==='day'&&at>=0?'あなたは '+(at+1)+'位 / '+rows.length+'人':'';
  rows.slice(0,20).forEach(r=>{const li=el('li',r.id===me?'me':'');li.append(el('span','',String(r.name||'名無し').slice(0,12)),el('span','',r.m+' m'));list.appendChild(li);});
 }catch(e){clearTimeout(timer);msg.textContent='ランキングを読み込めなかった';}}
async function rankSave(name,m){const [db,user]=await getDb();const me=user&&await user.id();if(!db||!me)return false;
 const ref=db.doc('endless/'+me),cur=await ref.get(),d=cur.exists?(cur.data()||{}):{};
 await ref.set({name,m:Math.max(Number(d.m)||0,m),at:Date.now(),day:DAY,dm:d.day===DAY?Math.max(Number(d.dm)||0,m):m});return true;}
function rankTabs(host,list,msg){host.innerHTML='';host.className='row';for(const [k,t] of [['day','今日'],['all','歴代']]){const b=el('button',k===rankTab?'':'plain',t);b.style.minHeight='40px';b.onclick=()=>{rankTab=k;rankTabs(host,list,msg);};host.appendChild(b);}rankInto(list,msg);}
function showEndless(){state='title';if(!g||!g.demo)startDemo();hideAll();$('endl').hidden=false;
 $('endlBest').textContent='今日のコース '+(DAY%10000/100|0)+'/'+DAY%100+'（朝5時に変わる）　今日のベスト '+dayBest.m+' m　/　歴代 '+(bests.endless||0)+' m';rankTabs($('endlTabs'),$('endlList'),$('endlMsg'));}
$('goEndless').onclick=showEndless;$('endlBack').onclick=()=>showTitle();$('endlGo').onclick=()=>start('endless',0);
// result card of an endless run: same two tabs; the score is saved by itself once a nickname has been registered
{const tabs=el('div');tabs.id='resTabs';$('rankMsg').parentNode.insertBefore(tabs,$('rankMsg'));
 $('send').onclick=async()=>{const name=$('nick').value.trim().slice(0,12)||'名無し';store.set('nick',name);const msg=$('rankMsg');
  try{if(await rankSave(name,lastM)){store.set('reg',1);await rankInto($('rankList'),msg);}else msg.textContent='登録できない（サインインが必要）';}
  catch(e){msg.textContent=e&&e.code==='invalid_argument'?'このページでは書き込みできない（閲覧のみの共有）':'登録に失敗した';}};}
function endlessDone(){lastM=Math.max(0,Math.round(g.R.x/10));if(lastM>dayBest.m){dayBest={k:DAY,m:lastM};store.set('day',dayBest);}
 const show=()=>rankTabs($('resTabs'),$('rankList'),$('rankMsg'));
 if(store.get('reg',0)&&store.get('nick',''))rankSave(String(store.get('nick','')).slice(0,12),lastM).then(show,show);else show();}

// ---- feel: pieces fly on a death, confetti on a goal, sparkles and a bar bump on a bottle, a pop on a newly yellow tile ----
const FX={p:[],dead:null,g:null,coins:0,tile:-1,calm:!!(window.matchMedia&&matchMedia('(prefers-reduced-motion: reduce)').matches)};
// vibration: one place to call; the app maps these to real haptics (browsers on iPhone have none)
let vib=store.get('vib',1);
function haptic(ms){if(vib&&navigator.vibrate)try{navigator.vibrate(ms);}catch(e){}}
function fxDeath(){haptic([30,40,60]);if(FX.calm||!g)return;const R=g.R,col=(g!==g2&&SKINS[skin][1])||C.pencil;FX.dead=g;
 for(let i=0;i<16;i++){const a=Math.random()*6.283,v=3+Math.random()*6;FX.p.push({x:R.x,y:R.y-28,vx:Math.cos(a)*v+2,vy:Math.sin(a)*v-3,g:.38,life:38+Math.random()*14,t:0,col,kind:'bar',len:7+Math.random()*9,rot:a,vr:(Math.random()-.5)*.6});}
 FX.p.push({x:R.x,y:R.y-28,vx:0,vy:0,g:0,life:14,t:0,col:C.red,kind:'ring'});}
function fxGoal(){haptic([20,30,20,30,40]);if(FX.calm)return;const cols=[C.coin,C.red,C.ink,'#2563eb','#db2777'],w=innerWidth;
 for(let i=0;i<80;i++)FX.p.push({scr:true,x:Math.random()*w,y:-20-Math.random()*160,vx:(Math.random()-.5)*3,vy:2+Math.random()*4,g:.07,life:120+Math.random()*40,t:0,col:cols[i%cols.length],kind:'flake',len:6+Math.random()*6,rot:Math.random()*6,vr:(Math.random()-.5)*.4});}
function fxBottle(){haptic(12);const bar=$('inkBar');bar.classList.remove('pop');void bar.offsetWidth;bar.classList.add('pop');if(FX.calm)return;const R=g.R;
 for(let i=0;i<10;i++){const a=i/10*6.283;FX.p.push({x:R.x,y:R.y-30,vx:Math.cos(a)*4,vy:Math.sin(a)*4,g:0,life:18,t:0,col:C.ink,kind:'dot',len:4});}}
{const r1=render;render=function(){r1();if(!g)return;
  if(FX.g!==g){FX.g=g;FX.coins=g.coinsTaken?g.coinsTaken.size:0;if(FX.dead&&FX.dead!==g)FX.dead=null;}
  else if(!g.demo&&g.coinsTaken&&g.coinsTaken.size>FX.coins){FX.coins=g.coinsTaken.size;fxBottle();}
  if(!FX.p.length)return;
  ctx.save();ctx.lineCap='round';
  for(const pass of [0,1]){ctx.setTransform(dpr,0,0,dpr,0,0);if(!pass){ctx.scale(zoom,zoom);ctx.translate(-cam.x,-cam.y);}
   for(const q of FX.p){if(!!q.scr!==!!pass)continue;const k=1-q.t/q.life;ctx.globalAlpha=Math.max(0,Math.min(1,k*1.6));
    if(q.kind==='ring'){ctx.strokeStyle=q.col;ctx.lineWidth=5*k+1;ctx.beginPath();ctx.arc(q.x,q.y,10+q.t*5,0,7);ctx.stroke();continue;}
    if(q.kind==='dot'){ctx.fillStyle=q.col;ctx.beginPath();ctx.arc(q.x,q.y,q.len*k+1,0,7);ctx.fill();continue;}
    ctx.save();ctx.translate(q.x,q.y);ctx.rotate(q.rot);
    if(q.kind==='bar'){ctx.strokeStyle=q.col;ctx.lineWidth=4;ctx.beginPath();ctx.moveTo(-q.len/2,0);ctx.lineTo(q.len/2,0);ctx.stroke();}
    else{ctx.fillStyle=q.col;ctx.fillRect(-q.len/2,-q.len/3*Math.cos(q.t*.2+q.rot),q.len,q.len*.66*Math.cos(q.t*.2+q.rot));}
    ctx.restore();}}
  ctx.restore();
  for(const q of FX.p){q.t++;q.x+=q.vx;q.y+=q.vy;q.vy+=q.g;if(q.vr)q.rot+=q.vr;}
  FX.p=FX.p.filter(q=>q.t<q.life);};}

// ---- settings: runner colour (purchases are the app's job: StoreKit) ----
const SKINS=[['くろ',null,'black'],['あお','#2563eb','blue'],['みどり','#15803d','green'],['むらさき','#7c3aed','purple'],['オレンジ','#ea580c','orange'],['ピンク','#db2777','pink']];
let skin=store.get('skin',0),ghosting=false;if(!SKINS[skin])skin=0;
{const d0=drawRunner;drawRunner=function(){if(FX.dead===g&&!ghosting)return;const c=SKINS[skin][1];if(c&&!ghosting&&g!==g2){const pp=C.pencil;C.pencil=c;d0();C.pencil=pp;}else d0();};}
function showCfg(){state='title';if(!g||!g.demo)startDemo();hideAll();$('cfg').hidden=false;const box=$('skins');box.innerHTML='';
 SKINS.forEach(([name,col],i)=>{const b=el('button',i===skin?'on':'');const d=el('i');d.style.background=col||C.pencil;b.append(d,el('span','',name));b.onclick=()=>{skin=i;store.set('skin',i);showCfg();};box.appendChild(b);});
 const vb=$('vibs');vb.innerHTML='';[['オン',1],['オフ',0]].forEach(([t,v])=>{const b=el('button',v===vib?'on':'',t);b.onclick=()=>{vib=v;store.set('vib',v);if(v)haptic(20);showCfg();};vb.appendChild(b);});}
{const b=el('button','plain snd');b.id='goCfg';b.style.right='68px';b.setAttribute('aria-label','設定');
 b.innerHTML='<svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><circle cx="12" cy="12" r="6"/><circle cx="12" cy="12" r="1.6" fill="currentColor"/><path d="M12 2.5v3.5M12 18v3.5M2.5 12H6M18 12h3.5M5.3 5.3l2.5 2.5M16.2 16.2l2.5 2.5M5.3 18.7l2.5-2.5M16.2 7.8l2.5-2.5"/></svg>';
 b.onclick=showCfg;$('title').appendChild(b);$('cfgBack').onclick=()=>showTitle();}

// ---- multiplayer. NET is the only part tied to this page's host: swap it for the app's backend, keep MP ----
// everyone publishes one small state object; the host's object also carries the chosen stage and the round number
const NET={r:null,
 async join(code){try{const lobby=window.claude&&claude.use?await claude.use('room'):null;if(!lobby)return false;this.r=await lobby.join('ld-'+code);return true;}catch(e){return false;}},
 set(p){if(this.r)this.r.presence(p).catch(()=>{});},
 peers(){return this.r?this.r.peers():[];},
 watch(fn){return this.r?this.r.onPeers(fn,()=>{}):()=>{};},
 leave(){if(this.r){this.r.leave().catch(()=>{});this.r=null;}}};
const MP={on:false,host:false,code:'',round:0,phase:'',st:0,t0:0,fin:null,deaths:0,un:null,tick:0,timers:[],ghost:{}};
// up to MAXP people in a room. Others get red, blue, green... in a fixed order, skipping the colour family of your own runner
const MAXP=4,GCOL=[['red','#e11d48'],['blue','#2563eb'],['green','#16a34a'],['orange','#f59e0b'],['purple','#7c3aed']];
function mpColors(){const mine=SKINS[skin][2],pal=GCOL.filter(c=>c[0]!==mine).map(c=>c[1]),out={};
 NET.peers().filter(p=>!(p.isMe&&p.sameTab)&&p.kind!=='agent').map(p=>p.peer).sort().forEach((id,i)=>{out[id]=pal[i%pal.length];});return out;}
const mpName=()=>String(store.get('nick','')||'ななし').slice(0,12);
function mpClear(){clearInterval(MP.tick);MP.timers.forEach(t=>{clearInterval(t);clearTimeout(t);});MP.timers=[];$('mpc').hidden=true;}
function mpQuit(){mpClear();if(MP.un)MP.un();MP.un=null;NET.leave();MP.on=false;MP.phase='';}
function mpHome(){state='title';if(!g||!g.demo)startDemo();hideAll();$('mp').hidden=false;$('mpTitle').textContent='みんなで遊ぶ';const b=$('mpBody');b.innerHTML='';
 const nick=el('input');nick.maxLength=12;nick.placeholder='ニックネーム';nick.value=store.get('nick','');nick.setAttribute('aria-label','ニックネーム');
 const mk=el('button','','部屋を作る'),row=el('div','row'),code=el('input'),jn=el('button','plain','参加する'),msg=el('p','sub','');
 code.maxLength=4;code.inputMode='numeric';code.placeholder='部屋コード';code.setAttribute('aria-label','部屋コード');jn.style.flex='0 0 110px';row.append(code,jn);msg.style.margin='8px 0 0';
 const go=async(c,host)=>{store.set('nick',nick.value.trim());mk.disabled=jn.disabled=true;msg.textContent='接続中…';
  if(!await NET.join(c)){mk.disabled=jn.disabled=false;msg.textContent='つながらない。このページを共有されてサインインしている人だけ使える';return;}
  Object.assign(MP,{on:true,host,code:c,round:0,phase:'lobby',fin:null,deaths:0,ghost:{}});if(host)MP.st=Math.min(MP.st,NALL-1);
  MP.j=Date.now();NET.set({n:mpName(),h:host?1:0,j:MP.j,rd:0,ph:'lobby',st:MP.st,x:null,y:null,f:null,d:0,l:null});MP.un=NET.watch(mpPeers);mpLobby();};
 mk.onclick=()=>go(String(1000+Math.floor(Math.random()*9000)),true);
 jn.onclick=()=>{const c=code.value.trim();if(!/^[0-9]{4}$/.test(c)){msg.textContent='4けたの数字を入れて';return;}go(c,false);};
 b.append(nick,mk,el('div','sub','または'),row,msg);b.children[2].style.marginTop='12px';}
const mpHost=()=>NET.peers().find(p=>p.presence&&p.presence.h===1&&(MP.host?p.isMe&&p.sameTab:!p.isMe));
function mpLobby(){mpClear();MP.phase='lobby';state='title';if(!g||!g.demo)startDemo();hideAll();$('mp').hidden=false;$('mpTitle').textContent='部屋';const b=$('mpBody');b.innerHTML='';
 b.append(el('div','sub','部屋コード'),el('div','code',MP.code));
 if(MP.host){NET.set({ph:'lobby',st:MP.st});const sel=el('select');sel.setAttribute('aria-label','ステージ');
  for(let i=0;i<NALL;i++)if(unlocked(i)){const o=el('option','',sname(i));o.value=i;if(i===MP.st)o.selected=true;sel.appendChild(o);}
  if(sel.selectedIndex<0||+sel.value!==MP.st){MP.st=+sel.value||0;NET.set({st:MP.st});}
  sel.onchange=()=>{MP.st=+sel.value;NET.set({st:MP.st});};
  const go=el('button','','スタート');go.onclick=mpHostStart;b.append(sel,go);}
 else{const w=el('p','sub','');w.id='mpWait';w.style.margin='8px 0 0';b.append(w);}
 const l=el('ol');l.id='mpList';b.append(el('div','sub','いる人（'+MAXP+'人まで）'),l);b.children[b.children.length-2].style.marginTop='12px';mpPeers();}
function mpHostStart(){MP.round++;NET.set({ph:'go',rd:MP.round,st:MP.st});mpBegin();}
function mpSend(){if(!g||g.demo)return;const l=[];   // the newest pieces of my line, as whole numbers: ax,ay,bx,by, ...
 for(let i=g.segs.length-1;i>=0&&l.length<240;i--){const q=g.segs[i];if(q.bx<g.R.x-500)break;l.push(Math.round(q.ax),Math.round(q.ay),Math.round(q.bx),Math.round(q.by));}
 NET.set({n:mpName(),rd:MP.round,x:Math.round(g.R.x),y:Math.round(g.R.y),f:MP.fin,d:MP.deaths,l});}
function mpBegin(){mpClear();MP.phase='race';MP.fin=null;MP.deaths=0;MP.ghost={};start('course',MP.st);g2=null;bot2=null;$('hint').hidden=true;state='mpwait';pen=null;mpSend();
 const c=$('mpc');let n=3;c.hidden=false;c.textContent=n;
 const iv=setInterval(()=>{n--;if(n>0){c.textContent=n;return;}clearInterval(iv);c.hidden=true;if(!MP.on||MP.phase!=='race')return;state='run';MP.t0=performance.now();MP.tick=setInterval(mpSend,150);},1000);MP.timers.push(iv);}
// back on the road a little before where it went wrong, on a short starter line, waiting for the first touch
function mpRespawn(){const c=g.c,R=g.R,f=c.secs[LD.form(g)];let x=Math.max(c.cps[0].x+60,(g.over?g.over.x:R.x)-110);
 for(let k=0;k<50;k++){const p=c.pits.find(q=>x+200>q.x0&&x-80<q.x1);if(p){x=p.x0-330;continue;}if(c.spikes.some(s=>s.x>x-80&&s.x<x+150)){x-=30;continue;}break;}
 x=Math.max(c.cps[0].x-200,x);const y=LD.guideAt(c.guide,x),sg={ax:x-60,ay:y,bx:x+120,by:y,a:0,born:g.t,fade:0};
 FX.dead=null;g.over=null;g.segs=g.segs.filter(q=>Math.max(q.ax,q.bx)<x-60);g.segs.push(sg);Object.assign(R,{x,y,vx:0,vy:0,sp:f.minS,seg:sg,air:0,a:0,blocked:0,bonkT:[]});g.ink=LD.inkCap(g);g.inkLock=0;g.last=null;g.prevSeg=null;}
{const f0=finish;const solo=()=>{const prev=g&&g.cfg&&!g.cfg.endless&&typeof cleared==='object'?cleared[g.cfg.stage|0]:null,r=f0();if(g&&g.cfg&&g.cfg.endless&&g.over)endlessDone();soloDone(prev);return r;};
 finish=function(){if(!MP.on||MP.phase!=='race'){const why=g&&g.over?(g.over.why||''):'';
   if(!g||!g.over||g.demo||FX.calm||/壁|赤い棒人間/.test(why))return solo();
   const gg=g;if(g.over.win)fxGoal();else fxDeath();state='fx';pen=null;setTimeout(()=>{if(g===gg&&state==='fx')solo();},g.over.win?650:480);return;}
  if(g.over&&g.over.win){fxGoal();MP.fin=Math.round((performance.now()-MP.t0)/10)/100;MP.phase='done';state='mpdone';pen=null;clearInterval(MP.tick);mpSend();mpResults();return;}
  fxDeath();MP.deaths++;state='mpwait';pen=null;let n=2;const c=$('mpc');c.hidden=false;c.textContent='復活まで '+n;
  const iv=setInterval(()=>{n--;if(n>0){c.textContent='復活まで '+n;return;}clearInterval(iv);c.hidden=true;if(!MP.on||MP.phase!=='race')return;mpRespawn();state='ready';$('hint').hidden=false;},1000);MP.timers.push(iv);};}
function mpRows(){const rows=[];NET.peers().forEach(p=>{const q=p.presence||{};if(p.kind==='agent')return;const mine=p.isMe&&p.sameTab;if(!mine&&(q.rd|0)!==MP.round&&MP.phase!=='lobby')return;
  rows.push({n:String(q.n||'ななし').slice(0,12),me:mine,h:q.h===1,f:typeof q.f==='number'?q.f:null,x:typeof q.x==='number'?q.x:0,d:q.d|0});});return rows;}
function mpResults(){hideAll();$('hud').hidden=true;$('mp').hidden=false;$('mpTitle').textContent='結果';const b=$('mpBody');b.innerHTML='';const l=el('ol');l.id='mpRes';b.append(l);
 if(MP.host){const again=el('button','','もう一回'),ch=el('button','plain','ステージを変える');again.onclick=mpHostStart;ch.onclick=mpLobby;b.append(again,ch);}
 else{const w=el('p','sub','ホストの操作を待ってる');w.style.margin='10px 0 0';b.append(w);}
 mpPeers();}
function mpPeers(){if(!MP.on)return;const hp=mpHost(),h=hp&&hp.presence;
 if(!MP.host&&MP.phase==='lobby'){const ahead=NET.peers().filter(p=>!(p.isMe&&p.sameTab)&&p.kind!=='agent'&&p.presence&&(p.presence.h===1||(typeof p.presence.j==='number'&&p.presence.j<MP.j))).length;
  if(ahead>=MAXP){mpQuit();mpHome();const m=$('mpBody').querySelector('p.sub');if(m)m.textContent='この部屋は満員（'+MAXP+'人まで）';return;}}
 if(!MP.host&&h){const st=h.st|0;if(st>=0&&st<NALL)MP.st=st;
  if(h.ph==='go'&&(h.rd|0)>MP.round){MP.round=h.rd|0;mpBegin();return;}
  if(h.ph==='lobby'&&MP.phase==='done'){mpLobby();return;}}
 const w=$('mpWait');if(w)w.textContent=h?sname(MP.st)+'　ホストのスタートを待ってる':'ホストがいない';
 const l=$('mpList');if(l){l.innerHTML='';mpRows().forEach(r=>{const li=el('li',r.me?'me':'');li.append(el('span','',r.n+(r.me?'（自分）':'')),el('span','',r.h?'ホスト':''));l.appendChild(li);});}
 const rs=$('mpRes');if(rs){rs.innerHTML='';mpRows().sort((a,b)=>(a.f==null)-(b.f==null)||(a.f!=null?a.f-b.f:b.x-a.x)).forEach(r=>{const li=el('li',r.me?'me':'');
   li.append(el('span','',r.n+(r.me?'（自分）':'')),el('span','',r.f!=null?r.f.toFixed(2)+' 秒':'走行中 '+Math.max(0,Math.round(r.x/10))+' m'));rs.appendChild(li);});}}
// ---- revive: once per run, back on the road just before the spot (in the app this sits behind a rewarded ad) ----
// a stage cleared with a revive still opens the next one, but its tile stays pale until it is cleared without one
let revFor=null,assist=store.get('assist2',{});
function revive(){revFor=g;FX.dead=null;hideAll();$('hud').hidden=false;$('quit').style.visibility='';$('dist').hidden=!g.cfg.endless;mpRespawn();pen=null;state='ready';$('hint').hidden=false;}
function soloDone(prev){const had=prev!=null;if(!g||!g.over||g.demo)return;const st=g.cfg.endless?-1:(g.cfg.stage|0);
 if(g.over.win){if(st<0)return;   // a stage already cleared without a revive stays clean; a time set with a revive never counts as a best
  if(revFor===g){if(had)cleared[st]=prev;else assist[st]=1;
   const sub=$('rBody').querySelector('.sub');if(sub)sub.textContent=sub.textContent.replace('自己ベスト更新！ ','')+'（復活あり：タイムは記録されない）';}
  else{if(assist[st]||!had)FX.tile=st;if(assist[st])cleared[st]=g.over.t;delete assist[st];}
  store.set('cleared',cleared);store.set('assist2',assist);return;}
 if(st<0||revFor===g||/赤い棒人間/.test(g.over.why||''))return;   // no revive in endless: the ranking stays one life for everyone
 const b=el('button','plain','復活する（1回だけ）');b.onclick=revive;const box=$('rBtns');box.insertBefore(b,box.children[1]||null);}
{const s1=showSelect;showSelect=function(a){s1(a);if(MP.on)return;const bs=$('pages').querySelectorAll('.grid button');if(!bs.length)return;
  const base=/^EX/.test(bs[0].textContent)?NALL-bs.length:0;bs.forEach((b,k)=>{if(assist[base+k]&&b.classList.contains('done')){b.classList.remove('done');b.classList.add('half');}if(base+k===FX.tile&&!FX.calm)b.classList.add('fresh');});FX.tile=-1;};}

// other players: see-through runners with a name tag (their lines are not sent)
{const r0=render;render=function(){r0();if(!MP.on||!g||g.demo||(MP.phase!=='race'&&MP.phase!=='done'))return;
  const me=g,pp=C.pencil,cols=mpColors();ctx.save();ctx.setTransform(dpr,0,0,dpr,0,0);ctx.scale(zoom,zoom);ctx.translate(-cam.x,-cam.y);ctx.lineCap='round';
  for(const p of NET.peers()){const q=p.presence||{};if((p.isMe&&p.sameTab)||p.kind==='agent'||(q.rd|0)!==MP.round||typeof q.x!=='number'||typeof q.y!=='number')continue;
   const col=cols[p.peer]||'#e11d48',gh=MP.ghost[p.peer]||(MP.ghost[p.peer]={x:q.x,y:q.y});gh.x+=(q.x-gh.x)*.2;gh.y+=(q.y-gh.y)*.2;
   if(Array.isArray(q.l)&&q.l.length<=240){ctx.globalAlpha=.45;ctx.strokeStyle=col;ctx.lineWidth=3;ctx.beginPath();for(let k=0;k+3<q.l.length;k+=4){ctx.moveTo(+q.l[k]||0,+q.l[k+1]||0);ctx.lineTo(+q.l[k+2]||0,+q.l[k+3]||0);}ctx.stroke();}
   if(gh.x<cam.x-80||gh.x>cam.x+W/zoom+80)continue;
   ctx.globalAlpha=.5;ghosting=true;C.pencil=col;g={c:me.c,startZone:0,frame:me.frame,t:me.t,R:{x:gh.x,y:gh.y,vx:5,vy:0,sp:5,ph:gh.x*.11,seg:{a:0},a:0}};
   try{drawRunner();}finally{g=me;C.pencil=pp;ghosting=false;}
   ctx.globalAlpha=1;ctx.fillStyle=col;ctx.font='900 '+(13/zoom)+'px "Zen Maru Gothic",sans-serif';ctx.textAlign='center';ctx.textBaseline='alphabetic';ctx.fillText(String(q.n||'ななし').slice(0,8),gh.x,gh.y-84);ctx.textAlign='left';}
  ctx.restore();};}
{const s0=showSelect;showSelect=function(a){if(MP.on){mpLobby();return;}s0(a);};}
{const t0=showTitle;showTitle=function(){if(MP.on)mpQuit();t0();};}
$('mpBack').onclick=()=>showTitle();
{const b=$('goMulti');b.disabled=false;b.textContent='みんなで';b.onclick=mpHome;}
}};
