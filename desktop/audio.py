"""System playback only. Run in a separate process to isolate native audio drivers."""
import json
import sys

import numpy as np


BANDS = 40
FRAME = 1024
WINDOW = np.hanning(FRAME)
EDGES = np.geomspace(1, FRAME // 2, BANDS + 1).astype(int)
TILT = 1 + 0.9 * np.arange(BANDS) / BANDS


def spectrum(frame):
    power = np.abs(np.fft.rfft(frame * WINDOW)) * (2 / FRAME)
    peaks = np.array([power[a:max(a + 1, b)].max()
                      for a, b in zip(EDGES, EDGES[1:])])
    db = 20 * np.log10(peaks + 1e-9)
    return np.clip((db + 65) / 45 * TILT, 0, 1)


def loopback(card):
    output = card.default_speaker().id
    expected = output if sys.platform == "win32" else output + ".monitor"
    for source in card.all_microphones(include_loopback=True):
        if source.id == expected and source.isloopback:
            return source
    raise RuntimeError("Default output has no loopback monitor")


def capture():
    import soundcard as card

    source = loopback(card)
    with source.recorder(samplerate=48000, blocksize=1024) as recorder:
        while True:
            samples = recorder.record(numframes=FRAME)
            mono = np.nan_to_num(samples.mean(axis=1), posinf=0, neginf=0)
            send(spectrum(mono))


def edge_levels(bands, count):
    half = (count + 1) // 2
    side = []
    for i in range(half):
        start = i * len(bands) // half
        end = max(start + 1, (i + 1) * len(bands) // half)
        side.append(max(bands[start:end]))
    return side[::-1] + side[count % 2:]


def send(values):
    payload = (json.dumps(values.tolist(), allow_nan=False) + "\n").encode()
    if sys.stdout is not None:
        sys.stdout.buffer.write(payload)
        sys.stdout.buffer.flush()
    else:
        # Windowed Windows builds can have a redirected native pipe but no
        # Python stdout object. Write only to the inherited QProcess handle.
        import ctypes
        from ctypes import wintypes
        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        kernel.GetStdHandle.restype = wintypes.HANDLE
        written = wintypes.DWORD()
        handle = wintypes.HANDLE(kernel.GetStdHandle(-11))
        if not kernel.WriteFile(handle, payload, len(payload), ctypes.byref(written), None):
            raise ctypes.WinError(ctypes.get_last_error())
