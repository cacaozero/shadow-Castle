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
def zone1():   # 성 입구: 무거운 현악과 하프시코드, 행진하듯 걷는 느낌
	s = Song(50, HARM, 80, 4, [0, 5, 3, 4, 0, 5, 6, 4] * 3 + [3, 3, 0, 0, 5, 3, 4, 4], seed=101)
	s.chords("strings", R(0, 32), octave=0, gain=0.8)
	s.bassline("bass", R(0, 32), [(0, 1.5, 0), (1.5, 0.5, 0), (2, 2, "f")])
	s.arp("harpsi", R(8, 32), 0.5, [0, 1, 2, 1, 3, 2, 1, 2], octave=1, gain=0.45)
	s.melody("brass", R(8, 16) + R(24, 32), RH4, octave=1, gain=0.55)
	s.melody("flute", R(16, 24), RH4, octave=2, gain=0.4, seed=7)
	s.drums(R(16, 32), [(lambda: p_timp(hz(38)), [0], 0.6), (lambda: p_timp(hz(45)), [8], 0.4)])
	return s


def zone2():   # 대연회장: 유령들의 왈츠 (3/4), 오르간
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


def zone3():   # 지하 묘지: 낮은 드론, 합창, 물방울, 드문 종소리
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


def zone7():   # 성벽: 바람 속 영웅적인 행진, 북과 금관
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


def zone8():   # 옥좌로 가는 길: 장엄한 오르간과 합창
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


def boss():   # 보스전: 빠르고 공격적인 오스티나토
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


TRACKS = dict(zone1=zone1, zone2=zone2, zone3=zone3, zone4=zone4, zone5=zone5, zone6=zone6, zone7=zone7, zone8=zone8,
	hub=hub, boss=boss, boss_final=boss_final)

if __name__ == "__main__":
	for name, fn in TRACKS.items():
		if ONLY and name not in ONLY:
			continue
		save(name, fn(), room=3.4 if name in ("zone3", "zone5", "hub") else 2.6)
