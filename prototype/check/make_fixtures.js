// Writes the fixtures that the Swift port (LineDashCore) must reproduce bit for bit:
//   dmath.txt   - inputs/outputs of the deterministic math functions (hex bits)
//   courses.txt - a hash of every stage's generated course (+ two endless courses)
//   traces.txt  - bot runs: per-frame hash of pen + runner state, final frame and x bits
// Usage: node prototype/check/make_fixtures.js [runsPerStage=1]
const fs=require('fs'),path=require('path');const LD=require('../engine.js'),S=require('../sim.js');
const OUT=path.join(__dirname,'../../LineDashCore/Tests/LineDashCoreTests/Fixtures');
const F64=new Float64Array(1),U32=new Uint32Array(F64.buffer);
const hex=v=>{F64[0]=v;return U32[1].toString(16).padStart(8,'0')+U32[0].toString(16).padStart(8,'0');};
function H(h,v){F64[0]=v;h=Math.imul(h^U32[0],16777619)>>>0;h=Math.imul(h^U32[1],16777619)>>>0;return h;}
// dmath
{const P10=[1e-2,1e-1,1,10,100,1000,10000,100000];let r=1;const rnd=()=>{r=(r*16807)%2147483647;return r/2147483647;};const L=[];
 for(let i=0;i<4000;i++){const x=(rnd()-.5)*P10[Math.floor(rnd()*8)],y=(rnd()-.5)*P10[Math.floor(rnd()*6)],l=rnd()+1e-9;   // no Math.pow: inputs must be identical on every machine
  L.push([hex(x),hex(y),hex(l),hex(LD.M.sin(x)),hex(LD.M.cos(x)),hex(LD.M.tan(x)),hex(LD.M.atan2(y,x)),hex(LD.M.log(l)),hex(LD.M.hypot(x,y))].join(' '));}
 fs.writeFileSync(path.join(OUT,'dmath.txt'),L.join('\n')+'\n');}
// courses
function courseHash(c){let h=2166136261;const add=v=>{h=H(h,v);};
 for(const s of c.spikes){add(s.x);add(s.y);}for(const q of c.coins){add(q.x);add(q.y);}for(const q of c.pits){add(q.x0);add(q.x1);add(q.y);add(q.dp);}
 for(const q of c.guide){add(q.x);add(q.y);}for(const v of c.abyss)add(v);for(const q of c.cps){add(q.x);add(q.y);}
 for(const s of c.secs){add(s.x0);add(s.len);add(s.regen);add(s.g);add(s.minS);add(s.minS2);add(s.reach);add(s.fade||0);add(s.dark||0);}
 return [c.spikes.length,c.coins.length,c.pits.length,c.guide.length,c.abyss.length,hex(c.end),h.toString(16)].join(' ');}
{const L=[];for(let i=0;i<LD.SECTIONS.length;i++)L.push('stage'+i+' '+courseHash(LD.buildCourse(Object.assign({},LD.DEF,{stage:i}))));
 for(const sd of [20261128,20270101])L.push('endless'+sd+' '+courseHash(LD.buildCourse(Object.assign({},LD.DEF,{endless:true,seed:sd}))));
 // a custom spec (no key) on stage 7 uses legacyKey(7); pitMul 0 falls back to 1
 L.push('custom7 '+courseHash(LD.buildCourse(Object.assign({},LD.DEF,{stage:7,pitMul:0,courseSpec:LD.courseSpec('car','jump+ice',8,2)}))));
 fs.writeFileSync(path.join(OUT,'courses.txt'),L.join('\n')+'\n');}
// traces
function trace(cfg,k,seed){const a=S.ARCH[k],r=LD.rng(seed*7919+k.length*31);const g=LD.newGame(cfg,0),bot=S.makeBot(a,r);let h=2166136261;
 for(let i=0;i<60*300&&!g.over;i++){const pen=S.botFrame(bot,g);if(pen){h=H(h,pen.x);h=H(h,pen.y);}LD.step(g,pen);h=H(h,g.R.x);h=H(h,g.R.y);h=H(h,g.ink);h=H(h,g.R.sp);}
 return [g.over?(g.over.win?'win':'lose'):'timeout',g.frame,hex(g.R.x),h.toString(16)].join(' ');}
{const N=+process.argv[2]||1,KEYS=['beginner','thrifty','expert'],L=[];
 for(let i=0;i<LD.SECTIONS.length;i++)for(const k of KEYS)for(let s=0;s<N;s++)L.push(['stage',i,k,9000+s,trace({stage:i},k,9000+s)].join(' '));
 LD.SECTIONS.forEach((sec,i)=>{const rv=sec.rival;if(!rv)return;const g=LD.newGame({stage:i},0),bot=S.makeBot(S.ARCH[rv.k],LD.rng(rv.s*7919+rv.k.length*31));let h=2166136261;
  while(!g.over&&g.frame<7200){LD.step(g,S.botFrame(bot,g));h=H(h,g.R.x);h=H(h,g.R.y);}
  L.push(['rival',i,rv.k,rv.s,g.over&&g.over.win?'win':'lose',g.frame,hex(g.R.x),h.toString(16)].join(' '));});
 for(const sd of [20261128,20270101])L.push(['endless',sd,'expert',1,trace({endless:true,seed:sd},'expert',1)].join(' '));
 fs.writeFileSync(path.join(OUT,'traces.txt'),L.join('\n')+'\n');console.log('traces',L.length);}
