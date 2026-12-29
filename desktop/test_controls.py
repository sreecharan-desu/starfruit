import os
import time
import unittest
from unittest.mock import patch

from PySide6.QtCore import QProcess, Qt
from PySide6.QtWidgets import QApplication

from starfruit import Controls, Overlay


class ControlsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication([])

    def test_soft_peaks_and_transparent_center(self):
        overlay = Overlay()
        overlay.resize(800, 600)
        overlay.feed([0.0] * 20 + [1.0] + [0.0] * 19)
        overlay.advance()
        self.assertAlmostEqual(overlay.levels[20], 0.09)
        self.assertAlmostEqual(overlay.levels[19], 0.045)
        overlay.feed([1.0] * 40)
        for _ in range(30):
            overlay.advance()
        image = overlay.grab().toImage().scaled(800, 600)
        edge = image.pixelColor(200, 1)
        self.assertGreater(edge.green(), edge.red())
        self.assertLessEqual(edge.alpha(), 100)
        self.assertGreater(edge.alpha(), image.pixelColor(200, 20).alpha())
        self.assertEqual(image.pixelColor(200, 40).alpha(), 0)
        self.assertEqual(image.pixelColor(400, 300).alpha(), 0)

    def test_idle_decay_and_click_through(self):
        overlay = Overlay()
        self.assertTrue(overlay.windowFlags() & Qt.WindowTransparentForInput)
        self.assertTrue(overlay.windowFlags() & Qt.WindowDoesNotAcceptFocus)
        overlay.feed([1.0] * 40)
        overlay.advance()
        self.assertGreater(overlay.levels.min(), 0)
        overlay.last -= 1
        for _ in range(60):
            overlay.advance()
        self.assertFalse(overlay.levels.any())

    def test_retry_cancelled_when_paused(self):
        with patch("starfruit.start_worker"):
            controls = Controls()
            controls.failed()
            self.assertTrue(controls.retry.isActive())
            controls.pause_resume()
            self.assertFalse(controls.retry.isActive())
            self.assertFalse(controls.overlay.isVisible())
            controls.close()

    @unittest.skipUnless(os.getenv("STARFRUIT_TEST_SINK") == "1", "needs virtual sink")
    def test_capture_restart(self):
        controls = Controls()
        try:
            for _ in range(2):
                deadline = time.monotonic() + 10
                while controls.status.text() != "Listening" and time.monotonic() < deadline:
                    self.app.processEvents()
                    time.sleep(0.02)
                self.assertEqual(controls.status.text(), "Listening")
                controls.pause_resume()
                self.assertEqual(controls.worker.state(), QProcess.NotRunning)
                self.assertEqual(controls.status.text(), "Paused")
                controls.pause_resume()
        finally:
            controls.stop()
            controls.close()
