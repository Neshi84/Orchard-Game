"""Bake Orchard's original Foley from seeded physical textures. No source samples."""

from array import array
from math import cos, exp, log10, pi, sin, sqrt, tau, tanh
from pathlib import Path
from random import Random
import sys
import wave

RATE = 24_000
OUT = Path(__file__).resolve().parents[1] / "assets/audio/workshop"
rng = Random(377)


def track(seconds):
    return [0.0] * round(seconds * RATE)


def layer(dst, start, samples):
    offset = round(start * RATE)
    for i, y in enumerate(samples, offset):
        if i >= len(dst):
            break
        dst[i] += y


def noise(size, low, high):
    """Two low passes with different time constants give a band of air or friction."""
    a, b = (1 - exp(-tau * f / RATE) for f in (low, high))
    bottom = top = 0.0
    gain = sqrt(RATE / (high - low))
    for _ in range(size):
        x = rng.uniform(-1, 1)
        top += b * (x - top)
        bottom += a * (top - bottom)
        yield (top - bottom) * gain


def brush(dst, start, duration, gain, low, high):
    n = round(duration * RATE)
    layer(dst, start, (gain * x * sin(pi * i / n) ** 2 for i, x in enumerate(noise(n, low, high))))


# Frequency, relative strength and decay time of each material's free modes.
WOOD = [(169, 1, .026), (287, .63, .021), (457, .48, .013), (918, .19, .01)]
BRASS = [(573, .65, .017), (1127, .49, .019), (1759, .43, .012), (2841, .22, .012)]
GLASS = [(1077, .74, .055), (1870, .59, .073), (2731, .44, .042), (4217, .14, .03)]


def tap(dst, start, modes, gain, pitch=1):
    for hz, weight, decay in modes:
        w = tau * hz * pitch * rng.uniform(.99, 1.01) / RATE
        d = -1 / (decay * RATE)
        layer(dst, start, (gain * weight * (1 - exp(-i / 17)) * sin(w * i) * exp(d * i)
                           for i in range(round(decay * RATE * 7))))
    brush(dst, start, .009, gain * .42, 340, 4200)
    brush(dst, start, .034, gain * .37, 100, 950)


def drive(dst, start, duration, speed, gain):
    """A loaded shaft, gear teeth, belt friction and slight eccentricity."""
    n = round(duration * RATE)
    phi = 0.0
    for i, grit in enumerate(noise(n, 200, 1270)):
        t = i / n
        load = sin(pi * t) ** .7
        phi += tau * speed / RATE * (.86 + .17 * load + .017 * sin(13 * t) + .03 * grit)
        teeth = sin(phi * 4 + .32 * sin(2 * phi)) + .26 * sin(7 * phi)
        motor = .48 * sin(phi) + .24 * sin(phi * 2) + .13 * teeth
        dst[round(start * RATE) + i] += gain * load * (motor + .41 * grit) * (.8 + .2 * cos(phi / 5))
    for k in range(round(duration * 37)):
        tap(dst, start + k / 37 + rng.uniform(0, .005), BRASS, gain * rng.uniform(.2, .68), .56)


def pluck():
    x = track(.4)
    # Spring jaws, breaking stem, then the sleeve sliding back.
    tap(x, 0, BRASS, .43, rng.uniform(.9, 1.12))
    tap(x, .018, WOOD, .7, rng.uniform(1.6, 2.1))
    for _ in range(26):
        brush(x, rng.uniform(0, .145), rng.uniform(.004, .036), rng.uniform(.04, .2), 1100, 4900)
    drive(x, .05, .24, rng.uniform(155, 195), .166)
    tap(x, .267, BRASS, .094, .87)
    return x


def drop():
    x = track(.36)
    p = rng.uniform(.91, 1.17)
    tap(x, 0, WOOD, .89, p)
    tap(x, rng.uniform(.072, .11), WOOD, .38, p * 1.23)
    tap(x, .164, WOOD, .18, 1.49)
    brush(x, .004, .076, .29, 120, 740)
    return x


def fill():
    # Rising cavity resonance, turbulent stream and many small entrained bubbles.
    x = track(.60)
    a = b = 0
    for i, water in enumerate(noise(len(x), 260, 3200)):
        t = i / len(x)
        w = tau * (305 + 180 * t ** 2) / RATE
        a, b = 1.94 * cos(w) * a - .97 ** 2 * b + .029 * water, a
        envelope = min(1, t * 16, (1 - t) * 9)
        x[i] = envelope * (.21 * water + .14 * a)
    for _ in range(630):
        start = rng.uniform(.006, .537)
        hz = rng.uniform(320, 2010) * (1 + .34 * start) * rng.choice([1, 1, 1.8])
        duration = rng.uniform(.008, .042)
        strength = rng.uniform(.18, .74) * (740 / hz) ** .88
        w = tau * hz / RATE
        n = round(duration * RATE)
        layer(x, start, (strength * sin(w * i * (1 + .17 * i / n)) * exp(-4 * i / n)
                         for i in range(n)))
    for start in [.014, .079, .158, .286, .371, .515]:
        hz = rng.uniform(280, 520) + 160 * start
        layer(x, start, (2.1 * min(i / 36, 1) * sin(tau * hz * i / RATE * (1 + .00058 * i))
                         * exp(-i / 310) for i in range(1900)))
    tap(x, .55, BRASS, .18, .7)
    return x


def grip():
    x = track(.85)
    tap(x, 0, BRASS, .46)
    tap(x, .023, GLASS, .12, 1.1)
    drive(x, .014, .75, 156, .109)
    brush(x, .1, .58, .035, 400, 1700)
    return x


def seat(full):
    x = track(.68)
    # The fingers part, then the bottle settles behind the board.
    tap(x, 0, BRASS, .14, .79)
    tap(x, .085, WOOD, .78, .97)
    tap(x, .091, GLASS, .36, rng.uniform(.91, 1.04))
    tap(x, .144, GLASS, .15, 1.16)
    if full:
        tap(x, .262, WOOD, .63, 1.45)
        tap(x, .291, BRASS, .46, 1.25)
        tap(x, .328, GLASS, .18, 1.41)
    return x


def approach():
    x = track(3.07)
    drive(x, .18, 2.83, 104, .28)
    brush(x, .12, 2.84, .16, 70, 430)
    for i in range(13):
        tap(x, .29 + .18 * i, WOOD, .133, .75)
    brush(x, 2.47, .51, .109, 240, 1500)
    tap(x, 2.92, BRASS, .24, .61)
    return x


def forklift():
    # Tines engage. The carriage waits .12 s, rises for .56 s and holds for .16 s.
    x = track(2.56)
    tap(x, 0, WOOD, .85, .71)
    tap(x, .026, BRASS, .42, .59)
    drive(x, .12, .56, 169, .36)
    for i in range(9):
        tap(x, .148 + i * .055, BRASS, rng.uniform(.06, .15), .76)
    tap(x, .68, WOOD, .61, .82)
    tap(x, .694, GLASS, .17, .91)
    drive(x, .84, 1.69, 106, .22)
    brush(x, .89, 1.61, .10, 80, 590)
    for i in range(13):
        tap(x, .91 + .18 * i ** .77, WOOD, .135, .96)
    return x


def bird():
    x = track(1.46)
    for start, dur, f0, slope, arc in [(.01, .092, 2180, 810, 525), (.18, .15, 2520, -360, 725),
                                        (.68, .056, 2590, 670, 290), (.78, .145, 3000, -1140, 305),
                                        (.965, .072, 2000, 750, 360)]:
        phase = 0
        n = round(dur * RATE)
        for i, air in enumerate(noise(n, 1450, 5300)):
            t = i / n
            phase += tau / RATE * (f0 + slope * t + arc * sin(pi * t) + 55 * sin(27 * t))
            x[round(start * RATE) + i] = (sin(phase) + .18 * sin(2 * phase) + .16 * air) * sin(pi * t) ** 2
    layer(x, .086, [v * .17 for v in x])
    return x


def grove():
    """Wide leaves over a common low breeze. Overlap the ends at equal power."""
    n, overlap = 16 * RATE, 2 * RATE
    wind = list(noise(n + overlap, 75, 370))
    for i in range(len(wind)):
        wind[i] *= .43 + .17 * sin(i * .76 / RATE) + .08 * cos(i * 2.4 / RATE)
    channels = []
    for _ in range(2):
        x = wind.copy()
        for i, air in enumerate(noise(len(x), 490, 2600)):
            x[i] += air * (.064 + .034 * sin(i * 1.8 / RATE))
        for _ in range(32):
            start = rng.uniform(-.55, 17.9)
            brush(x, max(0, start), rng.uniform(.3, 1.7), rng.uniform(.04, .18), 500, 2600)
            for _ in range(rng.randrange(7, 32)):
                brush(x, max(0, start + rng.random()), rng.uniform(.01, .12), rng.uniform(.015, .21), 1600, 5900)
        for i in range(overlap):
            theta = pi * .5 * i / overlap
            x[i] = x[i] * sin(theta) + x[n + i] * cos(theta)
        channels.append(x[:n])
    return channels


def mechanism(duration, impacts, motor=None, air=None):
    x = track(duration)
    for start, material, gain, pitch in impacts:
        tap(x, start, material, gain, pitch)
    if motor:
        drive(x, *motor)
    if air:
        brush(x, *air)
    return x


def flutter(length, frequency, beat):
    x = track(length)
    phase = 0
    for i, air in enumerate(noise(len(x), 800, 2800)):
        t = i / RATE
        phase += tau * frequency * (1 + .032 * sin(t * 29) + air * .012) / RATE
        wing = sin(phase) + .36 * sin(2.03 * phase) + .19 * sin(3 * phase + sin(phase))
        x[i] = sin(pi * t / length) ** 1.6 * (.62 + .28 * sin(tau * t * beat)) * (wing + .32 * air)
    return x


def hardware():
    write("reach", mechanism(.51, [(.02, BRASS, .28, .68), (.18, WOOD, .18, 1.9),
                                   (.34, BRASS, .16, .78)], (.01, .45, 182, .18)))
    write("gate", mechanism(.24, [(0, BRASS, .55, .89), (.089, WOOD, .39, 1.64)]))
    write("lid", mechanism(.42, [(0, WOOD, .75, .79), (.057, BRASS, .18, .61)],
                           air=(0, .32, .19, 140, 810)))
    write("belt", mechanism(.66, [(i * .073, WOOD, .097, 1.3) for i in range(8)],
                            (.005, .59, 111, .13), (.02, .6, .085, 120, 670)))
    write("start", mechanism(.64, [(0, BRASS, .6, .73), (.37, WOOD, .4, 1.37)],
                             (.02, .52, 132, .24), (.16, .38, .094, 450, 2100)))
    write("rest", mechanism(.65, [(.38, BRASS, .25, .72), (.41, WOOD, .29, 1.22)],
                            air=(0, .53, .135, 310, 1570)))
    write("shake", mechanism(.71, [(i * .14, WOOD, .26, .84) for i in range(4)],
                             air=(0, .65, .18, 570, 4100)))
    write("sweep", mechanism(.48, [(.31, WOOD, .19, 1.37)], (.005, .34, 190, .08),
                             (.01, .37, .21, 190, 1850)))
    write("roll", mechanism(.52, [], (.01, .49, 108, .24), (0, .5, .22, 90, 590)))
    write("tracks", mechanism(.56, [(i * .077, BRASS, .28, .52) for i in range(6)],
                              (.0, .49, 87, .16)))
    write("step", mechanism(.17, [(0, WOOD, .49, 1.13), (.021, BRASS, .17, .7)],
                            air=(0, .082, .18, 130, 750)))
    creak = mechanism(.37, [(0, WOOD, .44, .81)], air=(0, .32, .13, 180, 850))
    for i in range(14):
        tap(creak, .02 + .012 * i ** 1.22, WOOD, .13, 2.2 - .047 * i)
    write("creak", creak)
    write("bee", flutter(.84, 187, 8))
    write("cicada", flutter(1.77, 2930, 29))
    write("hello", mechanism(.44, [(0, BRASS, .3, .94), (.15, BRASS, .22, 1.27)],
                             (.01, .26, 241, .064)))


def interface():
    write("press", mechanism(.14, [(0, WOOD, .63, 2.1), (.013, BRASS, .23, 1.2)]))
    write("page", mechanism(.31, [(.064, WOOD, .26, 1.1)], air=(0, .26, .23, 680, 3500)))
    write("blocked", mechanism(.26, [(0, WOOD, .68, .81), (.071, WOOD, .55, .65)]))
    write("coin", mechanism(.43, [(0, BRASS, .55, 1.47), (.066, GLASS, .21, 1.29),
                                  (.132, WOOD, .47, 1.18)]))
    write("fit", mechanism(.39, [(.068, BRASS, .4, .97), (.129, WOOD, .75, 1.3),
                                 (.147, BRASS, .37, 1.44)], air=(0, .12, .19, 330, 1850)))
    write("stamp", mechanism(.54, [(.084, WOOD, .8, .97), (.119, BRASS, .31, .84),
                                   (.194, GLASS, .17, 1.14)], air=(0, .18, .22, 690, 2600)))
    write("reward", mechanism(.87, [(.012, WOOD, .8, 1.15), (.158, WOOD, .63, 1.6),
                                    (.193, BRASS, .41, .86), (.261, GLASS, .36, 1.5),
                                    (.317, GLASS, .15, 1.78)], air=(.17, .45, .083, 740, 2850)))
    write("save", mechanism(.29, [(0, WOOD, .41, 1.15), (.08, BRASS, .26, .92)],
                            air=(0, .15, .13, 580, 2500)))


def write(name, *channels):
    # Tame impulse peaks before scaling. Leave final loudness and variation to the mixer.
    samples = [v for frame in zip(*channels, strict=True) for v in frame]
    if len(channels) == 1:
        # Tiny, diffuse early reflections from the bench, crate or nearby ground.
        dry = samples.copy()
        for _ in range(16):
            delay = rng.uniform(.007, .075)
            layer(samples, delay, (x * .081 * exp(-24 * delay) for x in dry))
        scale = 1.6 / max(map(abs, samples))
        samples = [tanh(v * scale) * min(1, i / 12, (len(samples) - 1 - i) / 240)
                   for i, v in enumerate(samples)]
    scale = .55 / max(map(abs, samples))
    pcm = array("h", (round(v * scale * 32767) for v in samples))
    power = sum(v * v for v in pcm) / len(pcm)
    print(f"{name:12} {len(channels[0])/RATE:5.2f}s {20 * log10(sqrt(power) / 32768):5.1f} dBFS RMS")
    if sys.byteorder != "little":
        pcm.byteswap()
    with wave.open(str(OUT / (name + ".wav")), "wb") as output:
        output.setparams((len(channels), 2, RATE, 0, "NONE", ""))
        output.writeframes(pcm.tobytes())


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for take in range(1, 3):
        write(f"pluck{take}", pluck())
        write(f"drop{take}", drop())
        write(f"fill{take}", fill())
        write(f"seat{take}", seat(False))
    write("grip", grip())
    write("full", seat(True))
    write("lift", forklift())
    write("bird", bird())
    write("grove", *grove())
    write("approach", approach())
    hardware()
    interface()
