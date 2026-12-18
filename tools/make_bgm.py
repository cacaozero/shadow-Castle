# Shadow Castle BGM: every track is composed and synthesized from scratch by this script
# (no samples, no existing melodies). Melodies come from seeded random motifs, so they are original.
# Usage: python3 tools/make_bgm.py assets/bgm      (needs numpy, scipy, ffmpeg with libvorbis)
# Each track loops seamlessly: the reverb/release tail past the loop end is folded back onto the start.
import numpy as np, sys, os, subprocess, wave
from scipy import signal

SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/bgm"
ONLY = sys.argv[2:]   # optional: track names to render

HARM = [0, 2, 3, 5, 7, 8, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]
DORIAN = [0, 2, 3, 5, 7, 9, 10]
PHRYG = [0, 1, 3, 5, 7, 8, 10]


def hz(m): return 440.0 * 2 ** ((m - 69) / 12.0)


# ---------------------------------------------------------------- oscillators
def phase(f, n, vib=0.0, vib_rate=5.0, vib_delay=0.0):
	t = np.arange(n) / SR
	ff = np.full(n, f, float)
	if vib > 0:
		ramp = np.clip((t - vib_delay) / 0.4, 0, 1)
		ff = ff * (1 + vib * ramp * np.sin(2 * np.pi * vib_rate * t))
	return np.cumsum(ff) / SR, ff / SR


def saw(f, n, **kw):
	ph, dt = phase(f, n, **kw)
	t = ph % 1.0
	y = 2 * t - 1
	# polyBLEP to soften aliasing
	m = t < dt
	x = t[m] / dt[m]; y[m] -= x + x - x * x - 1
	m = t > 1 - dt
	x = (t[m] - 1) / dt[m]; y[m] -= x * x + x + x + 1
	return y


def sine(f, n, **kw):
	ph, _ = phase(f, n, **kw)
	return np.sin(2 * np.pi * ph)


def adsr(n, a=0.01, d=0.1, s=0.7, r=0.2, rel_at=None):
	t = np.arange(n) / SR
	rel_at = (n / SR - r) if rel_at is None else rel_at
	e = np.where(t < a, t / max(a, 1e-4), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
	e = np.where(t > rel_at, e * np.exp(-(t - rel_at) / max(r / 4, 1e-4)), e)
	return e


def decay(n, k):
	t = np.arange(n) / SR
	return np.exp(-t * k) * np.minimum(1, t / 0.002)


_sos = {}
def filt(x, kind, f):
	key = (kind, tuple(np.atleast_1d(f)))
	if key not in _sos:
		_sos[key] = signal.butter(2, f, btype=kind, fs=SR, output="sos")
	return signal.sosfilt(_sos[key], x)


_rng = np.random.default_rng(1)
def noise(n): return _rng.uniform(-1, 1, n)


# ---------------------------------------------------------------- instruments (mono, length = dur + release)
def i_strings(f, dur, bright=1800):
	n = int(SR * (dur + 0.9))
	y = sum(saw(f * 2 ** (c / 1200), n, vib=0.004, vib_rate=5.2 + c * 0.05, vib_delay=0.2) for c in (-8, 0, 8))
	y = filt(y, "low", bright)
	return y * adsr(n, a=0.25, d=0.5, s=0.85, r=0.9, rel_at=dur) * 0.33


def i_pad(f, dur, bright=900):
	n = int(SR * (dur + 1.6))
	y = sum(saw(f * 2 ** (c / 1200), n) for c in (-11, -4, 4, 11))
	y = filt(y, "low", bright)
	return y * adsr(n, a=1.0, d=1.0, s=0.9, r=1.6, rel_at=dur) * 0.22


def i_organ(f, dur):
	n = int(SR * (dur + 0.4))
	t = np.arange(n) / SR
	y = sum(a * np.sin(2 * np.pi * f * h * t) for h, a in ((0.5, 0.5), (1, 1), (2, 0.6), (3, 0.3), (4, 0.25), (6, 0.1), (8, 0.08)))
	y *= 1 + 0.08 * np.sin(2 * np.pi * 6.2 * t)
	return y * adsr(n, a=0.04, d=0.3, s=0.9, r=0.35, rel_at=dur) * 0.22


def i_choir(f, dur, vowel="ah"):
	n = int(SR * (dur + 1.2))
	y = sum(saw(f * 2 ** (c / 1200), n, vib=0.006, vib_rate=4.6 + c * 0.03) for c in (-10, 0, 10))
	forms = {"ah": ((700, 1.0), (1150, 0.6), (2700, 0.25)), "oo": ((330, 1.0), (850, 0.35), (2400, 0.1))}[vowel]
	z = sum(a * filt(y, "band", (fr * 0.85, fr * 1.15)) for fr, a in forms)
	return z * adsr(n, a=0.5, d=0.6, s=0.9, r=1.2, rel_at=dur) * 0.5


def i_pluck(f, dur, damp=0.996, bright=1.0):
	n = int(SR * min(dur + 1.0, 4.0))
	p = max(2, int(round(SR / f)))
	exc = np.zeros(n)
	burst = noise(p)
	if bright < 1.0:
		burst = filt(burst, "low", 1500 + 6000 * bright)
	exc[:p] = burst
	a = np.zeros(p + 2); a[0] = 1; a[p] = -damp * 0.5; a[p + 1] = -damp * 0.5
	y = signal.lfilter([1.0], a, exc)
	y *= adsr(n, a=0.001, d=9, s=1.0, r=0.3, rel_at=dur + 0.4)
	return filt(y, "high", 60) * 0.5


def i_bell(f, dur, k=1.6):
	n = int(SR * (dur + 3.0))
	t = np.arange(n) / SR
	y = sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * k * (1 + i * 0.9)) for i, (r, a) in enumerate(((1, 1), (2.0, 0.45), (2.76, 0.4), (5.4, 0.18), (8.93, 0.08))))
	return y * np.minimum(1, t / 0.002) * 0.35


def i_celesta(f, dur):
	n = int(SR * (dur + 1.8))
	t = np.arange(n) / SR
	y = np.sin(2 * np.pi * f * t) * np.exp(-t * 2.2) + 0.25 * np.sin(2 * np.pi * f * 4 * t) * np.exp(-t * 7) + 0.1 * np.sin(2 * np.pi * f * 9.8 * t) * np.exp(-t * 14)
	return y * np.minimum(1, t / 0.002) * 0.4


def i_flute(f, dur):
	n = int(SR * (dur + 0.4))
	y = sine(f, n, vib=0.007, vib_rate=5.0, vib_delay=0.25) + 0.12 * sine(f * 2, n) + 0.05 * filt(noise(n), "band", (f, f * 3))
	return y * adsr(n, a=0.08, d=0.3, s=0.85, r=0.3, rel_at=dur) * 0.35


def i_brass(f, dur):
	n = int(SR * (dur + 0.35))
	y = sum(saw(f * 2 ** (c / 1200), n, vib=0.005, vib_rate=5.5, vib_delay=0.3) for c in (-5, 5))
	t = np.arange(n) / SR
	bright = np.exp(-t * 3.0)
	y = bright * filt(y, "low", 3200) + (1 - bright) * filt(y, "low", 1300)
	return y * adsr(n, a=0.05, d=0.4, s=0.8, r=0.3, rel_at=dur) * 0.3


def i_bass(f, dur):
	n = int(SR * (dur + 0.2))
	y = filt(saw(f, n), "low", 380) * 0.8 + 0.6 * sine(f, n)
	y = np.tanh(y * 1.5)
	return y * adsr(n, a=0.008, d=0.25, s=0.75, r=0.15, rel_at=dur) * 0.45


def i_stacc(f, dur):
	n = int(SR * (min(dur, 0.3) + 0.15))
	y = sum(saw(f * 2 ** (c / 1200), n) for c in (-6, 6))
	y = filt(y, "low", 2400)
	return y * decay(n, 9) * 0.28


# ---------------------------------------------------------------- percussion
def p_kick(v=1.0):
	n = int(SR * 0.45); t = np.arange(n) / SR
	f = 45 + 90 * np.exp(-t * 30)
	return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7) * 0.9 * v


def p_snare(v=1.0):
	n = int(SR * 0.3); t = np.arange(n) / SR
	y = filt(noise(n), "band", (900, 7000)) * np.exp(-t * 16) + 0.4 * np.sin(2 * np.pi * 190 * t) * np.exp(-t * 25)
	return y * 0.6 * v


def p_hat(v=1.0):
	n = int(SR * 0.08)
	return filt(noise(n), "high", 7000) * decay(n, 50) * 0.25 * v


def p_timp(f=55.0, v=1.0):
	n = int(SR * 1.6); t = np.arange(n) / SR
	ff = f * (1 + 0.15 * np.exp(-t * 18))
	y = np.sin(2 * np.pi * np.cumsum(ff) / SR) * np.exp(-t * 2.6) + 0.5 * np.sin(2 * np.pi * np.cumsum(ff * 1.5) / SR) * np.exp(-t * 4)
	y += filt(noise(n), "low", 900) * np.exp(-t * 30) * 0.6
	return y * 0.8 * v


def p_taiko(v=1.0):
	n = int(SR * 0.9); t = np.arange(n) / SR
	f = 60 + 70 * np.exp(-t * 20)
	y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 5) + filt(noise(n), "low", 500) * np.exp(-t * 25) * 0.5
	return y * 0.9 * v


def p_tick(v=1.0, hi=True):
	n = int(SR * 0.05)
	y = filt(noise(n), "band", (3000, 6000) if hi else (1500, 3000)) * decay(n, 120)
	return y * 0.5 * v


def p_clank(v=1.0):
	f = _rng.uniform(320, 520)
	n = int(SR * 1.5); t = np.arange(n) / SR
	y = sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * (6 + i * 3)) for i, (r, a) in enumerate(((1, 1), (2.41, 0.7), (3.93, 0.5), (5.67, 0.4))))
	y += filt(noise(n), "high", 2000) * np.exp(-t * 40) * 0.5
	return y * 0.25 * v


def p_drip(v=1.0):
	n = int(SR * 0.25); t = np.arange(n) / SR
	f = _rng.uniform(900, 1500) * (1 + 0.6 * t / 0.25)
	return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 30) * 0.25 * v


def p_swell(dur, v=1.0):
	n = int(SR * dur); t = np.arange(n) / SR
	return filt(noise(n), "band", (3000, 10000)) * (t / dur) ** 2 * 0.3 * v


INST = dict(strings=i_strings, pad=i_pad, organ=i_organ, choir=i_choir, choir_oo=lambda f, d: i_choir(f, d, "oo"),
	pluck=i_pluck, harp=lambda f, d: i_pluck(f, d, 0.997, 0.6), harpsi=lambda f, d: i_pluck(f, d, 0.993, 1.0),
	bell=i_bell, celesta=i_celesta, flute=i_flute, brass=i_brass, bass=i_bass, stacc=i_stacc,
	dark_pad=lambda f, d: i_pad(f, d, 420), soft_str=lambda f, d: i_strings(f, d, 1100))


# ---------------------------------------------------------------- mixer
class Mix:
	def __init__(self, seconds, tail=6.0):
		self.L = int(SR * seconds)
		self.n = self.L + int(SR * tail)
		self.dry = np.zeros((2, self.n))
		self.wet = np.zeros((2, self.n))

	def add(self, y, t0, gain=1.0, pan=0.0, rev=0.25):
		i = int(SR * t0)
		if i >= self.n:
			return
		y = y[: self.n - i] * gain
		l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
		for ch, g in ((0, l), (1, r)):
			self.dry[ch, i:i + len(y)] += y * g * (1 - rev * 0.5)
			self.wet[ch, i:i + len(y)] += y * g * rev

	def render(self, room=2.8):
		m = int(SR * room)
		t = np.arange(m) / SR
		rng = np.random.default_rng(11)
		out = self.dry.copy()
		for ch in range(2):
			ir = rng.normal(0, 1, m) * np.exp(-t * 6.9 / room)
			ir = filt(ir, "low", 5000)
			ir[: int(SR * 0.012)] = 0
			ir /= np.sqrt(np.sum(ir ** 2))
			out[ch] += signal.fftconvolve(self.wet[ch], ir)[: self.n] * 0.9
		loop = out[:, : self.L].copy()
		tail = out[:, self.L:]
		k = min(tail.shape[1], self.L)
		loop[:, :k] += tail[:, :k]       # seamless loop
		loop = filt(np.concatenate([loop, loop], axis=1), "high", 28)[:, self.L:]   # filter as a circle: no click at the loop point
		rms = np.sqrt(np.mean(loop ** 2))
		loop *= 0.12 / max(rms, 1e-9)    # similar loudness for every track
		return np.tanh(loop * 1.1) / np.tanh(1.1)


# ---------------------------------------------------------------- composition helpers
class Song:
	def __init__(self, root, scale, bpm, beats, prog, seed):
		self.root, self.scale, self.bpm, self.beats = root, scale, bpm, beats
		self.prog = prog                 # chord root (scale degree) per bar
		self.beat = 60.0 / bpm
		self.bar = self.beat * beats
		self.rng = np.random.default_rng(seed)
		self.mix = Mix(self.bar * len(prog))

	def note(self, deg, octave=0):
		return self.root + 12 * octave + self.scale[deg % 7] + 12 * (deg // 7)

	def chord(self, bar, octave=0, size=3):
		c = self.prog[bar % len(self.prog)]
		return [self.note(c + 2 * k, octave) for k in range(size)]

	def t(self, bar, beat=0.0): return bar * self.bar + beat * self.beat

	def play(self, inst, midi_note, bar, beat, beats, gain=1.0, pan=0.0, rev=0.25):
		y = INST[inst](hz(midi_note), beats * self.beat)
		self.mix.add(y, self.t(bar, beat), gain, pan, rev)

	def hit(self, y, bar, beat, gain=1.0, pan=0.0, rev=0.15):
		self.mix.add(y, self.t(bar, beat), gain, pan, rev)

	# --- layers
	def chords(self, inst, bars, octave=0, gain=1.0, rev=0.35, size=3, spread=0.5):
		for b in bars:
			for k, m in enumerate(self.chord(b, octave, size)):
				self.play(inst, m, b, 0, self.beats, gain, pan=(k - (size - 1) / 2) * spread, rev=rev)

	def bassline(self, inst, bars, pattern, octave=-2, gain=1.0):
		# pattern: list of (beat, length, chord index or 'o' octave or 'f' fifth)
		for b in bars:
			r = self.chord(b, octave)[0]
			for beat, ln, w in pattern:
				m = {0: r, "f": self.chord(b, octave)[2], "o": r + 12, "3": self.chord(b, octave)[1]}[w]
				self.play(inst, m, b, beat, ln, gain, rev=0.1)

	def arp(self, inst, bars, step, order, octave=0, gain=1.0, pan=0.3, rev=0.3, length=None):
		n = int(round(self.beats / step))
		for b in bars:
			ch = self.chord(b, octave, 3) + [self.chord(b, octave + 1, 1)[0]]
			for i in range(n):
				idx = order[i % len(order)]
				if idx is None:
					continue
				self.play(inst, ch[idx], b, i * step, length or step * 1.5, gain, pan=pan * (1 if i % 2 else -1), rev=rev)

	def drums(self, bars, pattern, steps=16):
		# pattern: dict name -> (fn, list of step indices, gain)
		for b in bars:
			for fn, hits, g in pattern:
				for s in hits:
					self.hit(fn(), b, s * self.beats / steps, g, pan=self.rng.uniform(-0.2, 0.2))

	def motif(self, rhythm_pool, steps=(-2, -1, -1, 1, 1, 2, 0, 3, -3)):
		r = rhythm_pool[self.rng.integers(len(rhythm_pool))]
		r2 = rhythm_pool[self.rng.integers(len(rhythm_pool))]
		out, pos, d = [], 0.0, int(self.rng.choice([0, 2, 4]))
		for bar_i, rr in enumerate((r, r2)):
			pos = bar_i * self.beats
			for ln in rr:
				out.append((pos, ln, d))
				pos += ln
				d += int(self.rng.choice(steps))
				d = max(-3, min(9, d))
		return out

	def melody(self, inst, bars, rhythm_pool, octave=1, gain=1.0, pan=0.0, rev=0.35, seed=None):
		# 8-bar phrase: A A' B cadence, all derived from seeded motifs (original material)
		if seed is not None:
			self.rng = np.random.default_rng(seed)
		A = self.motif(rhythm_pool)
		B = self.motif(rhythm_pool)
		for k in range(0, len(bars), 8):
			ph = bars[k:k + 8]
			for u, start in enumerate(range(0, len(ph), 2)):
				mot = [A, A, B, None][u % 4]
				if mot is None:   # cadence: two notes landing on the chord root
					b = ph[start]
					c = self.prog[b % len(self.prog)]
					self.play(inst, self.note(c + 2 + 7 * octave), b, 0, self.beats * 0.5, gain, pan, rev)
					self.play(inst, self.note(c + 7 * octave), b, self.beats * 0.5, self.beats * 1.5 - 0.1, gain, pan, rev)
					continue
				c0 = self.prog[ph[start] % len(self.prog)]
				for pos, ln, d in mot:
					b = ph[start] + int(pos // self.beats)
					if b > ph[-1]:
						break
					beat = pos % self.beats
					deg = c0 + d
					if beat == 0:   # strong beat: snap to the bar's chord tone
						cb = self.prog[b % len(self.prog)]
						cands = [cb + 2 * j + 7 * o for j in range(3) for o in (-1, 0, 1)]
						deg = min(cands, key=lambda x: abs(x - deg))
					self.play(inst, self.note(deg + 7 * octave), b, beat, ln * 0.95, gain, pan, rev)


def R(a, b): return list(range(a, b))


def save(name, song, room=2.8):
	data = song.mix.render(room)
	os.makedirs(OUT, exist_ok=True)
	tmp = os.path.join(OUT, name + ".tmp.wav")
	with wave.open(tmp, "wb") as w:
		w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
		w.writeframes((np.clip(data.T, -1, 1) * 32767).astype("<i2").tobytes())
	subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, name + ".ogg")], check=True)
	os.remove(tmp)
	print(name, "%.1fs" % (data.shape[1] / SR))


RH4 = [[1, 1, 2], [1.5, 0.5, 2], [2, 1, 1], [0.5, 0.5, 1, 2], [1, 0.5, 0.5, 2], [3, 1]]
RH4_FAST = [[0.5, 0.5, 1, 1, 1], [1, 0.5, 0.5, 1, 1], [0.75, 0.25, 0.5, 0.5, 2], [0.5, 0.5, 0.5, 0.5, 2]]
RH3 = [[2, 1], [1, 1, 1], [1.5, 0.5, 1], [3]]
RH_SLOW = [[4], [2, 2], [3, 1]]


# ---------------------------------------------------------------- tracks
def zone1_old():   # (이전 버전) 성 입구: 무거운 현악과 하프시코드, 행진하듯 걷는 느낌
	s = Song(50, HARM, 80, 4, [0, 5, 3, 4, 0, 5, 6, 4] * 3 + [3, 3, 0, 0, 5, 3, 4, 4], seed=101)
	s.chords("strings", R(0, 32), octave=0, gain=0.8)
	s.bassline("bass", R(0, 32), [(0, 1.5, 0), (1.5, 0.5, 0), (2, 2, "f")])
	s.arp("harpsi", R(8, 32), 0.5, [0, 1, 2, 1, 3, 2, 1, 2], octave=1, gain=0.45)
	s.melody("brass", R(8, 16) + R(24, 32), RH4, octave=1, gain=0.55)
	s.melody("flute", R(16, 24), RH4, octave=2, gain=0.4, seed=7)
	s.drums(R(16, 32), [(lambda: p_timp(hz(38)), [0], 0.6), (lambda: p_timp(hz(45)), [8], 0.4)])
	return s


def zone2_old():   # (이전 버전) 대연회장: 유령들의 왈츠 (3/4), 오르간
	s = Song(43, MINOR, 138, 3, [0, 0, 3, 3, 6, 6, 2, 4] * 4 + [5, 5, 3, 3, 4, 4, 0, 0] * 2, seed=202)
	s.chords("organ", R(0, 48)[::2], octave=1, gain=0.55)
	for b in R(0, 48):
		r = s.chord(b, -1)[0]
		s.play("bass", r, b, 0, 1, 0.9)
		for k, m in enumerate(s.chord(b, 0)):
			s.play("harpsi", m, b, 1, 0.8, 0.25, pan=-0.4 + 0.4 * k)
			s.play("harpsi", m, b, 2, 0.8, 0.2, pan=-0.4 + 0.4 * k)
	s.melody("strings", R(8, 24), RH3, octave=1, gain=0.6)
	s.melody("celesta", R(24, 40), RH3, octave=2, gain=0.5, seed=19)
	s.melody("strings", R(40, 48), RH3, octave=1, gain=0.6, seed=None)
	s.drums(R(16, 48), [(lambda: p_timp(hz(31)), [0], 0.35)], steps=3)
	return s


def zone3_old():   # (이전 버전) 지하 묘지: 낮은 드론, 합창, 물방울, 드문 종소리
	s = Song(48, PHRYG, 56, 4, [0, 0, 1, 0, 0, 5, 1, 0, 3, 3, 1, 1, 0, 6, 1, 0], seed=303)
	for b in R(0, 16)[::2]:
		s.play("dark_pad", s.note(0, -2), b, 0, 8, 0.9, rev=0.5)
		s.play("dark_pad", s.note(4, -2), b, 0, 8, 0.6, rev=0.5)
	s.chords("choir_oo", R(4, 16), octave=0, gain=0.55, rev=0.6)
	s.melody("bell", R(8, 16), RH_SLOW, octave=1, gain=0.45, rev=0.6)
	for b in R(0, 16):
		for _ in range(2):
			s.hit(p_drip(), b, float(s.rng.uniform(0, 4)), 0.8, pan=float(s.rng.uniform(-0.8, 0.8)), rev=0.6)
		if b % 2 == 0 and b >= 4:
			s.hit(p_taiko(), b, 0, 0.35, rev=0.5)
			s.hit(p_taiko(), b, 0.6, 0.25, rev=0.5)
	return s


def zone4():   # 시계탑: 째깍째깍 박자, 빠른 튕김 아르페지오, 시계 종
	s = Song(45, HARM, 112, 4, [0, 3, 4, 0, 5, 3, 4, 4] * 4, seed=404)
	s.arp("pluck", R(0, 32), 0.25, [0, 2, 1, 3, 0, 2, 1, 2], octave=1, gain=0.35, pan=0.5)
	s.bassline("bass", R(4, 32), [(i * 0.5, 0.45, 0 if i % 4 != 3 else "o") for i in range(8)])
	s.chords("soft_str", R(8, 32), octave=0, gain=0.5)
	s.melody("celesta", R(8, 24), RH4_FAST, octave=2, gain=0.55)
	s.melody("brass", R(24, 32), RH4_FAST, octave=1, gain=0.5, seed=41)
	s.drums(R(0, 32), [(lambda: p_tick(1, True), [0, 4, 8, 12], 0.8), (lambda: p_tick(1, False), [2, 6, 10, 14], 0.7)])
	s.drums(R(16, 32), [(p_kick, [0, 10], 0.5), (p_snare, [4, 12], 0.25)])
	for b in (0, 16):
		for k, m in enumerate((s.note(0, 1), s.note(4, 0), s.note(2, 1))):
			s.play("bell", m, b, k * 1.0, 3, 0.4, rev=0.5)
	return s


def zone5():   # 대도서관: 오르골과 플루트, 신비롭고 조용한
	s = Song(52, DORIAN, 72, 4, [0, 3, 5, 4, 0, 3, 1, 4] * 3, seed=505)
	s.chords("pad", R(0, 24), octave=0, gain=0.7, rev=0.5)
	s.arp("celesta", R(0, 24), 1 / 3, [0, 1, 2, 3, 2, 1], octave=2, gain=0.3, rev=0.5)
	s.melody("flute", R(8, 24), RH4, octave=1, gain=0.55, rev=0.45)
	s.bassline("bass", R(8, 24), [(0, 3.5, 0)], gain=0.6)
	return s


def zone6():   # 감옥: 무거운 맥박, 쇠사슬 소리, 불협 합창
	s = Song(41, PHRYG, 66, 4, [0, 0, 1, 1, 0, 0, 6, 1] * 3, seed=606)
	s.chords("dark_pad", R(0, 24), octave=-1, gain=0.8, rev=0.4)
	s.bassline("bass", R(0, 24), [(0, 0.8, 0), (1, 0.8, 0), (2, 0.8, 0), (3, 0.8, "o")], gain=0.8)
	s.melody("choir", R(8, 24), RH_SLOW, octave=1, gain=0.45, rev=0.5)
	for b in R(0, 24):
		if s.rng.random() < 0.6:
			s.hit(p_clank(), b, float(s.rng.choice([1.5, 2.5, 3.0, 3.5])), 0.7, pan=float(s.rng.uniform(-0.7, 0.7)), rev=0.5)
	s.drums(R(8, 24), [(p_taiko, [0, 6], 0.45)])
	return s


def zone7_old():   # (이전 버전) 성벽: 바람 속 영웅적인 행진, 북과 금관
	s = Song(47, MINOR, 128, 4, [0, 5, 2, 6, 0, 5, 3, 4] * 4, seed=707)
	for b in R(0, 32):
		for i in range(8):
			for m in s.chord(b, 0)[:2]:
				s.play("stacc", m, b, i * 0.5, 0.4, 0.45 if i % 2 == 0 else 0.3, pan=0.4 if i % 2 else -0.4)
	s.bassline("bass", R(0, 32), [(0, 0.9, 0), (1, 0.4, 0), (1.5, 0.4, 0), (2, 0.9, "f"), (3, 0.9, "o")])
	s.melody("brass", R(8, 32), RH4, octave=1, gain=0.6)
	s.chords("choir", R(16, 32)[::2], octave=0, gain=0.35)
	s.drums(R(0, 32), [(p_taiko, [0, 6, 8, 14], 0.6), (lambda: p_timp(hz(35)), [12], 0.4)])
	s.drums(R(16, 32), [(p_snare, [4, 12], 0.3), (p_hat, [2, 6, 10, 14], 0.6)])
	for b in R(0, 32)[::4]:
		s.hit(p_swell(s.bar * 4), b, 0, 0.35, rev=0.6)
	return s


def zone8_old():   # (이전 버전) 옥좌로 가는 길: 장엄한 오르간과 합창
	s = Song(48, HARM, 88, 4, [0, 5, 3, 4, 0, 2, 5, 4] * 3 + [3, 1, 4, 4, 5, 3, 4, 4], seed=808)
	s.chords("organ", R(0, 32), octave=0, gain=0.55)
	s.chords("choir", R(8, 32), octave=0, gain=0.45)
	s.bassline("bass", R(0, 32), [(0, 2, 0), (2, 2, "f")])
	s.melody("brass", R(8, 24), RH4, octave=1, gain=0.6)
	s.melody("bell", R(24, 32), RH4, octave=1, gain=0.4, seed=81)
	s.drums(R(8, 32), [(lambda: p_timp(hz(36)), [0, 8], 0.55), (lambda: p_timp(hz(43)), [14], 0.35)])
	return s


def hub():   # 세이브·워프 석상 방: 잠깐 쉬어 가는 따뜻한 곡
	s = Song(57, MINOR, 64, 4, [5, 2, 3, 0, 5, 2, 6, 4] * 2, seed=909)
	s.chords("pad", R(0, 16), octave=-1, gain=0.6, rev=0.5)
	s.arp("harp", R(0, 16), 0.5, [0, 1, 2, 3, 2, 1, 0, None], octave=0, gain=0.4, rev=0.5)
	s.melody("flute", R(8, 16), RH4, octave=1, gain=0.5, rev=0.5)
	return s


def boss_old():   # (이전 버전) 보스전: 빠르고 공격적인 오스티나토
	s = Song(50, HARM, 152, 4, [0, 0, 5, 4, 0, 0, 3, 4] * 2 + [5, 5, 3, 3, 1, 1, 4, 4] * 2, seed=111)
	for b in R(0, 32):
		ch = s.chord(b, 0)
		for i in range(16):
			m = [ch[0], ch[0] + 12, ch[1], ch[0] + 12][i % 4]
			s.play("stacc", m, b, i * 0.25, 0.2, 0.32 if i % 4 == 0 else 0.22, pan=0.3 if i % 2 else -0.3, rev=0.1)
	s.bassline("bass", R(0, 32), [(i * 0.5, 0.45, 0 if i not in (3, 7) else "o") for i in range(8)], gain=1.0)
	s.melody("brass", R(8, 32), RH4_FAST, octave=1, gain=0.65, rev=0.2)
	s.drums(R(0, 32), [(p_kick, [0, 3, 8, 11], 0.9), (p_snare, [4, 12], 0.55), (p_hat, [2, 6, 10, 14], 0.8)])
	s.drums(R(16, 32), [(lambda: p_timp(hz(38)), [0], 0.5)])
	for b in (0, 8, 16, 24):
		s.chords("choir", [b], octave=0, gain=0.5)
		s.hit(p_swell(s.bar), b - 1 if b > 0 else 31, 0, 0.35)
	return s


def boss_final():   # 최종 보스(왕): 오르간, 합창, 종, 북
	s = Song(48, HARM, 140, 4, [0, 5, 1, 4, 0, 5, 3, 4] * 2 + [0, 3, 0, 3, 5, 1, 4, 4] * 2, seed=222)
	s.chords("organ", R(0, 32), octave=0, gain=0.5)
	s.chords("choir", R(0, 32)[::2], octave=0, gain=0.45)
	for b in R(0, 32):
		ch = s.chord(b, 1)
		for i in range(8):
			s.play("harpsi", [ch[0], ch[2], ch[1], ch[2]][i % 4], b, i * 0.5, 0.45, 0.3, pan=0.4 if i % 2 else -0.4)
	s.bassline("bass", R(0, 32), [(i * 0.5, 0.45, 0 if i % 2 == 0 else "o") for i in range(8)])
	s.melody("brass", R(8, 32), RH4, octave=1, gain=0.6, rev=0.25)
	s.drums(R(0, 32), [(p_kick, [0, 8, 10], 0.8), (p_snare, [4, 12], 0.5), (lambda: p_timp(hz(36)), [0], 0.5)])
	s.drums(R(16, 32), [(p_hat, [2, 6, 10, 14], 0.7)])
	for b in R(0, 32)[::4]:
		s.play("bell", s.note(0, 0), b, 0, 4, 0.35, rev=0.5)
	return s


# ================================================================ gothic action RPG kit (악마성·이스 풍 장르 스타일)
# Distorted lead guitar, FM brass lead, power-chord rhythm guitar, picked bass, rock drums, pipe organ, harpsichord.
# Melodies are hand-written here in note names (original, not taken from any game).
NOTE_PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi_of(name):   # "C#5", "Bb4", "E2"
	acc = name[1:-1]
	return 12 * (int(name[-1]) + 1) + NOTE_PC[name[0]] + acc.count("#") - acc.count("b")


def chord_of(name):   # "Dm", "Bb", "C#dim", "E" -> (root midi in octave 3, intervals)
	q = "m" if name.endswith("m") else ("dim" if name.endswith("dim") else "")
	r = name[: len(name) - len(q)]
	root = 48 + (NOTE_PC[r[0]] + r[1:].count("#") - r[1:].count("b")) % 12
	return root, {"": [0, 4, 7], "m": [0, 3, 7], "dim": [0, 3, 6]}[q]


def saw_ff(ff):
	dt = ff / SR
	t = np.cumsum(dt) % 1.0
	y = 2 * t - 1
	m = t < dt
	x = t[m] / dt[m]; y[m] -= x + x - x * x - 1
	m = t > 1 - dt
	x = (t[m] - 1) / dt[m]; y[m] -= x * x + x + x + 1
	return y


def lead_ff(f, n, vib=0.010, scoop=0.025):
	t = np.arange(n) / SR
	ramp = np.clip((t - 0.28) / 0.35, 0, 1)
	return f * (1 - scoop * np.exp(-t * 45)) * (1 + vib * ramp * np.sin(2 * np.pi * 5.6 * t))


def i_guitar(f, dur):   # overdriven lead guitar: detuned saws -> drive -> cabinet
	n = int(SR * (dur + 0.3))
	ff = lead_ff(f, n)
	y = saw_ff(ff) + 0.7 * saw_ff(ff * 1.004) + 0.5 * saw_ff(ff * 0.5)
	y = filt(y, "low", 2200)
	y = np.tanh(y * 7.0)
	y = filt(y, "low", 4200) + 0.6 * filt(y, "band", (900, 2200))
	y = filt(y, "high", 140)
	return y * adsr(n, a=0.004, d=0.4, s=0.85, r=0.12, rel_at=dur) * 0.16


def i_fmlead(f, dur):   # bright FM brass lead (PC 시절 RPG 느낌)
	n = int(SR * (dur + 0.25))
	t = np.arange(n) / SR
	ph = np.cumsum(lead_ff(f, n, vib=0.008, scoop=0.0)) / SR
	idx = 1.3 + 2.2 * np.exp(-t * 7)
	y = np.sin(2 * np.pi * ph + idx * np.sin(2 * np.pi * ph))
	y += 0.35 * np.sin(2 * np.pi * 2 * ph + 0.8 * np.sin(2 * np.pi * ph))
	return y * adsr(n, a=0.006, d=0.3, s=0.8, r=0.12, rel_at=dur) * 0.30


def i_power(f, dur, mute=False):   # power chord (root + fifth + octave), distorted
	n = int(SR * (dur + (0.08 if mute else 0.2)))
	t = np.arange(n) / SR
	y = sum(a * saw_ff(np.full(n, f * r)) for r, a in ((1, 1.0), (1.4983, 0.8), (2, 0.5), (1.003, 0.6)))
	y = np.tanh(filt(y, "low", 1800) * 6.0)
	if mute:
		y = filt(y, "low", 1100) * np.exp(-t * 14)
	else:
		y = filt(y, "low", 3200)
	y = filt(y, "high", 90)
	return y * adsr(n, a=0.003, d=0.2, s=0.9, r=0.06, rel_at=dur) * 0.22


def i_rbass(f, dur):   # picked rock bass with a bright attack
	n = int(SR * (dur + 0.1))
	t = np.arange(n) / SR
	s = saw_ff(np.full(n, f))
	y = filt(s, "low", 1800) * np.exp(-t * 18) + filt(s, "low", 450) + 0.7 * np.sin(2 * np.pi * f * t)
	y = np.tanh(y * 1.8)
	return y * adsr(n, a=0.002, d=0.2, s=0.8, r=0.05, rel_at=dur) * 0.34


def i_porgan(f, dur):   # cathedral pipe organ: full stops with a slow chorus
	n = int(SR * (dur + 0.6))
	t = np.arange(n) / SR
	y = np.zeros(n)
	for h, a in ((0.5, 0.7), (1, 1), (1.5, 0.35), (2, 0.7), (3, 0.35), (4, 0.45), (5, 0.12), (6, 0.2), (8, 0.25)):
		y += a * (np.sin(2 * np.pi * f * h * t) + 0.6 * np.sin(2 * np.pi * f * h * 1.0016 * t + h))
	y *= 1 + 0.05 * np.sin(2 * np.pi * 5.8 * t)
	return y * adsr(n, a=0.06, d=0.3, s=0.95, r=0.5, rel_at=dur) * 0.08


def i_harpsi2(f, dur):   # harpsichord with an extra 4' string an octave up
	return 1.4 * i_pluck(f, dur, 0.993, 1.0) + 0.55 * i_pluck(f * 2, dur, 0.990, 1.0)


INST.update(guitar=i_guitar, fmlead=i_fmlead, power=i_power, mute=lambda f, d: i_power(f, d, True),
	rbass=i_rbass, porgan=i_porgan, harpsi2=i_harpsi2)


def p_rkick(v=1.0):
	n = int(SR * 0.35); t = np.arange(n) / SR
	f = 50 + 140 * np.exp(-t * 38)
	y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9) + filt(noise(n), "band", (2000, 6000)) * np.exp(-t * 300) * 0.5
	return np.tanh(y * 1.5) * 0.85 * v


def p_rsnare(v=1.0):
	n = int(SR * 0.35); t = np.arange(n) / SR
	body = np.sin(2 * np.pi * np.cumsum(180 + 60 * np.exp(-t * 40)) / SR) * np.exp(-t * 20)
	y = filt(noise(n), "band", (1200, 9000)) * np.exp(-t * 13) + 0.7 * body
	return np.tanh(y * 1.4) * 0.6 * v


def p_crash(v=1.0):
	n = int(SR * 2.2); t = np.arange(n) / SR
	y = filt(noise(n), "high", 4500) * np.exp(-t * 2.2)
	y += sum(0.08 * np.sin(2 * np.pi * fr * t) * np.exp(-t * 3) for fr in (3150, 4410, 5230, 6870))
	return y * np.minimum(1, t / 0.002) * 0.32 * v


def p_ride(v=1.0):
	n = int(SR * 0.4); t = np.arange(n) / SR
	y = filt(noise(n), "high", 6000) * np.exp(-t * 12) * 0.6 + sum(0.15 * np.sin(2 * np.pi * fr * t) for fr in (5100, 7330)) * np.exp(-t * 9)
	return y * 0.22 * v


def p_tom(f=110.0, v=1.0):
	n = int(SR * 0.6); t = np.arange(n) / SR
	ff = f * (1 + 0.5 * np.exp(-t * 25))
	y = np.sin(2 * np.pi * np.cumsum(ff) / SR) * np.exp(-t * 7) + filt(noise(n), "low", 2500) * np.exp(-t * 60) * 0.3
	return y * 0.65 * v


class Tune:
	"""A song written bar by bar with chord names and note-name melodies."""
	def __init__(self, bpm, chords, seed=1):
		self.bpm, self.beat = bpm, 60.0 / bpm
		self.bar = self.beat * 4
		self.chords = chords.split()
		self.rng = np.random.default_rng(seed)
		self.mix = Mix(self.bar * len(self.chords))

	def t(self, bar, beat=0.0): return bar * self.bar + beat * self.beat

	def play(self, inst, m, bar, beat, beats, gain=1.0, pan=0.0, rev=0.25):
		self.mix.add(INST[inst](hz(m), beats * self.beat), self.t(bar, beat), gain, pan, rev)

	def hit(self, y, bar, beat, gain=1.0, pan=0.0, rev=0.15):
		self.mix.add(y, self.t(bar, beat), gain * 0.6, pan, rev)   # drum bus a little under the lead

	def ch(self, bar):
		return chord_of(self.chords[bar % len(self.chords)])

	def line(self, inst, bar0, text, gain=1.0, pan=0.0, rev=0.25, shift=0, legato=0.96, echo=0.0):
		pos = 0.0
		for tok in text.split():
			name, ln = tok.split(":")
			ln = float(ln)
			if name != "r":
				m = midi_of(name) + shift
				b = bar0 + int(pos // 4)
				self.play(inst, m, b, pos % 4, ln * legato, gain, pan, rev)
				if echo > 0:   # dotted-eighth echo on the other side
					self.play(inst, m, b, pos % 4 + 0.75, ln * legato, gain * echo, -pan - 0.5, rev + 0.2)
			pos += ln
		return pos / 4

	def twin(self, inst, bar0, text, key_pcs, gain=1.0, rev=0.25, echo=0.0):
		# second guitar a diatonic third below (twin lead)
		out = []
		for tok in text.split():
			name, ln = tok.split(":")
			if name == "r":
				out.append(tok); continue
			m = midi_of(name)
			cands = [m - k for k in (3, 4) if (m - k) % 12 in key_pcs]
			lo = cands[0] if cands else m - 4
			out.append("%s:%s" % (("C C# D D# E F F# G G# A A# B".split()[lo % 12]) + str(lo // 12 - 1), ln))
		self.line(inst, bar0, text, gain, -0.35, rev, echo=echo)
		self.line(inst, bar0, " ".join(out), gain * 0.8, 0.35, rev)

	def pads(self, inst, bars, octave=1, gain=1.0, rev=0.35, top=True):
		for b in bars:
			r, iv = self.ch(b)
			notes = [r + 12 * (octave - 1) + i for i in iv] + ([r + 12 * octave] if top else [])
			for k, m in enumerate(notes):
				self.play(inst, m, b, 0, 4, gain, pan=(k - 1.5) * 0.25, rev=rev)

	def bass(self, inst, bars, pat, gain=1.0, octave=-1):
		# pat: list of (beat, len, what) with what in r (root) o (octave) f (fifth) 3 (third) or a number of semitones
		for b in bars:
			r, iv = self.ch(b)
			r += 12 * octave
			for beat, ln, w in pat:
				m = r + {"r": 0, "o": 12, "f": 7, "3": iv[1]}.get(w, w if isinstance(w, int) else 0)
				self.play(inst, m, b, beat, ln, gain, rev=0.05)

	def chug(self, bars, steps, gain=1.0, accent=(0, 8), mute_all=False):
		# rhythm guitar: steps = 16 values per bar (semitones above the low root, None = rest, "P" = open power chord)
		for b in bars:
			r, _ = self.ch(b)
			r -= 12
			if r < 40:
				r += 12
			for i, s in enumerate(steps):
				if s is None:
					continue
				if s == "P":
					self.play("power", r, b, i * 0.25, 1.0, gain * 1.1, pan=-0.6, rev=0.15)
					self.play("power", r, b, i * 0.25 + 0.01, 1.0, gain * 1.1, pan=0.6, rev=0.15)
				else:
					g = gain * (1.0 if i in accent else 0.8)
					self.play("mute", r + s, b, i * 0.25, 0.22, g, pan=-0.6, rev=0.08)
					self.play("mute", r + s, b, i * 0.25 + 0.008, 0.22, g, pan=0.6, rev=0.08)

	def arp16(self, inst, bars, order, octave=1, gain=1.0, rev=0.25, pan=0.35):
		for b in bars:
			r, iv = self.ch(b)
			tones = [r + 12 * (octave - 1) + i for i in iv] + [r + 12 * octave, r + 12 * octave + iv[1]]
			for i in range(16):
				o = order[i % len(order)]
				if o is not None:
					self.play(inst, tones[o], b, i * 0.25, 0.3, gain, pan=pan if i % 2 else -pan, rev=rev)

	def drums(self, bars, pattern):
		for b in bars:
			for fn, hits, g in pattern:
				for s in hits:
					self.hit(fn(), b, s * 0.25, g * (1.0 if s % 4 == 0 else 0.85), pan=float(self.rng.uniform(-0.15, 0.15)), rev=0.12)


ROCK = lambda k, s, h: [(p_rkick, k, 0.9), (p_rsnare, s, 0.7), (p_hat, h, 0.8)]


# ---------------------------------------------------------------- 고딕 액션 RPG 풍 새 곡
D_MINOR = {2, 4, 5, 7, 9, 10, 0, 1}       # D minor + C# (harmonic)
E_MINOR = {4, 6, 7, 9, 11, 0, 2, 3}


def gate_rock():   # "성문을 넘어" (옥좌로 가는 길 zone8에 사용): D단조 148bpm, 오르간 도입 -> 기타 리드 -> 트윈 리드 -> 하프시코드 질주
	s = Tune(148, "Dm Dm Bb A  " + "Dm Bb C Dm Dm Bb Gm A  " + "Dm Bb C F Gm Dm Bb A  " + "Bb C Am Dm Gm C F A  " + "Dm Gm A A", seed=101)
	INTRO, A1, A2, B, BR = R(0, 4), R(4, 12), R(12, 20), R(20, 28), R(28, 32)
	# 도입: 파이프 오르간과 하프시코드 16분 아르페지오, 북이 점점 쌓인다
	s.pads("porgan", INTRO, octave=1, gain=0.9, rev=0.45)
	s.arp16("harpsi2", INTRO + BR, [0, 1, 2, 3, 4, 3, 2, 1], octave=2, gain=0.45)
	s.bass("rbass", INTRO, [(i * 0.5, 0.45, "r") for i in range(8)], gain=0.8)
	s.drums([0, 1], [(p_rkick, [0, 4, 8, 12], 0.8)])
	s.drums([2], [(p_rkick, [0, 4, 8, 12], 0.85), (lambda: p_tom(98), [14], 0.8)])
	s.drums([3], [(p_rsnare, [0, 2, 4, 6, 8, 10, 12, 13, 14, 15], 0.6), (lambda: p_tom(130), [8, 9], 0.8), (lambda: p_tom(90), [10, 11], 0.8)])
	s.hit(p_crash(), 0, 0, 0.9)
	# 본편 리듬: 록 드럼 + 질주하는 8분 베이스 + 기타 뮤트 리프
	main = A1 + A2 + B
	s.drums(A1 + A2, ROCK([0, 6, 8, 10], [4, 12], [0, 2, 4, 6, 8, 10, 12, 14]))
	s.drums(B, [(p_rkick, [0, 3, 6, 8, 11, 14], 0.9), (p_rsnare, [4, 12], 0.7), (p_ride, [0, 2, 4, 6, 8, 10, 12, 14], 0.9)])
	s.drums(BR, [(p_rkick, list(range(16)), 0.6), (p_rsnare, [4, 12], 0.7), (p_hat, [0, 2, 4, 6, 8, 10, 12, 14], 0.7)])
	for b in (4, 12, 20, 28):
		s.hit(p_crash(), b, 0, 0.8, pan=-0.3)
	s.drums([11, 19, 27], [(lambda: p_tom(130), [12, 13], 0.7), (lambda: p_tom(95), [14, 15], 0.7)])
	s.bass("rbass", main + BR, [(0, 0.45, "r"), (0.5, 0.45, "r"), (1, 0.45, "o"), (1.5, 0.45, "r"),
		(2, 0.45, "r"), (2.5, 0.45, "f"), (3, 0.45, "o"), (3.5, 0.45, "r")], gain=0.9)
	s.chug(A1 + A2, [0, None, 0, 0, None, 0, 0, None, 0, 0, None, 0, 0, 0, 0, 0], gain=0.55)
	s.chug(B, ["P", None, None, None, None, None, None, None, "P", None, None, None, None, None, 0, 0], gain=0.6)
	s.chug(BR, [0] * 16, gain=0.5)
	s.pads("porgan", A2 + B, octave=1, gain=0.35, rev=0.4, top=False)
	s.arp16("harpsi2", A2, [0, None, 2, None, 3, None, 2, None, 1, None, 2, None, 3, None, 4, None], octave=2, gain=0.3)
	# 주선율 A: 기타 리드
	A = ("A4:1.5 D5:0.5 E5:0.5 F5:1.5  G5:0.5 F5:0.5 E5:0.5 D5:0.5 F5:2  E5:1.5 C5:0.5 G4:1 C5:1  D5:0.5 C5:0.5 A4:3  "
		"A4:1.5 D5:0.5 E5:0.5 F5:1 A5:0.5  Bb5:1.5 A5:0.5 G5:0.5 F5:0.5 D5:1  G5:1 F5:0.5 E5:0.5 D5:1 Bb4:1  C#5:1.5 D5:0.5 E5:2")
	s.line("guitar", 4, A, gain=0.9, rev=0.28, echo=0.22)
	# A': 같은 시작, 더 높이 올라가는 끝 (오르간이 한 옥타브 아래로 겹친다)
	A2t = ("A4:1.5 D5:0.5 E5:0.5 F5:1.5  G5:0.5 F5:0.5 E5:0.5 D5:0.5 F5:2  E5:1.5 C5:0.5 G4:1 C5:1  F5:0.5 G5:0.5 A5:3  "
		"Bb5:1.5 A5:0.5 G5:1 D5:1  F5:1.5 E5:0.5 D5:1 A4:1  Bb4:0.5 C5:0.5 D5:0.5 E5:0.5 F5:0.5 G5:0.5 A5:1  A5:0.5 G5:0.5 E5:0.5 C#5:0.5 A4:2")
	s.line("guitar", 12, A2t, gain=0.9, rev=0.28, echo=0.22)
	s.line("porgan", 12, A2t, gain=0.35, rev=0.4, shift=-12)
	# B: 트윈 리드 (3도 화음), 장조 쪽으로 밝게 들어 올림
	Bt = ("F5:3 D5:0.5 F5:0.5  G5:3 E5:0.5 G5:0.5  A5:1.5 G5:0.5 E5:1 C5:1  D5:3.5 A4:0.5  "
		"Bb5:1.5 A5:0.5 G5:1 D5:1  C6:1.5 Bb5:0.5 G5:1 E5:1  A5:1 G5:0.5 F5:0.5 C5:1 F5:1  E5:1 C#5:1 E5:1 A5:1")
	s.twin("guitar", 20, Bt, D_MINOR, gain=0.8, rev=0.3, echo=0.18)
	# 다리: 바로크풍 16분 음형 (리드+하프시코드), 마지막 하행 질주 후 처음으로
	BRt = ("A5:.25 F5:.25 D5:.25 F5:.25 " * 2 + "Bb5:.25 F5:.25 D5:.25 F5:.25 A5:.25 F5:.25 D5:.25 F5:.25 "
		+ "Bb5:.25 G5:.25 D5:.25 G5:.25 " * 2 + "C6:.25 G5:.25 D5:.25 G5:.25 Bb5:.25 G5:.25 D5:.25 G5:.25 "
		+ "A5:.25 E5:.25 C#5:.25 E5:.25 " * 2 + "Bb5:.25 E5:.25 C#5:.25 E5:.25 A5:.25 E5:.25 C#5:.25 E5:.25 "
		+ "A5:.25 G5:.25 F5:.25 E5:.25 D5:.25 C#5:.25 Bb4:.25 A4:.25 E5:0.5 A4:0.5 r:1")
	s.line("fmlead", 28, BRt, gain=0.55, rev=0.25, pan=0.2)
	s.line("guitar", 28, BRt, gain=0.5, rev=0.25, pan=-0.2)
	return s


def boss():   # 보스전 "검은 왕관": E단조 168bpm, 16분 리프 -> 리드 -> 오르간과 리드 -> 합창 브레이크
	s = Tune(168, "Em Em  " + "Em Em C D Em Em C B  " + "Em Em C D Em Em C B  " + "Am Am Em Em C D B B  " + "Em C Am B  B B", seed=111)
	INTRO, RIFF, MA, MB, BRK, FILL = R(0, 2), R(2, 10), R(10, 18), R(18, 26), R(26, 30), R(30, 32)
	# 도입: 합창 + 파워 코드 + 팀파니 일격
	for b in INTRO:
		for beat in (0, 0.75, 1.5):
			s.play("power", 40, b, beat, 0.5, 1.2, pan=-0.5); s.play("power", 40, b, beat + 0.01, 0.5, 1.2, pan=0.5)
			s.hit(p_timp(hz(40)), b, beat, 0.7); s.hit(p_rkick(), b, beat, 0.9)
		s.hit(p_crash(), b, 0, 0.9)
	s.pads("choir", INTRO + BRK, octave=1, gain=0.6, rev=0.5)
	s.pads("porgan", INTRO, octave=1, gain=0.7, rev=0.4)
	s.drums([1], [(p_rsnare, [8, 10, 12, 13, 14, 15], 0.7), (lambda: p_tom(100), [9, 11], 0.8)])
	# 16분 리프 (기타와 베이스가 같이)
	RIFF_E = [0, 0, 12, 0, 0, 10, 0, 0, 8, 0, 0, 7, 0, 0, 3, 5]
	RIFF_X = [0, 0, 12, 0] * 4
	for b in RIFF + MA:
		chord = s.chords[b]
		pat = RIFF_E if chord == "Em" else RIFF_X
		s.chug([b], pat, gain=0.6, accent=(0, 2, 5, 8, 11, 14))
		r, _ = s.ch(b)
		for i, st in enumerate(pat):
			s.play("rbass", r - 24 + st + (12 if r - 24 < 28 else 0), b, i * 0.25, 0.22, 0.75, rev=0.03)
	s.drums(RIFF + MA, [(p_rkick, [0, 2, 4, 6, 8, 10, 12, 14], 0.85), (p_rsnare, [4, 12], 0.75), (p_hat, [0, 2, 4, 6, 8, 10, 12, 14], 0.7)])
	for b in (2, 6, 10, 14):
		s.hit(p_crash(), b, 0, 0.8, pan=0.3)
	s.pads("porgan", RIFF, octave=1, gain=0.3, rev=0.4, top=False)
	# 리드 A
	MAt = ("B4:.5 E5:.5 F#5:.5 G5:1.5 F#5:.5 E5:.5  B5:2 A5:.5 G5:.5 F#5:1  G5:1.5 E5:.5 C5:1 E5:1  F#5:1.5 A5:.5 D6:2  "
		"E6:1.5 D6:.5 B5:1 G5:1  A5:.5 B5:.5 G5:.5 F#5:.5 E5:2  C6:1 B5:.5 A5:.5 G5:1 E5:1  D#5:.5 E5:.5 F#5:.5 A5:.5 B5:2")
	s.line("guitar", 10, MAt, gain=0.9, rev=0.25, echo=0.2)
	# 리드 B: 오르간이 겹치고 크래시마다 밀어붙인다
	MBt = ("A5:3 C6:.5 B5:.5  A5:1.5 G5:.5 E5:1 C5:1  B5:3 E6:.5 D6:.5  B5:1.5 G5:.5 E5:2  "
		"E5:.5 G5:.5 C6:2 B5:.5 A5:.5  F#5:.5 A5:.5 D6:2 C6:.5 A5:.5  B5:.25 A5:.25 G5:.25 F#5:.25 E5:.25 D#5:.25 C5:.25 B4:.25 D#5:.5 F#5:.5 A5:1  B5:3 r:1")
	s.twin("guitar", 18, MBt, E_MINOR, gain=0.8, rev=0.28, echo=0.15)
	s.line("porgan", 18, MBt, gain=0.4, rev=0.4, shift=-12)
	s.pads("porgan", MB, octave=1, gain=0.35, rev=0.4, top=False)
	s.bass("rbass", MB, [(i * 0.5, 0.45, "r" if i % 4 != 3 else "o") for i in range(8)], gain=0.9)
	s.chug(MB, ["P", None, None, 0, 0, None, 0, 0, "P", None, None, 0, 0, None, 0, 0], gain=0.55)
	s.drums(MB, [(p_rkick, list(range(0, 16)), 0.6), (p_rsnare, [4, 12], 0.8), (p_ride, [0, 2, 4, 6, 8, 10, 12, 14], 0.9)])
	for b in MB:
		s.hit(p_crash(), b, 0, 0.55 if b % 2 else 0.8, pan=-0.3)
	# 브레이크: 반박자 드럼, 합창, 하프시코드 16분 아르페지오
	s.arp16("harpsi2", BRK, [0, 1, 2, 3, 4, 3, 2, 1], octave=2, gain=0.45)
	s.pads("porgan", BRK, octave=0, gain=0.6, rev=0.45)
	s.bass("rbass", BRK, [(0, 3.8, "r")], gain=0.9)
	s.drums(BRK, [(p_rkick, [0, 6, 10], 0.9), (p_rsnare, [8], 0.8), (p_ride, [0, 4, 8, 12], 0.8)])
	for b in BRK:
		s.hit(p_timp(hz(s.ch(b)[0] - 12)), b, 0, 0.5)
	# 필: 스네어와 탐 몰아치기 -> 다시 처음으로
	s.drums([30], [(p_rsnare, list(range(0, 16, 2)), 0.6), (p_rkick, [0, 4, 8, 12], 0.8)])
	s.drums([31], [(p_rsnare, list(range(0, 8)), 0.7), (lambda: p_tom(140), [8, 9], 0.8), (lambda: p_tom(110), [10, 11], 0.8), (lambda: p_tom(85), [12, 13, 14, 15], 0.8)])
	s.bass("rbass", FILL, [(i * 0.5, 0.45, "r") for i in range(8)], gain=0.9)
	s.chug(FILL, [0, None, 0, None] * 4, gain=0.55)
	s.line("guitar", 30, "B4:.5 C5:.5 D#5:.5 E5:.5 F#5:.5 G5:.5 A5:.5 B5:.5  C6:.25 B5:.25 A5:.25 G5:.25 F#5:.25 E5:.25 D#5:.25 C5:.25 B4:2", gain=0.75, rev=0.25)
	return s


# ---------------------------------------------------------------- FM 사운드 (PC 시절 액션 RPG 느낌)
def i_fmbass(f, dur):   # punchy FM bass: bright pluck that settles into a round tone
	n = int(SR * (dur + 0.08))
	t = np.arange(n) / SR
	ph = f * t
	idx = 0.9 + 4.0 * np.exp(-t * 14)
	y = np.sin(2 * np.pi * ph + idx * np.sin(2 * np.pi * ph)) + 0.5 * np.sin(2 * np.pi * ph)
	return np.tanh(y * 1.3) * adsr(n, a=0.002, d=0.15, s=0.75, r=0.04, rel_at=dur) * 0.30


def i_fmkey(f, dur):   # glassy FM keys for arpeggios
	n = int(SR * (min(dur, 0.6) + 0.5))
	t = np.arange(n) / SR
	ph = f * t
	y = np.sin(2 * np.pi * ph + (0.4 + 2.2 * np.exp(-t * 9)) * np.sin(2 * np.pi * ph))
	y += 0.25 * np.sin(2 * np.pi * 3 * ph + 0.5 * np.sin(2 * np.pi * 7 * ph)) * np.exp(-t * 12)
	return y * np.exp(-t * 3.5) * np.minimum(1, t / 0.002) * 0.26


def i_fmbrass(f, dur):   # FM brass stab / pad, two voices slightly apart
	n = int(SR * (dur + 0.2))
	t = np.arange(n) / SR
	y = np.zeros(n)
	for d in (0.997, 1.003):
		ph = np.cumsum(lead_ff(f * d, n, vib=0.004, scoop=0.0)) / SR
		idx = 1.0 + 2.6 * (1 - np.exp(-t * 40)) * np.exp(-t * 4)
		y += np.sin(2 * np.pi * ph + idx * np.sin(2 * np.pi * ph))
	return y * adsr(n, a=0.02, d=0.3, s=0.75, r=0.12, rel_at=dur) * 0.16


INST.update(fmbass=i_fmbass, fmkey=i_fmkey, fmbrass=i_fmbrass)
F_SHARP_MINOR = {6, 8, 9, 11, 1, 2, 4, 5}
C_MINOR = {0, 2, 3, 5, 7, 8, 10, 11, 1}


def zone7():   # 성벽 "무너진 성벽 위에서": F#단조 160bpm, FM 금관 도입 -> FM 리드 -> 기타 겹침 -> 트윈 리드 -> 16분 질주
	s = Tune(160, "F#m D E F#m  " + "F#m D E C# F#m D Bm C#  " + "F#m D E C# F#m D Bm C#  " + "D E C#m F#m Bm E A C#  " + "Bm C#m D C#", seed=707)
	INTRO, A1, A2, B, BR = R(0, 4), R(4, 12), R(12, 20), R(20, 28), R(28, 32)
	# 도입: 엇박 FM 금관 일격 + 북
	for b in INTRO:
		r, iv = s.ch(b)
		for beat, ln in ((0, 0.6), (0.75, 0.6), (1.5, 0.9), (2.5, 0.4), (3, 0.9)):
			for k, i in enumerate(iv + [12]):
				s.play("fmbrass", r + 12 + i, b, beat, ln, 0.9, pan=(k - 1.5) * 0.3, rev=0.3)
	s.drums(INTRO[:3], [(p_rkick, [0, 3, 6, 10, 12], 0.85), (p_rsnare, [4, 12], 0.6), (p_hat, list(range(0, 16, 2)), 0.6)])
	s.drums([3], [(p_rsnare, [0, 2, 4, 6, 8, 9, 10, 11], 0.6), (lambda: p_tom(130), [12, 13], 0.8), (lambda: p_tom(92), [14, 15], 0.8)])
	s.hit(p_crash(), 0, 0, 0.9)
	# 질주하는 FM 베이스: 근음과 옥타브가 번갈아 (8분)
	s.bass("fmbass", R(0, 32), [(i * 0.5, 0.42, "r" if i % 2 == 0 else "o") for i in range(8)], gain=1.0)
	s.drums(A1 + A2, [(p_rkick, [0, 6, 8, 11], 0.9), (p_rsnare, [4, 12], 0.7), (p_hat, list(range(16)), 0.55)])
	s.drums(B, [(p_rkick, [0, 3, 6, 8, 11, 14], 0.9), (p_rsnare, [4, 12], 0.75), (p_ride, list(range(0, 16, 2)), 0.9)])
	s.drums(BR, [(p_rkick, list(range(16)), 0.55), (p_rsnare, [4, 12], 0.7), (p_hat, list(range(0, 16, 2)), 0.7)])
	for b in (4, 12, 20, 24, 28):
		s.hit(p_crash(), b, 0, 0.8, pan=-0.3)
	s.drums([11, 19, 27], [(lambda: p_tom(130), [12, 13], 0.7), (lambda: p_tom(95), [14, 15], 0.7)])
	s.pads("fmbrass", A1 + A2, octave=1, gain=0.35, rev=0.4, top=False)
	s.chug(A2, [0, None, 0, 0, None, 0, 0, None, 0, 0, None, 0, 0, None, 0, 0], gain=0.5)
	s.chug(B, ["P", None, None, None, None, None, None, None, "P", None, None, None, None, None, 0, 0], gain=0.55)
	s.arp16("fmkey", B + BR, [0, 1, 2, 3, 4, 3, 2, 1], octave=2, gain=0.4, pan=0.45)
	A = ("F#5:.5 G#5:.5 A5:2.5 G#5:.5  F#5:1 E5:.5 D5:.5 A5:2  G#5:.5 B5:1 G#5:.5 E5:1 B4:1  E#5:1.5 G#5:.5 C#6:2  ")
	A1t = A + "C#6:1 B5:.5 A5:.5 G#5:.5 A5:.5 F#5:1  D5:.5 E5:.5 F#5:.5 A5:.5 D6:2  C#6:.5 D6:.5 C#6:.5 B5:.5 A5:1 F#5:1  G#5:1 E#5:1 C#5:2"
	A2t = A + "A5:1.5 B5:.5 C#6:2  D6:1 C#6:.5 B5:.5 A5:1 F#5:1  B5:.5 A5:.5 G#5:.5 F#5:.5 E5:.5 D5:.5 C#5:.5 B4:.5  C#5:.5 E#5:.5 G#5:.5 B5:.5 C#6:2"
	s.line("fmlead", 4, A1t, gain=0.75, rev=0.3, echo=0.22)
	s.line("fmlead", 12, A2t, gain=0.6, rev=0.3, pan=0.15)
	s.line("guitar", 12, A2t, gain=0.75, rev=0.3, pan=-0.15, echo=0.18)
	Bt = ("A5:3 F#5:.5 A5:.5  B5:3 G#5:.5 B5:.5  C#6:1.5 B5:.5 G#5:1 E5:1  F#5:3.5 C#5:.5  "
		"D6:1.5 C#6:.5 B5:1 F#5:1  E6:1.5 D6:.5 B5:1 G#5:1  C#6:1 B5:.5 A5:.5 E5:1 A5:1  G#5:.5 E#5:.5 G#5:.5 B5:.5 C#6:2")
	s.twin("guitar", 20, Bt, F_SHARP_MINOR, gain=0.75, rev=0.3, echo=0.15)
	s.line("fmlead", 20, Bt, gain=0.35, rev=0.3, shift=-12)
	BRt = ("B5:.25 F#5:.25 D5:.25 F#5:.25 " * 4 + "C#6:.25 G#5:.25 E5:.25 G#5:.25 " * 4 + "D6:.25 A5:.25 F#5:.25 A5:.25 " * 4
		+ "C#6:.25 B5:.25 A5:.25 G#5:.25 F#5:.25 E#5:.25 D5:.25 C#5:.25 G#4:.5 C#5:.5 E#5:.5 G#5:.5")
	s.line("fmlead", 28, BRt, gain=0.55, rev=0.25, pan=0.2)
	s.line("guitar", 28, BRt, gain=0.45, rev=0.25, pan=-0.2)
	return s


def zone3():   # 지하 묘지 "잠든 유적": C단조 132bpm, 엇박 베이스 리프, 신비로운 FM 건반, 나폴리 화음(Db)의 긴장감
	s = Tune(132, "Cm Cm Ab G  " + "Cm Ab Fm G Cm Ab Db G  " + "Cm Ab Fm G Cm Ab Db G  " + "Ab Bb Gm Cm Fm Bb Eb G  " + "Fm G Ab G", seed=303)
	INTRO, A1, A2, B, BR = R(0, 4), R(4, 12), R(12, 20), R(20, 28), R(28, 32)
	# FM 건반 16분 오스티나토 (전체), 합창 패드
	s.arp16("fmkey", R(0, 32), [0, 2, 3, 2, 1, 2, 3, 4, 0, 2, 3, 2, 4, 3, 2, 1], octave=2, gain=0.42, pan=0.4)
	s.pads("choir_oo", INTRO + BR, octave=1, gain=0.3, rev=0.55)
	s.pads("choir_oo", B, octave=1, gain=0.18, rev=0.55)
	s.bass("fmbass", INTRO, [(0, 1.4, "r"), (1.5, 0.4, "r"), (2.5, 0.4, "o"), (3, 0.9, "r")], gain=0.9)
	s.drums(INTRO, [(p_rkick, [0, 6, 10], 0.75), (lambda: p_tom(85), [14], 0.6)])
	s.drums([3], [(p_rsnare, [12, 13, 14, 15], 0.55)])
	# 엇박 베이스 리프 + 기타 뮤트
	riff = [(0, 0.4, "r"), (0.75, 0.25, "r"), (1.5, 0.4, "o"), (2, 0.4, "r"), (2.5, 0.25, "r"), (2.75, 0.4, "f"), (3.5, 0.4, "o")]
	s.bass("fmbass", A1 + A2 + B, riff, gain=1.0)
	s.bass("fmbass", BR, [(0, 1.9, "r"), (2, 1.9, "r")], gain=0.9)
	s.chug(A2, [0, None, None, 0, None, None, 12, None, 0, None, 0, 7, None, None, 12, None], gain=0.5, accent=(0, 6, 14))
	s.chug(B, ["P", None, None, None, None, None, "P", None, None, None, None, None, None, None, None, None], gain=0.55)
	s.drums(A1 + A2, [(p_rkick, [0, 3, 6, 10], 0.9), (p_rsnare, [4, 12], 0.7), (p_hat, list(range(16)), 0.45)])
	s.drums(B, [(p_rkick, [0, 3, 6, 8, 10], 0.9), (p_rsnare, [4, 12], 0.75), (p_ride, list(range(0, 16, 2)), 0.85)])
	s.drums(BR, [(p_rkick, [0, 10], 0.8), (p_rsnare, [8], 0.7), (p_ride, [0, 4, 8, 12], 0.7)])
	s.drums([31], [(lambda: p_tom(130), [8, 9, 10], 0.7), (lambda: p_tom(95), [11, 12, 13], 0.7), (p_rsnare, [14, 15], 0.7)])
	for b in (4, 12, 20, 28):
		s.hit(p_crash(), b, 0, 0.7, pan=0.3)
	for b in BR:
		s.hit(p_timp(hz(s.ch(b)[0] - 12)), b, 0, 0.45)
	A = "G4:1.5 C5:.5 Eb5:1 D5:1  C5:1.5 Ab4:.5 Eb5:2  F5:.5 G5:.5 Ab5:1 G5:.5 F5:.5 Eb5:1  D5:1 B4:1 G4:2  "
	A1t = A + "G5:1.5 Eb5:.5 C5:1 Eb5:1  Ab5:1.5 G5:.5 F5:1 Eb5:1  Db5:.5 F5:.5 Ab5:.5 Db6:1.5 C6:.5 Ab5:.5  B5:1 D5:.5 F5:.5 G5:2"
	A2t = A + "C6:2 Bb5:.5 G5:.5 Eb5:1  F5:.5 G5:.5 Ab5:.5 C6:.5 Eb6:2  Db6:1 C6:.5 Ab5:.5 F5:1 Db5:1  D5:.5 F5:.5 Ab5:.5 B5:.5 C6:2"
	s.line("fmlead", 4, A1t, gain=0.7, rev=0.35, echo=0.25)
	s.line("guitar", 12, A2t, gain=0.8, rev=0.35, echo=0.22)
	Bt = ("C5:.5 Eb5:.5 Ab5:3  Bb5:.5 Ab5:.5 F5:3  G5:1 Bb5:1 D6:1.5 C6:.5  Bb5:.5 G5:.5 Eb5:3  "
		"F5:.5 Ab5:.5 C6:3  D6:1 C6:.5 Bb5:.5 F5:2  G5:.5 Ab5:.5 Bb5:1 Eb6:2  D6:.5 C6:.5 B5:.5 Ab5:.5 G5:2")
	s.twin("guitar", 20, Bt, C_MINOR, gain=0.7, rev=0.35, echo=0.15)
	s.line("fmbrass", 20, Bt, gain=0.5, rev=0.35, shift=-12)
	s.line("fmlead", 28, "F5:4  G5:4  Ab5:4  B5:2 D6:2", gain=0.5, rev=0.5, echo=0.3)
	return s


# ---------------------------------------------------------------- 현악 리드 (2000년대 휴대기 악마성풍 오케스트라 록)
def i_violin(f, dur):   # violin section: three bowed voices with body resonances
	n = int(SR * (dur + 0.35))
	y = np.zeros(n)
	for c in (-7, 0, 7):
		ff = lead_ff(f * 2 ** (c / 1200), n, vib=0.011, scoop=0.008)
		y += saw_ff(ff)
	y = filt(y, "low", 5200) * 0.5 + filt(y, "band", (380, 700)) * 0.7 + filt(y, "band", (1900, 3200)) * 0.5
	y += 0.04 * filt(noise(n), "band", (2500, 6000))
	return filt(y, "high", 180) * adsr(n, a=0.035, d=0.3, s=0.9, r=0.25, rel_at=dur) * 0.33


INST.update(violin=i_violin)
G_MINOR = {7, 9, 10, 0, 2, 3, 6, 5}


def heroic():   # "푸른 쇠의 맹세": G단조 156bpm, 현악 16분 오스티나토 + 바이올린 리드 + 금관, 영웅적이고 급박한 성 탐험곡
	s = Tune(156, "Gm Gm Eb D  " + "Gm F Eb D Cm Gm A D  " + "Gm F Eb D Cm Eb D D  " + "Eb F Dm Gm Cm F Bb D  " + "Eb D Cm D", seed=515)
	INTRO, A1, A2, B, BR = R(0, 4), R(4, 12), R(12, 20), R(20, 28), R(28, 32)
	# 쉬지 않는 현악 16분 오스티나토 (근음-근음-5도-옥타브)
	s.arp16("stacc", R(0, 32), [0, 0, 2, 3, 0, 0, 2, 3, 0, 0, 2, 3, 1, 2, 3, 4], octave=1, gain=0.42, rev=0.2, pan=0.4)
	# 금관 일격 (도입, 다리)
	for b in INTRO + BR:
		r, iv = s.ch(b)
		for beat, ln in ((0, 0.4), (0.75, 0.4), (1.5, 1.2), (3, 0.4), (3.5, 0.4)):
			for k, i in enumerate(iv):
				s.play("brass", r + 12 + i, b, beat, ln, 0.5, pan=(k - 1) * 0.35, rev=0.3)
		s.hit(p_timp(hz(r - 12)), b, 0, 0.6)
	s.hit(p_crash(), 0, 0, 0.9)
	s.drums(INTRO[:3], [(p_rkick, [0, 6, 8, 14], 0.85), (p_rsnare, [12], 0.6)])
	s.drums([3], [(p_rsnare, list(range(8, 16)), 0.6), (p_rkick, [0, 6], 0.85)])
	s.bass("rbass", R(0, 32), [(0, 0.45, "r"), (0.5, 0.45, "r"), (1, 0.45, "o"), (1.5, 0.45, "r"),
		(2, 0.45, "r"), (2.5, 0.45, "f"), (3, 0.45, "o"), (3.5, 0.45, "f")], gain=0.9)
	s.drums(A1 + A2, ROCK([0, 6, 8, 10], [4, 12], list(range(0, 16, 2))))
	s.drums(B, [(p_rkick, [0, 3, 6, 8, 11, 14], 0.9), (p_rsnare, [4, 12], 0.75), (p_ride, list(range(0, 16, 2)), 0.9)])
	s.drums(BR, [(p_rkick, list(range(16)), 0.55), (p_rsnare, [4, 12], 0.7), (p_hat, list(range(0, 16, 2)), 0.7)])
	for b in (4, 12, 20, 28):
		s.hit(p_crash(), b, 0, 0.8, pan=-0.3)
	s.drums([11, 19, 27], [(lambda: p_tom(130), [12, 13], 0.7), (lambda: p_tom(95), [14, 15], 0.7)])
	s.pads("porgan", A2 + B, octave=1, gain=0.3, rev=0.45, top=False)
	s.chug(B, ["P", None, None, None, None, None, "P", None, None, None, None, None, None, None, None, None], gain=0.45)
	A = "D5:.75 G5:.75 A5:.5 Bb5:1.5 A5:.5  C6:.75 Bb5:.75 A5:.5 F5:2  G5:.75 Bb5:.75 Eb6:.5 D6:1 C6:.5 Bb5:.5  A5:1.5 F#5:.5 D5:2  "
	A1t = A + "Eb5:.5 G5:.5 C6:2 Bb5:.5 C6:.5  D6:1.5 Bb5:.5 G5:2  C#6:.75 Bb5:.75 A5:.5 G5:1 E5:1  F#5:.5 G5:.5 A5:.5 C6:.5 D6:2"
	A2t = A + "G5:.75 C6:.75 D6:.5 Eb6:2  D6:.5 C6:.5 Bb5:.5 G5:.5 Eb6:2  D6:.25 C6:.25 Bb5:.25 A5:.25 G5:.25 F#5:.25 E5:.25 D5:.25 F#5:1 A5:1  D6:3 r:1"
	s.line("violin", 4, A1t, gain=0.9, rev=0.35, echo=0.15)
	s.line("violin", 12, A2t, gain=0.9, rev=0.35, pan=0.15)
	s.line("brass", 12, A2t, gain=0.45, rev=0.35, shift=-12, pan=-0.15)
	Bt = ("Bb4:1 Eb5:1 G5:2  A5:1.5 G5:.5 F5:1 C5:1  D5:1 F5:1 A5:2  Bb5:1.5 A5:.5 G5:2  "
		"G5:1 C6:1 Eb6:2  D6:.5 C6:.5 A5:1 F5:2  F5:.5 G5:.5 A5:.5 Bb5:.5 D6:2  C6:1 A5:1 F#5:1 D5:1")
	s.line("brass", 20, Bt, gain=0.55, rev=0.35, shift=-12, pan=-0.2)
	s.line("violin", 20, Bt, gain=0.7, rev=0.35, pan=0.2, echo=0.12)
	s.line("violin", 28, "G5:4  F#5:4  G5:2 A5:2  Bb5:1 A5:1 F#5:1 D5:1", gain=0.85, rev=0.4)
	return s


EXTRA = dict()   # previews not used by the game yet: render with `python3 tools/make_bgm.py <dir> <name>`

# ---------------------------------------------------------------- 참고곡 3곡 분위기 시안 (멜로디는 모두 직접 작곡)
B_MINOR = {11, 1, 2, 4, 6, 7, 9, 10}
A_MINOR = {9, 11, 0, 2, 4, 5, 7, 8}
F_MINOR = {5, 7, 8, 10, 0, 1, 3, 4}


def _riff(s, bars, pat_home, pat_other, home, gain=0.6, bass_gain=0.8, accent=(0, 6, 8)):
	# rhythm guitar + bass in unison; the home chord gets the melodic riff, other chords a plain one
	for b in bars:
		pat = pat_home if s.chords[b] == home else pat_other
		s.chug([b], pat, gain=gain, accent=accent)
		r, _ = s.ch(b)
		low = r - 24 + (12 if r - 24 < 28 else 0)
		for i, st in enumerate(pat):
			if st is not None and st != "P":
				s.play("rbass", low + st, b, i * 0.25, 0.22, bass_gain, rev=0.03)


def fortress():   # 성 "잿빛 요새": B단조 176bpm, 무거운 갤럽 리프, 바이올린과 기타 리드, 트윈 기타
	s = Tune(176, "Bm Bm Bm Bm  " + "Bm G A Bm Bm G Em F#  " + "Em F#m G A Em F#m G F#  " + "Bm G A Bm Bm G Em F#  " + "Bm G A F#", seed=616)
	INTRO, A, B, C, BR = R(0, 4), R(4, 12), R(12, 20), R(20, 28), R(28, 32)
	gallop = [0, None, 0, 0, 0, None, 0, 0, 0, None, 0, 0, 3, None, 5, 7]
	plain = [0, None, 0, 0] * 4
	_riff(s, INTRO + A + C, gallop, plain, "Bm", accent=(0, 4, 8, 12))
	_riff(s, B, plain, plain, "-", gain=0.5)
	s.chug(B, ["P", None, None, None, None, None, None, None, "P", None, None, None, None, None, None, None], gain=0.5)
	s.drums(INTRO[2:], [(p_rkick, [0, 4, 8, 12], 0.8), (p_rsnare, [14, 15], 0.6)])
	s.drums(A + C, [(p_rkick, list(range(0, 16, 2)) + [3, 11], 0.85), (p_rsnare, [4, 12], 0.75), (p_hat, list(range(0, 16, 2)), 0.7)])
	s.drums(B, [(p_rkick, list(range(16)), 0.55), (p_rsnare, [4, 12], 0.75), (p_ride, list(range(0, 16, 2)), 0.9)])
	s.drums(BR, [(p_rkick, list(range(16)), 0.6), (p_rsnare, [4, 12], 0.75), (p_crash, [0], 0.6)])
	for b in (4, 12, 20, 28):
		s.hit(p_crash(), b, 0, 0.85, pan=-0.3)
	s.drums([11, 19, 27], [(lambda: p_tom(130), [12, 13], 0.7), (lambda: p_tom(95), [14, 15], 0.7)])
	s.pads("porgan", B + C, octave=1, gain=0.3, rev=0.45, top=False)
	s.pads("choir", C, octave=1, gain=0.25, rev=0.5)
	At = ("F#5:1.5 B5:.5 C#6:.5 D6:1.5  E6:1 D6:.5 B5:.5 G5:2  A5:.5 B5:.5 C#6:1 E6:1 C#6:1  D6:.75 C#6:.75 B5:.5 F#5:2  "
		"B4:.5 D5:.5 F#5:.5 B5:.5 D6:1.5 C#6:.5  B5:1 G5:.5 B5:.5 E6:2  D6:.5 E6:.5 G6:1 F#6:.5 E6:.5 D6:1  C#6:.5 A#5:.5 F#5:.5 E5:.5 F#5:2")
	s.line("violin", 4, At, gain=0.9, rev=0.35, echo=0.15)
	Bt = ("G5:1 F#5:.5 E5:.5 B4:2  C#5:1 D5:.5 E5:.5 F#5:2  G5:1.5 F#5:.5 G5:.5 A5:.5 B5:1  C#6:2.5 B5:.5 A5:1  "
		"B5:1 G5:.5 E5:.5 B5:1 E6:1  C#6:1.5 A5:.5 F#5:1 C#6:1  D6:.5 C#6:.5 B5:.5 A5:.5 G5:.5 F#5:.5 E5:.5 D5:.5  E#5:.5 F#5:.5 A#5:1 C#6:2")
	s.line("guitar", 12, Bt, gain=0.9, rev=0.3, echo=0.2)
	s.twin("guitar", 20, At, B_MINOR, gain=0.75, rev=0.3, echo=0.12)
	s.line("violin", 20, At, gain=0.4, rev=0.35, shift=-12)
	BRt = ("B4:.25 C#5:.25 D5:.25 E5:.25 C#5:.25 D5:.25 E5:.25 F#5:.25 D5:.25 E5:.25 F#5:.25 G5:.25 E5:.25 F#5:.25 G5:.25 A5:.25  "
		"B5:.25 A5:.25 G5:.25 F#5:.25 A5:.25 G5:.25 F#5:.25 E5:.25 G5:.25 F#5:.25 E5:.25 D5:.25 F#5:.25 E5:.25 D5:.25 C#5:.25  "
		"C#5:.25 D5:.25 E5:.25 C#5:.25 E5:.25 F#5:.25 G5:.25 E5:.25 G5:.25 A5:.25 B5:.25 G5:.25 A5:.25 B5:.25 C#6:.25 A5:.25  "
		"A#5:.5 C#6:.5 F#6:1 E6:.5 C#6:.5 A#5:1")
	s.line("violin", 28, BRt, gain=0.7, rev=0.3, pan=0.2)
	s.line("guitar", 28, BRt, gain=0.6, rev=0.3, pan=-0.2)
	return s


def ruins2():   # 유적 "모래에 묻힌 신전": A단조 150bpm, 엇박 기타 리프(Bb 프리지안 색), 기타 리드와 바이올린, 으스스한 다리
	s = Tune(150, "Am Am Bb Am  " + "Am F G Am Am F E E  " + "Dm Am Bb E Dm Am Bb E  " + "Am F G Am Am F E E  " + "F E F E", seed=717)
	INTRO, A, B, C, BR = R(0, 4), R(4, 12), R(12, 20), R(20, 28), R(28, 32)
	sync_home = [0, None, None, 0, None, None, 0, None, 0, 0, None, 0, None, 1, None, 0]
	sync = [0, None, None, 0, None, None, 0, None, 0, 0, None, 0, None, None, 0, None]
	_riff(s, R(0, 28), sync_home, sync, "Am", gain=0.6, accent=(0, 3, 6))
	_riff(s, BR, [0, None, None, None, None, None, 0, None, None, None, 0, None, None, None, None, None], sync, "-", gain=0.55)
	s.arp16("fmkey", INTRO + BR, [0, 2, 1, 3, 2, 4, 3, 2], octave=2, gain=0.35, pan=0.45)
	s.drums(INTRO[1:], [(p_rkick, [0, 3, 6, 9, 11], 0.8), (p_hat, list(range(0, 16, 2)), 0.5)])
	s.drums(A + C, [(p_rkick, [0, 3, 6, 8, 9, 11, 14], 0.85), (p_rsnare, [4, 12], 0.75), (p_hat, list(range(0, 16, 2)), 0.7)])
	s.drums(B, [(p_rkick, [0, 3, 6, 8, 11, 14], 0.85), (p_rsnare, [4, 12], 0.75), (p_ride, list(range(0, 16, 2)), 0.9)])
	s.drums(BR, [(lambda: p_tom(90), [0, 6, 10], 0.8), (p_rsnare, [8], 0.6), (p_ride, [0, 4, 8, 12], 0.6)])
	s.drums([31], [(lambda: p_tom(130), [12, 13], 0.7), (lambda: p_tom(95), [14, 15], 0.7)])
	for b in (4, 12, 20):
		s.hit(p_crash(), b, 0, 0.85, pan=0.3)
	s.pads("choir_oo", INTRO + BR, octave=1, gain=0.15, rev=0.55)
	s.pads("porgan", B, octave=1, gain=0.28, rev=0.45, top=False)
	At = ("E5:1.5 A5:.5 B5:1 C6:1  A5:1.5 F5:.5 C5:2  D5:.5 G5:.5 B5:1.5 A5:.5 G5:1  A5:2.5 G5:.5 E5:1  "
		"C6:1.5 B5:.5 A5:1 E5:1  F5:.5 A5:.5 C6:1.5 D6:.5 C6:1  B5:1 G#5:1 E5:1 D5:1  E5:.5 F5:.5 G#5:.5 B5:.5 D6:1 B5:1")
	s.line("guitar", 4, At, gain=0.9, rev=0.3, echo=0.2)
	Bt = ("F5:3 A5:1  E5:3 C6:1  D6:1.5 C6:.5 Bb5:1 F5:1  G#5:3 B5:1  "
		"D6:1.5 F6:.5 E6:1 D6:1  C6:1.5 B5:.5 A5:1 E5:1  F5:.5 G5:.5 A5:.5 Bb5:.5 D6:1 F6:1  E6:3 r:1")
	s.line("violin", 12, Bt, gain=0.9, rev=0.4, echo=0.15)
	s.twin("guitar", 20, At, A_MINOR, gain=0.75, rev=0.3, echo=0.12)
	s.line("violin", 20, At, gain=0.35, rev=0.35, shift=12)
	s.line("violin", 28, "A5:4  G#5:4  A5:2 C6:2  B5:4", gain=0.7, rev=0.55, echo=0.3)
	return s


def knight():   # 기사 "서약의 기사": F단조 140bpm, 호른 부름 -> 금관 주제 -> 바이올린 -> 전원 합주, 영웅적인 오케스트라 록
	s = Tune(140, "Fm Fm Db C  " + "Fm Db Eb C Fm Db Bbm C  " + "Db Eb Cm Fm Bbm Eb Ab C  " + "Fm Db Eb C Fm Db C Fm  " + "Db Eb C C", seed=818)
	INTRO, A, B, A2, END = R(0, 4), R(4, 12), R(12, 20), R(20, 28), R(28, 32)
	s.arp16("stacc", R(4, 32), [0, None, 2, None, 3, None, 2, None, 0, None, 2, None, 3, None, 4, None], octave=1, gain=0.5, rev=0.25, pan=0.4)
	s.pads("strings", INTRO, octave=1, gain=0.25, rev=0.45)
	s.pads("choir", INTRO + B + A2, octave=1, gain=0.22, rev=0.5)
	for b in INTRO:
		s.hit(p_timp(hz(s.ch(b)[0] - 12)), b, 0, 0.7)
		s.hit(p_timp(hz(s.ch(b)[0] - 12)), b, 2.5, 0.45)
	s.hit(p_crash(), 0, 0, 0.7)
	s.line("brass", 0, "F4:.5 C5:.5 F5:3  Eb5:.5 F5:.5 Ab5:3  Bb5:1 Ab5:1 F5:1 Db5:1  C5:2 E5:1 G5:1", gain=0.8, rev=0.4)
	s.bass("rbass", A + B + A2 + END, [(i * 0.5, 0.45, "r" if i % 4 != 3 else "o") for i in range(8)], gain=0.85)
	s.bass("rbass", INTRO, [(0, 3.8, "r")], gain=0.8)
	march = [(p_rkick, [0, 8], 0.85), (p_rsnare, [4, 12], 0.75), (p_rsnare, [14, 15], 0.3), (p_hat, list(range(0, 16, 2)), 0.6)]
	s.drums(A, march)
	s.drums(B + A2, [(p_rkick, [0, 3, 6, 8, 11, 14], 0.9), (p_rsnare, [4, 12], 0.8), (p_ride, list(range(0, 16, 2)), 0.9)])
	s.drums(END, [(p_rkick, [0, 6, 8, 14], 0.85), (p_rsnare, [4, 12], 0.75), (p_hat, list(range(0, 16, 2)), 0.6)])
	s.drums([31], [(p_rsnare, list(range(8, 16)), 0.6)])
	for b in (4, 12, 20, 28):
		s.hit(p_crash(), b, 0, 0.8, pan=-0.3)
	s.chug(B + A2, ["P", None, None, None, None, None, None, None, "P", None, None, None, None, None, None, None], gain=0.5)
	Atxt = ("C5:1 F5:1 Ab5:1.5 G5:.5  F5:1 Db5:1 Ab4:2  Bb4:.5 Eb5:.5 G5:2 Bb5:.5 G5:.5  E5:2 C5:2  "
		"F5:.5 G5:.5 Ab5:1 C6:2  Db6:1 C6:.5 Bb5:.5 Ab5:2  ")
	At = Atxt + "Bb5:1 Db6:1 F5:1 Ab5:1  G5:2 E5:1 C5:1"
	A2t = Atxt + "Bb5:.5 Ab5:.5 G5:.5 F5:.5 E5:1 G5:1  F5:4"
	s.line("brass", 4, At, gain=0.75, rev=0.35, shift=-12, echo=0.1)
	s.line("violin", 4, At, gain=0.35, rev=0.35)
	Bt = ("F5:.5 Ab5:.5 Db6:2 C6:1  Bb5:2 G5:1 Eb5:1  Eb5:.5 G5:.5 C6:2 Bb5:.5 G5:.5  Ab5:2 C6:1 F6:1  "
		"F6:1.5 Eb6:.5 Db6:1 Bb5:1  Eb6:1.5 Db6:.5 Bb5:1 G5:1  C6:.5 Bb5:.5 Ab5:.5 Eb5:.5 Ab5:1 C6:1  C6:1 G5:1 E5:1 G5:1")
	s.line("violin", 12, Bt, gain=0.9, rev=0.4, echo=0.12)
	s.line("brass", 12, Bt, gain=0.35, rev=0.4, shift=-12)
	s.line("violin", 20, A2t, gain=0.8, rev=0.35, pan=0.2)
	s.line("guitar", 20, A2t, gain=0.7, rev=0.3, pan=-0.2, echo=0.15)
	s.line("brass", 20, A2t, gain=0.55, rev=0.35, shift=-12)
	s.line("violin", 28, "Ab5:4  Bb5:4  C6:2 G5:1 E5:1  C5:4", gain=0.8, rev=0.4)
	for b in END:
		r, iv = s.ch(b)
		for beat in (0, 1.5, 3):
			for k, i in enumerate(iv):
				s.play("brass", r + i, b, beat, 0.6, 0.45, pan=(k - 1) * 0.35, rev=0.3)
	return s



# ---------------------------------------------------------------- 보스별 전용 곡 (boss_<id>.ogg, 없으면 boss.ogg)
# 모든 보스 곡은 같은 뼈대: 도입 4마디 / A 8마디(리드 1) / B 8마디(리드 2) / C 8마디(A를 트윈 기타로) / 브레이크 4마디
GALLOP = [0, None, 0, 0] * 4
CHUG8 = [0, None, 0, None] * 4


def _hits(s, b, beats, gain=1.1):
	r, _ = s.ch(b)
	low = r - 12 if r - 12 >= 40 else r
	for beat in beats:
		s.play("power", low, b, beat, 0.5, gain, pan=-0.5); s.play("power", low, b, beat + 0.01, 0.5, gain, pan=0.5)
		s.hit(p_timp(hz(r - 12)), b, beat, 0.6)


def _boss_intro(s, kind, INTRO, intro_hits):
	# 보스마다 완전히 다른 도입 4마디
	if kind == "flamenco":   # 하프시코드 혼자 빠른 프리지안 질주 + 캐스터네츠, 3마디째 밴드 합류
		run = "E6:.25 D6:.25 C6:.25 B5:.25 A5:.25 G#5:.25 F5:.25 E5:.25 F5:.25 G#5:.25 A5:.25 B5:.25 C6:.25 B5:.25 A5:.25 G#5:.25  "
		s.line("harpsi2", 0, run + "F6:.25 E6:.25 D6:.25 C6:.25 B5:.25 A5:.25 G#5:.25 F5:.25 E5:.5 F5:.5 E5:1", gain=0.7, rev=0.3)
		s.drums(INTRO, [(lambda: p_tick(1, True), [0, 3, 6, 8, 10, 12, 13, 14], 0.7)])
		s.bass("rbass", [2, 3], [(i * 0.5, 0.45, "r") for i in range(8)], gain=0.8)
		s.drums([2], [(p_rkick, [0, 4, 8, 12], 0.8)])
		s.drums([3], [(p_rkick, [0, 4], 0.8), (p_rsnare, [8, 10, 12, 13, 14, 15], 0.6)])
		_hits(s, 3, (0,), 0.9)
	elif kind == "toll":   # 낮은 조종이 울리고 합창이 부풀어 오름, 북은 마지막에만
		for b in INTRO:
			for beat in (0, 2):
				s.play("bell", s.ch(b)[0] - 12, b, beat, 2, 0.5, rev=0.6)
		s.pads("choir_oo", INTRO, octave=1, gain=0.35, rev=0.6)
		s.drums([3], [(p_taiko, [0, 6, 8, 12, 14], 0.8)])
	elif kind == "clock":   # 째깍 소리만 -> 종 -> 톱니바퀴 건반 -> 네 박 킥과 일격
		s.line("bell", 1, "A5:1 E5:1 C6:1 B5:1", gain=0.45, rev=0.5)
		s.drums([2, 3], [(p_rkick, [0, 4, 8, 12], 0.8)])
		s.drums([3], [(p_rsnare, [12, 13, 14, 15], 0.6)])
		_hits(s, 3, (2, 3), 0.9)
	elif kind == "arcane":   # 하프시코드와 셀레스타가 마법진처럼 도는 아르페지오, 바이올린이 길게
		s.arp16("harpsi2", INTRO, [0, 2, 4, 2, 1, 3, 4, 3], octave=2, gain=0.45)
		s.arp16("celesta", INTRO, [4, None, None, 2, None, None, 3, None, 4, None, None, 1, None, None, None, None], octave=2, gain=0.3)
		s.line("violin", 2, "F#5:4  A#5:4", gain=0.6, rev=0.5)
		s.drums([3], [(p_rkick, [0, 8], 0.7), (p_rsnare, [12, 14, 15], 0.6)])
	elif kind == "chains":   # 쇠사슬과 큰북만, 무거운 파워 코드 두 번, 낮은 금관이 길게
		_hits(s, 0, (0,), 1.2)
		_hits(s, 2, (0,), 1.2)
		s.line("brass", 0, "D3:4  D3:4  Eb3:4  D3:2 A2:2", gain=0.7, rev=0.4)
	elif kind == "roar":   # 팀파니 연타가 커지고 바람이 몰아친 뒤 금관 팡파르
		for b in (0, 1):
			for i in range(16):
				s.hit(p_timp(hz(s.ch(b)[0] - 12)), b, i * 0.25, 0.15 + 0.3 * (b * 16 + i) / 32)
		s.hit(p_swell(s.bar * 2), 0, 0, 0.6, rev=0.6)
		for b in (2, 3):
			r, iv = s.ch(b)
			for beat, ln in ((0, 0.4), (0.5, 0.4), (1, 1.4), (3, 0.9)):
				for k, i in enumerate(iv):
					s.play("brass", r + i, b, beat, ln, 0.55, pan=(k - 1) * 0.35, rev=0.3)
		s.hit(p_crash(), 2, 0, 0.8)
	elif kind == "cathedral":   # 파이프 오르간 독주로 시작, 종이 울리고 마지막 마디에 밴드가 들어옴
		s.line("porgan", 0, "D5:1 A4:1 F5:1 D5:1  D5:1 Bb4:1 F5:1 D5:1  Bb4:1 G4:1 D5:1 Bb4:1  C#5:1 E5:1 A5:2", gain=0.6, rev=0.5)
		s.line("porgan", 0, "D3:4  Bb2:4  G2:4  A2:4", gain=0.6, rev=0.5)
		s.drums([3], [(p_rsnare, list(range(8, 16)), 0.6), (lambda: p_tom(110), [12, 14], 0.7)])
		_hits(s, 3, (2,), 1.0)
	elif kind == "waves":   # 파도와 물방울, 깊은 베이스가 길게 깔리고 북은 없음
		s.bass("fmbass", INTRO, [(0, 3.8, "r")], gain=0.9, octave=-1)
		for b in INTRO:
			for _ in range(3):
				s.hit(p_drip(), b, float(s.rng.uniform(0, 4)), 1.2, pan=float(s.rng.uniform(-0.8, 0.8)), rev=0.6)
		s.hit(p_swell(s.bar * 4), 0, 0, 0.8, rev=0.7)
	elif kind == "march":   # 스네어 행진만 -> 금관 팡파르와 말발굽 킥
		s.drums([0, 1], [(p_rsnare, [0, 3, 4, 6, 8, 11, 12, 13, 14, 15], 0.55)])
		for b in (2, 3):
			r, iv = s.ch(b)
			for beat, ln in ((0, 0.3), (0.33, 0.3), (0.67, 0.3), (1, 1.4), (3, 0.9)):
				for k, i in enumerate(iv):
					s.play("brass", r + 12 + i, b, beat, ln, 0.5, pan=(k - 1) * 0.35, rev=0.3)
		s.drums([2, 3], [(p_rkick, [0, 2, 3, 4, 6, 7, 8, 10, 11, 12, 14, 15], 0.6)])
		s.hit(p_crash(), 2, 0, 0.8)
	else:   # 기본: 파워 코드 + 팀파니 일격, 마지막 마디에 드럼이 몰아침
		for b in INTRO:
			_hits(s, b, intro_hits)
			s.hit(p_crash(), b, 0, 0.6 if b else 0.9)
		s.drums([3], [(p_rsnare, list(range(8, 16)), 0.6), (lambda: p_tom(120), [8, 10], 0.6)])



def boss_tune(bpm, chords, seed, key, melA, melB, leadA="guitar", leadB="violin", riff=None, home="",
		drums="rock", flavors=(), brk_line="", intro_hits=(0, 0.75, 1.5), intro="hits"):
	s = Tune(bpm, chords, seed=seed)
	INTRO, A, B, C, BRK = R(0, 4), R(4, 12), R(12, 20), R(20, 28), R(28, 32)
	main = A + B + C
	riff = riff or GALLOP
	_boss_intro(s, intro, INTRO, intro_hits)
	# 리프와 베이스
	_riff(s, main, riff, CHUG8 if riff is not CHUG8 else riff, home, gain=0.55, bass_gain=0.75, accent=(0, 4, 8, 12))
	s.bass("rbass", BRK, [(0, 1.9, "r"), (2, 1.9, "r")], gain=0.85)
	# 드럼
	if drums == "half":
		s.drums(main, [(p_rkick, [0, 3, 10], 0.9), (p_rsnare, [8], 0.85), (p_ride, [0, 4, 8, 12], 0.8)])
	elif drums == "gallop":
		s.drums(main, [(p_rkick, [0, 2, 3, 4, 6, 7, 8, 10, 11, 12, 14, 15], 0.6), (p_rsnare, [4, 12], 0.8), (p_hat, list(range(0, 16, 2)), 0.6)])
	else:
		s.drums(A + C, [(p_rkick, [0, 3, 6, 8, 11, 14], 0.85), (p_rsnare, [4, 12], 0.75), (p_hat, list(range(0, 16, 2)), 0.7)])
		s.drums(B, [(p_rkick, list(range(0, 16, 2)), 0.8), (p_rsnare, [4, 12], 0.8), (p_ride, list(range(0, 16, 2)), 0.9)])
	s.drums(BRK, [(p_rkick, [0, 10], 0.8), (p_rsnare, [8], 0.7), (p_ride, [0, 4, 8, 12], 0.6)])
	s.drums([31], [(lambda: p_tom(130), [8, 9, 10], 0.7), (lambda: p_tom(95), [11, 12, 13], 0.7), (p_rsnare, [14, 15], 0.7)])
	for b in (4, 12, 20):
		s.hit(p_crash(), b, 0, 0.85, pan=0.3)
	# 멜로디
	s.line(leadA, 4, melA, gain=0.85, rev=0.3, echo=0.18)
	s.line(leadB, 12, melB, gain=0.85, rev=0.35, echo=0.15)
	s.twin("guitar", 20, melA, key, gain=0.72, rev=0.3, echo=0.12)
	s.line("porgan" if "organ" in flavors else "violin", 20, melA, gain=0.35, rev=0.35, shift=-12 if "organ" in flavors else 0)
	if brk_line:
		s.line(leadB, 28, brk_line, gain=0.6, rev=0.5, echo=0.3)
	# 보스마다 다른 색
	if "organ" in flavors:
		s.pads("porgan", INTRO + B + BRK, octave=1, gain=0.4, rev=0.45, top=False)
	if "choir" in flavors:
		s.pads("choir", INTRO + C + BRK, octave=1, gain=0.25, rev=0.5)
	if "harpsi" in flavors:
		s.arp16("harpsi2", B + BRK, [0, 1, 2, 3, 4, 3, 2, 1], octave=2, gain=0.35)
	if "fmkey" in flavors:
		s.arp16("fmkey", INTRO + B + BRK, [0, 2, 1, 3, 2, 4, 3, 2], octave=2, gain=0.35, pan=0.45)
	if "celesta" in flavors:
		s.arp16("celesta", A + C, [4, None, None, 3, None, None, 2, None, 4, None, None, 3, None, 1, None, None], octave=2, gain=0.25, pan=0.5)
	if "ticks" in flavors:
		s.drums(R(0, 32), [(lambda: p_tick(1, True), [0, 4, 8, 12], 0.7), (lambda: p_tick(1, False), [2, 6, 10, 14], 0.6)])
	if "castanet" in flavors:
		s.drums(A + C, [(lambda: p_tick(1, True), [1, 3, 5, 9, 11, 13], 0.55)])
	if "chains" in flavors:
		for b in R(0, 32):
			if b % 2 == 1:
				s.hit(p_clank(), b, float(s.rng.choice([1.5, 2.5, 3.5])), 0.9, pan=float(s.rng.uniform(-0.7, 0.7)), rev=0.4)
		s.drums(INTRO + BRK, [(p_taiko, [0, 6, 10], 0.7)])
	if "bells" in flavors:
		for b in INTRO + BRK:
			s.play("bell", s.ch(b)[0] + 12, b, 0, 4, 0.35, rev=0.5)
	if "swell" in flavors:
		for b in R(0, 32)[::4]:
			s.hit(p_swell(s.bar * 4), b, 0, 0.5, rev=0.6)
		s.pads("soft_str", A + C, octave=1, gain=0.18, rev=0.5, top=False)
	if "stabs" in flavors:
		for b in B:
			r, iv = s.ch(b)
			for beat in (0, 1.5, 3):
				for k, i in enumerate(iv):
					s.play("brass", r + i, b, beat, 0.5, 0.3, pan=(k - 1) * 0.35, rev=0.3)
	return s


E_PHRYG = {4, 5, 7, 8, 9, 11, 0, 2}
C_DOOM = {0, 2, 3, 5, 7, 8, 10, 11, 1}
A_HARM = {9, 11, 0, 2, 4, 5, 7, 8}
B_HARM = {11, 1, 2, 4, 6, 7, 9, 10}
D_PHRYG = {2, 3, 5, 7, 9, 10, 0, 1}
F_HARM = {5, 7, 8, 10, 0, 1, 3, 4}
D_HARM = {2, 4, 5, 7, 9, 10, 1, 3}
G_HARM = {7, 9, 10, 0, 2, 3, 5, 6}
C_HARM = {0, 2, 3, 5, 7, 8, 10, 11}


def boss_captain():   # 진홍의 그림자 대장(도적): E 프리지안 도미넌트 184bpm, 스페인풍, 캐스터네츠
	return boss_tune(184, "E F E F  E F G F E F Dm E  Am G F E Am G F E  E F G F E F Dm E  Dm E Dm E", 901, E_PHRYG,
		"B4:.5 C5:.5 B4:.5 G#4:.5 B4:1 E5:1  F5:1.5 E5:.5 D5:.5 C5:.5 A4:1  B4:.5 D5:.5 G5:1.5 F5:.5 D5:1  C5:.5 D5:.5 E5:.5 F5:.5 A5:2  "
		"G#5:1 F5:.5 E5:.5 D5:.5 C5:.5 B4:1  A4:.5 C5:.5 F5:1 E5:.5 F5:.5 A5:1  F5:1 D5:1 A4:1 F5:1  E5:.25 F5:.25 E5:.25 D5:.25 C5:.25 B4:.25 A4:.25 G#4:.25 E4:2",
		"E5:2 A5:2  B5:1.5 A5:.5 G5:2  A5:1 C6:1 F5:2  G#5:3 B5:1  C6:1.5 B5:.5 A5:1 E5:1  D6:1.5 C6:.5 B5:1 G5:1  C6:.5 B5:.5 A5:.5 G5:.5 F5:1 A5:1  G#5:2 B5:1 E6:1",
		riff=[0, None, 0, 1, 0, None, 0, 1, 0, None, 4, None, 3, None, 1, None], home="E", flavors=("castanet", "harpsi"),
		brk_line="F5:4  G#5:4  F5:2 A5:2  G#5:4", intro="flamenco")


def boss_gravekeeper():   # 묘지기(사령술사): C단조 108bpm, 반박자 둠, 오르간·합창·종
	return boss_tune(108, "Cm Cm Ab G  Cm Ab Fm G Cm Ab Db G  Fm Cm Ab G Fm Cm Db G  Cm Ab Fm G Cm Ab Db G  Cm Db Cm G", 902, C_DOOM,
		"C5:2 Eb5:1 D5:1  C5:3 G4:1  Ab4:1 C5:1 F5:1.5 Eb5:.5  D5:3 B4:1  G5:2 F5:1 Eb5:1  Eb5:1.5 D5:.5 C5:2  Db5:1 F5:1 Ab5:1.5 G5:.5  G5:3 B4:1",
		"Ab5:2 G5:1 F5:1  G5:2 Eb5:1 C5:1  C6:2 Bb5:1 Ab5:1  B5:3 G5:1  F5:1 Ab5:1 C6:2  Eb6:1.5 D6:.5 C6:2  Db6:1 C6:1 Ab5:1 F5:1  G5:2 F5:1 D5:1",
		leadB="porgan", riff=[0, None, None, None, 0, None, 1, None, 0, None, None, None, 0, None, 1, None], home="Cm", drums="half",
		flavors=("organ", "choir", "bells"), intro_hits=(0, 2), brk_line="C5:4  Db5:4  C5:4  B4:4", intro="toll")


def boss_clockwarden():   # 시계탑 수호자(기계): A단조 152bpm, 째깍 박자, FM 건반 톱니바퀴, 기계 리프
	return boss_tune(152, "Am Am Am Am  Am F G E Am F Dm E  F G Em Am F G E E  Am F G E Am F Dm E  Am Dm E E", 903, A_HARM,
		"A5:.5 E5:.5 A5:.5 B5:.5 C6:1 B5:1  A5:.5 F5:.5 A5:.5 C6:.5 F6:1 E6:1  D6:.5 B5:.5 G5:.5 B5:.5 D6:1 C6:1  B5:1 G#5:1 E5:2  "
		"C6:.5 B5:.5 A5:.5 G#5:.5 A5:1 E5:1  F5:.5 G5:.5 A5:.5 C6:.5 F6:2  E6:.5 D6:.5 C6:.5 A5:.5 F5:1 D6:1  B5:.5 C6:.5 B5:.5 G#5:.5 E5:2",
		"A5:3 C6:1  B5:3 D6:1  E6:1.5 D6:.5 B5:1 G5:1  A5:3 r:1  F5:.5 A5:.5 C6:1 F6:1.5 E6:.5  D6:1.5 B5:.5 G5:2  G#5:1 B5:1 D6:1 F6:1  E6:3 r:1",
		leadA="fmlead", leadB="guitar", riff=[0, 0, 12, 0, 0, 0, 10, 0, 0, 0, 8, 0, 7, 0, 3, 0], home="Am",
		flavors=("ticks", "fmkey", "bells"), intro_hits=(0, 1, 2, 3), intro="clock")


def boss_librarian():   # 사서(마법사): B단조 144bpm, 하프시코드 질주, 셀레스타 반짝임, 바이올린
	return boss_tune(144, "Bm Bm G F#  Bm Em F# Bm G Em C# F#  Em Bm G D Em Bm C#dim F#  Bm Em F# Bm G Em C# F#  Bm G Em F#", 904, B_HARM,
		"F#5:1 B5:1 D6:1.5 C#6:.5  B5:1 G5:1 E5:2  A#5:1 C#6:1 F#6:1.5 E6:.5  D6:2 B5:2  B5:.5 D6:.5 G6:2 F#6:.5 E6:.5  D6:.5 C#6:.5 B5:1 G5:1 E5:1  E#5:.5 G#5:.5 C#6:1 B5:1 G#5:1  A#5:1 C#6:1 F#5:2",
		"G5:2 B5:1 E6:1  D6:1.5 C#6:.5 B5:2  B5:1 D6:1 G5:2  F#5:2 A5:1 D6:1  E6:1.5 D6:.5 B5:1 G5:1  F#5:1.5 G5:.5 B5:2  C#6:.5 E6:.5 G6:.5 E6:.5 C#6:1 A#5:1  F#5:3 r:1",
		leadA="violin", leadB="fmlead", riff=CHUG8, home="", drums="rock", flavors=("harpsi", "celesta", "choir"),
		brk_line="B5:4  G5:4  E5:2 G5:2  F#5:4", intro="arcane")


def boss_warden():   # 감옥 간수장(거한): D 프리지안 128bpm, 무거운 리프, 쇠사슬과 타이코, 낮은 금관
	return boss_tune(128, "Dm Dm Eb Dm  Dm Eb Dm C Dm Eb Bb A  Gm Dm Eb Dm Gm Dm Eb A  Dm Eb Dm C Dm Eb Bb A  Dm Eb Dm A", 905, D_PHRYG,
		"D4:1.5 F4:.5 A4:2  G4:1 Bb4:1 Eb5:2  D5:1.5 C5:.5 A4:2  G4:1 E4:1 C4:2  A4:1 D5:1 F5:1.5 E5:.5  Eb5:2 D5:1 Bb4:1  D5:1 F5:1 Bb4:2  C#5:2 E5:1 A4:1",
		"Bb5:2 A5:1 G5:1  F5:2 E5:1 D5:1  G5:1 Bb5:1 Eb6:1.5 D6:.5  D6:3 A5:1  G5:.5 A5:.5 Bb5:.5 D6:.5 G6:2  F6:1.5 E6:.5 D6:1 A5:1  G5:1 Bb5:1 Eb6:1 D6:1  C#6:3 r:1",
		leadA="brass", leadB="guitar", riff=[0, None, 0, None, None, 1, None, None, 0, None, 0, None, None, 1, None, 0], home="Dm",
		drums="half", flavors=("chains", "stabs"), intro_hits=(0, 1.5, 3), intro="chains")


def boss_wyrm():   # 그림자 비룡(용): F단조 166bpm, 장대한 합창·금관, 팀파니
	return boss_tune(166, "Fm Fm Db C  Fm Db Ab Eb Fm Db Bbm C  Db Eb Fm Fm Db Eb C C  Fm Db Ab Eb Fm Db Bbm C  Bbm C Db C", 906, F_HARM,
		"C5:.5 F5:.5 Ab5:1 G5:.5 F5:.5 C6:1  Db6:1.5 C6:.5 Ab5:2  Eb5:.5 Ab5:.5 C6:1 Bb5:1 Ab5:1  G5:2 Bb5:1 Eb6:1  "
		"F6:1.5 Eb6:.5 C6:1 Ab5:1  Ab5:.5 Bb5:.5 C6:.5 Db6:.5 F6:2  Db6:1 Bb5:1 F5:1 Db6:1  C6:.25 Bb5:.25 Ab5:.25 G5:.25 F5:.25 E5:.25 Db5:.25 C5:.25 E5:1 G5:1",
		"Ab5:3 F5:1  G5:3 Bb5:1  C6:2 Ab5:1 F5:1  F5:3 r:1  Db6:2 C6:1 Ab5:1  Bb5:2 G5:1 Eb5:1  E5:1 G5:1 C6:1 E6:1  C6:3 r:1",
		leadA="guitar", leadB="brass", riff=[0, None, 0, 0, 0, None, 0, 0, 0, None, 0, 0, 3, None, 5, 7], home="Fm",
		flavors=("choir", "stabs", "organ"), intro="roar")


def boss_king():   # 그림자 왕(최종): D단조 150bpm, 대성당 오르간·합창·종, 바이올린과 트윈 기타
	return boss_tune(150, "Dm Bb Gm A  Dm Bb Gm A Dm Bb Eb A  Gm Dm Bb F Gm Dm Eb A  Dm Bb Gm A Dm Bb Eb A  Dm C Bb A", 907, D_HARM,
		"A5:1.5 D6:.5 F6:2  F6:.5 E6:.5 D6:1 Bb5:2  G5:.5 A5:.5 Bb5:1 D6:1 G6:1  E6:1.5 C#6:.5 A5:2  "
		"D6:1 F6:1 A6:1.5 G6:.5  F6:1 D6:1 Bb5:2  G5:.5 Bb5:.5 Eb6:1 D6:1 C6:1  C#6:.5 D6:.5 E6:1 A5:2",
		"D5:2 G5:1 Bb5:1  A5:2 F5:1 D5:1  F5:1 Bb5:1 D6:1.5 C6:.5  C6:2 A5:1 F5:1  Bb5:1.5 A5:.5 G5:1 D6:1  F6:1.5 E6:.5 D6:1 A5:1  G5:1 Bb5:1 Eb6:1 G6:1  E6:2 C#6:1 A5:1",
		leadA="violin", leadB="guitar", riff=[0, None, 0, 0, 0, None, 0, 0, 0, None, 0, 0, 12, None, 10, 7], home="Dm",
		flavors=("organ", "choir", "bells", "harpsi"), intro_hits=(0, 2), intro="cathedral")


def boss_leviathan():   # 거대어(물): G단조 136bpm, 물결 같은 FM 건반, 깊은 베이스, 파도 소리
	return boss_tune(136, "Gm Gm Eb D  Gm Eb Cm D Gm Eb F D  Eb F Dm Gm Eb F D D  Gm Eb Cm D Gm Eb F D  Cm D Eb D", 908, G_HARM,
		"D5:1 G5:1 Bb5:1.5 A5:.5  G5:1 Eb5:1 Bb4:2  C5:.5 Eb5:.5 G5:1 C6:1.5 Bb5:.5  A5:2 F#5:1 D5:1  G5:1.5 A5:.5 Bb5:1 D6:1  Eb6:2 D6:1 Bb5:1  C6:1 A5:1 F5:1 C6:1  D6:3 r:1",
		"Bb5:3 G5:1  C6:3 A5:1  D6:1.5 C6:.5 A5:1 F5:1  G5:3 D5:1  Eb6:1.5 D6:.5 Bb5:1 G5:1  F6:1.5 Eb6:.5 C6:1 A5:1  D6:.5 C6:.5 Bb5:.5 A5:.5 G5:.5 F#5:.5 E5:.5 D5:.5  F#5:3 r:1",
		leadA="fmlead", leadB="violin", riff=[0, None, None, 0, None, None, 0, None, 0, None, None, 0, None, None, 7, None], home="Gm",
		drums="half", flavors=("fmkey", "swell"), brk_line="G5:4  F#5:4  G5:2 Bb5:2  A5:4", intro="waves")


def boss_commander():   # 흑기사단 단장: C단조 174bpm, 말발굽 갤럽, 금관 일격, 바이올린과 트윈 기타
	return boss_tune(174, "Cm Cm Ab G  Cm Ab Bb Cm Cm Ab Fm G  Ab Bb Gm Cm Ab Bb G G  Cm Ab Bb Cm Cm Ab Fm G  Fm G Ab G", 909, C_HARM,
		"G5:1 C6:1 Eb6:1.5 D6:.5  C6:1 Ab5:1 Eb5:2  F5:.5 Bb5:.5 D6:1 C6:1 Bb5:1  C6:3 G5:1  Eb6:1 D6:.5 C6:.5 G5:1 Eb5:1  Ab5:1.5 C6:.5 Eb6:2  F6:1 Eb6:.5 D6:.5 C6:1 Ab5:1  B5:.5 C6:.5 D6:1 G5:2",
		"Eb5:2 Ab5:1 C6:1  D6:2 Bb5:1 F5:1  G5:1.5 Bb5:.5 D6:2  C6:2 G5:1 Eb5:1  Ab5:1 C6:1 Eb6:2  F6:1.5 Eb6:.5 D6:1 Bb5:1  B5:1 D6:1 F6:1 D6:1  G5:3 r:1",
		leadA="violin", leadB="guitar", riff=[0, None, 0, 0, 0, None, 0, 0, 0, None, 0, 0, 3, None, 5, 7], home="Cm", drums="gallop",
		flavors=("stabs", "choir"), intro="march")


def boss_tempest():   # 폭풍의 여왕(7구역 곁가지 선택 보스): E단조 172bpm, 질주하는 바이올린과 기타, 하프시코드·합창, 번개 같은 심벌
	return boss_tune(172, "Em Em C B  Em C Am B Em C D B  C D Em Em C D B B  Em C Am B Em C D B  Am B C B", 910, E_MINOR,
		"E5:.5 G5:.5 B5:1 A5:.5 G5:.5 E6:1  D#6:1.5 B5:.5 F#5:2  G5:.5 B5:.5 E6:1 D6:1 C6:1  B5:2 A5:1 F#5:1  "
		"G5:1.5 A5:.5 B5:1 E6:1  F#6:1 E6:.5 D#6:.5 B5:2  C6:.5 B5:.5 A5:.5 G5:.5 F#5:1 A5:1  B5:.25 A5:.25 G5:.25 F#5:.25 E5:.25 D#5:.25 E5:.5 B4:1 E5:1",
		"B5:3 G5:1  A5:3 C6:1  B5:2 G5:1 E5:1  F#5:3 r:1  E6:2 D6:1 B5:1  C6:2 A5:1 F#5:1  D#5:1 F#5:1 B5:1 D#6:1  E6:3 r:1",
		leadA="violin", leadB="guitar", riff=[0, None, 0, 0, 7, None, 0, 0, 0, None, 0, 0, 10, None, 7, 3], home="Em",
		drums="gallop", flavors=("harpsi", "celesta", "choir"), intro="hits")


def boss_chaos():   # 혼돈의 목소리(숨겨진 진보스): C단조 128bpm 하프타임, 조종으로 시작, 나폴리 Db 화음, 오르간·합창·종
	return boss_tune(128, "Cm Cm Db G  Cm Ab Db G Cm Ab Fm G  Ab Bb Cm Cm Db Ab G G  Cm Ab Db G Fm Db G G  Cm Db Cm G", 913, C_MINOR,
		"C6:1 Eb6:1 G6:1.5 F6:.5  Eb6:1 C6:1 Ab5:2  Db6:1 F6:1 Ab6:1.5 G6:.5  G6:2 B5:1 D6:1  "
		"C6:1 Eb6:1 G6:1 C7:1  Bb6:1.5 Ab6:.5 C6:2  Ab6:1 G6:1 F6:1 Eb6:1  D6:1 B5:1 G5:2",
		"Eb6:3 C6:1  F6:3 D6:1  G6:2 Eb6:1 C6:1  G6:3 r:1  Ab6:2 F6:1 Db6:1  C6:2 Eb6:1 F6:1  G6:1 F6:1 D6:1 B5:1  C6:3 r:1",
		leadA="violin", leadB="guitar", riff=[0, None, 0, 1, 0, None, 0, 0, 0, None, 1, 0, 7, None, 6, 1], home="Cm",
		drums="half", flavors=("organ", "choir", "bells"), intro="toll")


BOSS_TRACKS = dict(boss_captain=boss_captain, boss_gravekeeper=boss_gravekeeper, boss_clockwarden=boss_clockwarden,
	boss_librarian=boss_librarian, boss_warden=boss_warden, boss_wyrm=boss_wyrm, boss_king=boss_king,
	boss_leviathan=boss_leviathan, boss_commander=boss_commander, boss_tempest=boss_tempest,
	boss_chaos=boss_chaos)


# 구역 곡 배치: 성 입구=푸른 쇠의 맹세, 대연회장=서약의 기사, 지하 묘지=잠든 유적, 성벽=무너진 성벽 위에서, 옥좌로 가는 길=성문을 넘어
# 새 구역(방 데이터의 "bgm"): 지하 수로=ruins2(모래에 묻힌 신전), 버려진 병영=fortress(잿빛 요새)
TRACKS = dict(zone1=heroic, zone2=knight, zone3=zone3, zone4=zone4, zone5=zone5, zone6=zone6, zone7=zone7, zone8=gate_rock,
	hub=hub, boss=boss, boss_final=boss_final, ruins2=ruins2, fortress=fortress, **BOSS_TRACKS)   # boss = 문지기 기사, boss_final = 옛 왕 곡(예비)

if __name__ == "__main__":
	for name, fn in list(TRACKS.items()) + list(EXTRA.items()):
		if (ONLY and name not in ONLY) or (not ONLY and name in EXTRA):
			continue
		save(name, fn(), room=3.4 if name in ("zone5", "hub") else 2.6)
