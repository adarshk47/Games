"""Our own music for the promo video: a fast phonk-like beat, made from scratch.

One beat is exactly 14 video frames, so every scene can change on a beat.
"""
import wave

import numpy as np

SR = 48000
BEAT = 14 / 30  # seconds, about 128.6 BPM
STEP = BEAT / 4


def _env(n, decay, attack=0.002):
    t = np.arange(n) / SR
    return np.minimum(t / attack, 1) * np.exp(-t / decay)


def _hp(x, k):
    """Cheap high-pass: the signal minus its moving average over [k] samples."""
    return x - np.convolve(x, np.ones(k) / k, 'same')


def _kick():
    n = int(.34 * SR)
    t = np.arange(n) / SR
    return np.tanh(2.2 * np.sin(2 * np.pi * (48 * t + 9 * (1 - np.exp(-t / .028)))) * _env(n, .13))


def _clap(rng):
    n = int(.24 * SR)
    noise = _hp(rng.standard_normal(n), 24)
    e = _env(n, .07)
    for d in (.011, .022):
        k = int(d * SR)
        e[k:] += _env(n - k, .012)
    return .55 * noise * e


def _hat(rng, decay):
    n = int(.16 * SR)
    return .42 * _hp(rng.standard_normal(n), 5) * _env(n, decay, .0005)


def _bass(f, secs, slide=None):
    """Distorted 808; [slide] is the pitch it ends on."""
    n = int(secs * SR)
    t = np.arange(n) / SR
    g = f if slide is None else f + (slide - f) * np.clip((t - secs * .55) / (secs * .3), 0, 1)
    s = np.sin(2 * np.pi * np.cumsum(np.broadcast_to(g, n)) / SR)
    return .30 * np.tanh(3.4 * s) * _env(n, secs * .7, .004) * np.minimum((n - np.arange(n)) / 400, 1)


def _bell(f):
    """Cowbell lead: two detuned pulse tones."""
    n = int(.3 * SR)
    t = np.arange(n) / SR
    s = sum(np.tanh(4 * np.sin(2 * np.pi * f * r * t)) for r in (1, 1.4983)) / 2
    return .42 * _hp(s, 60) * _env(n, .085)


def make(path, secs, quiet_end=4):
    """Writes [secs] of music to [path]: short build-up, drop, a break in the
    middle and a last hit on the first beat of the closing card."""
    rng = np.random.default_rng(7)
    beats = int(round(secs / BEAT))
    out = np.zeros((int((secs + 1.5) * SR), 2))

    def put(s, at, vol=1.0, pan=0.0):
        i = int(at * SR)
        s = s[:max(0, len(out) - i)]
        out[i:i + len(s), 0] += s * vol * min(1, 1 - pan)
        out[i:i + len(s), 1] += s * vol * min(1, 1 + pan)

    kick, clap, hat, open_hat = _kick(), _clap(rng), _hat(rng, .018), _hat(rng, .07)
    def hz(m): return 440 * 2 ** ((m - 69) / 12)
    roots = [29, 29, 32, 27]  # F F Ab Eb
    # 16 steps a bar: notes over F minor, None = rest.
    riff = [77, None, None, 77, None, None, 80, None, 77, None, 75, None, 72, None, 75, None]
    riff2 = [77, None, None, 77, None, None, 84, None, 82, None, 80, None, 77, None, 75, None]
    drop = 4
    last = beats - quiet_end
    mid = range(last // 2 // 4 * 4, last // 2 // 4 * 4 + 4)
    for b in range(beats):
        at, bar = b * BEAT, b // 4
        root = roots[bar % 4]
        for s in range(4):
            note = (riff2 if bar % 4 == 3 else riff)[b % 4 * 4 + s]
            if note and b < last:
                put(_bell(hz(note)), at + s * STEP, .55 if b < drop else .9, .25 if s % 2 else -.25)
        if b < drop:
            # Build-up: a clap roll that doubles each beat or so.
            hits = (1, 2, 4, 8)[b]
            for k in range(hits):
                put(clap, at + k * BEAT / hits, .25 + .12 * b)
            continue
        if b >= last:
            if b == last:
                put(kick, at, 1)
                put(_bass(hz(29), BEAT * 3.4, hz(24)), at)
                put(open_hat, at, 1.6)
                for m in (65, 72, 77, 80):
                    put(_bell(hz(m)), at, .8)
            continue
        if b not in mid:
            put(kick, at, .75)
            if b % 4 == 3:
                put(kick, at + 3 * STEP, .55)
            put(_bass(hz(root), BEAT * .95, hz(root + 12) if b % 8 == 7 else None), at + (0 if b % 2 == 0 else 2 * STEP), .85)
        if b % 2 == 1:
            put(clap, at, 1)
        for s in range(4):
            put(open_hat if s == 2 else hat, at + s * STEP, 1 if s % 2 == 0 else .6, .3)
        if b % 4 == 3:
            for k in range(6):
                put(hat, at + 2 * STEP + k * STEP / 3, .7, -.3)
    out = np.tanh(out * .9)
    out *= .89 / np.abs(out).max()
    with wave.open(path, 'wb') as f:
        f.setnchannels(2)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((out * 32767).astype('<i2').tobytes())
