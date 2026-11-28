// proof of clearability: for every stage find at least one recorded successful run by a bot
const LD=require('./engine.js'),S=require('./sim.js');
const tries=+process.argv[2]||30;let bad=[];
for(let i=0;i<LD.SECTIONS.length;i++){let ok=null,n=0,wins=0;
 for(let s=0;s<tries;s++)for(const k of ['expert','thrifty','careful']){n++;const r=S.run(k,s+900,{stage:i},0,false);if(r.win){wins++;if(!ok)ok=k+'#'+s;}}
 const c=LD.buildCourse(Object.assign({},LD.DEF,{stage:i}));
 console.log(String(i+1).padStart(2),LD.SECTIONS[i].label.padEnd(15),'obst',String(new Set(c.spikes.map(p=>p.x|0)).size).padStart(2),'pits',c.pits.length,'btl',c.coins.length,'len',LD.SECTIONS[i].len,'  wins',wins+'/'+n,ok?'':'  <<< NO CLEAR');if(!ok)bad.push(i+1);}
console.log('unverified:',bad.join(',')||'none');
