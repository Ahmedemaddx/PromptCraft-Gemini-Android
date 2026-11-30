"""Premium OLED Dark QSS stylesheet matching the Prompt Gemini Aurora aesthetic."""

from __future__ import annotations

PALETTE = {
    "bg": "#090D16",
    "sidebar": "#0D1322",
    "surface": "#111827",
    "elevated": "#172033",
    "border": "#1F2D45",
    "border_strong": "#2C3E5E",
    "text": "#F8FAFC",
    "muted": "#94A3B8",
    "dim": "#64748B",
    "blue": "#3B82F6",
    "violet": "#8B5CF6",
    "cyan": "#0EA5E9",
    "ok": "#10B981",
    "warn": "#F59E0B",
    "danger": "#EF4444",
}

DARK_QSS = """
* {
    font-family: "Segoe UI", "Cairo", "Tahoma", sans-serif;
    outline: none;
}

QMainWindow, QDialog, QStackedWidget {
    background-color: #090D16;
    color: #F8FAFC;
}

QWidget#PageCanvas {
    background-color: #090D16;
}

QWidget {
    color: #F8FAFC;
}

/* Sidebar */
#SidebarFrame {
    background-color: #0D1322;
    border-left: 1px solid #1F2D45;
}

QPushButton.navBtn {
    background-color: transparent;
    color: #94A3B8;
    border: 1px solid transparent;
    border-radius: 12px;
    padding: 11px 14px;
    text-align: right;
    font-size: 13.5px;
    font-weight: 700;
}
QPushButton.navBtn:hover {
    background-color: #151E31;
    color: #F8FAFC;
}
QPushButton.navBtn[active="true"] {
    background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 #1D3566, stop:1 #162447);
    color: #FFFFFF;
    border: 1px solid #3B82F6;
}

/* Top Header */
#HeaderBar {
    background-color: #0D1322;
    border-bottom: 1px solid #1F2D45;
}

/* Cards */
QFrame.card {
    background-color: #111827;
    border: 1px solid #1F2D45;
    border-radius: 16px;
}
QFrame.kpiCard {
    background-color: #111827;
    border: 1px solid #1F2D45;
    border-radius: 16px;
}
QFrame.kpiCard:hover {
    border: 1px solid #2C3E5E;
    background-color: #141D30;
}
QFrame.infoBanner {
    background-color: #111D35;
    border: 1px solid #274472;
    border-radius: 14px;
}
QFrame.okBanner {
    background-color: #07261E;
    border: 1px solid #059669;
    border-radius: 14px;
}
QFrame.warnBanner {
    background-color: #2A1D08;
    border: 1px solid #B45309;
    border-radius: 14px;
}

/* Badges / Pills */
QLabel.pillBlue {
    background-color: #172554;
    color: #93C5FD;
    border: 1px solid #1E40AF;
    border-radius: 11px;
    padding: 4px 10px;
    font-size: 11.5px;
    font-weight: 700;
}
QLabel.pillOk {
    background-color: #062C22;
    color: #6EE7B7;
    border: 1px solid #059669;
    border-radius: 11px;
    padding: 4px 10px;
    font-size: 11.5px;
    font-weight: 700;
}
QLabel.pillWarn {
    background-color: #2E1F06;
    color: #FCD34D;
    border: 1px solid #B45309;
    border-radius: 11px;
    padding: 4px 10px;
    font-size: 11.5px;
    font-weight: 700;
}
QLabel.pillDanger {
    background-color: #311015;
    color: #FCA5A5;
    border: 1px solid #B91C1C;
    border-radius: 11px;
    padding: 4px 10px;
    font-size: 11.5px;
    font-weight: 700;
}

/* Buttons */
QPushButton {
    background-color: #172033;
    color: #F8FAFC;
    border: 1px solid #263552;
    border-radius: 11px;
    padding: 8px 16px;
    font-size: 13px;
    font-weight: 700;
}
QPushButton:hover {
    background-color: #1E2B44;
    border-color: #3B82F6;
}
QPushButton:pressed {
    background-color: #121B2D;
}
QPushButton:disabled {
    background-color: #111827;
    color: #64748B;
    border-color: #1F2D45;
}

QPushButton.primaryBtn {
    background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 #8B5CF6, stop:0.5 #3B82F6, stop:1 #0EA5E9);
    color: #FFFFFF;
    border: none;
    padding: 10px 20px;
    font-size: 13.5px;
    font-weight: 800;
}
QPushButton.primaryBtn:hover {
    background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 #7C3AED, stop:0.5 #2563EB, stop:1 #0284C7);
}

QPushButton.successBtn {
    background-color: #059669;
    color: #FFFFFF;
    border: none;
    padding: 10px 20px;
    font-size: 13.5px;
    font-weight: 800;
}
QPushButton.successBtn:hover {
    background-color: #10B981;
}

/* Inputs */
QLineEdit, QTextEdit, QPlainTextEdit, QSpinBox, QComboBox {
    background-color: #172033;
    color: #F8FAFC;
    border: 1px solid #24334E;
    border-radius: 11px;
    padding: 8px 12px;
    font-size: 13px;
    selection-background-color: #3B82F6;
}
QLineEdit:focus, QTextEdit:focus, QPlainTextEdit:focus, QSpinBox:focus, QComboBox:focus {
    border: 1.5px solid #3B82F6;
    background-color: #1A253B;
}
QComboBox::drop-down {
    border: none;
    width: 26px;
}
QComboBox QAbstractItemView {
    background-color: #111827;
    color: #F8FAFC;
    border: 1px solid #2C3E5E;
    selection-background-color: #2563EB;
    padding: 4px;
}

QCheckBox {
    spacing: 8px;
    font-size: 13px;
    font-weight: 600;
    color: #CBD5E1;
}
QCheckBox::indicator {
    width: 18px;
    height: 18px;
    border-radius: 5px;
    border: 1.5px solid #334155;
    background-color: #172033;
}
QCheckBox::indicator:checked {
    background-color: #3B82F6;
    border-color: #3B82F6;
}

/* Tables */
QTableWidget {
    background-color: #111827;
    alternate-background-color: #0F1625;
    gridline-color: #1C2940;
    border: 1px solid #1F2D45;
    border-radius: 14px;
    selection-background-color: #1D3566;
    selection-color: #FFFFFF;
    font-size: 12.5px;
}
QTableWidget::item {
    padding: 7px 10px;
}
QHeaderView::section {
    background-color: #151E31;
    color: #94A3B8;
    font-size: 12px;
    font-weight: 800;
    border: none;
    border-bottom: 1px solid #1F2D45;
    padding: 9px 10px;
}

/* Scroll Areas & Bars */
QScrollArea {
    background-color: #090D16;
    border: none;
}
QScrollArea > QWidget > QWidget {
    background-color: #090D16;
}
QScrollBar:vertical {
    background: #090D16;
    width: 9px;
    margin: 2px;
    border-radius: 4px;
}
QScrollBar::handle:vertical {
    background: #24334E;
    min-height: 28px;
    border-radius: 4px;
}
QScrollBar::handle:vertical:hover {
    background: #3B82F6;
}
QScrollBar::add-line:vertical, QScrollBar::sub-line:vertical {
    height: 0px;
}
QScrollBar:horizontal {
    background: #090D16;
    height: 9px;
    margin: 2px;
    border-radius: 4px;
}
QScrollBar::handle:horizontal {
    background: #24334E;
    min-width: 28px;
    border-radius: 4px;
}
QScrollBar::handle:horizontal:hover {
    background: #3B82F6;
}
QScrollBar::add-line:horizontal, QScrollBar::sub-line:horizontal {
    width: 0px;
}
"""
