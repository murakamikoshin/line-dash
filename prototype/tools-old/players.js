// Simulated player population: each player has own skill/style/patience and plays the stages in order until they quit.
const LD=require('./engine.js'),S=require('./sim.js');
const [from,to]=[+process.argv[2],+process.argv[3]];
const B=S.ARCH.beginner,E=S.ARCH.expert,NS=LD.SECTIONS.length;
const lerp=(a,b,t)=>a+(b-a)*t;
function mkArch(skill,st){const a={};
 for(const k in B){if(typeof B[k]==='number')a[k]=lerp(B[k],E[k],skill);else if(Array.isArray(B[k]))a[k]=B[k].map((v,i)=>lerp(v,E[k][i],skill));else a[k]=B[k];}
 a.replan=Math.max(4,Math.round(a.replan));a.react=Math.round(a.react);
 a.wob*=st.shaky;a.inkW*=st.thrift;a.downW+=st.speed;a.upW+=st.speed*1.2;a.margin*=st.careful;return a;}
const out=[];
for(let id=from;id<to;id++){
 const r=LD.rng(id*104729+11);const u=()=>r();
 const skill=Math.min(1,Math.max(0,Math.pow(u(),1.6)*1.05));           // most players are casual
 const st={shaky:.6+u()*1.6,thrift:.5+u()*2.5,speed:u()<.25?u()*.9:0,careful:.6+u()*.9};
 const patience=3+Math.floor(Math.pow(u(),1.5)*14);                    // fails in a row on one stage before quitting
 const budget=15+Math.floor(u()*75);                                   // total attempts in the session
 const p={id,skill:+skill.toFixed(2),patience,budget,cleared:0,attempts:0,per:[],quit:null,deaths:{},near:0,playSec:0};
 let stage=0;
 while(stage<NS&&p.attempts<budget){let fails=0,ok=false,tries=0;
  while(fails<patience&&p.attempts<budget){
   const key='p';S.ARCH[key]=mkArch(Math.min(1,skill+Math.min(.2,tries*.03)),st);   // learns the stage a little each retry
   const res=S.run(key,id*1000+p.attempts,{stage},0,false);p.attempts++;tries++;p.playSec+=res.t||0;
   if(res.win){ok=true;break;}
   fails++;const w=LD.SECTIONS[stage].label+'|'+res.why;p.deaths[w]=(p.deaths[w]||0)+1;
   if(res.x>LD.SECTIONS[stage].len*.8)p.near++;}
  p.per.push(tries);
  if(ok){p.cleared++;stage++;}else{p.quit={stage,reason:fails>=patience?'stuck':'time'};break;}}
 if(!p.quit)p.quit={stage,reason:stage>=NS?'all':'time'};
 out.push(p);}
require('fs').writeFileSync(`/tmp/players_${from}.json`,JSON.stringify(out));
