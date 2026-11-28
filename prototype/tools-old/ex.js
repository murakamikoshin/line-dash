const LD=require('./engine.js'),S=require('./sim.js');const out=[];
for(let i=0;i<LD.EX_PLAN.length;i++){const [f,gm]=LD.EX_PLAN[i];let res=null;
 for(let e=0;e<=8&&!res;e++){const spec=LD.courseSpec(f,gm,10,e);let best=null;
  for(let s=0;s<10;s++)for(const k of ['expert','thrifty','careful']){const r=S.run(k,s+900,{courseSpec:spec,stage:LD.NORMAL+i},0,false);if(r.win&&(best===null||r.t<best))best=r.t;}
  if(best!==null)res={ease:e,rivalT:+(best*1.1).toFixed(1)};}
 console.log(f,gm,JSON.stringify(res));out.push(res||{ease:8,rivalT:0});}
const fs=require('fs');let s=fs.readFileSync('engine.js','utf8');s=s.replace(/\/\*EX\*\/.*?\/\*EX\*\//,'/*EX*/'+JSON.stringify(out)+'/*EX*/');fs.writeFileSync('engine.js',s);
