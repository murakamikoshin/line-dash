const LD=require('./engine.js');const fs=require('fs');const cal={};
for(const f of ['/tmp/cal_0.json','/tmp/cal_1.json','/tmp/ref_0.json','/tmp/ref_1.json']){if(!fs.existsSync(f))continue;const a=JSON.parse(fs.readFileSync(f));for(const k in a){if(!cal[k]||Math.abs(a[k].rate-a[k].target)<Math.abs(cal[k].rate-cal[k].target))cal[k]=a[k];}}
const arr=[];for(let k=0;k<LD.NORMAL;k++)arr.push(cal[k]?cal[k].ease:0);const ex=[];for(let k=LD.NORMAL;k<LD.NORMAL+LD.EX_PLAN.length;k++)ex.push({ease:cal[k]?cal[k].ease:6});
let s=fs.readFileSync('engine.js','utf8');s=s.replace(/\/\*EASE\*\/.*?\/\*EASE\*\//,'/*EASE*/'+JSON.stringify(arr)+'/*EASE*/').replace(/\/\*EX\*\/.*?\/\*EX\*\//,'/*EX*/'+JSON.stringify(ex)+'/*EX*/');fs.writeFileSync('engine.js',s);
console.log(Object.keys(cal).map(k=>(+k+1)+':'+cal[k].rate.toFixed(2)+'/'+cal[k].target.toFixed(2)).join(' '));
