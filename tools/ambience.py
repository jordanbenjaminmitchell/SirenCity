"""Rebuild the Moon and jungle ambience loops (needs NumPy). Run from the project root."""
import wave
import numpy as np

SR, SECS = 22050, 16
N = SR * SECS
t = np.arange(N) / SR


def noise(rng, lo, hi):
    """Band-limited noise built in the frequency domain, so the loop has no seam."""
    f = np.fft.rfftfreq(N, 1 / SR)
    spec = np.where((f > lo) & (f < hi), 1.0, 0.0) * np.exp(2j * np.pi * rng.random(f.size))
    x = np.fft.irfft(spec, N)
    return x / np.abs(x).max()


def slow(cycles, phase=0.0):
    return 0.5 + 0.5 * np.sin(2 * np.pi * cycles * t / SECS + phase)


def tone(hz):
    return np.sin(2 * np.pi * round(hz * SECS) / SECS * t)


def place(out, start, clip):
    idx = (int(start * SR) + np.arange(clip.size)) % N
    out[idx] += clip


def save(name, x, rms):
    x = x * rms / x.std()
    x = np.tanh(x * 1.4) / 1.4
    with wave.open(f"audio/ambience/{name}.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


rng = np.random.default_rng(42)

# Moon: a soft floating chord, a breath of air and far-away twinkles
moon = np.zeros(N)
for i, hz in enumerate([110, 164.8, 220, 277.2, 329.6]):
    moon += (tone(hz) + 0.5 * tone(hz * 1.003)) * slow(1 + i % 3, i * 1.3) * 0.30 / (1 + i * 0.35)
moon += noise(rng, 200, 900) * slow(1) * 0.22
for i in range(11):
    hz = rng.choice([880, 1108.7, 1318.5, 1760])
    d = np.arange(int(SR * 1.8)) / SR
    place(moon, i * SECS / 11 + rng.random() * 0.6, np.sin(2 * np.pi * hz * d) * np.exp(-d * 3.2) * np.minimum(1, d * 60) * 0.13)
save("moon_hum", moon, 0.05)

# Jungle: leaves, a stream, crickets and three kinds of bird
jungle = noise(rng, 300, 2400) * (0.25 + 0.2 * slow(2)) + noise(rng, 900, 5200) * 0.12
jungle += tone(4150) * (np.sin(2 * np.pi * 18 * t) > 0.2) * slow(4, 1.0) * 0.035
for i in range(13):
    kind = i % 3
    start = i * SECS / 13 + rng.random() * 0.5
    for k in range([3, 5, 2][kind]):
        d = np.arange(int(SR * [0.16, 0.07, 0.42][kind])) / SR
        u = d / d[-1]
        hz = [1700 + 900 * u, 3000 - 700 * u, 720 + 160 * np.sin(u * np.pi)][kind]
        chirp = np.sin(2 * np.pi * np.cumsum(hz) / SR) * np.sin(np.pi * u) ** 1.5
        place(jungle, start + k * [0.22, 0.10, 0.55][kind], chirp * [0.34, 0.24, 0.36][kind])
save("jungle", jungle, 0.05)
