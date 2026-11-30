"""Entry point for Prompt Gemini Ultra-Modern Desktop Admin Console (PyQt6)."""

from __future__ import annotations

import sys

from PyQt6.QtCore import Qt
from PyQt6.QtGui import QFont
from PyQt6.QtWidgets import QApplication

from app.main_window import AdminMainWindow
from app.theme import DARK_QSS


def main() -> int:
    QApplication.setHighDpiScaleFactorRoundingPolicy(
        Qt.HighDpiScaleFactorRoundingPolicy.PassThrough
    )
    app = QApplication(sys.argv)
    app.setApplicationName("Prompt Gemini Admin")
    app.setOrganizationName("ByteAhmed")
    app.setLayoutDirection(Qt.LayoutDirection.RightToLeft)

    font = QFont("Segoe UI", 10)
    font.setStyleStrategy(QFont.StyleStrategy.PreferAntialias)
    app.setFont(font)
    app.setStyleSheet(DARK_QSS)

    window = AdminMainWindow()
    window.show()
    return app.exec()


if __name__ == "__main__":
    raise SystemExit(main())
