"""Verify bundled audio assets without an audio device."""
import struct
import unittest
import wave
from pathlib import Path


class TestSound(unittest.TestCase):
    def test_pcm(self):
        assets = Path(__file__).resolve().parents[1] / "kde/contents/ui/sounds"
        tones = []
        for name in ["alert.wav", "power.wav"]:
            with wave.open(str(assets / name), "rb") as f:
                self.assertEqual((f.getnchannels(), f.getsampwidth(), f.getframerate()), (1, 2, 44100))
                self.assertTrue(0.5 < f.getnframes() / f.getframerate() < 2)
                tone = f.readframes(f.getnframes())
                peak = max(abs(n[0]) for n in struct.iter_unpack("<h", tone))
                self.assertTrue(10000 < peak < 30000)
                tones.append(tone)
        self.assertNotEqual(*tones)


if __name__ == "__main__":
    unittest.main()
