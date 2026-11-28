// choose each stage's ease so the measured clear rate of skilled bots follows a falling target curve
const LD=require('./engine.js'),S=require('./sim.js');const par=+process.argv[2],out={};const BOTS=['expert','thrifty','careful'];
function spec(i,e){return i<LD.NORMAL?LD.courseSpec(LD.COURSE_PLAN[i][0],LD.COURSE_PLAN[i][1],LD.tierOf(i),e):LD.courseSpec(LD.EX_PLAN[i-LD.NORMAL][0],LD.EX_PLAN[i-LD.NORMAL][1],10,e);}
function evalE(i,e,n){const sp=spec(i,e);let w=0,best=null,tot=0;for(let s=0;s<n;s++)for(const k of BOTS){const r=S.run(k,s+900,{courseSpec:sp,stage:i},0,false);tot++;if(r.win){w++;if(best===null||r.t<best)best=r.t;}}return{rate:w/tot,best};}
const A=+process.argv[3]||0,B=+process.argv[4]||(LD.NORMAL+LD.EX_PLAN.length);
for(let i=A+par;i<B;i+=2){const target=LD.TARGET(i);let lo=-3,hi=12,bestE=null,bestD=9,bestR=null;
 for(let it=0;it<6;it++){const e=+((lo+hi)/2).toFixed(2),r=evalE(i,e,10);const d=Math.abs(r.rate-target);
  if(r.rate>0&&d<bestD){bestD=d;bestE=e;bestR=r;}
  if(r.rate>target)hi=e;else lo=e;}
 if(bestE===null){bestE=12;bestR=evalE(i,12,10);}
 out[i]={ease:bestE,rate:bestR.rate,best:bestR.best,target};console.log(i+1,'target',target.toFixed(2),'ease',bestE,'rate',bestR.rate.toFixed(2));
 require('fs').writeFileSync('/tmp/cal_'+par+'.json',JSON.stringify(out));}
