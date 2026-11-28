import numpy as np, wave, os
SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

def hz(m): return 440.0 * 2 ** ((m - 69) / 12)
def t_(d): return np.arange(int(SR * d)) / SR

def save(name, x, peak=0.89):
    x = np.tanh(x * 1.2)
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    if x.ndim == 1: x = np.stack([x, x], 1)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())

def lp(x, a):  # one-pole lowpass
    y = np.empty_like(x); acc = 0.0
    for i in range(len(x)):
        acc += a * (x[i] - acc); y[i] = acc
    return y

def fade(x, n=200):
    n = min(n, len(x) // 2)
    x = x.copy(); x[:n] *= np.linspace(0, 1, n); x[-n:] *= np.linspace(1, 0, n); return x

# ---------- instruments ----------
def pluck(m, d=0.45, v=1.0):       # marimba / pencil-tap like
    t = t_(d); f = hz(m)
    x = np.sin(2*np.pi*f*t) + 0.35*np.sin(2*np.pi*f*4*t)*np.exp(-t*30) + 0.2*np.sin(2*np.pi*f*2*t)*np.exp(-t*12)
    return fade(x * np.exp(-t*9) * v, 40)

def soft(m, d=0.2, v=1.0):         # soft arp
    t = t_(d); f = hz(m)
    x = np.sin(2*np.pi*f*t) + 0.25*np.sign(np.sin(2*np.pi*f*t))
    return fade(lp(x, 0.25) * np.exp(-t*14) * v, 60)

def bass(m, d=0.22, v=1.0):
    t = t_(d); f = hz(m)
    x = np.sin(2*np.pi*f*t) + 0.5*np.sin(2*np.pi*2*f*t) + 0.25*np.sin(2*np.pi*3*f*t)
    return fade(x * np.exp(-t*7) * v, 80)

def kick(v=1.0):
    t = t_(0.18); f = 45 + 110*np.exp(-t*38)
    return fade(np.sin(2*np.pi*np.cumsum(f)/SR) * np.exp(-t*20) * v, 20)

def snare(v=1.0):                  # brushy, paper-like
    t = t_(0.14); n = rng.standard_normal(len(t))
    n = n - lp(n, 0.15)
    return fade((n*0.8 + 0.4*np.sin(2*np.pi*190*t)) * np.exp(-t*30) * v, 20)

def hat(v=1.0, d=0.04):
    t = t_(d); n = rng.standard_normal(len(t)); n = n - lp(n, 0.5)
    return n * np.exp(-t*90) * v

def scratch(v=1.0, d=0.09):        # pencil scribble as percussion
    t = t_(d); n = rng.standard_normal(len(t)); n = lp(n - lp(n, 0.08), 0.35)
    return fade(n * (0.6 + 0.4*np.sin(2*np.pi*55*t)) * np.exp(-t*18) * v, 100)

# ---------- BGM ----------
def bgm():
    bpm = 152; e = 60/bpm/2; s = e/2            # 8th, 16th
    bars = 16; L = int(SR * e * 8 * bars)
    mix = np.zeros((L, 2))
    def put(x, pos, pan=0.0, g=1.0):
        i = int(pos * SR)
        idx = (i + np.arange(len(x))) % L       # wrap tails for a seamless loop
        np.add.at(mix[:, 0], idx, x * g * (1 - max(0, pan)))
        np.add.at(mix[:, 1], idx, x * g * (1 + min(0, pan)))
    chords = [(48,[60,64,67]),(43,[59,62,67]),(45,[60,64,69]),(41,[60,65,69])]*2 + \
             [(41,[60,65,69]),(43,[59,62,67]),(40,[59,64,67]),(45,[60,64,69]),
              (41,[60,65,69]),(43,[59,62,67]),(48,[60,64,67]),(48,[60,64,67])]
    mel = [[76,0,79,0,84,0,79,76],[74,0,79,0,83,0,79,74],[72,76,81,0,79,0,76,0],[77,0,81,0,79,77,76,74],
           [76,0,79,0,84,0,86,84],[83,0,79,0,74,0,79,83],[84,0,81,0,76,0,81,84],[81,0,79,0,77,76,74,0],
           [81,0,84,0,81,0,77,0],[83,0,86,0,83,0,79,0],[79,0,83,0,79,76,0,76],[81,0,0,76,81,0,84,0],
           [84,0,81,0,77,0,81,84],[86,0,83,0,79,0,83,86],[88,0,0,84,0,79,84,0],[84,0,79,0,76,79,84,0]]
    for b in range(bars):
        t0 = b * e * 8; root, ch = chords[b]
        for i, m in enumerate(mel[b]):
            if m:
                put(pluck(m, 0.5), t0 + i*e, -0.15, 0.55)
                put(pluck(m, 0.3), t0 + i*e + e*1.5, 0.5, 0.12)   # echo
        for i in range(16):                                        # arp
            m = ch[[0,1,2,1][i % 4]] + (12 if i % 8 >= 4 else 0)
            put(soft(m, 0.16), t0 + i*s, 0.35, 0.16)
        for i in [0, 3, 4, 6, 7]:                                  # bass
            put(bass(root if i != 7 else root + 7), t0 + i*e, 0, 0.5)
        for i in [0, 3, 4] + ([7] if b % 4 == 3 else []):
            put(kick(), t0 + i*e, 0, 0.75)
        for i in [2, 6]:
            put(snare(), t0 + i*e, 0, 0.4)
        for i in range(16):
            put(hat(0.6 if i % 2 else 1.0), t0 + i*s + (s*0.12 if i % 2 else 0), -0.3, 0.1)
        if b >= 4:
            for i in [1, 5, 7] if b % 2 else [3, 5]:
                put(scratch(), t0 + i*e, 0.4, 0.22)
    save("bgm_stage_loop.wav", mix)

# ---------- SE ----------
def sweep(f0, f1, d, k=1.0, shape="sin"):
    t = t_(d); f = f0 + (f1 - f0) * (t/d) ** k
    ph = 2*np.pi*np.cumsum(f)/SR
    return np.sin(ph) if shape == "sin" else lp(np.sign(np.sin(ph)), 0.3)

def seq(notes, step, d=0.25, fn=pluck):
    L = int(SR * (step*(len(notes)-1) + d)) + 1; x = np.zeros(L)
    for i, m in enumerate(notes):
        n = fn(m, d); p = int(i*step*SR); x[p:p+len(n)] += n
    return x

def se():
    t = t_(0.16); save("se_jump.wav", fade(sweep(380, 900, 0.16, 0.6) * np.exp(-t*10)))
    t = t_(0.22)
    save("se_hopping.wav", fade(sweep(240, 620, 0.22, 1.6) * (1+0.3*np.sin(2*np.pi*30*t)) * np.exp(-t*9)))
    # drawing: loopable scribble
    d = 0.6; t = t_(d); n = rng.standard_normal(len(t)); n = lp(n - lp(n, 0.06), 0.3)
    x = n * (0.55 + 0.45*np.sin(2*np.pi*10*t)) * (0.8 + 0.2*np.sin(2*np.pi*5*t))
    k = 2000; x[:k] = x[:k]*np.linspace(0,1,k) + x[-k:]*np.linspace(1,0,k); x = x[:-k]
    save("se_draw_loop.wav", x, 0.5)
    save("se_ink_get.wav", seq([72, 76, 79], 0.06, 0.28))
    t = t_(0.2); save("se_ink_empty.wav", fade(sweep(300, 140, 0.2, 1, "sq") * np.exp(-t*8)), 0.6)
    t = t_(0.45); n = rng.standard_normal(len(t))
    save("se_gameover.wav", fade(sweep(520, 70, 0.45, 0.5, "sq")*np.exp(-t*5) + 0.5*lp(n, 0.2)*np.exp(-t*25)))
    save("se_goal.wav", seq([72, 76, 79, 84, 79, 84, 88], 0.09, 0.6))
    t = t_(0.05); save("se_button.wav", fade(np.sin(2*np.pi*880*t) * np.exp(-t*70)), 0.6)
    w = sweep(200, 1400, 0.35, 2.0) * np.linspace(0.2, 1, int(SR*0.35)) * 0.4
    a = seq([67, 72, 76, 79, 84], 0.06, 0.3); m = np.zeros(max(len(w), len(a))); m[:len(w)] += w; m[:len(a)] += a
    save("se_transform.wav", fade(m))
    save("se_respawn.wav", seq([72, 79], 0.07, 0.25, soft))
    save("se_countdown.wav", fade(pluck(76, 0.18)), 0.7)
    save("se_start.wav", fade(pluck(88, 0.4)))
    t = t_(0.3); n = rng.standard_normal(len(t)); n = n - lp(n, 0.2)
    save("se_land.wav", fade(np.sin(2*np.pi*90*t)*np.exp(-t*40) + 0.7*np.sin(2*np.pi*240*t)*np.exp(-t*45) + 0.4*n*np.exp(-t*60)), 0.6)

se()
for f in sorted(os.listdir(OUT)): print(f, os.path.getsize(os.path.join(OUT, f)))
