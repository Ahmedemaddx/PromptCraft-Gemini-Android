"""Ultra-Modern 2026 Obsidian Glass + Aurora QSS Design System for Prompt Gemini Admin."""

from __future__ import annotations

PALETTE = {
    "bg": "#060912",
    "sidebar": "#0A0F1C",
    "surface": "#0E1525",
    "elevated": "#141E33",
    "border": "#1B2740",
    "border_strong": "#293B5E",
    "text": "#F8FAFC",
    "muted": "#94A3B8",
    "dim": "#64748B",
    "indigo": "#6366F1",
    "blue": "#3B82F6",
    "violet": "#8B5CF6",
    "cyan": "#06B6D4",
    "sky": "#38BDF8",
    "ok": "#10B981",
    "warn": "#F59E0B",
    "danger": "#EF4444",
}

DARK_QSS = """
* {
    font-family: "Segoe UI", "Inter", "Tahoma", sans-serif;
    outline: none;
}

QMainWindow#AdminRoot, QDialog#ModernLoginDialog {
    background-color: transparent;
    color: #F8FAFC;
}

QDialog, QMessageBox {
    background-color: #0E1525;
    color: #F8FAFC;
}

#WindowShell {
    background-color: #060912;
    border: 1px solid #1E2C47;
    border-radius: 14px;
}

#WindowShell[maximized="true"] {
    border-radius: 0px;
    border: none;
}

QStackedWidget, QWidget#PageCanvas, QWidget#WorkspaceArea, QWidget#ScrollViewport {
    background-color: #060912;
}

QWidget {
    color: #F8FAFC;
}

QLabel {
    background-color: transparent;
    border: none;
}

/* Custom Frameless Title Bar */
#TitleBar {
    background-color: #090E1A;
    border-bottom: 1px solid #162136;
    border-top-left-radius: 14px;
    border-top-right-radius: 14px;
}
#TitleBar[maximized="true"] {
    border-top-left-radius: 0px;
    border-top-right-radius: 0px;
}

QPushButton[class="winBtn"] {
    background-color: transparent;
    border: none;
    border-radius: 8px;
    padding: 0px;
}
QPushButton[class="winBtn"]:hover {
    background-color: #19243B;
}
QPushButton[class="winCloseBtn"] {
    background-color: transparent;
    border: none;
    border-radius: 8px;
    padding: 0px;
}
QPushButton[class="winCloseBtn"]:hover {
    background-color: #DC2626;
}

/* Sidebar */
#SidebarFrame {
    background-color: #0A0F1C;
    border-left: 1px solid #162136;
    border-bottom-right-radius: 14px;
}

QFrame#SidebarCard {
    background-color: #0F172A;
    border: 1px solid #1C2B48;
    border-radius: 15px;
}

QPushButton[class="navBtn"] {
    background-color: transparent;
    color: #94A3B8;
    border: 1px solid transparent;
    border-right: 3px solid transparent;
    border-radius: 11px;
    padding: 0px;
    text-align: right;
    font-size: 13px;
    font-weight: 700;
}
QPushButton[class="navBtn"]:hover {
    background-color: #111B30;
    color: #F1F5F9;
}
QPushButton[class="navBtn"][active="true"] {
    background-color: qlineargradient(x1:1, y1:0, x2:0, y2:0, stop:0 rgba(56,189,248,0.22), stop:0.6 rgba(99,102,241,0.12), stop:1 rgba(139,92,246,0.04));
    color: #FFFFFF;
    border: 1px solid rgba(56,189,248,0.36);
    border-right: 3px solid #38BDF8;
}

/* Sub-Header Bar */
#SubHeaderBar {
    background-color: #080D18;
    border-bottom: 1px solid #141E33;
}

QFrame#AutoRefreshPill {
    background-color: #0F172A;
    border: 1px solid #1E2E4D;
    border-radius: 10px;
}

/* Glassmorphic Modern Cards */
QFrame[class="card"] {
    background-color: #0D1424;
    border: 1px solid #1B2842;
    border-radius: 18px;
}
QFrame[class="inspectorCard"] {
    background-color: #0B1222;
    border: 1px solid #223557;
    border-radius: 18px;
}
QFrame[class="subMetricCard"] {
    background-color: #0D1526;
    border: 1px solid #1A2742;
    border-radius: 15px;
}
QFrame[class="subMetricCard"]:hover {
    border: 1px solid #2B426B;
    background-color: #101A2F;
}
QFrame[class="infoBanner"] {
    background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 #0F1B36, stop:0.55 #111A38, stop:1 #0E1F36);
    border: 1px solid #28477D;
    border-radius: 18px;
}
QFrame#ToggleRowBox {
    background-color: #090F1C;
    border: 1px solid #1E2C47;
    border-radius: 11px;
}
QFrame#MiniStatBox {
    background-color: #10192E;
    border: 1px solid #1E2E4D;
    border-radius: 12px;
}
QFrame#DeviceIdBox {
    background-color: #070C17;
    border: 1px solid #1B2945;
    border-radius: 12px;
}
QFrame#CountdownBox {
    background-color: rgba(6, 9, 18, 0.58);
    border: 1px solid rgba(56, 189, 248, 0.34);
    border-radius: 12px;
}

/* Segmented Toggle Group */
#SegmentTrack {
    background-color: #080D18;
    border: 1px solid #1C2942;
    border-radius: 10px;
}
QPushButton[class="segBtn"] {
    background-color: transparent;
    color: #94A3B8;
    border: none;
    border-radius: 8px;
    padding: 5px 12px;
    font-size: 12px;
    font-weight: 700;
}
QPushButton[class="segBtn"]:hover {
    color: #F8FAFC;
}
QPushButton[class="segBtn"][active="true"] {
    background-color: #1B2C4D;
    border: 1px solid rgba(56,189,248,0.35);
    color: #FFFFFF;
}

/* Buttons */
QPushButton {
    background-color: #131E34;
    color: #E2E8F0;
    border: 1px solid #233454;
    border-radius: 11px;
    padding: 8px 15px;
    font-size: 12.8px;
    font-weight: 700;
}
QPushButton:hover {
    background-color: #1A2845;
    border-color: #38BDF8;
    color: #FFFFFF;
}
QPushButton:pressed {
    background-color: #0E172A;
}
QPushButton:disabled {
    background-color: #0E1525;
    color: #475569;
    border-color: #182236;
}

QPushButton[class="primaryBtn"] {
    background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 #7C3AED, stop:0.5 #2563EB, stop:1 #0EA5E9);
    color: #FFFFFF;
    border: 1px solid rgba(125,211,252,0.35);
    border-radius: 11px;
    padding: 8px 18px;
    font-size: 13px;
    font-weight: 800;
}
QPushButton[class="primaryBtn"]:hover {
    background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 #8B5CF6, stop:0.5 #3B82F6, stop:1 #38BDF8);
    border: 1px solid rgba(186,230,253,0.55);
}
QPushButton[class="primaryBtn"]:pressed {
    background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 #6D28D9, stop:1 #0284C7);
}
QPushButton[class="primaryBtn"]:disabled {
    background-color: #17233B;
    color: #64748B;
    border: 1px solid #1E2E4D;
}

QPushButton[class="successBtn"] {
    background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 #059669, stop:1 #10B981);
    color: #FFFFFF;
    border: 1px solid rgba(110,231,183,0.38);
    border-radius: 12px;
    padding: 11px 22px;
    font-size: 13.5px;
    font-weight: 800;
}
QPushButton[class="successBtn"]:hover {
    background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 #10B981, stop:1 #34D399);
}
QPushButton[class="successBtn"]:disabled {
    background-color: #122B24;
    color: #64748B;
    border-color: #1D4338;
}

QPushButton[class="linkTile"] {
    background-color: #101A2F;
    color: #E2E8F0;
    border: 1px solid #1E2E4D;
    border-radius: 14px;
    padding: 14px 16px;
    font-size: 13px;
    font-weight: 700;
    text-align: right;
}
QPushButton[class="linkTile"]:hover {
    background-color: #162542;
    border-color: #38BDF8;
    color: #FFFFFF;
}

/* Inputs */
QLineEdit, QPlainTextEdit, QSpinBox, QComboBox {
    background-color: #090F1C;
    color: #F8FAFC;
    border: 1px solid #1E2C47;
    border-radius: 11px;
    padding: 9px 13px;
    font-size: 13px;
    selection-background-color: #2563EB;
}
QLineEdit:hover, QPlainTextEdit:hover, QSpinBox:hover, QComboBox:hover {
    border-color: #2E446D;
}
QLineEdit:focus, QPlainTextEdit:focus, QSpinBox:focus, QComboBox:focus {
    border: 1.5px solid #38BDF8;
    background-color: #0C1426;
}
QComboBox::drop-down {
    border: none;
    width: 26px;
}
QComboBox QAbstractItemView {
    background-color: #0E1629;
    color: #F8FAFC;
    border: 1px solid #2A3F66;
    border-radius: 10px;
    selection-background-color: #1D3566;
    padding: 4px;
}
QSpinBox::up-button, QSpinBox::down-button {
    background-color: #15223B;
    border: none;
    width: 22px;
    border-radius: 5px;
    margin: 2px;
}
QSpinBox::up-button:hover, QSpinBox::down-button:hover {
    background-color: #2563EB;
}

/* Ultra-Modern Borderless-Grid Table */
QTableWidget {
    background-color: #0D1424;
    alternate-background-color: #0B1120;
    gridline-color: transparent;
    border: 1px solid #1B2842;
    border-radius: 16px;
    selection-background-color: rgba(56, 189, 248, 0.16);
    selection-color: #FFFFFF;
    font-size: 12.6px;
}
QTableWidget::item {
    padding: 6px 6px;
    border-bottom: 1px solid #141E33;
}
QTableWidget::item:selected {
    background-color: rgba(56, 189, 248, 0.16);
    color: #FFFFFF;
}
QHeaderView::section {
    background-color: #10192E;
    color: #94A3B8;
    font-size: 11.6px;
    font-weight: 800;
    border: none;
    border-bottom: 1px solid #1E2E4D;
    padding: 11px 10px;
}

/* Scroll Areas & Thin Floating Scrollbars */
QScrollArea {
    background-color: #060912;
    border: none;
}
QScrollArea > QWidget > QWidget {
    background-color: #060912;
}
QScrollBar:vertical {
    background: transparent;
    width: 7px;
    margin: 4px 2px;
}
QScrollBar::handle:vertical {
    background: #1F2E4A;
    min-height: 32px;
    border-radius: 3.5px;
}
QScrollBar::handle:vertical:hover {
    background: #38BDF8;
}
QScrollBar::add-line:vertical, QScrollBar::sub-line:vertical {
    height: 0px;
}
QScrollBar:horizontal {
    background: transparent;
    height: 7px;
    margin: 2px 4px;
}
QScrollBar::handle:horizontal {
    background: #1F2E4A;
    min-width: 32px;
    border-radius: 3.5px;
}
QScrollBar::handle:horizontal:hover {
    background: #38BDF8;
}
QScrollBar::add-line:horizontal, QScrollBar::sub-line:horizontal {
    width: 0px;
}
"""
