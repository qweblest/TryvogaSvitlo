"""Recreate the two short, original notification sounds. Standard PCM WAV."""
import math
import struct
import wave
from pathlib import Path

RATE = 44100
NOTES = {
    "alert": [(0, 740, .22), (.21, 988, .27), (.55, 740, .21), (.76, 988, .50)],
    "power": [(0, 784, .40), (.19, 659, .41), (.37, 523, .58)]
}


def compose(folder):
    folder.mkdir(parents=True, exist_ok=True)
    for name, notes in NOTES.items():
        samples = [0.0] * int(RATE * (max(t + d for t, _, d in notes) + .03))
        for start, freq, duration in notes:
            for i in range(int(RATE * duration)):
                t = i / RATE
                envelope = min(1, t / .012, (duration - t) / .075) * math.exp(-3 * t)
                angle = math.tau * freq * t
                samples[int(start * RATE) + i] += envelope * (math.sin(angle) + .15 * math.sin(2 * angle))
        scale = 23500 / max(map(abs, samples))
        with wave.open(str(folder / (name + ".wav")), "wb") as f:
            f.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            f.writeframes(struct.pack("<%dh" % len(samples), *(round(s * scale) for s in samples)))


if __name__ == "__main__":
    compose(Path(__file__).resolve().parents[1] / "kde/contents/ui/sounds")
