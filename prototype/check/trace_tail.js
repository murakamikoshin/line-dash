// Runs bots on every stage (plus rivals and an endless run) and prints one line per run with a hash of
// the runner's state every frame. Used to prove that two JS engines (and later the Swift port) agree bit for bit.
var F64=new Float64Array(1),U32=new Uint32Array(F64.buffer);
function H(h,v){F64[0]=v;h=Math.imul(h^U32[0],16777619)>>>0;h=Math.imul(h^U32[1],16777619)>>>0;return h;}
function trace(label,cfg,k,seed,zone){var a=ARCH[k],r=LD.rng(seed*7919+k.length*31+(zone||0)*101);var g=LD.newGame(cfg,zone),bot=makeBot(a,r),h=2166136261;
 for(var i=0;i<60*300&&!g.over;i++){var pen=botFrame(bot,g);if(pen){h=H(h,pen.x);h=H(h,pen.y);}LD.step(g,pen);h=H(h,g.R.x);h=H(h,g.R.y);h=H(h,g.ink);h=H(h,g.R.sp);}
 return label+' '+k+' '+seed+' win='+!!(g.over&&g.over.win)+' f='+g.frame+' x='+g.R.x.toPrecision(17)+' h='+h.toString(16);}
var out=[],KEYS=['beginner','sloppy','speedy','careful','thrifty','expert','rival'],N=+(typeof NRUN!=='undefined'?NRUN:1);
for(var i=0;i<LD.SECTIONS.length;i++)for(var j=0;j<KEYS.length;j++)for(var s=0;s<N;s++)out.push(trace('stage'+i,{stage:i},KEYS[j],9000+s,0));
LD.SECTIONS.forEach(function(sec,i){var rv=sec.rival;if(!rv)return;var g=LD.newGame({stage:i},0),bot=makeBot(ARCH[rv.k],LD.rng(rv.s*7919+rv.k.length*31)),h=2166136261;
 while(!g.over&&g.frame<7200){LD.step(g,botFrame(bot,g));h=H(h,g.R.x);h=H(h,g.R.y);}
 out.push('rival'+i+' win='+!!(g.over&&g.over.win)+' t='+g.t.toFixed(2)+' rec='+rv.t+' h='+h.toString(16));});
for(var d=0;d<3;d++)out.push(trace('endless'+d,{endless:true,seed:20261128+d},'expert',1,0));
P(out.join('\n'));
