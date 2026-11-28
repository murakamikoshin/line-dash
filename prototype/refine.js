const LD=require('./engine.js'),S=require('./sim.js');const BOTS=['expert','thrifty','careful'];
const cal=Object.assign({},require('/tmp/cal_0.json'),require('/tmp/cal_1.json'));
function spec(i,e){return i<LD.NORMAL?LD.courseSpec(LD.COURSE_PLAN[i][0],LD.COURSE_PLAN[i][1],Math.floor(i/3),e):LD.courseSpec(LD.EX_PLAN[i-LD.NORMAL][0],LD.EX_PLAN[i-LD.NORMAL][1],10,e);}
function evalE(i,e,n){const sp=spec(i,e);let w=0,best=null,tot=0;for(let s=0;s<n;s++)for(const k of BOTS){const r=S.run(k,s+900,{courseSpec:sp,stage:i},0,false);tot++;if(r.win){w++;if(best===null||r.t<best)best=r.t;}}return{rate:w/tot,best};}
const par=+process.argv[2];let n=0;
for(const k of Object.keys(cal)){const i=+k;if(Math.abs(cal[i].rate-cal[i].target)<=.13)continue;if((n++)%2!==par)continue;
 let b=cal[i],bd=Math.abs(b.rate-b.target);
 for(const e of [-2,0,2,4,6,8,10,12]){const r=evalE(i,e,10),d=Math.abs(r.rate-b.target);if(r.rate>0&&d<bd){bd=d;b={ease:e,rate:r.rate,best:r.best,target:cal[i].target};}}
 cal[i]=b;console.log(i+1,'ease',b.ease,'rate',b.rate.toFixed(2),'target',b.target.toFixed(2));}
const out={};for(const k of Object.keys(cal)){const i=+k;out[i]=cal[i];}
require('fs').writeFileSync('/tmp/ref_'+par+'.json',JSON.stringify(out));
