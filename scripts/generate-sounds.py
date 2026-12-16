#!/usr/bin/env python3
"""
Synthesizes Overload's 10 original UI & workout sound effects using only the Python standard library.
Style: short, bright, glassy 'ting' pings (1.5-3 kHz fundamentals, slightly inharmonic bell/glass
overtones, near-instant attack, fast 150-580 ms exponential decay, and light airy shimmer tails).
Output: 22,050 Hz, 16-bit mono PCM WAV files under Apps/Shared/Resources/Sounds/.
"""

import math
import os
import struct
import wave

SAMPLE_RATE = 22050
NYQUIST_SAFE_HZ = SAMPLE_RATE * 0.43  # ~9,480 Hz to prevent overtone aliasing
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
    if t < 0.0:
        return 0.0
    if t < attack:
        return 0.5 * (1.0 - math.cos(math.pi * t / max(attack, 1e-6)))
    return math.exp(-(t - attack) / max(decay, 1e-6))


def glass_ting(
    t: float,
    freq: float,
    decay: float,
    attack: float = 0.0018,
    brightness: float = 1.0,
    shimmer: float = 0.0,
) -> float:
    """
    Pure-sine modal synthesis for a struck glass/bell 'ting' ping.
    Uses slightly inharmonic partials with faster decay on upper modes and zero square/saw waves.
    """
    if t < 0.0:
        return 0.0

    # (frequency_ratio, relative_amplitude, decay_multiplier)
    partials = (
        (1.000, 1.00, 1.00),
        (2.012, 0.34 * brightness, 0.58),
        (2.756, 0.20 * brightness, 0.42),
        (3.890, 0.10 * brightness, 0.28),
    )

    out = 0.0
    for ratio, amp, decay_mul in partials:
        f = freq * ratio
        if f >= NYQUIST_SAFE_HZ:
            continue
        # Gentle high-frequency rolloff near Nyquist for clean Watch speaker playback
        rolloff = 1.0 if f < 7200.0 else max(0.0, (NYQUIST_SAFE_HZ - f) / (NYQUIST_SAFE_HZ - 7200.0))
        out += amp * rolloff * math.sin(2.0 * math.pi * f * t) * env_ad(t, attack, decay * decay_mul)

    # Subtle transient tap at strike onset
    tap_f = min(freq * 1.5, 4200.0)
    out += 0.12 * brightness * math.sin(2.0 * math.pi * tap_f * t) * env_ad(t, 0.0008, 0.009)

    # Optional light airy shimmer tail (closely detuned high-partial pair for gentle beating)
    if shimmer > 0.0:
        shimmer_f = min(freq * 2.0, 5600.0)
        if shimmer_f < NYQUIST_SAFE_HZ:
            s_env = env_ad(t, 0.008, decay * 1.15)
            beat = 0.5 * (
                math.sin(2.0 * math.pi * (shimmer_f - 3.5) * t)
                + math.sin(2.0 * math.pi * (shimmer_f + 3.5) * t)
            )
            out += shimmer * beat * s_env

    return out


def write_wav(filename: str, samples: list[float], target_peak: float = 0.84) -> tuple[int, float, float]:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)

    # Smooth 3 ms edge fades for zero click/pop
    fade = min(int(0.003 * SAMPLE_RATE), max(1, len(samples) // 8))
    for i in range(fade):
        g = 0.5 * (1.0 - math.cos(math.pi * i / fade))
        samples[i] *= g
        samples[-(i + 1)] *= g

    peak = max((abs(s) for s in samples), default=1.0)
    scale = target_peak / max(peak, 1e-6)

    scaled: list[float] = []
    frames = bytearray()
    for s in samples:
        y = max(-1.0, min(1.0, soft_clip(s * scale)))
        scaled.append(y)
        frames += struct.pack("<h", int(y * 32767))

    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(frames))

    final_peak = max((abs(y) for y in scaled), default=0.0)
    rms = math.sqrt(sum(y * y for y in scaled) / max(1, len(scaled)))
    return os.path.getsize(path), final_peak, rms


def render(duration: float, fn) -> list[float]:
    n = int(SAMPLE_RATE * duration)
    return [fn(i / SAMPLE_RATE) for i in range(n)]


def synth_progress_tick() -> tuple[list[float], float]:
    # Tiniest soft ting (single light 2349 Hz glass tap)
    def sample(t: float) -> float:
        return glass_ting(t, freq=2349.32, decay=0.055, attack=0.0015, brightness=0.75)

    return render(0.17, sample), 0.62


def synth_window_open() -> tuple[list[float], float]:
    # Two-note rising ting-ting (A6 -> D7, crisp upward fourth)
    def sample(t: float) -> float:
        s1 = glass_ting(t, freq=1760.0, decay=0.085, attack=0.0015, brightness=0.95)
        s2 = glass_ting(t - 0.085, freq=2349.32, decay=0.115, attack=0.0015, brightness=1.05, shimmer=0.10)
        return 0.80 * s1 + 1.00 * s2

    return render(0.36, sample), 0.82


def synth_window_closing() -> tuple[list[float], float]:
    # Softer, lower double ping (G6 -> F6, gentle attentive reminder)
    def sample(t: float) -> float:
        s1 = glass_ting(t, freq=1567.98, decay=0.080, attack=0.0020, brightness=0.70)
        s2 = glass_ting(t - 0.105, freq=1396.91, decay=0.105, attack=0.0020, brightness=0.65)
        return 0.85 * s1 + 0.90 * s2

    return render(0.36, sample), 0.74


def synth_window_lock_in() -> tuple[list[float], float]:
    # Mid-session white-tick lock-in: bright layered ting strike with a glassy sparkle tail (C7 + E7 + G7)
    def sample(t: float) -> float:
        base = glass_ting(t, freq=2093.00, decay=0.125, attack=0.0012, brightness=1.05, shimmer=0.16)
        third = glass_ting(t - 0.022, freq=2637.02, decay=0.135, attack=0.0015, brightness=1.00, shimmer=0.18)
        sparkle = glass_ting(t - 0.048, freq=3135.96, decay=0.140, attack=0.0020, brightness=0.90, shimmer=0.22)
        return 0.85 * base + 0.75 * third + 0.60 * sparkle

    return render(0.44, sample), 0.86


def synth_session_complete() -> tuple[list[float], float]:
    # Session / 1/3 workout cycle complete: crisp rising 3-note glassy ting cadence (A6 -> D7 -> F#7)
    notes = (
        (0.000, 1760.00, 0.075, 0.78, 0.04),
        (0.062, 2349.32, 0.095, 0.90, 0.10),
        (0.128, 2959.96, 0.135, 1.00, 0.18),
    )

    def sample(t: float) -> float:
        out = 0.0
        for onset, freq, decay, amp, shimmer in notes:
            dt = t - onset
            if dt >= 0.0:
                out += amp * glass_ting(dt, freq=freq, decay=decay, attack=0.0014, brightness=1.02, shimmer=shimmer)
        return out

    return render(0.40, sample), 0.88


def synth_ring_closed() -> tuple[list[float], float]:
    # BIGGEST PAYOFF: 3rd cycle closes the full 360-degree ring.
    # Rich 4-note rising glassy ting chord (C7 -> E7 -> G7 -> C8) with airy harmonic shimmer tail.
    # Decays cleanly by ~0.56s so a sequenced level-up arpeggio lands without overlapping into mush.
    notes = (
        (0.000, 2093.00, 0.165, 0.92, 0.20),
        (0.045, 2637.02, 0.175, 0.88, 0.24),
        (0.092, 3135.96, 0.185, 0.86, 0.26),
        (0.145, 4186.01, 0.205, 0.78, 0.28),
    )

    def sample(t: float) -> float:
        out = 0.0
        for onset, freq, decay, amp, shimmer in notes:
            dt = t - onset
            if dt >= 0.0:
                out += amp * glass_ting(dt, freq=freq, decay=decay, attack=0.0012, brightness=1.10, shimmer=shimmer)
        # Subtle warm lower octave reinforcement (C6) at onset for physical fullness on Watch speaker
        out += 0.34 * glass_ting(t, freq=1046.50, decay=0.140, attack=0.0020, brightness=0.55)
        return out

    return render(0.58, sample), 0.92


def synth_level_up() -> tuple[list[float], float]:
    # Quick rising three-note ting arpeggio (A6 -> C#7 -> E7)
    notes = (
        (0.000, 1760.00, 0.075, 0.78, 0.00),
        (0.068, 2217.46, 0.085, 0.88, 0.06),
        (0.136, 2637.02, 0.135, 1.00, 0.18),
    )

    def sample(t: float) -> float:
        out = 0.0
        for onset, freq, decay, amp, shimmer in notes:
            dt = t - onset
            if dt >= 0.0:
                out += amp * glass_ting(dt, freq=freq, decay=decay, attack=0.0014, brightness=1.05, shimmer=shimmer)
        return out

    return render(0.44, sample), 0.86


def synth_level_lost() -> tuple[list[float], float]:
    # Falling, muted ping (F#6 -> D6 with damped overtones)
    def sample(t: float) -> float:
        s1 = glass_ting(t, freq=1479.98, decay=0.075, attack=0.0025, brightness=0.45)
        s2 = glass_ting(t - 0.095, freq=1174.66, decay=0.115, attack=0.0030, brightness=0.35)
        return 0.80 * s1 + 0.90 * s2

    return render(0.35, sample), 0.72


def synth_locked_or_resting() -> tuple[list[float], float]:
    # Dull, muted tap (short damped double-tap, low brightness, no shimmer)
    def sample(t: float) -> float:
        s1 = glass_ting(t, freq=1046.50, decay=0.028, attack=0.0020, brightness=0.20)
        s2 = glass_ting(t - 0.048, freq=880.00, decay=0.036, attack=0.0025, brightness=0.15)
        return 0.75 * s1 + 0.85 * s2

    return render(0.16, sample), 0.60


def synth_focus_gain() -> tuple[list[float], float]:
    # Soft, airy bell (G6 + D7 gentle harmonic shimmer)
    def sample(t: float) -> float:
        bell = glass_ting(t, freq=1567.98, decay=0.140, attack=0.0040, brightness=0.65, shimmer=0.20)
        overtone = glass_ting(t - 0.015, freq=2349.32, decay=0.125, attack=0.0050, brightness=0.55, shimmer=0.18)
        return 0.85 * bell + 0.55 * overtone

    return render(0.42, sample), 0.76


def main() -> None:
    generators = {
        "overload_window_open.wav": synth_window_open,
        "overload_window_closing.wav": synth_window_closing,
        "overload_progress_tick.wav": synth_progress_tick,
        "overload_window_lock_in.wav": synth_window_lock_in,
        "overload_session_complete.wav": synth_session_complete,
        "overload_ring_closed.wav": synth_ring_closed,
        "overload_level_up.wav": synth_level_up,
        "overload_level_lost.wav": synth_level_lost,
        "overload_locked_or_resting.wav": synth_locked_or_resting,
        "overload_focus_gain.wav": synth_focus_gain,
    }
    total_bytes = 0
    for filename, fn in generators.items():
        samples, target_peak = fn()
        size, peak, rms = write_wav(filename, samples, target_peak=target_peak)
        total_bytes += size
        print(f"Generated {filename:30s} ({size:6,d} bytes | peak={peak:.2f} | rms={rms:.3f})")
    print(f"Total: {total_bytes:,} bytes across {len(generators)} WAV files")


if __name__ == "__main__":
    main()
