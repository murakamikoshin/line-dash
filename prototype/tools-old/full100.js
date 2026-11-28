// every stage x 6 player types x 100 plays each
const LD=require('./engine.js'),S=require('./sim.js');
const par=+process.argv[2],mod=+process.argv[3],N=+process.argv[4];const keys=['beginner','sloppy','speedy','careful','thrifty','expert'];const out={};
for(let i=par;i<LD.SECTIONS.length;i+=mod){const sec=LD.SECTIONS[i];const o={label:sec.label,race:!!sec.rival,per:{},why:{},t:[]};
 for(const k of keys){let w=0;for(let s=0;s<N;s++){const r=S.run(k,s+9000,{stage:i},0,false);if(r.win){w++;o.t.push(r.t);}else o.why[r.why]=(o.why[r.why]||0)+1;}o.per[k]=w;}
 out[i]=o;require('fs').writeFileSync(`/tmp/f100_${par}.json`,JSON.stringify(out));}
