// Scripted pencil for the promo: from world x `x0`, draw `n` downhill ramps with a small kick at the end and lift the
// pencil between them, so the runner speeds up on each slope and jumps each gap. Outside that stretch the normal bot draws.
// Works in node (module.exports) and in the page (window.makeStairs), with the same engine API the bot uses.
function makeStairs(o, botPen) {
  const S = { k: -1, pen: null, end: null, lift: 0, done: false, log: [] };
  const n = o.n || 3, L = o.len || 260, s = o.slope || 0.42, kick = o.kick || 50, ks = o.kickSlope || 0.35, gap = o.gap || 150, v = o.finger || 40;
  const f = function (g, bot) {
    const R = g.R;
    if (S.done || R.x < o.x0) return botPen(g);
    if (S.k < 0) { // first ramp starts past the end of what the bot has drawn
      const lx = g.last ? g.last.x : R.x + 60, ly = g.last ? g.last.y : R.y;
      S.k = 0; S.start = { x: lx + gap * 0.6, y: ly + 40 }; S.pen = null; S.lift = 1; return null;
    }
    if (S.lift > 0) { S.lift--; return null; }
    const st = S.start, ex = st.x + L, kx = ex + kick;
    if (!S.pen) { S.pen = { x: st.x, y: st.y }; return { x: S.pen.x, y: S.pen.y }; }
    // do not run too far ahead of the runner (keeps the drawing on screen)
    const nx = Math.min(S.pen.x + v, kx, R.x + (o.lead || 330));
    const y = nx <= ex ? st.y + (nx - st.x) * s : st.y + L * s - (nx - ex) * ks;
    S.pen = { x: nx, y };
    if (nx >= kx) { // ramp done: lift, and plan where the runner comes down
      S.log.push({ k: S.k, x0: st.x, x1: kx });
      S.k++;
      if (S.k >= n) { S.done = true; if (bot) { bot.pen = null; bot.plan = null; bot.mode = null; bot.lift = 0; } return null; }
      // next ramp starts just under where the runner will be after flying `gap` px (it then lands on it and keeps its speed)
      const f0 = g.c.secs[Math.max(0, Math.min(g.c.secs.length - 1, g.zone || 0))], a = -Math.atan(ks);
      let sp = Math.min(f0.maxS, R.sp + (o.spAdd ?? 2)), tx = kx, ty = y, vx = sp * Math.cos(a), vy = sp * Math.sin(a);
      while (tx < kx + gap) { vy = Math.min(22, vy + f0.g); tx += vx; ty += vy; }
      S.start = { x: kx + gap, y: ty + (o.below ?? 14) }; S.pen = null; S.lift = 2; return null;
    }
    return { x: nx, y };
  };
  f.S = S; return f;
}
if (typeof module !== 'undefined') module.exports = { makeStairs }; else window.makeStairs = makeStairs;
