"""Line Dash BGM set: one motif, five arrangements. Each loop is exported as
[last PAD sec][loop][first PAD sec] so a compressed file still loops seamlessly
with loopStart=PAD, loopEnd=PAD+len."""
import numpy as np, wave, os, json, subprocess
from scipy.signal import lfilter
SR = 44100; PAD = 0.5
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "game_audio"); os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(11)
hz = lambda m: 440.0 * 2 ** ((m - 69) / 12)
t_ = lambda d: np.arange(int(SR * d)) / SR
lp = lambda x, a: lfilter([a], [1, -(1 - a)], x)
def fade(x, n=120):
    n = min(n, len(x) // 2); x = x.copy()
    x[:n] *= np.linspace(0, 1, n); x[-n:] *= np.linspace(1, 0, n); return x

# ---------- instruments ----------
def pluck(m, d=0.5, v=1.0):
    t = t_(d); f = hz(m)
    x = np.sin(2*np.pi*f*t) + .35*np.sin(2*np.pi*f*4*t)*np.exp(-t*30) + .2*np.sin(2*np.pi*f*2*t)*np.exp(-t*12)
    return fade(x*np.exp(-t*9)*v, 40)
def box(m, d=1.1, v=1.0):            # music box, for the title
    t = t_(d); f = hz(m)
    x = np.sin(2*np.pi*f*t) + .3*np.sin(2*np.pi*f*3.01*t)*np.exp(-t*8) + .15*np.sin(2*np.pi*f*5.4*t)*np.exp(-t*20)
    return fade(x*np.exp(-t*3.8)*v, 40)
def soft(m, d=0.2, v=1.0):
    t = t_(d); f = hz(m)
    x = np.sin(2*np.pi*f*t) + .25*np.sign(np.sin(2*np.pi*f*t))
    return fade(lp(x, .25)*np.exp(-t*14)*v, 60)
def sq(m, d=0.3, v=1.0, duty=.3, cut=.35):   # pulse lead
    t = t_(d); f = hz(m)*(1 + .004*np.sin(2*np.pi*5.5*t))
    ph = np.cumsum(f)/SR % 1
    x = lp(np.where(ph < duty, 1.0, -1.0), cut)
    return fade(x*np.minimum(1, t*200)*np.exp(-t*4.5)*v*.6, 120)
def saw(m, d=0.3, v=1.0):                    # brighter lead for EX
    t = t_(d); f = hz(m)
    ph1 = np.cumsum(f*1.004)/SR % 1; ph2 = np.cumsum(f*.996)/SR % 1
    x = lp((ph1 + ph2) - 1, .3)
    return fade(x*np.minimum(1, t*300)*np.exp(-t*5)*v*.7, 120)
def bass(m, d=0.22, v=1.0):
    t = t_(d); f = hz(m)
    x = np.sin(2*np.pi*f*t) + .5*np.sin(2*np.pi*2*f*t) + .25*np.sin(2*np.pi*3*f*t)
    return fade(x*np.exp(-t*7)*v, 80)
def pad(notes, d, v=1.0):
    t = t_(d); x = sum(np.sin(2*np.pi*hz(m)*t) + .2*np.sin(2*np.pi*hz(m)*2*t) for m in notes)
    env = np.minimum(1, t/.35)*np.minimum(1, (d - t)/.5)
    return x*env*v/len(notes)
def kick(v=1.0):
    t = t_(.18); f = 45 + 110*np.exp(-t*38)
    return fade(np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*20)*v, 20)
def snare(v=1.0):
    t = t_(.14); n = rng.standard_normal(len(t)); n = n - lp(n, .15)
    return fade((n*.8 + .4*np.sin(2*np.pi*190*t))*np.exp(-t*30)*v, 20)
def tom(m, v=1.0):
    t = t_(.2); f = hz(m)*(1 + .5*np.exp(-t*30))
    return fade(np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*14)*v, 20)
def hat(v=1.0, d=.04):
    t = t_(d); n = rng.standard_normal(len(t)); n = n - lp(n, .5)
    return n*np.exp(-t*90)*v
def scratch(v=1.0, d=.09):           # pencil scribble as percussion
    t = t_(d); n = rng.standard_normal(len(t)); n = lp(n - lp(n, .08), .35)
    return fade(n*(.6 + .4*np.sin(2*np.pi*55*t))*np.exp(-t*18)*v, 100)

CH = {'C':(48,[60,64,67]),'G':(43,[59,62,67]),'Am':(45,[60,64,69]),'F':(41,[60,65,69]),
      'Em':(40,[59,64,67]),'Dm':(50,[62,65,69]),'E':(40,[59,64,68])}
# the motif (8th notes, one list per bar)
A1 = [[76,0,79,0,84,0,79,76],[74,0,79,0,83,0,79,74],[72,76,81,0,79,0,76,0],[77,0,81,0,79,77,76,74]]
A2 = [[76,0,79,0,84,0,86,84],[83,0,79,0,74,0,79,83],[84,0,81,0,76,0,81,84],[81,0,79,0,77,76,74,0]]
B1 = [[81,0,84,0,81,0,77,0],[83,0,86,0,83,0,79,0],[79,0,83,0,79,76,0,76],[81,0,0,76,81,0,84,0]]
B2 = [[84,0,81,0,77,0,81,84],[86,0,83,0,79,0,83,86],[88,0,0,84,0,79,84,0],[84,0,79,0,76,79,84,0]]
R = [0]*8

class Song:
    def __init__(s, bpm, bars):
        s.e = 60/bpm/2; s.s = s.e/2; s.bar = s.e*8; s.bars = bars
        s.L = int(round(SR*s.bar*bars)); s.mix = np.zeros((s.L, 2))
    def put(s, x, pos, pan=0.0, g=1.0):
        idx = (int(pos*SR) + np.arange(len(x))) % s.L       # tails wrap around the loop
        np.add.at(s.mix[:, 0], idx, x*g*(1 - max(0, pan)))
        np.add.at(s.mix[:, 1], idx, x*g*(1 + min(0, pan)))
    def mel(s, bars, b0, inst=pluck, g=.55, pan=-.15, tr=0, d=.5, echo=.12):
        for b, row in enumerate(bars):
            for i, m in enumerate(row):
                if not m: continue
                s.put(inst(m + tr, d), (b0 + b)*s.bar + i*s.e, pan, g)
                if echo: s.put(inst(m + tr, d*.6), (b0 + b)*s.bar + (i + 1.5)*s.e, -pan*2 or .5, g*echo/.55)
    def arp(s, b, ch, g=.16, step=16, up=True, pan=.35):
        n = CH[ch][1]; dt = s.bar/step
        for i in range(step):
            m = n[[0,1,2,1][i % 4]] + (12 if up and i % 8 >= 4 else 0)
            s.put(soft(m, .16), b*s.bar + i*dt, pan, g)
    def bass(s, b, ch, pat=((0,0),(3,0),(4,0),(6,0),(7,7)), g=.5, d=.22):
        for i, o in pat: s.put(bass(CH[ch][0] + o, d), b*s.bar + i*s.e, 0, g)
    def pad(s, b, ch, g=.12, n=1):
        s.put(pad(CH[ch][1], s.bar*n + .3), b*s.bar, 0, g)
    def drums(s, b, style, fill=False, g=1.0):
        t0 = b*s.bar; K = lambda i, v=.75: s.put(kick(), t0 + i*s.e, 0, v*g)
        S = lambda i, v=.4: s.put(snare(), t0 + i*s.e, 0, v*g)
        def hats(n, v=.1):
            for i in range(n):
                s.put(hat(.6 if i % 2 else 1.0), t0 + i*s.bar/n + (s.bar/n*.12 if i % 2 else 0), -.3, v*g)
        if style == 'light':
            hats(8, .08)
            for i in [3, 7]: s.put(scratch(), t0 + i*s.e, .4, .16*g)
        elif style == 'main':
            for i in [0, 3, 4]: K(i)
            for i in [2, 6]: S(i)
            hats(16)
            for i in ([1, 5, 7] if b % 2 else [3, 5]): s.put(scratch(), t0 + i*s.e, .4, .2*g)
        elif style == 'four':
            for i in [0, 2, 4, 6]: K(i)
            for i in [2, 6]: S(i)
            hats(16, .11)
            for i in [1, 3, 5, 7]: s.put(hat(1, .09), t0 + i*s.e, .3, .1*g)
        elif style == 'drive':
            for i in [0, 2, 3, 4, 6]: K(i)
            for i in [2, 6]: S(i, .5)
            hats(16, .13)
            for i in [1, 3, 5, 7]: s.put(hat(1, .09), t0 + i*s.e, .3, .12*g)
        elif style == 'break':
            K(0)
            for i in [2, 6]: s.put(scratch(1, .12), t0 + i*s.e, .2, .3*g)
            hats(8, .06)
        if fill:
            for i in range(8): s.put(snare(), t0 + 4*s.e + i*s.s, (i - 4)/10, (.18 + i*.04)*g)
    def render(s, name, wet=.05, out=1.0):
        x = np.tile(s.mix, (2, 1)); w = np.zeros_like(x)        # reverb on a doubled loop -> tail wraps too
        for c in range(2):
            for D, fb in zip([1557 + 37*c, 1617 + 41*c, 1491 + 29*c, 1422 + 31*c], [.78, .76, .8, .77]):
                y = x[:, c].copy()
                for k in range(D, len(y), D): y[k:k+D] += fb*y[k-D:k][:len(y[k:k+D])]
                w[:, c] += lp(y, .35)/4
        m = x + wet*w
        for c in range(2): m[:, c] -= lp(m[:, c], .004)     # remove DC / rumble below ~30 Hz
        m = m[s.L:]
        m = m/np.max(np.abs(m)); m = np.tanh(m*1.1)/np.tanh(1.1)*.8*out
        p = int(PAD*SR); full = np.concatenate([m[-p:], m, m[:p]])
        wav = os.path.join(OUT, name + ".wav")
        with wave.open(wav, "wb") as f:
            f.setnchannels(2); f.setsampwidth(2); f.setframerate(SR)
            f.writeframes((full*32767).astype(np.int16).tobytes())
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libmp3lame", "-b:a", "112k",
                        os.path.join(OUT, name + ".mp3")], check=True)
        os.remove(wav)
        rms = float(np.sqrt((m**2).mean())); seam = float(np.abs(m[0] - m[-1]).max())
        print(f"{name}: {s.L/SR:.2f}s rms={rms:.3f} seam={seam:.3f}")
        return s.L/SR

def title():
    s = Song(100, 16); prog = ['C','G','Am','F','C','G','Am','F','F','G','Em','Am','F','G','C','C']
    s.mel(A1 + A2 + B1 + B2, 0, box, .42, -.1, d=1.1, echo=.07)
    for b, c in enumerate(prog):
        s.pad(b, c, .16); s.arp(b, c, .1, step=8, up=b >= 8)
        s.bass(b, c, ((0, 0), (4, 0)) if b % 4 != 3 else ((0, 0), (4, 0), (6, 7)), .38, .5)
        if b >= 4: s.drums(b, 'light')
    return s.render("title", .1, .8)

X = [77,0,81,0,84,0,81,77]; Y = [79,0,83,0,86,0,83,79]
E1 = [76,0,79,0,83,0,79,76]; E2 = [79,0,83,0,88,0,86,83]
def syn(m, d, v=1.0):                 # smooth, airy lead: soft attack, sustained, gentle vibrato
    t = t_(d); f = hz(m)*(1 + .003*np.sin(2*np.pi*5*t)*np.minimum(1, t/.25))
    ph = np.cumsum(f)/SR
    x = .7*np.sin(2*np.pi*ph) + .3*(2*np.abs(2*(ph % 1) - 1) - 1) + .12*np.sin(4*np.pi*ph)
    return x*np.minimum(1, t/.012)*np.exp(-t*1.3)*np.minimum(1, (d - t)/.06)*v
def leg(s, bars, b0, g=.36, pan=-.1, tr=0, cap=6, syn=None):
    syn = syn or globals()['syn']     # legato: every note is held until the next one
    ev = [(b*8 + i, m) for b, row in enumerate(bars) for i, m in enumerate(row) if m]
    for k, (p, m) in enumerate(ev):
        nxt = ev[k + 1][0] if k + 1 < len(ev) else len(bars)*8
        d = min(nxt - p, cap)*s.e*1.03
        s.put(syn(m + tr, d), b0*s.bar + p*s.e, pan, g)
        s.put(syn(m + tr, d), b0*s.bar + (p + 1.5)*s.e, -pan*3 or .3, g*.14)
def bed(s, b, c, g=1.0, beat=True):   # pad + flowing 8th bass + steady beat
    s.pad(b, c, .11*g); s.arp(b, c, .07*g, step=8)
    for i in range(8): s.put(bass(CH[c][0], .32), b*s.bar + i*s.e, 0, (.25 if i % 2 == 0 else .18)*g)
    if not beat: return
    t0 = b*s.bar
    for i in [0, 2, 4, 6]: s.put(kick(), t0 + i*s.e, 0, .52*g)
    for i in [2, 6]: s.put(snare(), t0 + i*s.e, 0, .3*g)
    for i in range(16): s.put(hat(.6 if i % 2 else 1.0), t0 + i*s.s, -.3, .07*g)

def stage1():
    s = Song(164, 32); O = ['F','G','Em','Am']
    prog = O*2 + O + ['F','G','C','C'] + ['Am','F','C','G']*2 + O*2
    P1 = [X, A1[1], E1, A1[2]]; P2 = [A1[3], Y, E2, A2[2]]
    C1 = [[69,0,72,0,76,0,72,0],[69,0,72,0,77,0,72,0],[67,0,72,0,76,0,79,0],[67,0,71,0,74,0,79,83]]
    C2 = [[84,0,81,0,76,0,81,0],[84,0,81,0,77,0,81,0],[84,0,79,0,76,0,79,84],[86,0,83,0,79,83,86,88]]
    leg(s, P1 + P2 + B1 + B2, 0); leg(s, C1, 16, .32); leg(s, C2, 20); leg(s, P1 + P2, 24)
    for b, c in enumerate(prog): bed(s, b, c, beat=not 16 <= b < 20)
    return s.render("stage1", .09)

def stage2():
    """Stages 31-60: its own tune. Open space - long notes, wide pads, twinkling echoes, deep reverb."""
    CH.update({'D': (38, [62, 66, 69]), 'Bm': (47, [59, 62, 66])})
    s = Song(160, 32); O = ['Em','C','G','D']
    prog = O*2 + ['C','D','Em','Em','C','D','Bm','Bm'] + O*2 + O*2
    A = [[83,0,0,0,79,0,0,76],[0,0,79,0,0,0,76,0],[74,0,0,0,79,0,0,83],[0,0,81,0,0,0,78,0],
         [83,0,0,0,86,0,0,88],[0,0,91,0,0,0,88,0],[86,0,0,0,83,0,0,79],[81,0,0,0,0,0,78,81]]
    B = [[84,0,0,83,0,0,79,0],[81,0,0,78,0,0,74,0],[76,0,0,0,79,0,83,0],R,
         [84,0,0,88,0,0,91,0],[90,0,0,86,0,0,81,0],[83,0,0,0,78,0,0,0],[0,0,0,0,74,78,83,86]]
    def bell(m, d=.45):
        t = t_(d); f = hz(m)
        return fade((np.sin(2*np.pi*f*t) + .12*np.sin(2*np.pi*f*3*t)*np.exp(-t*20))*np.exp(-t*8), 60)
    leg(s, A + B, 0, .34, cap=14); leg(s, A[:4], 16, .3, tr=-12, cap=14); leg(s, A[4:], 20, .34, cap=14)
    leg(s, A, 24, .34, cap=14); leg(s, A, 24, .1, .3, tr=-12, cap=14)
    for b, c in enumerate(prog):
        root, tri = CH[c]; t0 = b*s.bar; quiet = 16 <= b < 20
        s.put(pad(tri + [root + 26], s.bar + .4), t0, 0, .17)                     # wide chord with a 9th on top
        s.put(pad([n + 12 for n in tri], s.bar + .4), t0, .3, .05)
        stars = [tri[0] + 12, tri[2] + 12, tri[1] + 24, root + 38, tri[2] + 12, tri[1] + 12, tri[0] + 24, tri[2] + 24]
        for i, m in enumerate(stars):                                             # twinkles, echoing left-right
            s.put(bell(m), t0 + i*s.e, -.5, .085); s.put(bell(m), t0 + (i + .75)*s.e, .5, .05); s.put(bell(m), t0 + (i + 1.5)*s.e, -.3, .025)
        s.put(bass(root, s.bar*.98)*1.0, t0, 0, .3)                                # long deep bass
        if quiet: continue
        for i in range(8): s.put(bass(root + 12, .3), t0 + i*s.e, 0, .17 if i % 2 == 0 else .12)
        for i in [0, 2, 4, 6]: s.put(kick(), t0 + i*s.e, 0, .55)
        for i in [2, 6]: s.put(snare(), t0 + i*s.e, 0, .16)
        for i in [1, 3, 5, 7]: s.put(hat(1, .07), t0 + i*s.e, .3, .07)
    return s.render("stage2", .3)

def endless():
    """Endless: four tunes that hand over to each other. Same tempo, same scale (D major), same beat, and every
    one ends on two bars of A - so a 2-bar crossfade at the loop point sounds like one long piece changing scene."""
    CH.update({'D': (38, [62, 66, 69]), 'Bm': (47, [59, 62, 66]), 'A': (45, [61, 64, 69])})
    def whistle(m, d, v=1.0):
        t = t_(d); f = hz(m)*(1 - .02*np.exp(-t*25))*(1 + .006*np.sin(2*np.pi*5.2*t)*np.minimum(1, t/.3))
        return np.sin(2*np.pi*np.cumsum(f)/SR)*np.minimum(1, t/.03)*np.exp(-t*.9)*np.minimum(1, (d - t)/.08)*v
    def glass(m, d, v=1.0):
        t = t_(d); f = hz(m)
        return (np.sin(2*np.pi*f*t) + .2*np.sin(2*np.pi*f*2*t)*np.exp(-t*3))*np.minimum(1, t/.004)*np.exp(-t*2.2)*np.minimum(1, (d - t)/.08)*v
    W1 = [[78,0,0,0,0,0,81,0],[0,0,83,0,0,0,81,0],[78,0,0,0,0,0,74,0],R,[79,0,0,0,0,0,83,0],[0,0,86,0,0,0,83,0],[85,0,0,0,0,0,81,0],[0,0,0,0,76,0,81,0]]
    W2 = [[90,0,0,0,0,0,86,0],[0,0,83,0,0,0,86,0],[90,0,0,0,0,0,86,0],[0,0,0,0,83,0,0,0],[91,0,0,0,0,0,86,0],[0,0,83,0,0,0,79,0],[81,0,0,0,85,0,0,0],[88,0,0,0,0,0,0,0]]
    P1 = [[83,0,0,0,0,0,86,0],[0,0,90,0,0,0,86,0],[83,0,0,0,0,0,79,0],[0,0,0,0,81,0,83,0],[81,0,0,0,0,0,78,0],[0,0,74,0,0,0,78,0],[76,0,0,0,0,0,81,0],R]
    P2 = [[90,0,0,0,0,0,88,0],[0,0,86,0,0,0,83,0],[86,0,0,0,0,0,83,0],[0,0,79,0,0,0,83,0],[86,0,0,0,0,0,90,0],[0,0,93,0,0,0,90,0],[88,0,0,0,85,0,0,0],[81,0,0,0,0,0,0,0]]
    Q1 = [[74,0,0,0,79,0,0,0],[83,0,0,0,0,0,0,0],[74,0,0,0,78,0,0,0],[81,0,0,0,0,0,0,0],[76,0,0,0,79,0,0,0],[83,0,0,0,0,0,86,0],[85,0,0,0,0,0,81,0],R]
    Q2 = [[86,0,0,0,83,0,0,0],[79,0,0,0,0,0,83,0],[86,0,0,0,81,0,0,0],[78,0,0,0,0,0,81,0],[88,0,0,0,83,0,0,0],[79,0,0,0,0,0,76,0],[76,0,0,0,81,0,0,0],[85,0,0,0,0,0,0,0]]
    S1 = [[86,0,0,90,0,0,93,0],[0,0,90,0,0,0,86,0],[83,0,0,86,0,0,91,0],[0,0,86,0,0,0,83,0],[86,0,0,90,0,0,95,0],[0,0,93,0,0,0,90,0],[88,0,0,0,85,0,0,0],[81,0,0,0,85,0,88,0]]
    S2 = [[93,0,0,90,0,0,86,0],[0,0,90,0,0,0,93,0],[95,0,0,91,0,0,86,0],[0,0,83,0,0,0,86,0],[90,0,0,86,0,0,83,0],[0,0,78,0,0,0,83,0],[85,0,0,0,88,0,0,0],[81,0,0,0,0,0,0,0]]
    sets = [  # name, chords (2 bars each), phrases, voice, gain
        ("endless1", ['D','Bm','G','A'],  W1, W2, whistle, .3),     # dusk road
        ("endless2", ['Bm','G','D','A'],  P1, P2, syn, .34),        # a little wistful
        ("endless3", ['G','D','Em','A'],  Q1, Q2, glass, .36),      # night, glassy
        ("endless4", ['D','G','Bm','A'],  S1, S2, syn, .32),        # brightest, most movement
    ]
    out = {}
    for n, (name, ch, a, b2, voice, g) in enumerate(sets):
        s = Song(128, 32); prog = [c for c in ch for _ in (0, 1)]*4
        leg(s, a, 0, g, cap=12, syn=voice); leg(s, b2, 8, g, cap=12, syn=voice)
        leg(s, a, 24, g, cap=12, syn=voice); leg(s, b2, 24, g*.33, .3, tr=-12, cap=12, syn=voice)
        for b, c in enumerate(prog):
            root, tri = CH[c]; t0 = b*s.bar; mid = 16 <= b < 24
            s.put(pad(tri, s.bar + .4), t0, 0, .15)
            for i in range(8): s.put(bass(root + (12 if i % 2 else 0), .3), t0 + i*s.e, 0, .2 if i % 2 == 0 else .34)
            ost = [[tri[0], tri[2], tri[1] + 12, tri[2]], [tri[1], tri[2], tri[0] + 12, tri[2]],
                   [tri[2], tri[0] + 12, tri[1] + 12, tri[0] + 12], [tri[0], tri[1], tri[2], tri[1] + 12]][n]
            for i in range(8): s.put(soft(ost[i % 4] + 12, .3), t0 + i*s.e, .4 if i % 2 else -.4, .2 if mid else .09)
            for i in [0, 2, 4, 6]: s.put(kick(), t0 + i*s.e, 0, .5)                 # identical beat in all four
            for i in [2, 6]: s.put(snare(), t0 + i*s.e, 0, .2)
            for i in [1, 3, 5, 7]: s.put(hat(1, .06), t0 + i*s.e, .3, .06)
        out[name] = s.render(name, .12)
    return out

def ex():
    """EX: its own tune. A race - a riff in the bass, and two voices (you on the left, the rival on the right)
    that take turns, trade bar by bar, then run side by side."""
    s = Song(190, 32); prog = ['Am','Am','F','G','Am','Am','F','E']*4
    M = [[81,0,84,0,88,0,86,84],[81,0,0,0,0,0,79,81],[84,0,81,0,77,0,81,84],[86,0,0,0,83,0,86,0],
         [88,0,86,0,84,0,81,0],[84,0,81,0,79,0,76,0],[77,0,81,0,84,0,89,0],[88,0,0,0,80,83,88,0]]
    V = [[69,0,72,0,76,0,74,72],[69,0,0,0,0,0,76,74],[72,0,69,0,65,0,69,72],[74,0,0,0,71,0,67,0],
         [76,0,74,0,72,0,69,0],[72,0,76,0,81,0,76,0],[77,0,76,0,72,0,69,0],[68,0,71,0,76,0,80,0]]
    def reed(m, d, v=1.0):                                   # the rival: a darker, buzzier voice
        t = t_(d); ph = np.cumsum(np.full(len(t), hz(m)))/SR % 1
        return lp(np.where(ph < .35, 1.0, -1.0), .18)*np.minimum(1, t/.01)*np.exp(-t*1.5)*np.minimum(1, (d - t)/.05)*v*.8
    you = lambda bars, b0, g=.36: leg(s, bars, b0, g, -.35)
    riv = lambda bars, b0, g=.36: leg(s, bars, b0, g, .35, syn=reed)
    you(M, 0); riv(V, 8)
    for k in range(4): you([M[2*k]], 16 + 2*k); riv([V[2*k + 1]], 17 + 2*k)
    you(M, 24, .33); riv(V, 24, .3)
    riff = [0, 0, 12, 0, 7, 0, 12, 10]
    for b, c in enumerate(prog):
        root = CH[c][0]; t0 = b*s.bar
        for i, o in enumerate(riff): s.put(bass(root + (o if c != 'E' or o != 10 else 8), .26), t0 + i*s.e, 0, .25)
        s.put(pad(CH[c][1], s.bar + .2), t0, 0, .07)
        for i in [0, 2, 4, 6]: s.put(kick(), t0 + i*s.e, 0, .55)
        s.put(kick(), t0 + 3*s.e, 0, .3)
        for i in [2, 6]: s.put(snare(), t0 + i*s.e, 0, .38)
        for i in range(16): s.put(hat(.6 if i % 2 else 1.0), t0 + i*s.s, -.3, .08)
    return s.render("ex", .07)

man = {"pad": PAD, "bgm": {}}
for fn in (title, stage1, stage2, ex): man["bgm"][fn.__name__] = round(fn(), 5)
man["bgm"].update(endless())
json.dump(man, open(os.path.join(OUT, "manifest.json"), "w"))
print(man)
