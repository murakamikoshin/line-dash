// for each EX stage: collect winning bot runs, use the slowest as the rival (so faster recorded runs exist)
const LD=require('./engine.js'),S=require('./sim.js');const fs=require('fs');
let src=fs.readFileSync('engine.js','utf8');const ex=JSON.parse(src.match(/\/\*EX\*\/(.*?)\/\*EX\*\//)[1]);
for(let i=0;i<LD.EX_PLAN.length;i++){ex[i]=ex[i]||{ease:0};if(!LD.EX_PLAN[i][2]){ex[i]={ease:ex[i].ease};continue;}const wins=[];
 for(let s=0;s<30;s++)for(const k of ['rival','expert']){const r=S.run(k,s+900,{stage:LD.NORMAL+i},0,false);if(r.win)wins.push({k,s:s+900,t:+r.t.toFixed(2)});}
 wins.sort((a,b)=>a.t-b.t);const pick=wins.length>=2?wins[wins.length-1]:null;
 ex[i]={ease:ex[i].ease,rival:pick};console.log(i+1,'wins',wins.length,'fastest',wins[0]&&wins[0].t,'rival',JSON.stringify(pick));}
src=src.replace(/\/\*EX\*\/.*?\/\*EX\*\//,'/*EX*/'+JSON.stringify(ex)+'/*EX*/');fs.writeFileSync('engine.js',src);
