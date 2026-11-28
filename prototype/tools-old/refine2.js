const LD=require('./engine.js'),S=require('./sim.js');const BOTS=['expert','thrifty','careful'];
const cal=Object.assign({},require('/tmp/ref_0.json'),require('/tmp/ref_1.json'));
const a0=require('/tmp/ref_0.json'),a1=require('/tmp/ref_1.json');for(const k in a1){if(!cal[k]||Math.abs(a1[k].rate-a1[k].target)<Math.abs(cal[k].rate-cal[k].target))cal[k]=a1[k];}for(const k in a0){if(Math.abs(a0[k].rate-a0[k].target)<Math.abs(cal[k].rate-cal[k].target))cal[k]=a0[k];}
function spec(i,e){return LD.courseSpec(LD.COURSE_PLAN[i][0],LD.COURSE_PLAN[i][1],Math.floor(i/3),e);}
function evalE(i,e,n){const sp=spec(i,e);let w=0,best=null,tot=0;for(let s=0;s<n;s++)for(const k of BOTS){const r=S.run(k,s+900,{courseSpec:sp,stage:i},0,false);tot++;if(r.win){w++;if(best===null||r.t<best)best=r.t;}}return{rate:w/tot,best};}
for(const i of [7,13,25,27]){const target=LD.TARGET(i);let b=null,bd=9;
 for(const e of [-2,0,2,4,6,8,10,12]){const r=evalE(i,e,10),d=Math.abs(r.rate-target);if(r.rate>0&&d<bd){bd=d;b={ease:e,rate:r.rate,best:r.best,target};}}
 cal[i]=b||{ease:12,rate:0,best:null,target};console.log(i+1,LD.COURSE_PLAN[i].join('×'),JSON.stringify(cal[i]));}
const arr=[];for(let k=0;k<30;k++)arr.push(cal[k].ease);const ex=[];for(let k=30;k<35;k++)ex.push({ease:cal[k].ease,rivalT:+((cal[k].best||30)*1.1).toFixed(1)});
const fs=require('fs');let s=fs.readFileSync('engine.js','utf8');s=s.replace(/\/\*EASE\*\/.*?\/\*EASE\*\//,'/*EASE*/'+JSON.stringify(arr)+'/*EASE*/').replace(/\/\*EX\*\/.*?\/\*EX\*\//,'/*EX*/'+JSON.stringify(ex)+'/*EX*/');fs.writeFileSync('engine.js',s);
console.log(JSON.stringify(arr),JSON.stringify(ex));
