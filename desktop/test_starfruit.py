import os
import sys
import unittest
from types import SimpleNamespace
from unittest.mock import patch

import numpy as np

from audio import BANDS, FRAME, edge_levels, loopback, spectrum


class AudioTests(unittest.TestCase):
    def test_silence(self):
        np.testing.assert_array_equal(spectrum(np.zeros(FRAME)), np.zeros(BANDS))

    def test_tone(self):
        levels = spectrum(0.5 * np.sin(2 * np.pi * 32 * np.arange(FRAME) / FRAME))
        self.assertEqual(levels[22], 1)
        self.assertEqual(levels[5], 0)
        self.assertTrue(np.all((0 <= levels) & (levels <= 1)))

    def test_full_spectrum(self):
        for count in (2, 33, 40, 81, 120):
            for signal in np.eye(BANDS):
                output = edge_levels(signal, count)
                self.assertEqual(output, output[::-1])
                self.assertEqual(len(output), count)
                self.assertEqual(max(output), 1)

    def test_never_fall_back_to_microphone(self):
        for platform, name in (("win32", "speakers"), ("linux", "speakers.monitor")):
            devices = [SimpleNamespace(id=name, isloopback=False),
                       SimpleNamespace(id="other", isloopback=True)]
            card = SimpleNamespace(default_speaker=lambda: SimpleNamespace(id="speakers"),
                                   all_microphones=lambda include_loopback: devices)
            with patch.object(sys, "platform", platform):
                with self.assertRaises(RuntimeError):
                    loopback(card)
                devices.append(SimpleNamespace(id=name, isloopback=True))
                self.assertIs(loopback(card), devices[-1])

    @unittest.skipUnless(os.getenv("STARFRUIT_TEST_SINK") == "1", "needs virtual sink")
    def test_virtual_playback(self):
        import soundcard
        speaker = soundcard.default_speaker()
        self.assertEqual(speaker.id, "starfruit_test")
        tone = 0.2 * np.sin(2 * np.pi * 32 * np.arange(48000) / FRAME)
        with loopback(soundcard).recorder(samplerate=48000, blocksize=1024) as recorder:
            with speaker.player(samplerate=48000, blocksize=1024) as player:
                player.play(np.column_stack((tone, tone)))
                for _ in range(100):
                    levels = spectrum(recorder.record(numframes=FRAME).mean(axis=1))
                    if levels[22] > 0.8 and levels[5] < 0.1:
                        return
        self.fail("Output tone never reached the monitor")
