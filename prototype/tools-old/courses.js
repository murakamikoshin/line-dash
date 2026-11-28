// play every course with several bot types; prints clear rates per course
const LD=require('./engine.js'),S=require('./sim.js');
const N=+process.argv[2]||15,keys=(process.argv[3]||'beginner,careful,expert').split(','),cfgx=JSON.parse(process.argv[4]||'{}');
const rows=[];
for(let i=0;i<LD.SECTIONS.length;i++){const row={no:i+1,label:LD.SECTIONS[i].label};
 for(const k of keys){let w=0,why={};for(let s=0;s<N;s++){const r=S.run(k,s+77,Object.assign({stage:i},cfgx),0,false);if(r.win)w++;else why[r.why]=(why[r.why]||0)+1;}
  row[k]=Math.round(w/N*100);row[k+'_why']=Object.entries(why).sort((a,b)=>b[1]-a[1])[0];}
 rows.push(row);console.log(String(row.no).padStart(2),row.label.padEnd(14),keys.map(k=>String(row[k]).padStart(4)+'%').join(''),' ',keys.map(k=>row[k+'_why']?row[k+'_why'][0]:'').join(' | '));}
require('fs').writeFileSync('/tmp/courses.json',JSON.stringify(rows));
