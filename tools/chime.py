"""Render the Yandaxi public build's original three-note notification."""
import math
import struct
import wave
from pathlib import Path

root = Path(__file__).resolve().parents[1]
rate = 44100
notes = [(0.00, 587.33), (0.13, 880.00), (0.31, 1108.73)]

def note(t, freq):
    if t < 0:
        return 0
    phase = math.tau * freq * t
    envelope = min(t / 0.006, 1) * math.exp(-6 * t)
    return envelope * (math.sin(phase) + 0.16 * math.sin(phase * 2.003))

data = bytearray()
for i in range(int(rate * 1.25)):
    now = i / rate
    sample = sum(note(now - start, f) for start, f in notes)
    data.extend(struct.pack("<h", round(14200 * sample * min(1, (1.25 - now) * 40))))

for dest in ["scripts/media/yandaxi/order.wav", "docs/order.wav"]:
    with wave.open(str(root / dest), "wb") as stream:
        stream.setparams((1, 2, rate, 0, "NONE", "not compressed"))
        stream.writeframes(data)
