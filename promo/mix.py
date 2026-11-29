# Mixes the promo soundtrack from timeline.json: game BGM, the game's own sound effects at the moments they
# happened in each take (same volumes as the game), the draw loop, Zundamon's lines, and small UI sounds.
# uv run --with numpy python promo/mix.py  -> work/mix.wav
import json, os, subprocess, wave, numpy as np
here = os.path.dirname(os.path.abspath(__file__))
TL = json.load(open(os.path.join(here, 'timeline.json')))
SR = 48000; FPS = TL.get('fps', 60); N = int(TL['duration'] * SR)
AUD = os.path.join(here, '../prototype/audio')

def load(path):
    out = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-'], capture_output=True, check=True).stdout
    return np.frombuffer(out, dtype=np.float32).reshape(-1, 2).copy()

L = np.zeros((N, 2), np.float32)
def add(buf, t, gain=1.0, rate=1.0):
    if rate != 1.0:
        idx = np.arange(0, len(buf) - 1, rate); i0 = idx.astype(int); f = (idx - i0)[:, None]
        buf = buf[i0] * (1 - f) + buf[i0 + 1] * f
    s = int(t * SR)
    if s >= N: return
    if s < 0: buf = buf[-s:]; s = 0
    n = min(len(buf), N - s); L[s:s + n] += buf[:n] * gain

se = {k: load(f'{AUD}/se_{k}.wav') for k in ['button', 'start', 'draw_loop', 'gameover', 'goal', 'hopping', 'ink_get', 'land', 'transform']}

def out_time(cut, fr):
    m = cut['map']
    for (ta, fa), (tb, fb) in zip(m, m[1:]):
        if fb != fa and min(fa, fb) <= fr < max(fa, fb):
            return ta + (tb - ta) * (fr - fa) / (fb - fa)
    return None

# game sounds of every cut
draw_env = np.zeros(N, np.float32)
for cut in TL['cuts']:
    if not cut.get('take'): continue
    meta = json.load(open(os.path.join(here, 'takes', cut['take'], 'meta.json')))
    gain_cut = cut.get('sfx', 1.0)
    for e in meta['log']:
        if e['f'] != 'se': continue
        t = out_time(cut, e['fr'])
        if t is None or not (cut['t0'] <= t < cut['t1']): continue
        a = e['a']; name = a[0]; vol = a[1] if len(a) > 1 and a[1] is not None else 1; rate = a[2] if len(a) > 2 and a[2] else 1
        if name in se: add(se[name], t, 0.8 * vol * gain_cut * 1.2, rate)
    # draw loop on/off per output frame (the game calls draw() every step)
    # the bot draws without a finger, so the pencil being on the page is what turns the draw sound on
    st = [f.get('px') is not None and f['st'] == 'run' for f in meta['frames']]
    for n in range(int(cut['t0'] * FPS), int(cut['t1'] * FPS)):
        m = cut['map']; t = n / FPS
        for (ta, fa), (tb, fb) in zip(m, m[1:]):
            if ta <= t <= tb: fr = round(fa + (fb - fa) * (t - ta) / (tb - ta)); break
        else: fr = m[-1][1]
        if 0 <= fr < len(st) and st[fr] and not cut.get('noDraw'): draw_env[int(t * SR):int((t + 1 / FPS) * SR)] = 1
# smooth the draw envelope (20 ms) and lay the loop under it
k = int(.02 * SR); env = np.convolve(draw_env, np.ones(k) / k, mode='same')
dl = se['draw_loop']; reps = np.tile(dl, (N // len(dl) + 1, 1))[:N]
drawl = reps * (env[:, None] * 0.09 * 0.8 * 2.6); L += drawl

# voice lines, BGM ducked under them
voice = np.zeros((N, 2), np.float32); duck = np.zeros(N, np.float32)
for v in TL['voice']:
    b = load(os.path.join(here, 'voice', v['file'] + '.wav'))
    s = int(v['t'] * SR); n = min(len(b), N - s)
    b = b * (10 ** (-17 / 20) / (np.sqrt((b[np.abs(b).sum(1) > 1e-3] ** 2).mean()) + 1e-9))  # every line at the same loudness
    voice[s:s + n] += b[:n] * v.get('gain', 1.0); duck[s:s + n] = 1
k = int(.12 * SR); duck = np.convolve(duck, np.ones(k) / k, mode='same')
bg = load(f"{AUD}/{TL['bgm']['file']}")[int(TL['bgm'].get('offset', .5) * SR):]
bgm = np.zeros((N, 2), np.float32); n = min(len(bg), N); bgm[:n] = bg[:n]
fade = np.ones(N, np.float32); fo = int(TL['bgm'].get('fadeOut', 1.2) * SR); fade[-fo:] = np.linspace(1, 0, fo)
fi = int(.08 * SR); fade[:fi] = np.linspace(0, 1, fi)
bgm *= ((TL['bgm'].get('vol', .5)) * (1 - .66 * duck) * fade)[:, None]
L += bgm + voice
def _db(a): return round(20*np.log10(np.sqrt((a**2).mean())+1e-9),1)
_vm=np.abs(voice).sum(1)>1e-4
print('stems: voice',_db(voice[_vm]),' bgm(all)',_db(bgm),' bgm(under voice)',_db(bgm[_vm]),' bgm(alone)',_db(bgm[~_vm]),' draw',_db(drawl),' sfx',_db(L-bgm-voice-drawl))

# extra one-shots from the timeline (caption pops, end card)
for s in TL.get('sfx', []):
    add(se[s['se']], s['t'], s.get('gain', .4), s.get('rate', 1))
# whoosh on each cut: a short band-passed noise sweep
rng = np.random.default_rng(7)
for cut in TL['cuts'][1:]:
    if cut.get('whoosh') is False: continue
    n = int(.22 * SR); x = rng.standard_normal(n).astype(np.float32)
    x = np.convolve(x, np.ones(18) / 18, mode='same'); e = np.sin(np.linspace(0, np.pi, n)) ** 2
    w = (x * e * .5)[:, None].repeat(2, 1); add(w, cut['t0'] - .12, .3)

L = np.tanh(L * 0.9) / 0.9 * 0.97
os.makedirs(os.path.join(here, 'work'), exist_ok=True)
with wave.open(os.path.join(here, 'work/mix_raw.wav'), 'wb') as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((np.clip(L, -1, 1) * 32767).astype('<i2').tobytes())
# TikTok-ish loudness
subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', os.path.join(here, 'work/mix_raw.wav'), '-af', 'loudnorm=I=-14:TP=-1.5:LRA=9', '-ar', str(SR), os.path.join(here, 'work/mix.wav')], check=True)
print('mix ok', TL['duration'], 's')
