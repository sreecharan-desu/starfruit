import json
import os
from pathlib import Path
import sys
import time

import numpy as np

from audio import BANDS, capture, spectrum, edge_levels, send

if __name__ == "__main__" and "--capture" in sys.argv:
    if "--tone" in sys.argv:
        send(spectrum(np.sin(np.arange(1024) * np.pi / 16)))
    else:
        capture()
    sys.exit(0)

from PySide6.QtCore import QProcess, QRectF, Qt, QTimer
from PySide6.QtGui import QColor, QIcon, QLinearGradient, QPainter, QPixmap
from PySide6.QtWidgets import (QApplication, QLabel, QMenu, QPushButton,
                               QSystemTrayIcon, QVBoxLayout, QWidget)


def start_worker(worker, *extra):
    args = [] if getattr(sys, "frozen", False) else [str(Path(__file__).resolve())]
    worker.start(sys.executable, args + ["--capture", *extra])


class Overlay(QWidget):
    def __init__(self):
        flags = Qt.WindowType
        super().__init__(None, flags.Tool | flags.FramelessWindowHint |
                         flags.WindowStaysOnTopHint | flags.WindowTransparentForInput |
                         flags.WindowDoesNotAcceptFocus)
        self.setAttribute(Qt.WA_TranslucentBackground)
        self.setAttribute(Qt.WA_ShowWithoutActivating)
        self.levels = np.zeros(BANDS)
        self.target = np.zeros(BANDS)
        self.last = 0
        self.screen_changed(QApplication.primaryScreen())
        QApplication.instance().primaryScreenChanged.connect(self.screen_changed)
        self.timer = QTimer(self)
        self.timer.timeout.connect(self.advance)
        self.timer.start(33)

    def screen_changed(self, screen):
        if screen:
            self.setGeometry(screen.geometry())
            screen.geometryChanged.connect(self.resize_overlay, Qt.UniqueConnection)

    def resize_overlay(self, _):
        self.setGeometry(QApplication.primaryScreen().geometry())

    def feed(self, values):
        self.target = np.convolve(np.pad(values, 1, mode="edge"), [0.25, 0.5, 0.25], "valid")
        self.last = time.monotonic()

    def advance(self):
        if time.monotonic() - self.last > 0.35:
            self.target.fill(0)
        if not self.levels.any() and not self.target.any():
            return
        self.levels += (self.target - self.levels) * np.where(
            self.target > self.levels, 0.18, 0.088)
        self.levels[self.levels < 0.005] = 0
        self.update()

    def paintEvent(self, event):
        painter = QPainter(self)
        w, h = self.width(), self.height()
        depth = min(72, min(w, h) * 0.065)
        gradient = QLinearGradient(0, 0, 0, depth)
        gradient.setColorAt(0, QColor(163, 227, 219, 97))
        gradient.setColorAt(0.48, QColor(173, 199, 242, 43))
        gradient.setColorAt(1, QColor(201, 186, 250, 0))
        painter.setPen(Qt.NoPen)
        painter.setRenderHint(QPainter.Antialiasing)
        for length in (w, h, w, h):
            count = max(2, length // 16)
            for i, level in enumerate(edge_levels(self.levels, count)):
                size = level * depth
                if size > 0.5:
                    x = (i + 0.5) * length / count
                    gradient.setFinalStop(0, size)
                    painter.setBrush(gradient)
                    painter.setOpacity(min(1, 2 * level))
                    painter.drawRoundedRect(QRectF(x - 2.5, -2.5, 5, size + 2.5), 2.5, 2.5)
            painter.translate(length, 0)
            painter.rotate(90)
        painter.end()


def icon():
    image = QPixmap(32, 32)
    image.fill(QColor("#192337"))
    painter = QPainter(image)
    for i, height in enumerate((8, 16, 24, 12, 6)):
        painter.fillRect(5 + i * 5, 16 - height // 2, 3, height, QColor("#92ffce"))
    painter.end()
    return QIcon(image)


class Controls(QWidget):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("Starfruit")
        self.overlay = Overlay()
        self.tray = QSystemTrayIcon(icon(), self)
        self.menu = QMenu(self)
        self.tray.setContextMenu(self.menu)
        layout = QVBoxLayout(self)
        self.label = QLabel()
        layout.addWidget(self.label)
        self.status = self.menu.addAction("Starting")
        self.status.setEnabled(False)
        self.button = QPushButton()
        self.toggle = self.menu.addAction("Pause", self.pause_resume)
        self.button.clicked.connect(self.pause_resume)
        layout.addWidget(self.button)
        self.menu.addAction("Reconnect audio", self.start)
        reconnect = QPushButton("Reconnect audio")
        reconnect.clicked.connect(self.start)
        layout.addWidget(reconnect)
        self.menu.addAction("Quit", QApplication.quit)
        quit_button = QPushButton("Quit")
        quit_button.clicked.connect(QApplication.quit)
        layout.addWidget(quit_button)
        self.worker = QProcess(self)
        self.worker.readyReadStandardOutput.connect(self.receive)
        self.worker.readyReadStandardError.connect(self.worker.readAllStandardError)
        self.worker.finished.connect(self.failed)
        self.worker.errorOccurred.connect(self.failed)
        self.retry = QTimer(self)
        self.retry.setSingleShot(True)
        self.retry.timeout.connect(self.start)
        QApplication.instance().aboutToQuit.connect(self.stop)
        if self.tray.isSystemTrayAvailable():
            self.tray.show()
        else:
            self.show()
        self.start()

    def message(self, text):
        self.label.setText(text)
        self.status.setText(text)
        self.tray.setToolTip("Starfruit — " + text)

    def stop(self):
        self.running = False
        self.retry.stop()
        if self.worker.state() != QProcess.NotRunning:
            self.worker.kill()
            self.worker.waitForFinished(1500)
        self.overlay.hide()
        self.overlay.levels.fill(0)
        self.overlay.target.fill(0)

    def start(self):
        self.stop()
        self.running = True
        self.button.setText("Pause")
        self.toggle.setText("Pause")
        self.message("Connecting to system audio…")
        self.overlay.show()
        start_worker(self.worker)

    def pause_resume(self):
        if self.running:
            self.stop()
            self.message("Paused")
            self.button.setText("Resume")
            self.toggle.setText("Resume")
        else:
            self.start()

    def receive(self):
        while self.worker.canReadLine():
            values = json.loads(bytes(self.worker.readLine()))
            if self.running:
                self.overlay.feed(values)
                if self.status.text() != "Listening":
                    self.message("Listening")

    def failed(self, *_):
        if self.running and not self.retry.isActive():
            self.message("Check audio output • retrying in 5 seconds")
            self.retry.start(5000)


def main():
    if sys.platform.startswith("linux") and os.getenv("WAYLAND_DISPLAY"):
        os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = QApplication(sys.argv)
    app.setWindowIcon(icon())
    if "--smoke-test" in sys.argv:
        overlay = Overlay()
        overlay.resize(800, 600)
        worker = QProcess()
        start_worker(worker, "--tone")
        if not worker.waitForFinished(15000) or worker.exitCode() or not worker.canReadLine():
            return 1
        overlay.feed(json.loads(bytes(worker.readLine())))
        overlay.advance()
        image = overlay.grab().toImage().scaled(800, 600)
        if image.pixelColor(400, 300).alpha() or not any(
                image.pixelColor(x, 1).alpha() for x in range(800)):
            return 1
        return 0
    controls = Controls()
    app.setQuitOnLastWindowClosed(not controls.tray.isVisible())
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
