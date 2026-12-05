// node promo/tools/simstairs.js <stage> <seed> '<stairs json>': headless try of the scripted ramps before a capture
const LD = require('../../prototype/engine.js'); const { makeBot, botFrame, ARCH } = require('../../prototype/sim.js');
const { makeStairs } = require('./stairs.js');
const [st, seed] = process.argv.slice(2, 4).map(Number); const o = JSON.parse(process.argv[4] || '{}');
const g = LD.newGame({ stage: st }, 0), bot = makeBot(ARCH.expert, LD.rng(seed));
const pen = makeStairs(o, (g) => botFrame(bot, g));
let air = -1, out = [];
for (let i = 0; i < 3000 && !g.over; i++) {
  const p = pen(g, bot); LD.step(g, p);
  if (!g.R.seg && air < 0) air = i;
  if (g.R.seg && air >= 0) { if (i - air >= 4) out.push(`air@${air}+${i - air} x${Math.round(g.R.x)} sp${g.R.sp.toFixed(1)}`); air = -1; }
  if (i % 20 == 0 && g.R.x > o.x0 - 400 && g.R.x < o.x0 + 3000) out.push(`${i} x${Math.round(g.R.x)} y${Math.round(g.R.y)} sp${g.R.sp.toFixed(1)}`);
}
console.log(JSON.stringify(pen.S.log)); console.log(out.join('\n')); console.log('over', JSON.stringify(g.over), 'frame', Math.round(g.t * 60));
