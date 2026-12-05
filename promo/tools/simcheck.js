// node promo/tools/simcheck.js <stage> <seed>: headless run, prints frame of death/win and air spans (to match a capture)
const LD=require('../../prototype/engine.js');const {makeBot,botFrame,ARCH}=require('../../prototype/sim.js');
const [st,seed]=process.argv.slice(2).map(Number);
const g=LD.newGame({stage:st},0),bot=makeBot(ARCH.expert,LD.rng(seed));
let air=-1;
for(let i=0;i<3000&&!g.over;i++){const p=botFrame(bot,g);LD.step(g,p);
 if(!g.R.seg&&air<0)air=i;if(g.R.seg&&air>=0){if(i-air>=20)console.log('air',air,i-air,'x',Math.round(g.R.x));air=-1;}
 if(i%60==0)console.log(i,Math.round(g.R.x),Math.round(g.R.y),g.R.sp.toFixed(1));}
console.log('over',JSON.stringify(g.over),'t',g.t);
console.log('pits',JSON.stringify(g.c.pits.slice(0,4)));
