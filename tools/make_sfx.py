# Shadow Castle SFX: all sounds synthesized from scratch (no samples).
import numpy as np, wave, sys, os
SR = 44100
rng = np.random.default_rng(7)
OUT = sys.argv[1]

def t(d): return np.arange(int(SR*d))/SR
def env(n, a=0.005, d=None, curve=4.0):
    x = np.arange(n)/SR; dur = n/SR
    e = np.minimum(1.0, x/max(a,1e-4))
    rel = np.exp(-curve*np.maximum(0, x-a)/max(dur-a,1e-4))
    return e*rel
def sweep(f0, f1, d, wave_='sine', expo=True):
    n = int(SR*d)
    f = f0*(f1/f0)**(np.arange(n)/n) if expo else np.linspace(f0, f1, n)
    ph = 2*np.pi*np.cumsum(f)/SR
    if wave_=='sine': return np.sin(ph)
    if wave_=='square': return np.sign(np.sin(ph))*0.6
    if wave_=='saw': return (2*((ph/(2*np.pi))%1)-1)*0.6
    if wave_=='tri': return (2*np.abs(2*((ph/(2*np.pi))%1)-1)-1)
def noise(d): return rng.uniform(-1,1,int(SR*d))
def lp(x, cutoff):
    # one-pole low-pass; cutoff may be array
    c = np.broadcast_to(np.asarray(cutoff, float), x.shape)
    a = 1-np.exp(-2*np.pi*c/SR)
    y = np.zeros_like(x); s = 0.0
    for i in range(len(x)):
        s += a[i]*(x[i]-s); y[i] = s
    return y
def hp(x, cutoff): return x - lp(x, cutoff)
def bp(x, lo, hi): return hp(lp(x, hi), lo)
def mix(*parts):
    n = max(len(p) for p in parts); y = np.zeros(n)
    for p in parts: y[:len(p)] += p
    return y
def delay(x, at): return np.concatenate([np.zeros(int(SR*at)), x])
def tone(f, d, a=0.005, curve=4.0, harm=(1.0,), w='sine'):
    x = t(d); y = np.zeros_like(x)
    for k,h in enumerate(harm):
        if w=='sine': y += h*np.sin(2*np.pi*f*(k+1)*x)
    return y*env(len(x), a, curve=curve)
def bell(f, d, curve=5.0):
    x = t(d); ratios = [1, 2.76, 5.4, 8.93]; amps=[1,0.5,0.25,0.12]
    y = sum(a*np.sin(2*np.pi*f*r*x)*np.exp(-curve*(1+i*0.8)*x/d) for i,(r,a) in enumerate(zip(ratios,amps)))
    return y*np.minimum(1, x/0.002)
def pluck(f, d, damp=0.996):
    n = int(SR*d); p = int(SR/f); buf = rng.uniform(-1,1,p); y = np.zeros(n)
    for i in range(n):
        y[i] = buf[i%p]; buf[i%p] = damp*0.5*(buf[i%p]+buf[(i+1)%p])
    return y
def bitcrush(x, steps=24): return np.round(x*steps)/steps
def norm(x, peak=0.8):
    m = np.max(np.abs(x)); x = x/m*peak if m>0 else x
    fade = min(len(x), int(SR*0.01)); x[-fade:] *= np.linspace(1,0,fade)
    return x
def save(name, x, peak=0.8):
    x = norm(np.asarray(x, float), peak)
    with wave.open(os.path.join(OUT, name+'.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x*32767).astype('<i2').tobytes())

# --- movement ---
d=0.16; save('jump', sweep(180,520,d,'tri')*env(int(SR*d),0.003,curve=5)*0.6 + lp(noise(d),2500)*env(int(SR*d),0.002,curve=10)*0.5, 0.55)
d=0.18; n=noise(d); save('dodge', bp(n, 600, np.linspace(1500,5000,len(n)))*np.sin(np.pi*np.arange(len(n))/len(n))**2, 0.5)
# --- melee ---
d=0.2; n=noise(d); e=np.sin(np.pi*np.minimum(1,np.arange(len(n))/(len(n)*0.9)))**3
save('swing', bp(n, 400, np.linspace(5000,1200,len(n)))*e, 0.55)
d=0.14; save('hit', mix(lp(noise(d),3000)*env(int(SR*d),0.001,curve=14), sweep(160,50,d)*env(int(SR*d),0.001,curve=7)*1.2), 0.8)
d=0.25; save('crit', mix(lp(noise(0.12),5000)*env(int(SR*0.12),0.001,curve=12), sweep(200,45,0.18)*env(int(SR*0.18),0.001,curve=6)*1.3, bell(1350,d,6)*0.35), 0.85)
d=0.42; save('parry', mix(bell(980,d,5), bell(1470,d,6)*0.6, hp(noise(0.05),3000)*env(int(SR*0.05),0.001,curve=10)*0.8), 0.75)
# --- ranged / magic ---
save('shoot', mix(pluck(220,0.25,0.994)*0.9, bp(noise(0.12),1500,6000)*env(int(SR*0.12),0.002,curve=6)*0.6), 0.6)
d=0.3; x=t(d); fm=np.sin(2*np.pi*np.cumsum(500*(3**(x/d)))/SR + 3*np.sin(2*np.pi*90*x))
save('magic', fm*env(len(x),0.01,curve=4)*0.8 + hp(noise(d),4000)*env(len(x),0.01,curve=6)*0.3, 0.55)
d=0.5; x=t(d); sh=sum(np.sin(2*np.pi*f*x)*(0.5+0.5*np.sin(2*np.pi*(6+i*2)*x)) for i,f in enumerate([660,880,1320,1760]))
save('heal', sh*np.sin(np.pi*x/d)**1.5 + sweep(300,900,d)*0.3*env(len(x),0.05,curve=3), 0.55)
d=0.7; n=noise(d); save('warp', mix(bp(n,300,np.linspace(400,6000,len(n)))*np.sin(np.pi*np.arange(len(n))/len(n)), sweep(150,1200,d,'sine')*0.4*np.sin(np.pi*np.arange(len(n))/len(n))), 0.6)
# --- damage / death ---
d=0.22; save('hurt', mix(bitcrush(sweep(420,140,d,'square'))*env(int(SR*d),0.002,curve=6), lp(noise(0.08),2500)*env(int(SR*0.08),0.001,curve=10)*0.7), 0.6)
d=0.9; save('player_die', mix(sweep(440,80,d,'saw')*env(int(SR*d),0.01,curve=3)*0.6, sweep(330,60,d,'tri')*env(int(SR*d),0.01,curve=3)*0.6), 0.6)
d=0.45; n=noise(d); save('enemy_die', mix(lp(n, np.linspace(3000,200,len(n)))*env(len(n),0.002,curve=5), sweep(240,40,d)*env(len(n),0.002,curve=4)*0.9), 0.7)
d=0.2; save('boss_hit', mix(lp(noise(d),1800)*env(int(SR*d),0.001,curve=10), sweep(110,35,d)*env(int(SR*d),0.001,curve=5)*1.4), 0.85)
d=1.8; n=noise(d); x=t(d)
save('boss_die', mix(lp(n, 120+2500*np.exp(-3*x))*np.exp(-2.2*x), sweep(90,25,d)*np.exp(-2*x)*1.2, delay(lp(noise(0.8),1500)*env(int(SR*0.8),0.002,curve=5)*0.6, 0.3)), 0.9)
d=1.1; x=t(d); f=70*(1+0.04*np.sin(2*np.pi*7*x)); ph=2*np.pi*np.cumsum(f*(1+0.6*np.sin(np.pi*x/d)))/SR
roar=sum(np.sin(ph*k)/k for k in range(1,12))
save('boss_roar', lp(roar + 0.5*lp(noise(d),900), 1400)*np.sin(np.pi*np.minimum(1,x/d*1.05))**0.7, 0.8)
# --- items / world ---
save('pickup', mix(tone(988,0.12,0.002,6), delay(tone(1319,0.22,0.002,5),0.07)), 0.5)
d=0.35; n=noise(d); creak=bp(sweep(90,140,d,'saw')*(0.6+0.4*np.sign(np.sin(2*np.pi*28*t(d)))),200,2000)*env(len(n),0.02,curve=3)
save('chest', mix(creak*0.8, delay(lp(noise(0.08),1200)*env(int(SR*0.08),0.001,curve=10),0.3), *[delay(bell(f,0.5,5)*0.35,0.38+i*0.07) for i,f in enumerate([784,988,1175,1568])]), 0.65)
save('level_up', mix(*[delay(tone(f,0.45 if i<3 else 0.8,0.003,4,(1,0.3,0.1))*0.5,i*0.09) for i,f in enumerate([523,659,784,1047])], delay(bell(2093,0.8,4)*0.2,0.27)), 0.6)
save('save', mix(bell(523,1.4,3), delay(bell(659,1.3,3)*0.8,0.08), delay(bell(784,1.2,3)*0.7,0.16), lp(noise(1.4),800)*env(int(SR*1.4),0.3,curve=4)*0.15), 0.55)
d=0.5; n=noise(d); save('door', mix(lp(n,400)*env(len(n),0.005,curve=5), sweep(80,45,0.3)*env(int(SR*0.3),0.002,curve=5)), 0.7)
d=0.7; n=noise(d); x=t(d)
crum=lp(n,1500)*np.exp(-4*x)*(0.5+0.5*(rng.uniform(0,1,len(n))>0.97).astype(float)*3)
save('wall_break', mix(crum, sweep(120,40,0.25)*env(int(SR*0.25),0.001,curve=5)*1.2, *[delay(lp(noise(0.04),3000)*env(int(SR*0.04),0.001,curve=8)*0.5, 0.1+i*0.09) for i in range(5)]), 0.8)
save('ui_move', tone(1200,0.045,0.001,8,(1,0.3)), 0.35)
save('ui_ok', mix(tone(880,0.07,0.001,6,(1,0.3)), delay(tone(1320,0.1,0.001,6,(1,0.3)),0.05)), 0.4)
# --- 타격감 (2026-12-27): 묵직한 타격음, 내려찍기 바람 소리, 착지 충격 ---
d=0.24; save('strike', np.tanh(1.6*mix(lp(noise(0.16),np.linspace(4500,1200,int(SR*0.16)))*env(int(SR*0.16),0.001,curve=8)*1.6, sweep(210,48,d)*env(int(SR*d),0.001,curve=5)*1.3, hp(noise(0.015),2500)*env(int(SR*0.015),0.0005,curve=5)*0.7)), 0.9)
d=0.34; n=noise(d); q=np.arange(len(n))/len(n)
save('plunge', np.tanh(1.4*mix(hp(lp(n,np.linspace(6500,1100,len(n))),350)*np.sin(np.pi*q**0.7)**1.5*1.8, sweep(620,120,d)*np.sin(np.pi*q)*0.35)), 0.8)
d=0.6; save('slam', np.tanh(1.6*mix(lp(noise(0.45),np.linspace(3200,200,int(SR*0.45)))*env(int(SR*0.45),0.001,curve=6)*1.5, sweep(125,32,d)*env(int(SR*d),0.001,curve=3.8)*1.5, *[delay(lp(noise(0.05),2600)*env(int(SR*0.05),0.001,curve=8)*(0.45-0.08*k), 0.12+0.085*k) for k in range(4)])), 0.95)
print('ok')
