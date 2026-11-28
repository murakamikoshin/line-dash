// every stage x 6 bot types x N runs; prints clears per stage. Usage: node check/allstages.js <slice> <of> <N>
const LD=require('../engine.js'),S=require('../sim.js');
const par=+process.argv[2],mod=+process.argv[3],N=+process.argv[4];const keys=['beginner','sloppy','speedy','careful','thrifty','expert'];
for(let i=par;i<LD.SECTIONS.length;i+=mod){const sec=LD.SECTIONS[i];let w=0,n=0;
 for(const k of keys)for(let s=0;s<N;s++){const r=S.run(k,s+9000,{stage:i},0,false);n++;if(r.win)w++;}
 console.log(i,sec.label,w,n);}
