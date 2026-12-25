"""엔딩 음악 두 곡을 합성한다. 악보도 소리도 여기 있는 것이 전부다 (남의 음원을 쓰지 않는다).
  bgm_ending_mayor.ogg  구구 행진곡 (백기와 황금 비둘기)   bgm_ending_panic.ogg  쫓기는 구청장
  python3 tools/build_ending_music.py        # numpy, ffmpeg 필요"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parents[1]/'assets/audio/bgm'
STEPS = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
rng = np.random.default_rng(47)


def hz(name):
    """'C5', 'G#4', 'Bb3' → 주파수"""
    n = STEPS[name[0]]+(name[1] == '#')-(name[1] == 'b')
    return 440.*2**((n+12*(int(name[-1])+1)-69)/12)


def env(n, a, d, hold=1.):
    """처음 a초 동안 커지고 마지막 d초 동안 사라진다"""
    t = np.arange(n)/SR
    return np.minimum(1., t/a)*np.clip((n/SR-t)/d, 0, 1)**.8*hold


def tone(f, seconds, parts, vib=0., bright=0.):
    n = int(seconds*SR)
    t = np.arange(n)/SR
    wobble = 1.+vib*np.sin(2*np.pi*5.6*t)*np.clip((t-.12)*5, 0, 1)
    ph = 2*np.pi*f*np.cumsum(wobble)/SR
    out = np.zeros(n)
    for h, a in enumerate(parts, 1):
        if f*h < 15000:
            out += a*np.sin(h*ph)*np.exp(-bright*h*t)
    return out


BRASS = [1., .72, .58, .40, .28, .19, .13, .09, .06]


def trumpet(f, d):
    x = tone(f*.9985, d, BRASS, .0045, .35)+tone(f*1.0018, d, BRASS, .005, .35)
    return x*env(len(x), .018, .07)*.16


def horn(f, d):
    x = tone(f, d, [1., .45, .22, .10, .04], .002, 1.6)
    return x*env(len(x), .012, .06)*np.exp(-np.arange(len(x))/SR*3.2)*.20


def tuba(f, d):
    x = tone(f, d, [1., .62, .30, .16, .07], 0., 1.4)
    return x*env(len(x), .014, .08)*np.exp(-np.arange(len(x))/SR*1.6)*.42


def piccolo(f, d):
    x = tone(f, d, [1., .16, .05], .007)
    x += rng.normal(0, .035, len(x))
    return x*env(len(x), .02, .05)*.13


def bells(f, d):
    n = int(max(d, .9)*SR)
    t = np.arange(n)/SR
    return (np.sin(2*np.pi*f*t)*np.exp(-t*4.2)+.42*np.sin(2*np.pi*f*2.76*t)*np.exp(-t*8)+.18*np.sin(2*np.pi*f*5.4*t)*np.exp(-t*15))*.15


def xylo(f, d):
    n = int(.34*SR)
    t = np.arange(n)/SR
    return (np.sin(2*np.pi*f*t)*np.exp(-t*13)+.38*np.sin(2*np.pi*f*3.93*t)*np.exp(-t*30)+.12*np.sin(2*np.pi*f*9.6*t)*np.exp(-t*55))*.32


def coo(f, d):
    """구구~ : 목을 울리는 낮은 소리"""
    n = int(d*SR)
    t = np.arange(n)/SR
    f0 = f*(1.+.10*np.sin(np.pi*np.clip(t/d, 0, 1)))
    ph = 2*np.pi*np.cumsum(f0)/SR
    purr = .72+.28*np.sin(2*np.pi*27*t)
    return (np.sin(ph)+.28*np.sin(2*ph)+.08*np.sin(3*ph))*purr*np.sin(np.pi*np.clip(t/d, 0, 1))**.7*.30


def band(x, low, high):
    s = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1/SR)
    return np.fft.irfft(s*(1/(1+(low/np.maximum(f, 1))**6))*(1/(1+(f/high)**6)), len(x))


def snare(v=1.):
    n = int(.20*SR)
    t = np.arange(n)/SR
    return (band(rng.normal(0, 1, n), 900, 8200)*np.exp(-t*24)*.34+np.sin(2*np.pi*188*t)*np.exp(-t*30)*.30)*v


def drum(v=1.):
    n = int(.36*SR)
    t = np.arange(n)/SR
    return np.sin(2*np.pi*(46*t+70*(1-np.exp(-t*26))/26))*np.exp(-t*10)*.62*v


def cymbal(v=1., long=1.3):
    n = int(long*SR)
    t = np.arange(n)/SR
    return band(rng.normal(0, 1, n), 3800, 15000)*np.exp(-t*3.4/long)*.20*v


def block(f=980, v=1.):
    n = int(.09*SR)
    t = np.arange(n)/SR
    return np.sin(2*np.pi*f*t)*np.exp(-t*52)*.30*v


class Song:
    def __init__(self, bpm, bars):
        self.beat = 60./bpm
        self.n = int(bars*4*self.beat*SR)
        self.left = np.zeros(self.n)
        self.right = np.zeros(self.n)

    def put(self, sound, at, pan=0., gain=1.):
        """at은 박자. 끝을 넘으면 처음으로 이어 붙여 되풀이가 매끄럽다."""
        i = (int(at*self.beat*SR)+np.arange(len(sound))) % self.n
        np.add.at(self.left, i, sound*gain*np.cos((pan+1)*np.pi/4)*1.2)
        np.add.at(self.right, i, sound*gain*np.sin((pan+1)*np.pi/4)*1.2)

    def tune(self, play, text, at=0., pan=0., gain=1., gate=.92):
        """'C5:1 E5:.5 -:1' 처럼 음과 박자를 적은 악보"""
        for word in text.split():
            name, length = word.split(':')
            length = float(length)
            if name != '-':
                self.put(play(hz(name), length*self.beat*gate), at, pan, gain)
            at += length
        return at

    def save(self, name, wet=.16, peak=.80):
        room = int(1.1*SR)
        t = np.arange(room)/SR
        mix = []
        for x in (self.left, self.right):
            tail = rng.normal(0, 1, room)*np.exp(-t*5.2)
            tail = band(tail, 250, 6000)
            tail /= np.sqrt((tail**2).sum())
            k = np.zeros(self.n)
            k[:room] = tail
            mix.append(x+wet*np.fft.irfft(np.fft.rfft(x)*np.fft.rfft(k), self.n))
        both = np.stack(mix, 1)
        both = np.tanh(both/np.abs(both).max()*1.5)
        both *= peak/np.abs(both).max()
        with tempfile.TemporaryDirectory() as d:
            path = Path(d)/'a.wav'
            with wave.open(str(path), 'wb') as w:
                w.setnchannels(2)
                w.setsampwidth(2)
                w.setframerate(SR)
                w.writeframes((both*32767).astype('<i2').tobytes())
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(path), '-c:a', 'libvorbis', '-q:a', '4', '-map_metadata', '-1', str(OUT/name)], check=True)
        print(f'{name}: {self.n/SR:.1f}초, 크기 {np.sqrt((both**2).mean()):.3f}')


CHORDS = {'C': ('C2', 'G1', 'E4 G4 C4'), 'F': ('F1', 'C2', 'F4 A4 C4'), 'G': ('G1', 'D2', 'D4 G4 B3'), 'Dm': ('D2', 'A1', 'D4 F4 A3'),
          'Am': ('A1', 'E2', 'E4 A4 C4'), 'E': ('E2', 'B1', 'E4 G#4 B3'), 'Bb': ('Bb1', 'F2', 'D4 F4 Bb3')}


def oompah(song, chords, k=1., swing=0.):
    for bar, name in enumerate(chords):
        root, fifth, triad = CHORDS[name]
        for beat, note in ((0, root), (2, fifth)):
            song.put(tuba(hz(note[:-1]+str(int(note[-1])+1)), song.beat*.85), bar*4+beat, 0., k)
        for beat in (1, 3):
            for i, note in enumerate(triad.split()):
                song.put(horn(hz(note), song.beat*.42), bar*4+beat, -.35+.3*i, .75*k)


def march():
    s = Song(126, 16)
    oompah(s, 'C F Dm G C F G C C Am Dm G C F G C'.split())
    a = '''G4:.5 C5:.5 E5:.5 C5:.5 G5:1 E5:1  F5:.5 E5:.5 D5:.5 F5:.5 E5:1 C5:1  A4:.5 D5:.5 F5:.5 D5:.5 A5:1 F5:1  G5:.5 F5:.5 E5:.5 D5:.5 G5:2
           G4:.5 C5:.5 E5:.5 C5:.5 G5:1 E5:1  A5:1 G5:.5 F5:.5 E5:1 A5:1  G5:.5 E5:.5 F5:.5 D5:.5 B4:1 D5:1  C5:1 G4:.5 G4:.5 C5:2'''
    b = '''E5:1.5 F5:.5 G5:1 C6:1  B5:.5 A5:.5 G5:1 E5:2  F5:1.5 G5:.5 A5:1 D6:1  C6:.5 B5:.5 A5:1 G5:2
           C6:1 G5:.5 E5:.5 C6:1 G5:.5 E5:.5  A5:1 F5:.5 C5:.5 A5:1 F5:.5 C5:.5  G5:.5 A5:.5 B5:.5 G5:.5 D6:1 B5:1  C6:1 G5:.5 G5:.5 C6:1 -:1'''
    s.tune(trumpet, a, 0., -.15)
    s.tune(trumpet, b, 32., -.15)
    # 아래 성부
    low = '''E4:2 E4:2  A4:2 G4:2  F4:2 F4:2  B4:2 B4:2  E4:2 C5:2  C5:2 C5:2  B4:2 G4:2  E4:2 E4:2'''
    s.tune(horn, low, 0., .35, .9)
    s.tune(horn, '''C5:2 E5:2  C5:2 C5:2  A4:2 F5:2  B4:2 D5:2  E5:2 E5:2  F5:2 F5:2  D5:2 F5:2  E5:2 E5:1 -:1''', 32., .35, .9)
    # 피콜로와 종
    s.tune(piccolo, '''-:3 G6:.25 A6:.25 G6:.5  -:3 C7:.25 B6:.25 G6:.5  -:3 D7:.25 C7:.25 A6:.5  -:2 G6:.25 A6:.25 B6:.25 C7:.25 D7:1''', 16., .45)
    s.tune(piccolo, '''G6:.5 E6:.5 G6:.5 E6:.5 C7:1 G6:1  E6:.5 C6:.5 E6:.5 A6:.5 G6:2  A6:.5 F6:.5 A6:.5 D7:.5 C7:1 A6:1  G6:.25 A6:.25 B6:.25 C7:.25 D7:1 B6:2
        C7:.5 G6:.5 E6:.5 G6:.5 C7:.5 G6:.5 E6:.5 G6:.5  A6:.5 F6:.5 C6:.5 F6:.5 A6:.5 F6:.5 C6:.5 F6:.5  B6:.25 C7:.25 D7:.5 B6:.5 G6:.5 F7:1 D7:1  E7:1 -:.5 G6:.5 C7:1 -:1''', 32., .45, .85)
    s.tune(bells, 'C6:2 E6:2 F6:2 E6:2 D6:2 F6:2 G6:4 C6:2 E6:2 F6:2 A6:2 B5:2 D6:2 C6:4', 0., .55, .5)
    # 비둘기도 한 소절씩 거든다
    for bar in (3, 7, 11, 15):
        s.put(coo(330, s.beat*.55), bar*4+2, .1, 1.)
        s.put(coo(294, s.beat*.40), bar*4+2.66, .1, .9)
        s.put(coo(294, s.beat*.55), bar*4+3.1, .1, .9)
    for bar in range(16):
        s.put(drum(), bar*4)
        s.put(drum(.8), bar*4+2)
        for beat, v in ((1, .9), (3, .9), (.5, .35), (1.5, .4), (2.5, .4), (3.5, .5), (1.75, .3), (3.75, .4)):
            s.put(snare(v), bar*4+beat, .15, .72)
        for beat in (1, 3):
            s.put(cymbal(.32, .3), bar*4+beat, -.4)
        if bar in (3, 7, 11, 15):
            for i in range(8):
                s.put(snare(.25+.07*i), bar*4+3+i*.125, .15, .72)
    for bar, v in ((0, 1.), (8, 1.), (4, .55), (12, .7)):
        s.put(cymbal(v, 1.6), bar*4, -.3)
    s.save('bgm_ending_mayor.ogg')


def panic():
    s = Song(168, 8)
    oompah(s, 'Am Am Dm E Am Bb E Am'.split(), .85)
    run = '''A4 C5 E5 C5 A4 C5 E5 C5  A4 C5 E5 A5 G#5 E5 B4 E5  F4 A4 D5 A4 F4 A4 D5 F5  E5 D#5 E5 D#5 E5 B4 G#4 E4
             A4 C5 E5 C5 A4 C5 E5 C5  Bb4 D5 F5 D5 Bb4 D5 F5 A5  G#5 A5 G#5 F5 E5 D5 C5 B4  A4 E5 A5 - A4 - E4 -'''.split()
    s.tune(xylo, ' '.join(w+':.5' for w in run), 0., -.25)
    s.tune(piccolo, '''-:4  -:2 A6:.25 G#6:.25 A6:.25 G#6:.25 E6:1  -:4  E6:.25 D#6:.25 E6:.25 F6:.25 E6:1 -:2  -:4  -:2 F6:.25 E6:.25 F6:.25 G6:.25 A6:1  G#6:1 F6:1 E6:1 D6:1  C6:.5 E6:.5 A6:1 -:2''', 0., .4, .8)
    s.tune(trumpet, '''-:12 E5:.25 -:.75 E5:.25 -:.75 E5:.5 G#4:.5 -:1  -:4 Bb4:.5 -:.5 D5:.5 -:.5 F5:1 -:1  E5:.5 -:.5 D5:.5 -:.5 C5:.5 -:.5 B4:.5 -:.5  A4:.5 -:.5 A4:.5 -:2.5''', 0., .15, .55, .8)
    for bar in range(8):
        for k in range(8):
            s.put(block(1180 if k % 2 else 820, .55 if k % 4 else .8), bar*4+k*.5, .5)
        s.put(drum(.9), bar*4)
        s.put(drum(.7), bar*4+2)
        for beat in (1, 3):
            s.put(snare(.8), bar*4+beat, .1, .7)
        for beat in (.5, 1.5, 2.5, 3.5):
            s.put(snare(.3), bar*4+beat, .1, .7)
    s.put(cymbal(.8, 1.4), 0., -.3)
    for i in range(10):
        s.put(snare(.2+.07*i), 31+i*.1, .1, .7)
    s.save('bgm_ending_panic.ogg')


if __name__ == '__main__':
    march()
    panic()
