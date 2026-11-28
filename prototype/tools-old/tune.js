// find, for each stage, the lowest ease level at which a bot has a recorded clear
const LD=require('./engine.js'),S=require('./sim.js');const par=+process.argv[2],out={};
for(let i=par;i<LD.COURSE_PLAN.length;i+=2){const [f,gm]=LD.COURSE_PLAN[i];let found=null;
 for(let e=0;e<=8&&found===null;e++){const spec=LD.courseSpec(f,gm,Math.floor(i/3),e);
  loop:for(let s=0;s<10;s++)for(const k of ['expert','thrifty','careful']){const r=S.run(k,s+900,{courseSpec:spec,stage:i},0,false);if(r.win){found=e;break loop;}}}
 out[i]=found;console.log(i+1,f,gm||'-','ease',found);}
require('fs').writeFileSync('/tmp/ease_'+par+'.json',JSON.stringify(out));
