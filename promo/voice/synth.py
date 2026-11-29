# Zundamon lines from lines.json via the local VOICEVOX engine: [file, style, text, speed, pitch, intonation]
# python3 -I promo/voice/synth.py [file ...]   (no args: all lines)
import json, os, sys, urllib.request, urllib.parse, wave
here = os.path.dirname(os.path.abspath(__file__)); H = 'http://127.0.0.1:50021'
only = sys.argv[1:]
def post(path, body=None, **q):
    r = urllib.request.Request(H + path + '?' + urllib.parse.urlencode(q), data=body, method='POST', headers={'Content-Type': 'application/json'})
    return urllib.request.urlopen(r).read()
for row in json.load(open(os.path.join(here, 'lines.json'))):
    f, sp, text, speed = row[:4]; pitch = row[4] if len(row) > 4 else 0; inton = row[5] if len(row) > 5 else 1
    if only and f not in only: continue
    q = json.loads(post('/audio_query', text=text, speaker=sp))
    q.update(speedScale=speed, pitchScale=pitch, intonationScale=inton, outputSamplingRate=48000, prePhonemeLength=0.05, postPhonemeLength=0.1)
    open(os.path.join(here, f + '.wav'), 'wb').write(post('/synthesis', json.dumps(q).encode(), speaker=sp))
    w = wave.open(os.path.join(here, f + '.wav')); print(f, round(w.getnframes() / w.getframerate(), 2), 's', text)
