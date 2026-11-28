// every stage x every player type x N runs; records clears, causes and where players die
const LD=require('./engine.js'),S=require('./sim.js');
const par=+process.argv[2],mod=+process.argv[3],N=+process.argv[4];const keys=Object.keys(S.ARCH).filter(k=>k!=='p');const out={};
for(let i=par;i<LD.SECTIONS.length;i+=mod){const sec=LD.SECTIONS[i];const o={label:sec.label,len:sec.len,per:{},why:{},where:Array(10).fill(0),ink:0,n:0,t:[]};
 for(const k of keys){let w=0;for(let s=0;s<N;s++){const r=S.run(k,s+4000,{stage:i},0,false);o.n++;if(r.inkOut>0)o.ink++;
   if(r.win){w++;o.t.push(r.t);}else{o.why[r.why]=(o.why[r.why]||0)+1;o.where[Math.max(0,Math.min(9,Math.floor(r.x/sec.len*10)))]++;}}
  o.per[k]=w;}
 out[i]=o;require('fs').writeFileSync(`/tmp/st_${par}.json`,JSON.stringify(out));}
