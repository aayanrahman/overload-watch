#!/usr/bin/env python3
"""
Synthesizes Overload's 8 original UI & workout sound effects using only the Python standard library.
Output: 22,050 Hz, 16-bit mono PCM WAV files under Apps/Shared/Resources/Sounds/.
Total footprint is ~175 KB across all 8 files.
"""

import math
import os
import struct
import wave

SAMPLE_RATE = 22050
OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "Apps",
    "Shared",
    "Resources",
    "Sounds",
)


def soft_clip(x: float) -> float:
    return math.tanh(x)


def env_ad(t: float, attack: float, decay: float) -> float:
    if t < 0:
        return 0.0
    if t < attack:
        return 0.5 * (1.0 - math.cos(math.pi * t / max(attack, 1e-6)))
    return math.exp(-(t - attack) / max(decay, 1e-6))


def sine_harmonic(t: float, freq: float, h2: float = 0.18, h3: float = 0.06) -> float:
    w = 2.0 * math.pi * freq * t
    return math.sin(w) + h2 * math.sin(2.0 * w) + h3 * math.sin(3.0 * w)


def write_wav(filename: str, samples: list[float]) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)

    # Smooth 4ms edge fades to guarantee zero click/pop
    fade = min(int(0.004 * SAMPLE_RATE), len(samples) // 4)
    for i in range(fade):
        g = 0.5 * (1.0 - math.cos(math.pi * i / fade))
        samples[i] *= g
        samples[-(i + 1)] *= g

    peak = max((abs(s) for s in samples), default=1.0)
    scale = 0.88 / max(peak, 1e-6)

    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            val = int(max(-1.0, min(1.0, soft_clip(s * scale))) * 32767)
            frames += struct.pack("<h", val)
        wf.writeframes(bytes(frames))


def render(duration: float, fn) -> list[float]:
    n = int(SAMPLE_RATE * duration)
    return [fn(i / SAMPLE_RATE) for i in range(n)]


def synth_window_open() -> list[float]:
    # Clean ascending fifth chime (C5 -> G5)
    def sample(t: float) -> float:
        s1 = sine_harmonic(t, 523.25, 0.15, 0.04) * env_ad(t, 0.008, 0.14)
        s2 = sine_harmonic(t - 0.11, 783.99, 0.20, 0.05) * env_ad(t - 0.11, 0.008, 0.20)
        return 0.7 * s1 + 0.9 * s2

    return render(0.42, sample)


def synth_window_closing() -> list[float]:
    # Attentive double-pulse warning (E5 -> C5)
    def sample(t: float) -> float:
        s1 = sine_harmonic(t, 659.25, 0.25, 0.10) * env_ad(t, 0.006, 0.11)
        s2 = sine_harmonic(t - 0.17, 523.25, 0.22, 0.08) * env_ad(t - 0.17, 0.006, 0.16)
        return 0.8 * s1 + 0.85 * s2

    return render(0.44, sample)


def synth_progress_tick() -> list[float]:
    # Crisp glass-mechanical progress tick
    def sample(t: float) -> float:
        freq = 920.0 + 320.0 * math.exp(-t / 0.015)
        body = math.sin(2.0 * math.pi * freq * t) * env_ad(t, 0.002, 0.032)
        ping = math.sin(2.0 * math.pi * 1760.0 * t) * env_ad(t, 0.002, 0.020)
        return body + 0.35 * ping

    return render(0.11, sample)


def synth_window_lock_in() -> list[float]:
    # HERO SOUND: crisp tick transient + warm sub punch + ascending Cmaj9 neon shimmer
    notes = [
        (0.00, 523.25, 0.28, 0.55),  # C5
        (0.05, 659.25, 0.30, 0.60),  # E5
        (0.10, 783.99, 0.34, 0.70),  # G5
        (0.16, 1174.66, 0.38, 0.85), # D6 shimmer
    ]

    def sample(t: float) -> float:
        click = math.sin(2.0 * math.pi * 2200.0 * t) * env_ad(t, 0.001, 0.014) * 0.45
        sub = math.sin(2.0 * math.pi * 130.81 * t) * env_ad(t, 0.010, 0.22) * 0.55
        chord = 0.0
        for onset, freq, decay, amp in notes:
            dt = t - onset
            if dt >= 0:
                chord += sine_harmonic(dt, freq, 0.20, 0.08) * env_ad(dt, 0.008, decay) * amp
        return click + sub + 0.55 * chord

    return render(0.72, sample)


def synth_level_up() -> list[float]:
    # Triumphant 4-note ascending fanfare (C5 -> E5 -> G5 -> C6)
    notes = [
        (0.00, 523.25, 0.16, 0.65),
        (0.09, 659.25, 0.18, 0.72),
        (0.18, 783.99, 0.22, 0.82),
        (0.28, 1046.50, 0.42, 1.00),
    ]

    def sample(t: float) -> float:
        out = 0.0
        for onset, freq, decay, amp in notes:
            dt = t - onset
            if dt >= 0:
                out += sine_harmonic(dt, freq, 0.24, 0.10) * env_ad(dt, 0.007, decay) * amp
        # Warm octave foundation on final hit
        dt_final = t - 0.28
        if dt_final >= 0:
            out += math.sin(2.0 * math.pi * 261.63 * dt_final) * env_ad(dt_final, 0.012, 0.36) * 0.55
        return out * 0.65

    return render(0.86, sample)


def synth_level_lost() -> list[float]:
    # Somber descending decay cue (F4 -> D4 -> B3)
    notes = [
        (0.00, 349.23, 0.15, 0.75),
        (0.14, 293.66, 0.17, 0.75),
        (0.28, 246.94, 0.24, 0.85),
    ]

    def sample(t: float) -> float:
        out = 0.0
        for onset, freq, decay, amp in notes:
            dt = t - onset
            if dt >= 0:
                out += sine_harmonic(dt, freq, 0.12, 0.03) * env_ad(dt, 0.010, decay) * amp
        return out * 0.75

    return render(0.58, sample)


def synth_locked_or_resting() -> list[float]:
    # Soft damped padlock double-thud (220 Hz -> 165 Hz)
    def sample(t: float) -> float:
        t1 = math.sin(2.0 * math.pi * 220.0 * t) * env_ad(t, 0.003, 0.032)
        t2 = math.sin(2.0 * math.pi * 165.0 * (t - 0.07)) * env_ad(t - 0.07, 0.003, 0.045)
        return 0.75 * t1 + 0.9 * t2

    return render(0.18, sample)


def synth_focus_gain() -> list[float]:
    # Calm singing-bowl / glass harmonic chord (A4 + E5 + B5)
    def sample(t: float) -> float:
        vib = 1.0 + 0.003 * math.sin(2.0 * math.pi * 4.5 * t)
        a4 = math.sin(2.0 * math.pi * 440.0 * vib * t) * env_ad(t, 0.04, 0.34)
        e5 = math.sin(2.0 * math.pi * 659.25 * vib * t) * env_ad(t, 0.05, 0.30) * 0.65
        b5 = math.sin(2.0 * math.pi * 987.77 * t) * env_ad(t, 0.06, 0.24) * 0.35
        return 0.65 * (a4 + e5 + b5)

    return render(0.60, sample)


def main() -> None:
    generators = {
        "overload_window_open.wav": synth_window_open,
        "overload_window_closing.wav": synth_window_closing,
        "overload_progress_tick.wav": synth_progress_tick,
        "overload_window_lock_in.wav": synth_window_lock_in,
        "overload_level_up.wav": synth_level_up,
        "overload_level_lost.wav": synth_level_lost,
        "overload_locked_or_resting.wav": synth_locked_or_resting,
        "overload_focus_gain.wav": synth_focus_gain,
    }
    for filename, fn in generators.items():
        write_wav(filename, fn())
        size = os.path.getsize(os.path.join(OUT_DIR, filename))
        print(f"Generated {filename} ({size:,} bytes)")


if __name__ == "__main__":
    main()
