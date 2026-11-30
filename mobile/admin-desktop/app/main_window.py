"""Ultra-Modern Frameless PyQt6 Obsidian Glass Desktop Admin Console for Prompt Gemini."""

from __future__ import annotations

import sys
import webbrowser
from datetime import datetime
from pathlib import Path
from typing import Any

from PyQt6.QtCore import QEvent, QPoint, QSize, Qt, QTimer
from PyQt6.QtGui import QColor, QIcon, QPixmap
from PyQt6.QtWidgets import (
    QAbstractItemView,
    QApplication,
    QComboBox,
    QDialog,
    QFileDialog,
    QFrame,
    QGridLayout,
    QHBoxLayout,
    QHeaderView,
    QLabel,
    QLineEdit,
    QMainWindow,
    QMessageBox,
    QPlainTextEdit,
    QPushButton,
    QScrollArea,
    QSizePolicy,
    QSpinBox,
    QStackedWidget,
    QTableWidget,
    QTableWidgetItem,
    QVBoxLayout,
    QWidget,
)

from .api_client import ConfigSaveWorker, StatsWorker
from .charts import (
    CompactMetricTile,
    ModernActivityChart,
    ModernDonutChart,
    ModernKpiCard,
    ModernProgressList,
)
from .config_store import AdminSettings, DEFAULT_WORKER_URL, load_settings, save_settings
from .formatters import (
    export_devices_csv,
    format_abi_label,
    format_android_version,
    format_country_ar,
    format_country_name_only,
    format_local_time,
    format_mb,
    format_relative_time_ar,
)
from .icons import make_icon, make_pixmap
from .widgets import (
    AnimatedToggleSwitch,
    FloatingToast,
    HeroStatusBanner,
    PillBadge,
    PulsingStatusDot,
)


def _find_logo_path() -> Path | None:
    meipass = getattr(sys, "_MEIPASS", None)
    here = Path(__file__).resolve()
    candidates = [
        *([Path(meipass) / "assets" / "branding" / "logo.png"] if meipass else []),
        here.parents[2] / "assets" / "branding" / "logo.png",
        here.parents[3] / "LOGO.png",
    ]
    for c in candidates:
        if c.exists():
            return c
    return None


def _make_card(
    title: str | None = None,
    subtitle: str | None = None,
    header_extra: QWidget | None = None,
) -> tuple[QFrame, QVBoxLayout]:
    frame = QFrame()
    frame.setProperty("class", "card")
    lay = QVBoxLayout(frame)
    lay.setContentsMargins(18, 16, 18, 16)
    lay.setSpacing(12)
    if title:
        top_row = QHBoxLayout()
        top_row.setSpacing(10)
        hdr = QVBoxLayout()
        hdr.setSpacing(2)
        lbl = QLabel(title)
        lbl.setStyleSheet("font-size: 14.5px; font-weight: 800; color: #F8FAFC; background: transparent;")
        hdr.addWidget(lbl)
        if subtitle:
            sub = QLabel(subtitle)
            sub.setStyleSheet("font-size: 11.8px; color: #64748B; font-weight: 600; background: transparent;")
            hdr.addWidget(sub)
        top_row.addLayout(hdr, 1)
        if header_extra is not None:
            top_row.addWidget(header_extra, 0, Qt.AlignmentFlag.AlignVCenter)
        lay.addLayout(top_row)
    return frame, lay


def _wrap_scroll(content: QWidget) -> QScrollArea:
    content.setObjectName("PageCanvas")
    scroll = QScrollArea()
    scroll.setWidgetResizable(True)
    scroll.setFrameShape(QFrame.Shape.NoFrame)
    scroll.viewport().setObjectName("ScrollViewport")
    scroll.setWidget(content)
    return scroll


def _make_pill_cell(badge: PillBadge) -> QWidget:
    wrap = QWidget()
    wrap.setStyleSheet("background: transparent;")
    lay = QHBoxLayout(wrap)
    lay.setContentsMargins(3, 2, 3, 2)
    lay.setAlignment(Qt.AlignmentFlag.AlignCenter)
    lay.addWidget(badge)
    return wrap


class _NavItemButton(QPushButton):
    """Modern sidebar navigation item with crisp vector icon tinting and live pill badge."""

    def __init__(self, icon_name: str, label: str, parent: QWidget | None = None) -> None:
        super().__init__(parent)
        self._icon_name = icon_name
        self._active = False
        self.setProperty("class", "navBtn")
        self.setFixedHeight(44)
        self.setCursor(Qt.CursorShape.PointingHandCursor)

        lay = QHBoxLayout(self)
        lay.setContentsMargins(12, 0, 12, 0)
        lay.setSpacing(11)

        self._icon_lbl = QLabel()
        self._icon_lbl.setFixedSize(20, 20)
        self._icon_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self._icon_lbl.setStyleSheet("background: transparent;")
        self._icon_lbl.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents, True)
        lay.addWidget(self._icon_lbl)

        self._text_lbl = QLabel(label)
        self._text_lbl.setStyleSheet("color: #94A3B8; font-size: 13px; font-weight: 700; background: transparent;")
        self._text_lbl.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents, True)
        lay.addWidget(self._text_lbl, 1)

        self._badge = QLabel("")
        self._badge.setVisible(False)
        self._badge.setFixedHeight(21)
        self._badge.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self._badge.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents, True)
        self._badge.setStyleSheet(
            "background-color: rgba(56,189,248,0.16); color: #7DD3FC;"
            "border: 1px solid rgba(56,189,248,0.38); border-radius: 9px;"
            "padding: 0px 8px; font-size: 10.5px; font-weight: 800;"
        )
        lay.addWidget(self._badge, 0, Qt.AlignmentFlag.AlignVCenter)

        self.set_active(False)

    def set_active(self, active: bool) -> None:
        self._active = active
        self.setProperty("active", "true" if active else "false")
        self._icon_lbl.setPixmap(
            make_pixmap(self._icon_name, "#38BDF8" if active else "#64748B", 18, stroke=1.95)
        )
        self._text_lbl.setStyleSheet(
            f"color: {'#FFFFFF' if active else '#94A3B8'}; font-size: 13px; font-weight: 700; background: transparent;"
        )
        self.style().unpolish(self)
        self.style().polish(self)

    def set_badge(self, text: str) -> None:
        clean = text.strip()
        self._badge.setText(clean)
        self._badge.setVisible(bool(clean))


class _CustomTitleBar(QFrame):
    """Sleek 44px frameless dark title bar with native Windows drag/snap and thin-stroke controls."""

    def __init__(self, window: AdminMainWindow, logo_path: Path | None) -> None:
        super().__init__(window)
        self._win = window
        self._drag_offset: QPoint | None = None
        self.setObjectName("TitleBar")
        self.setFixedHeight(44)

        lay = QHBoxLayout(self)
        lay.setContentsMargins(14, 0, 14, 0)
        lay.setSpacing(10)

        # Right side (RTL start): Brand mark + title + Aurora version pill
        logo_lbl = QLabel()
        logo_lbl.setFixedSize(24, 24)
        logo_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        if logo_path:
            logo_lbl.setPixmap(
                QPixmap(str(logo_path)).scaled(
                    22, 22, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation
                )
            )
        else:
            logo_lbl.setPixmap(make_pixmap("sparkles", "#38BDF8", 18))
        lay.addWidget(logo_lbl)

        title_lbl = QLabel("Prompt Gemini")
        title_lbl.setStyleSheet("color: #F8FAFC; font-size: 13px; font-weight: 900; background: transparent;")
        lay.addWidget(title_lbl)

        pro_pill = PillBadge("CLOUD ADMIN", "#7DD3FC", "rgba(56,189,248,0.14)", "rgba(56,189,248,0.34)")
        pro_pill.setStyleSheet(
            "background-color: rgba(56,189,248,0.14); color: #7DD3FC;"
            "border: 1px solid rgba(56,189,248,0.34); border-radius: 7px;"
            "padding: 2px 7px; font-size: 10px; font-weight: 800;"
        )
        lay.addWidget(pro_pill)

        lay.addStretch()

        # Center subtle host pill
        self.host_lbl = QLabel("prompt-gemini-api.byteahmed.workers.dev")
        self.host_lbl.setStyleSheet(
            "color: #475569; font-size: 11px; font-weight: 700; background: transparent;"
        )
        lay.addWidget(self.host_lbl)

        lay.addStretch()

        # Left side (RTL end): Crisp vector window controls
        self.min_btn = QPushButton()
        self.min_btn.setProperty("class", "winBtn")
        self.min_btn.setFixedSize(36, 30)
        self.min_btn.setIcon(make_icon("minimize", "#94A3B8", 14, stroke=1.8))
        self.min_btn.setIconSize(QSize(14, 14))
        self.min_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.min_btn.setToolTip("تصغير")
        self.min_btn.clicked.connect(self._win.showMinimized)
        lay.addWidget(self.min_btn)

        self.max_btn = QPushButton()
        self.max_btn.setProperty("class", "winBtn")
        self.max_btn.setFixedSize(36, 30)
        self.max_btn.setIcon(make_icon("maximize", "#94A3B8", 13, stroke=1.8))
        self.max_btn.setIconSize(QSize(13, 13))
        self.max_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.max_btn.setToolTip("تكبير / استعادة")
        self.max_btn.clicked.connect(self._win.toggle_maximize)
        lay.addWidget(self.max_btn)

        self.close_btn = QPushButton()
        self.close_btn.setProperty("class", "winCloseBtn")
        self.close_btn.setFixedSize(36, 30)
        self.close_btn.setIcon(make_icon("close", "#CBD5E1", 14, stroke=1.8))
        self.close_btn.setIconSize(QSize(14, 14))
        self.close_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.close_btn.setToolTip("إغلاق")
        self.close_btn.clicked.connect(self._win.close)
        lay.addWidget(self.close_btn)

    def sync_maximized_icon(self, is_max: bool) -> None:
        self.max_btn.setIcon(make_icon("restore" if is_max else "maximize", "#94A3B8", 13, stroke=1.8))
        self.setProperty("maximized", "true" if is_max else "false")
        self.style().unpolish(self)
        self.style().polish(self)

    def mousePressEvent(self, event) -> None:  # type: ignore[override]
        if event.button() == Qt.MouseButton.LeftButton:
            handle = self._win.windowHandle()
            if handle is not None and handle.startSystemMove():
                event.accept()
                return
            self._drag_offset = event.globalPosition().toPoint() - self._win.frameGeometry().topLeft()
            event.accept()
        super().mousePressEvent(event)

    def mouseMoveEvent(self, event) -> None:  # type: ignore[override]
        if self._drag_offset is not None and (event.buttons() & Qt.MouseButton.LeftButton):
            if self._win.isMaximized():
                self._win.showNormal()
                self._win._sync_window_chrome()
            self._win.move(event.globalPosition().toPoint() - self._drag_offset)
            event.accept()
        super().mouseMoveEvent(event)

    def mouseReleaseEvent(self, event) -> None:  # type: ignore[override]
        self._drag_offset = None
        super().mouseReleaseEvent(event)

    def mouseDoubleClickEvent(self, event) -> None:  # type: ignore[override]
        if event.button() == Qt.MouseButton.LeftButton:
            self._win.toggle_maximize()
            event.accept()
        super().mouseDoubleClickEvent(event)


class LoginDialog(QDialog):
    """Sleek obsidian glass frameless login dialog matching the v2 theme."""

    def __init__(self, settings: AdminSettings, error_text: str = "", parent=None) -> None:
        super().__init__(parent)
        self.setObjectName("ModernLoginDialog")
        self.setWindowFlags(Qt.WindowType.FramelessWindowHint | Qt.WindowType.Dialog)
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground, True)
        self.setLayoutDirection(Qt.LayoutDirection.RightToLeft)
        self.setFixedWidth(452)
        self.setModal(True)

        root = QVBoxLayout(self)
        root.setContentsMargins(0, 0, 0, 0)

        shell = QFrame()
        shell.setObjectName("WindowShell")
        lay = QVBoxLayout(shell)
        lay.setContentsMargins(26, 22, 26, 24)
        lay.setSpacing(14)

        # Header row
        brand = QHBoxLayout()
        brand.setSpacing(12)
        logo_lbl = QLabel()
        logo_lbl.setFixedSize(46, 46)
        logo_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        logo_lbl.setStyleSheet(
            "background-color: #111A2E; border: 1px solid rgba(56,189,248,0.38); border-radius: 13px;"
        )
        logo_path = _find_logo_path()
        if logo_path:
            logo_lbl.setPixmap(
                QPixmap(str(logo_path)).scaled(
                    36, 36, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation
                )
            )
        else:
            logo_lbl.setPixmap(make_pixmap("shield", "#38BDF8", 24))
        brand.addWidget(logo_lbl)

        title_col = QVBoxLayout()
        title_col.setSpacing(2)
        t1 = QLabel("تسجيل الدخول الآمن")
        t1.setStyleSheet("font-size: 17px; font-weight: 900; color: #FFFFFF; background: transparent;")
        t2 = QLabel("Prompt Gemini Cloud Console · ByteAhmed")
        t2.setStyleSheet("font-size: 11.8px; color: #64748B; font-weight: 600; background: transparent;")
        title_col.addWidget(t1)
        title_col.addWidget(t2)
        brand.addLayout(title_col, 1)

        close_x = QPushButton()
        close_x.setProperty("class", "winCloseBtn")
        close_x.setFixedSize(32, 32)
        close_x.setIcon(make_icon("close", "#94A3B8", 14))
        close_x.setCursor(Qt.CursorShape.PointingHandCursor)
        close_x.clicked.connect(self.reject)
        brand.addWidget(close_x, 0, Qt.AlignmentFlag.AlignTop)
        lay.addLayout(brand)

        if error_text:
            err_lbl = QLabel(error_text)
            err_lbl.setWordWrap(True)
            err_lbl.setStyleSheet(
                "background: #2A0F15; color: #FCA5A5; border: 1px solid #DC2626;"
                "border-radius: 11px; padding: 10px 13px; font-size: 12.2px; font-weight: 700;"
            )
            lay.addWidget(err_lbl)

        lbl_url = QLabel("رابط سيرفر Cloudflare Worker")
        lbl_url.setStyleSheet("font-size: 12px; font-weight: 700; color: #94A3B8; background: transparent;")
        lay.addWidget(lbl_url)
        self.url_input = QLineEdit(settings.worker_url or DEFAULT_WORKER_URL)
        self.url_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        lay.addWidget(self.url_input)

        lbl_pw = QLabel("كلمة مرور الإدارة (ADMIN_PASSWORD)")
        lbl_pw.setStyleSheet("font-size: 12px; font-weight: 700; color: #94A3B8; background: transparent;")
        lay.addWidget(lbl_pw)

        pw_row = QHBoxLayout()
        pw_row.setSpacing(8)
        self.pw_input = QLineEdit(settings.admin_password)
        self.pw_input.setEchoMode(QLineEdit.EchoMode.Password)
        self.pw_input.setPlaceholderText("أدخل كلمة المرور...")
        self.pw_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        pw_row.addWidget(self.pw_input, 1)

        self.toggle_btn = QPushButton("إظهار")
        self.toggle_btn.setFixedWidth(68)
        self.toggle_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.toggle_btn.clicked.connect(self._toggle_pw)
        pw_row.addWidget(self.toggle_btn)
        lay.addLayout(pw_row)

        rem_row = QHBoxLayout()
        rem_row.setSpacing(10)
        self.remember_sw = AnimatedToggleSwitch(checked=settings.remember_password)
        rem_row.addWidget(self.remember_sw)
        rem_lbl = QLabel("حفظ كلمة المرور بأمان على هذا الجهاز (AppData)")
        rem_lbl.setStyleSheet("color: #CBD5E1; font-size: 12.2px; font-weight: 700; background: transparent;")
        rem_row.addWidget(rem_lbl, 1)
        lay.addLayout(rem_row)

        btn_row = QHBoxLayout()
        btn_row.setSpacing(10)
        login_btn = QPushButton("دخول ومتابعة البيانات")
        login_btn.setProperty("class", "primaryBtn")
        login_btn.setIcon(make_icon("shield", "#FFFFFF", 16))
        login_btn.setIconSize(QSize(16, 16))
        login_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        login_btn.setDefault(True)
        login_btn.clicked.connect(self._on_submit)
        btn_row.addWidget(login_btn, 1)

        cancel_btn = QPushButton("إلغاء")
        cancel_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        cancel_btn.clicked.connect(self.reject)
        btn_row.addWidget(cancel_btn)
        lay.addLayout(btn_row)

        root.addWidget(shell)
        self.pw_input.returnPressed.connect(self._on_submit)
        self.pw_input.setFocus()

    def _toggle_pw(self) -> None:
        hidden = self.pw_input.echoMode() == QLineEdit.EchoMode.Password
        self.pw_input.setEchoMode(
            QLineEdit.EchoMode.Normal if hidden else QLineEdit.EchoMode.Password
        )
        self.toggle_btn.setText("إخفاء" if hidden else "إظهار")

    def _on_submit(self) -> None:
        if not self.url_input.text().strip() or not self.pw_input.text().strip():
            QMessageBox.warning(self, "تنبيه", "يرجى إدخال رابط السيرفر وكلمة المرور.")
            return
        self.accept()

    def result_settings(self, base: AdminSettings) -> AdminSettings:
        return AdminSettings(
            worker_url=self.url_input.text().strip().rstrip("/"),
            admin_password=self.pw_input.text().strip(),
            remember_password=self.remember_sw.isChecked(),
            auto_refresh_seconds=base.auto_refresh_seconds,
        )


class AdminMainWindow(QMainWindow):
    """Ultra-Modern Frameless PyQt6 Arabic RTL Desktop Analytics & Remote Control Console."""

    _EDGE_MARGIN = 6

    def __init__(self) -> None:
        super().__init__()
        self.setObjectName("AdminRoot")
        self.setWindowTitle("Prompt Gemini — لوحة متابعة المستخدمين والتحكم السحابي")
        self.setWindowFlags(Qt.WindowType.FramelessWindowHint | Qt.WindowType.Window)
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground, True)
        self.setLayoutDirection(Qt.LayoutDirection.RightToLeft)
        self.resize(1380, 860)
        self.setMinimumSize(1080, 700)
        self.setMouseTracking(True)

        logo_path = _find_logo_path()
        if logo_path:
            self.setWindowIcon(QIcon(str(logo_path)))

        self._settings: AdminSettings = load_settings()
        self._last_data: dict[str, Any] = {}
        self._all_devices: list[dict[str, Any]] = []
        self._filtered_devices: list[dict[str, Any]] = []
        self._selected_device: dict[str, Any] | None = None
        self._stats_worker: StatsWorker | None = None
        self._save_worker: ConfigSaveWorker | None = None
        self._nav_buttons: list[_NavItemButton] = []

        self._refresh_timer = QTimer(self)
        self._refresh_timer.timeout.connect(self.refresh_data)

        self._build_ui(logo_path)
        self._apply_auto_refresh_timer()
        self._sync_window_chrome()

        QTimer.singleShot(120, self._bootstrap_connection)

    # ===================== Frameless Window Helpers =====================

    def toggle_maximize(self) -> None:
        if self.isMaximized():
            self.showNormal()
        else:
            self.showMaximized()
        self._sync_window_chrome()

    def _sync_window_chrome(self) -> None:
        is_max = self.isMaximized()
        self._root_layout.setContentsMargins(0, 0, 0, 0)
        self._shell.setProperty("maximized", "true" if is_max else "false")
        self._repolish(self._shell)
        self.title_bar.sync_maximized_icon(is_max)

    def _detect_resize_edges(self, pos: QPoint) -> Qt.Edge:
        if self.isMaximized():
            return Qt.Edge(0)
        m = self._EDGE_MARGIN
        edges = Qt.Edge(0)
        if pos.x() <= m:
            edges |= Qt.Edge.LeftEdge
        elif pos.x() >= self.width() - m:
            edges |= Qt.Edge.RightEdge
        if pos.y() <= m:
            edges |= Qt.Edge.TopEdge
        elif pos.y() >= self.height() - m:
            edges |= Qt.Edge.BottomEdge
        return edges

    def _cursor_for_edges(self, edges: Qt.Edge) -> Qt.CursorShape | None:
        left = bool(edges & Qt.Edge.LeftEdge)
        right = bool(edges & Qt.Edge.RightEdge)
        top = bool(edges & Qt.Edge.TopEdge)
        bottom = bool(edges & Qt.Edge.BottomEdge)
        if (left and top) or (right and bottom):
            return Qt.CursorShape.SizeFDiagCursor
        if (right and top) or (left and bottom):
            return Qt.CursorShape.SizeBDiagCursor
        if left or right:
            return Qt.CursorShape.SizeHorCursor
        if top or bottom:
            return Qt.CursorShape.SizeVerCursor
        return None

    def eventFilter(self, obj, event) -> bool:  # type: ignore[override]
        if obj is self._shell and not self.isMaximized():
            et = event.type()
            if et == QEvent.Type.HoverMove:
                edges = self._detect_resize_edges(event.position().toPoint())
                cur = self._cursor_for_edges(edges)
                if cur is not None:
                    self._shell.setCursor(cur)
                else:
                    self._shell.unsetCursor()
            elif et == QEvent.Type.MouseButtonPress and event.button() == Qt.MouseButton.LeftButton:
                edges = self._detect_resize_edges(event.position().toPoint())
                if edges != Qt.Edge(0) and self.windowHandle() is not None:
                    if self.windowHandle().startSystemResize(edges):
                        return True
        return super().eventFilter(obj, event)

    def resizeEvent(self, event) -> None:  # type: ignore[override]
        super().resizeEvent(event)
        if hasattr(self, "toast"):
            self.toast.reposition()

    # ===================== UI Construction =====================

    def _build_ui(self, logo_path: Path | None) -> None:
        central = QWidget()
        self.setCentralWidget(central)
        self._root_layout = QVBoxLayout(central)
        self._root_layout.setContentsMargins(0, 0, 0, 0)
        self._root_layout.setSpacing(0)

        self._shell = QFrame()
        self._shell.setObjectName("WindowShell")
        self._shell.setAttribute(Qt.WidgetAttribute.WA_Hover, True)
        self._shell.installEventFilter(self)

        shell_lay = QVBoxLayout(self._shell)
        shell_lay.setContentsMargins(0, 0, 0, 0)
        shell_lay.setSpacing(0)

        # Custom Frameless Title Bar
        self.title_bar = _CustomTitleBar(self, logo_path)
        shell_lay.addWidget(self.title_bar)

        # Body Split: RTL Sidebar + Main Workspace
        body = QHBoxLayout()
        body.setContentsMargins(0, 0, 0, 0)
        body.setSpacing(0)

        body.addWidget(self._build_sidebar(logo_path))

        workspace = QWidget()
        workspace.setObjectName("WorkspaceArea")
        ws_lay = QVBoxLayout(workspace)
        ws_lay.setContentsMargins(0, 0, 0, 0)
        ws_lay.setSpacing(0)

        ws_lay.addWidget(self._build_subheader())

        self.stack = QStackedWidget()
        self.stack.addWidget(self._build_overview_page())
        self.stack.addWidget(self._build_geo_page())
        self.stack.addWidget(self._build_devices_page())
        self.stack.addWidget(self._build_control_page())
        self.stack.addWidget(self._build_settings_page())
        ws_lay.addWidget(self.stack, 1)

        body.addWidget(workspace, 1)
        shell_lay.addLayout(body, 1)

        self._root_layout.addWidget(self._shell)

        # Non-blocking floating toast overlay inside shell
        self.toast = FloatingToast(self._shell)

        self._switch_page(0)

    def _build_sidebar(self, logo_path: Path | None) -> QFrame:
        sidebar = QFrame()
        sidebar.setObjectName("SidebarFrame")
        sidebar.setFixedWidth(256)

        lay = QVBoxLayout(sidebar)
        lay.setContentsMargins(14, 18, 14, 16)
        lay.setSpacing(6)

        # Brand Block
        brand_card = QFrame()
        brand_card.setObjectName("SidebarCard")
        b_lay = QHBoxLayout(brand_card)
        b_lay.setContentsMargins(12, 11, 12, 11)
        b_lay.setSpacing(10)

        logo_box = QLabel()
        logo_box.setFixedSize(42, 42)
        logo_box.setAlignment(Qt.AlignmentFlag.AlignCenter)
        logo_box.setStyleSheet(
            "background-color: #131E36; border: 1px solid rgba(56,189,248,0.40); border-radius: 11px;"
        )
        if logo_path:
            logo_box.setPixmap(
                QPixmap(str(logo_path)).scaled(
                    34, 34, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation
                )
            )
        else:
            logo_box.setPixmap(make_pixmap("sparkles", "#38BDF8", 22))
        b_lay.addWidget(logo_box)

        b_txt = QVBoxLayout()
        b_txt.setSpacing(1)
        b_title = QLabel("Prompt Gemini")
        b_title.setStyleSheet("font-size: 14.5px; font-weight: 900; color: #FFFFFF; background: transparent;")
        b_sub = QLabel("ByteAhmed Analytics")
        b_sub.setStyleSheet("font-size: 11px; color: #7DD3FC; font-weight: 700; background: transparent;")
        b_txt.addWidget(b_title)
        b_txt.addWidget(b_sub)
        b_lay.addLayout(b_txt, 1)
        lay.addWidget(brand_card)

        sec_lbl = QLabel("التنقل والتحكم")
        sec_lbl.setStyleSheet(
            "color: #475569; font-size: 11px; font-weight: 800; padding: 10px 8px 4px 8px; background: transparent;"
        )
        lay.addWidget(sec_lbl)

        nav_defs = [
            ("dashboard", "نظرة عامة", "نظرة عامة والإحصائيات الحية"),
            ("globe", "الدول والمدن", "التوزيع الجغرافي وعتاد الأجهزة"),
            ("devices", "الأجهزة والمستخدمون", "سجل الأجهزة النشطة والفاحص الفوري"),
            ("rocket", "التحديثات والتحكم", "التحكم عن بُعد والتحديث المباشر"),
            ("settings", "الاتصال والإعدادات", "إعدادات السيرفر والربط السحابي"),
        ]
        self._page_titles = [t for _, _, t in nav_defs]

        for idx, (icon_name, label, _) in enumerate(nav_defs):
            btn = _NavItemButton(icon_name, label)
            btn.clicked.connect(lambda checked=False, i=idx: self._switch_page(i))
            self._nav_buttons.append(btn)
            lay.addWidget(btn)

        lay.addStretch()

        # Live Cloud Health Card at bottom of sidebar
        health = QFrame()
        health.setObjectName("SidebarCard")
        h_lay = QVBoxLayout(health)
        h_lay.setContentsMargins(13, 12, 13, 12)
        h_lay.setSpacing(7)

        st_row = QHBoxLayout()
        st_row.setSpacing(7)
        self.sidebar_pulse = PulsingStatusDot("#38BDF8")
        st_row.addWidget(self.sidebar_pulse)
        self.sidebar_status_lbl = QLabel("جاري الاتصال بالسحابة...")
        self.sidebar_status_lbl.setStyleSheet(
            "color: #7DD3FC; font-size: 12px; font-weight: 800; background: transparent;"
        )
        st_row.addWidget(self.sidebar_status_lbl, 1)
        h_lay.addLayout(st_row)

        div = QFrame()
        div.setFixedHeight(1)
        div.setStyleSheet("background-color: #192640;")
        h_lay.addWidget(div)

        self.sidebar_keys_lbl = QLabel("المفاتيح السحابية: —")
        self.sidebar_keys_lbl.setStyleSheet("font-size: 11.5px; color: #CBD5E1; font-weight: 700; background: transparent;")
        h_lay.addWidget(self.sidebar_keys_lbl)

        self.sidebar_day_lbl = QLabel("يوم الحصة (PT): —")
        self.sidebar_day_lbl.setStyleSheet("font-size: 11.2px; color: #64748B; font-weight: 600; background: transparent;")
        h_lay.addWidget(self.sidebar_day_lbl)

        self.sidebar_sync_lbl = QLabel("آخر مزامنة: —")
        self.sidebar_sync_lbl.setStyleSheet("font-size: 11px; color: #475569; font-weight: 600; background: transparent;")
        h_lay.addWidget(self.sidebar_sync_lbl)

        lay.addWidget(health)
        return sidebar

    def _build_subheader(self) -> QFrame:
        bar = QFrame()
        bar.setObjectName("SubHeaderBar")
        bar.setFixedHeight(60)
        lay = QHBoxLayout(bar)
        lay.setContentsMargins(22, 0, 22, 0)
        lay.setSpacing(12)

        t_col = QVBoxLayout()
        t_col.setSpacing(1)
        self.header_title = QLabel("نظرة عامة والإحصائيات الحية")
        self.header_title.setStyleSheet("font-size: 16.5px; font-weight: 900; color: #FFFFFF; background: transparent;")
        self.header_sub = QLabel("Cloudflare Workers + D1 · بث فوري للبيانات")
        self.header_sub.setStyleSheet("font-size: 11.5px; color: #64748B; font-weight: 600; background: transparent;")
        t_col.addWidget(self.header_title)
        t_col.addWidget(self.header_sub)
        lay.addLayout(t_col)

        lay.addStretch()

        # Auto-refresh pill with clock icon
        auto_box = QFrame()
        auto_box.setObjectName("AutoRefreshPill")
        auto_box.setFixedHeight(34)
        a_lay = QHBoxLayout(auto_box)
        a_lay.setContentsMargins(10, 0, 10, 0)
        a_lay.setSpacing(6)
        a_ico = QLabel()
        a_ico.setPixmap(make_pixmap("clock", "#38BDF8", 14))
        a_lay.addWidget(a_ico)
        self.auto_refresh_lbl = QLabel("تحديث تلقائي: 60ث")
        self.auto_refresh_lbl.setStyleSheet("color: #CBD5E1; font-size: 11.8px; font-weight: 700; background: transparent;")
        a_lay.addWidget(self.auto_refresh_lbl)
        lay.addWidget(auto_box)

        self.refresh_btn = QPushButton("تحديث البيانات")
        self.refresh_btn.setProperty("class", "primaryBtn")
        self.refresh_btn.setIcon(make_icon("refresh", "#FFFFFF", 15, stroke=2.0))
        self.refresh_btn.setIconSize(QSize(15, 15))
        self.refresh_btn.setFixedHeight(36)
        self.refresh_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.refresh_btn.clicked.connect(self.refresh_data)
        lay.addWidget(self.refresh_btn)

        return bar

    # --------------------- Page 1: Overview ---------------------

    def _build_overview_page(self) -> QScrollArea:
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(22, 18, 22, 26)
        lay.setSpacing(16)

        # Ambient Aurora Hero Banner with live Pacific Reset Countdown
        self.hero_banner = HeroStatusBanner()
        lay.addWidget(self.hero_banner)

        # Row 1: 4 Hero Sparkline KPI Cards
        kpi_row = QHBoxLayout()
        kpi_row.setSpacing(14)
        self.kpi_total = ModernKpiCard("إجمالي المستخدمين", "+0 جديد آخر 24 ساعة", "#38BDF8", "users")
        self.kpi_dau = ModernKpiCard("نشط اليوم (DAU)", "بتوقيت المحيط الهادئ", "#10B981", "activity")
        self.kpi_extracts = ModernKpiCard("استخراج البرومبت", "اليوم: +0", "#8B5CF6", "sparkles")
        self.kpi_fusions = ModernKpiCard("دمج الهوية (صورتين)", "اليوم: +0", "#F59E0B", "layers")
        for card in (self.kpi_total, self.kpi_dau, self.kpi_extracts, self.kpi_fusions):
            kpi_row.addWidget(card, 1)
        lay.addLayout(kpi_row)

        # Row 2: 4 Sleek Compact Secondary Metric Tiles
        sec_row = QHBoxLayout()
        sec_row.setSpacing(14)
        self.tile_wau = CompactMetricTile("نشط آخر 7 أيام (WAU)", "نشاط أسبوعي", "#3B82F6", "users")
        self.tile_mau = CompactMetricTile("نشط آخر 30 يوماً (MAU)", "نشاط شهري", "#10B981", "activity")
        self.tile_refines = CompactMetricTile("تحسينات البرومبت", "اليوم: +0", "#F59E0B", "sparkles")
        self.tile_personal = CompactMetricTile("مستخدمو المفتاح الخاص", "0% من الإجمالي", "#06B6D4", "key")
        for tile in (self.tile_wau, self.tile_mau, self.tile_refines, self.tile_personal):
            sec_row.addWidget(tile, 1)
        lay.addLayout(sec_row)

        # Row 3: 65% Interactive Area/Bar Chart + 35% Countries Donut
        mid_row = QHBoxLayout()
        mid_row.setSpacing(16)

        # Segmented chart mode toggle
        seg_track = QFrame()
        seg_track.setObjectName("SegmentTrack")
        seg_lay = QHBoxLayout(seg_track)
        seg_lay.setContentsMargins(3, 3, 3, 3)
        seg_lay.setSpacing(3)

        self.btn_mode_area = QPushButton("منحنى")
        self.btn_mode_area.setProperty("class", "segBtn")
        self.btn_mode_area.setIcon(make_icon("chart_area", "#38BDF8", 14))
        self.btn_mode_area.setIconSize(QSize(14, 14))
        self.btn_mode_area.setCursor(Qt.CursorShape.PointingHandCursor)
        self.btn_mode_area.clicked.connect(lambda: self._set_chart_mode("area"))
        seg_lay.addWidget(self.btn_mode_area)

        self.btn_mode_bar = QPushButton("أعمدة")
        self.btn_mode_bar.setProperty("class", "segBtn")
        self.btn_mode_bar.setIcon(make_icon("chart_bar", "#94A3B8", 14))
        self.btn_mode_bar.setIconSize(QSize(14, 14))
        self.btn_mode_bar.setCursor(Qt.CursorShape.PointingHandCursor)
        self.btn_mode_bar.clicked.connect(lambda: self._set_chart_mode("bar"))
        seg_lay.addWidget(self.btn_mode_bar)

        chart_card, chart_lay = _make_card(
            "النشاط اليومي خلال آخر 14 يوماً",
            "مرّر المؤشر فوق أي يوم لعرض بطاقة التفاصيل الحية",
            header_extra=seg_track,
        )
        self.activity_chart = ModernActivityChart()
        chart_lay.addWidget(self.activity_chart)
        mid_row.addWidget(chart_card, 65)

        countries_donut_card, cd_lay = _make_card(
            "توزيع الدول",
            "أعلى الدول استخداماً للتطبيق",
        )
        self.ov_countries_donut = ModernDonutChart(center_subtitle="جهاز")
        cd_lay.addWidget(self.ov_countries_donut)
        mid_row.addWidget(countries_donut_card, 35)

        lay.addLayout(mid_row)
        self._set_chart_mode("area")

        # Row 4: 50% ABI Donut + 50% App Versions Progress List
        bot_row = QHBoxLayout()
        bot_row.setSpacing(16)

        abi_card, abi_lay = _make_card(
            "معمارية الهواتف (64-bit / 32-bit)",
            "توزيع معالجات أجهزة المستخدمين",
        )
        self.ov_abi_donut = ModernDonutChart(
            center_subtitle="معمارية",
            colors=["#38BDF8", "#F59E0B", "#8B5CF6", "#10B981"],
        )
        abi_lay.addWidget(self.ov_abi_donut)
        bot_row.addWidget(abi_card, 1)

        ver_card, ver_lay = _make_card(
            "إصدارات التطبيق المثبّتة",
            "تتبّع سرعة انتقال المستخدمين لأحدث إصدار",
        )
        self.ov_versions_list = ModernProgressList(start_hex="#10B981", end_hex="#38BDF8")
        ver_lay.addWidget(self.ov_versions_list)
        bot_row.addWidget(ver_card, 1)

        lay.addLayout(bot_row)
        lay.addStretch()
        return _wrap_scroll(page)

    def _set_chart_mode(self, mode: str) -> None:
        self.activity_chart.set_mode(mode)
        is_area = mode == "area"
        self.btn_mode_area.setProperty("active", "true" if is_area else "false")
        self.btn_mode_bar.setProperty("active", "false" if is_area else "true")
        self.btn_mode_area.setIcon(make_icon("chart_area", "#38BDF8" if is_area else "#94A3B8", 14))
        self.btn_mode_bar.setIcon(make_icon("chart_bar", "#38BDF8" if not is_area else "#94A3B8", 14))
        self._repolish(self.btn_mode_area)
        self._repolish(self.btn_mode_bar)

    # --------------------- Page 2: Geography & Hardware ---------------------

    def _build_geo_page(self) -> QScrollArea:
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(22, 18, 22, 26)
        lay.setSpacing(16)

        # Top summary tiles
        top_tiles = QHBoxLayout()
        top_tiles.setSpacing(14)
        self.geo_tile_countries = CompactMetricTile("الدول النشطة", "تغطية جغرافية", "#38BDF8", "globe")
        self.geo_tile_cities = CompactMetricTile("المدن المسجّلة", "أعلى 25 مدينة", "#8B5CF6", "layers")
        self.geo_tile_top_country = CompactMetricTile("الدولة الأكثر نشاطاً", "الأعلى نصيباً", "#10B981", "sparkles")
        for t in (self.geo_tile_countries, self.geo_tile_cities, self.geo_tile_top_country):
            top_tiles.addWidget(t, 1)
        lay.addLayout(top_tiles)

        # Countries + Cities
        row1 = QHBoxLayout()
        row1.setSpacing(16)

        c_card, c_lay = _make_card(
            "توزيع المستخدمين حسب الدولة",
            "يُكتشف تلقائياً عبر شبكة Cloudflare Edge بدون جمع بيانات شخصية",
        )
        self.geo_countries_bars = ModernProgressList(start_hex="#38BDF8", end_hex="#6366F1")
        c_lay.addWidget(self.geo_countries_bars)
        row1.addWidget(c_card, 1)

        ci_card, ci_lay = _make_card(
            "أكثر المدن نشاطاً",
            "أعلى 25 مدينة على مستوى العالم",
        )
        self.geo_cities_bars = ModernProgressList(
            empty_text="ستظهر المدن هنا فور اتصال المستخدمين",
            start_hex="#A855F7",
            end_hex="#EC4899",
        )
        ci_lay.addWidget(self.geo_cities_bars)
        row1.addWidget(ci_card, 1)
        lay.addLayout(row1)

        # Models + Android SDK
        row2 = QHBoxLayout()
        row2.setSpacing(16)

        m_card, m_lay = _make_card(
            "أكثر موديلات الهواتف شيوعاً",
            "أجهزة المستخدمين الأكثر استخداماً للتطبيق",
        )
        self.geo_models_bars = ModernProgressList(start_hex="#10B981", end_hex="#38BDF8")
        m_lay.addWidget(self.geo_models_bars)
        row2.addWidget(m_card, 1)

        sdk_card, sdk_lay = _make_card(
            "إصدارات نظام Android",
            "مستويات Android API النشطة",
        )
        self.geo_sdk_bars = ModernProgressList(start_hex="#F59E0B", end_hex="#EF4444")
        sdk_lay.addWidget(self.geo_sdk_bars)
        row2.addWidget(sdk_card, 1)
        lay.addLayout(row2)

        lay.addStretch()
        return _wrap_scroll(page)

    # --------------------- Page 3: Devices + Side Detail Inspector ---------------------

    def _build_devices_page(self) -> QWidget:
        page = QWidget()
        page.setObjectName("PageCanvas")
        lay = QVBoxLayout(page)
        lay.setContentsMargins(22, 18, 22, 18)
        lay.setSpacing(14)

        # Filter Toolbar Card
        tb_card, tb_lay = _make_card()
        tb_lay.setContentsMargins(14, 12, 14, 12)
        tb_lay.setSpacing(10)

        f_row = QHBoxLayout()
        f_row.setSpacing(10)

        self.dev_search = QLineEdit()
        self.dev_search.setPlaceholderText("ابحث بالموديل أو المدينة أو معرّف الجهاز...")
        self.dev_search.addAction(
            make_icon("search", "#64748B", 16),
            QLineEdit.ActionPosition.LeadingPosition,
        )
        self.dev_search.textChanged.connect(self._apply_device_filters)
        f_row.addWidget(self.dev_search, 2)

        self.dev_country_filter = QComboBox()
        self.dev_country_filter.addItem("كل الدول", "")
        self.dev_country_filter.currentIndexChanged.connect(self._apply_device_filters)
        f_row.addWidget(self.dev_country_filter, 1)

        self.dev_abi_filter = QComboBox()
        self.dev_abi_filter.addItem("كل المعماريات", "")
        self.dev_abi_filter.addItem("64-bit (arm64)", "arm64")
        self.dev_abi_filter.addItem("32-bit (armv7)", "armeabi")
        self.dev_abi_filter.addItem("محاكي (x86)", "x86")
        self.dev_abi_filter.currentIndexChanged.connect(self._apply_device_filters)
        f_row.addWidget(self.dev_abi_filter, 1)

        self.dev_key_filter = QComboBox()
        self.dev_key_filter.addItem("كل المفاتيح", "")
        self.dev_key_filter.addItem("حصة البرنامج", "free")
        self.dev_key_filter.addItem("مفتاح شخصي", "personal")
        self.dev_key_filter.currentIndexChanged.connect(self._apply_device_filters)
        f_row.addWidget(self.dev_key_filter, 1)

        export_btn = QPushButton("تصدير CSV")
        export_btn.setIcon(make_icon("export", "#38BDF8", 15))
        export_btn.setIconSize(QSize(15, 15))
        export_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        export_btn.clicked.connect(self._export_csv)
        f_row.addWidget(export_btn)

        tb_lay.addLayout(f_row)

        meta_row = QHBoxLayout()
        self.dev_count_lbl = QLabel("عرض 0 جهاز")
        self.dev_count_lbl.setStyleSheet("color: #64748B; font-size: 11.8px; font-weight: 700; background: transparent;")
        meta_row.addWidget(self.dev_count_lbl)
        meta_row.addStretch()
        hint_lbl = QLabel("اضغط على أي صف لعرض بطاقة الفحص الكاملة للجهاز")
        hint_lbl.setStyleSheet("color: #475569; font-size: 11.5px; font-weight: 600; background: transparent;")
        meta_row.addWidget(hint_lbl)
        tb_lay.addLayout(meta_row)

        lay.addWidget(tb_card)

        # Master-Detail Split: Modern Borderless Table + Live Device Inspector
        split = QHBoxLayout()
        split.setSpacing(14)

        self.devices_table = QTableWidget(0, 8)
        self.devices_table.setHorizontalHeaderLabels([
            "موديل الهاتف",
            "الموقع",
            "Android",
            "المعمارية",
            "الإصدار",
            "الاستخراج",
            "وضع المفتاح",
            "آخر نشاط",
        ])
        self.devices_table.setAlternatingRowColors(True)
        self.devices_table.setShowGrid(False)
        self.devices_table.setEditTriggers(QAbstractItemView.EditTrigger.NoEditTriggers)
        self.devices_table.setSelectionBehavior(QAbstractItemView.SelectionBehavior.SelectRows)
        self.devices_table.setSelectionMode(QAbstractItemView.SelectionMode.SingleSelection)
        self.devices_table.setSortingEnabled(True)
        self.devices_table.verticalHeader().setVisible(False)
        self.devices_table.verticalHeader().setDefaultSectionSize(44)
        self.devices_table.itemSelectionChanged.connect(self._on_device_selected)

        hdr = self.devices_table.horizontalHeader()
        hdr.setSectionResizeMode(QHeaderView.ResizeMode.Interactive)
        hdr.setSectionResizeMode(0, QHeaderView.ResizeMode.Stretch)
        hdr.setSectionResizeMode(1, QHeaderView.ResizeMode.Stretch)
        self.devices_table.setColumnWidth(2, 86)
        self.devices_table.setColumnWidth(3, 70)
        self.devices_table.setColumnWidth(4, 76)
        self.devices_table.setColumnWidth(5, 74)
        self.devices_table.setColumnWidth(6, 110)
        self.devices_table.setColumnWidth(7, 94)

        split.addWidget(self.devices_table, 1)
        split.addWidget(self._build_device_inspector())

        lay.addLayout(split, 1)
        return page

    def _build_device_inspector(self) -> QFrame:
        panel = QFrame()
        panel.setProperty("class", "inspectorCard")
        panel.setFixedWidth(276)

        lay = QVBoxLayout(panel)
        lay.setContentsMargins(18, 18, 18, 18)
        lay.setSpacing(14)

        # Header
        top = QHBoxLayout()
        top.setSpacing(12)
        ico_box = QLabel()
        ico_box.setFixedSize(44, 44)
        ico_box.setAlignment(Qt.AlignmentFlag.AlignCenter)
        ico_box.setPixmap(make_pixmap("devices", "#38BDF8", 22))
        ico_box.setStyleSheet(
            "background-color: rgba(56,189,248,0.14); border: 1px solid rgba(56,189,248,0.36); border-radius: 13px;"
        )
        top.addWidget(ico_box)

        hdr_col = QVBoxLayout()
        hdr_col.setSpacing(2)
        self.insp_model = QLabel("اختر جهازاً للفحص")
        self.insp_model.setWordWrap(True)
        self.insp_model.setStyleSheet("color: #FFFFFF; font-size: 15px; font-weight: 900; background: transparent;")
        self.insp_geo = QLabel("اضغط على أي صف في الجدول")
        self.insp_geo.setStyleSheet("color: #64748B; font-size: 12px; font-weight: 700; background: transparent;")
        hdr_col.addWidget(self.insp_model)
        hdr_col.addWidget(self.insp_geo)
        top.addLayout(hdr_col, 1)
        lay.addLayout(top)

        # Badge Chips Row
        chips_row = QHBoxLayout()
        chips_row.setSpacing(6)
        self.insp_abi_pill = PillBadge("—", "#7DD3FC", "rgba(56,189,248,0.14)", "rgba(56,189,248,0.36)")
        self.insp_ver_pill = PillBadge("—", "#C4B5FD", "rgba(139,92,246,0.16)", "rgba(139,92,246,0.40)")
        self.insp_key_pill = PillBadge("—", "#6EE7B7", "rgba(16,185,129,0.14)", "rgba(16,185,129,0.38)")
        chips_row.addWidget(self.insp_abi_pill)
        chips_row.addWidget(self.insp_ver_pill)
        chips_row.addWidget(self.insp_key_pill)
        chips_row.addStretch()
        lay.addLayout(chips_row)

        # 3 Mini Telemetry Counters
        cnt_row = QHBoxLayout()
        cnt_row.setSpacing(8)
        self.insp_ext_val, box1 = self._make_mini_stat("استخراج", "#38BDF8")
        self.insp_fus_val, box2 = self._make_mini_stat("دمج", "#A855F7")
        self.insp_ref_val, box3 = self._make_mini_stat("تحسين", "#F59E0B")
        cnt_row.addWidget(box1, 1)
        cnt_row.addWidget(box2, 1)
        cnt_row.addWidget(box3, 1)
        lay.addLayout(cnt_row)

        div = QFrame()
        div.setFixedHeight(1)
        div.setStyleSheet("background-color: #192640;")
        lay.addWidget(div)

        # Key-Value Details
        details_grid = QGridLayout()
        details_grid.setVerticalSpacing(9)
        details_grid.setHorizontalSpacing(8)
        self.insp_kv: dict[str, QLabel] = {}
        kv_defs = [
            ("android", "نظام التشغيل"),
            ("lang", "لغة التطبيق"),
            ("first", "أول ظهور"),
            ("last", "آخر نشاط"),
        ]
        for row_i, (k, lbl_txt) in enumerate(kv_defs):
            k_lbl = QLabel(lbl_txt)
            k_lbl.setStyleSheet("color: #64748B; font-size: 11.8px; font-weight: 700; background: transparent;")
            v_lbl = QLabel("—")
            v_lbl.setAlignment(Qt.AlignmentFlag.AlignLeft | Qt.AlignmentFlag.AlignVCenter)
            v_lbl.setStyleSheet("color: #E2E8F0; font-size: 12px; font-weight: 700; background: transparent;")
            details_grid.addWidget(k_lbl, row_i, 0)
            details_grid.addWidget(v_lbl, row_i, 1)
            self.insp_kv[k] = v_lbl
        lay.addLayout(details_grid)

        lay.addStretch()

        # Device ID Copy Box
        id_box = QFrame()
        id_box.setObjectName("DeviceIdBox")
        id_lay = QVBoxLayout(id_box)
        id_lay.setContentsMargins(12, 10, 12, 10)
        id_lay.setSpacing(6)
        id_title = QLabel("معرّف الجهاز الفريد (Device ID)")
        id_title.setStyleSheet("color: #64748B; font-size: 10.8px; font-weight: 700; background: transparent;")
        id_lay.addWidget(id_title)

        self.insp_id_lbl = QLabel("—")
        self.insp_id_lbl.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        self.insp_id_lbl.setWordWrap(True)
        self.insp_id_lbl.setStyleSheet("color: #93C5FD; font-size: 11.2px; font-weight: 700; background: transparent;")
        id_lay.addWidget(self.insp_id_lbl)

        self.copy_id_btn = QPushButton("نسخ معرّف الجهاز")
        self.copy_id_btn.setIcon(make_icon("copy", "#E2E8F0", 14))
        self.copy_id_btn.setIconSize(QSize(14, 14))
        self.copy_id_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.copy_id_btn.setEnabled(False)
        self.copy_id_btn.clicked.connect(self._copy_selected_device_id)
        id_lay.addWidget(self.copy_id_btn)

        lay.addWidget(id_box)
        return panel

    @staticmethod
    def _make_mini_stat(label: str, color: str) -> tuple[QLabel, QFrame]:
        box = QFrame()
        box.setObjectName("MiniStatBox")
        b_lay = QVBoxLayout(box)
        b_lay.setContentsMargins(8, 9, 8, 9)
        b_lay.setSpacing(2)
        val = QLabel("0")
        val.setAlignment(Qt.AlignmentFlag.AlignCenter)
        val.setStyleSheet(f"color: {color}; font-size: 18px; font-weight: 900; background: transparent;")
        lbl = QLabel(label)
        lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        lbl.setStyleSheet("color: #94A3B8; font-size: 10.8px; font-weight: 700; background: transparent;")
        b_lay.addWidget(val)
        b_lay.addWidget(lbl)
        return val, box

    # --------------------- Page 4: Remote Control & Updates ---------------------

    def _build_control_page(self) -> QScrollArea:
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(22, 18, 22, 26)
        lay.setSpacing(16)

        # Glowing Live GitHub Release Card
        rel_card = QFrame()
        rel_card.setProperty("class", "infoBanner")
        rel_lay = QHBoxLayout(rel_card)
        rel_lay.setContentsMargins(18, 16, 18, 16)
        rel_lay.setSpacing(14)

        rocket_box = QLabel()
        rocket_box.setFixedSize(46, 46)
        rocket_box.setAlignment(Qt.AlignmentFlag.AlignCenter)
        rocket_box.setPixmap(make_pixmap("rocket", "#38BDF8", 23))
        rocket_box.setStyleSheet(
            "background-color: rgba(56,189,248,0.16); border: 1px solid rgba(56,189,248,0.40); border-radius: 14px;"
        )
        rel_lay.addWidget(rocket_box, 0, Qt.AlignmentFlag.AlignTop)

        rel_col = QVBoxLayout()
        rel_col.setSpacing(6)
        self.live_release_title = QLabel("جاري فحص أحدث إصدار حي على GitHub Releases...")
        self.live_release_title.setStyleSheet("font-size: 14.5px; font-weight: 900; color: #FFFFFF; background: transparent;")
        rel_col.addWidget(self.live_release_title)

        self.release_chips_row = QHBoxLayout()
        self.release_chips_row.setSpacing(8)
        self.release_chips_row.addStretch()
        rel_col.addLayout(self.release_chips_row)
        rel_lay.addLayout(rel_col, 1)

        open_gh_btn = QPushButton("فتح GitHub Releases")
        open_gh_btn.setIcon(make_icon("external", "#7DD3FC", 15))
        open_gh_btn.setIconSize(QSize(15, 15))
        open_gh_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        open_gh_btn.clicked.connect(
            lambda: webbrowser.open("https://github.com/Ahmedemaddx/PromptCraft-Gemini-Android/releases")
        )
        rel_lay.addWidget(open_gh_btn, 0, Qt.AlignmentFlag.AlignVCenter)
        lay.addWidget(rel_card)

        # Cloud Config Card
        cfg_card, c_lay = _make_card(
            "التحكم السحابي الفوري في التطبيق",
            "كل تعديل يُحفظ مباشرة في Cloudflare D1 وينعكس فوراً على جميع الهواتف بدون إعادة بناء",
        )

        form_grid = QGridLayout()
        form_grid.setSpacing(12)

        # Row 0-1: Quota + Force Update Toggle Switch
        lbl_q = QLabel("الحصة اليومية المجانية للبرنامج (عدد الصور/يوم):")
        lbl_q.setStyleSheet("font-size: 12.2px; font-weight: 700; color: #CBD5E1; background: transparent;")
        self.cfg_limit_spin = QSpinBox()
        self.cfg_limit_spin.setRange(1, 50)
        self.cfg_limit_spin.setValue(4)
        self.cfg_limit_spin.setSuffix("  صور / يوم")
        form_grid.addWidget(lbl_q, 0, 0)
        form_grid.addWidget(self.cfg_limit_spin, 1, 0)

        lbl_f = QLabel("سياسة التحديث (Force Update):")
        lbl_f.setStyleSheet("font-size: 12.2px; font-weight: 700; color: #CBD5E1; background: transparent;")
        force_box = QFrame()
        force_box.setObjectName("ToggleRowBox")
        f_lay = QHBoxLayout(force_box)
        f_lay.setContentsMargins(13, 8, 13, 8)
        f_lay.setSpacing(12)
        self.cfg_force_switch = AnimatedToggleSwitch(checked=False)
        self.cfg_force_switch.toggled.connect(self._update_force_label)
        f_lay.addWidget(self.cfg_force_switch)
        self.cfg_force_lbl = QLabel("تحديث اختياري (يمكن للمستخدم التأجيل)")
        self.cfg_force_lbl.setStyleSheet("color: #6EE7B7; font-size: 12.2px; font-weight: 700; background: transparent;")
        f_lay.addWidget(self.cfg_force_lbl, 1)
        form_grid.addWidget(lbl_f, 0, 1)
        form_grid.addWidget(force_box, 1, 1)

        # Row 2-3: Version + Build overrides
        lbl_v = QLabel("تجاوز رقم الإصدار يدوياً (اختياري — اتركه فارغاً للتلقائي من GitHub):")
        lbl_v.setStyleSheet("font-size: 12.2px; font-weight: 700; color: #CBD5E1; background: transparent;")
        self.cfg_ver_input = QLineEdit()
        self.cfg_ver_input.setPlaceholderText("تلقائي من GitHub — أو مثال: 2.2.0")
        self.cfg_ver_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        form_grid.addWidget(lbl_v, 2, 0)
        form_grid.addWidget(self.cfg_ver_input, 3, 0)

        lbl_b = QLabel("رقم البناء الأحدث (Latest Build — اختياري):")
        lbl_b.setStyleSheet("font-size: 12.2px; font-weight: 700; color: #CBD5E1; background: transparent;")
        self.cfg_build_input = QLineEdit()
        self.cfg_build_input.setPlaceholderText("تلقائي — أو مثال: 4")
        self.cfg_build_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        form_grid.addWidget(lbl_b, 2, 1)
        form_grid.addWidget(self.cfg_build_input, 3, 1)

        # Row 4-5: Arabic & English release notes
        lbl_nar = QLabel("ملاحظات التحديث بالعربية (تظهر للمستخدم في نافذة التحديث):")
        lbl_nar.setStyleSheet("font-size: 12.2px; font-weight: 700; color: #CBD5E1; background: transparent;")
        self.cfg_notes_ar = QPlainTextEdit()
        self.cfg_notes_ar.setMinimumHeight(88)
        self.cfg_notes_ar.setMaximumHeight(115)
        self.cfg_notes_ar.setPlaceholderText("• تحسينات في السرعة...\n• إصلاحات مهمة...")
        form_grid.addWidget(lbl_nar, 4, 0)
        form_grid.addWidget(self.cfg_notes_ar, 5, 0)

        lbl_nen = QLabel("Release Notes (English):")
        lbl_nen.setStyleSheet("font-size: 12.2px; font-weight: 700; color: #CBD5E1; background: transparent;")
        self.cfg_notes_en = QPlainTextEdit()
        self.cfg_notes_en.setMinimumHeight(88)
        self.cfg_notes_en.setMaximumHeight(115)
        self.cfg_notes_en.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        self.cfg_notes_en.setPlaceholderText("• Performance improvements...\n• Bug fixes...")
        form_grid.addWidget(lbl_nen, 4, 1)
        form_grid.addWidget(self.cfg_notes_en, 5, 1)

        # Row 6-7: Custom APK URL
        lbl_apk = QLabel("رابط APK مخصص (اختياري — اتركه فارغاً للاختيار الذكي 64/32-bit من GitHub Releases):")
        lbl_apk.setStyleSheet("font-size: 12.2px; font-weight: 700; color: #CBD5E1; background: transparent;")
        self.cfg_apk_input = QLineEdit()
        self.cfg_apk_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        self.cfg_apk_input.setPlaceholderText("اتركه فارغاً للتحميل الذكي التلقائي حسب معمارية الهاتف")
        form_grid.addWidget(lbl_apk, 6, 0, 1, 2)
        form_grid.addWidget(self.cfg_apk_input, 7, 0, 1, 2)

        c_lay.addLayout(form_grid)

        actions_row = QHBoxLayout()
        actions_row.setSpacing(12)
        self.save_cfg_btn = QPushButton("حفظ الإعدادات السحابية الآن")
        self.save_cfg_btn.setProperty("class", "successBtn")
        self.save_cfg_btn.setIcon(make_icon("save", "#FFFFFF", 16))
        self.save_cfg_btn.setIconSize(QSize(16, 16))
        self.save_cfg_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.save_cfg_btn.clicked.connect(self._save_remote_config)
        actions_row.addWidget(self.save_cfg_btn)

        self.cfg_feedback_lbl = QLabel("")
        self.cfg_feedback_lbl.setStyleSheet("font-size: 12.2px; font-weight: 700; background: transparent;")
        actions_row.addWidget(self.cfg_feedback_lbl, 1)
        c_lay.addLayout(actions_row)

        lay.addWidget(cfg_card)
        lay.addStretch()
        return _wrap_scroll(page)

    def _update_force_label(self, is_forced: bool) -> None:
        if is_forced:
            self.cfg_force_lbl.setText("تحديث إجباري — يُلزم المستخدم بالتحديث قبل المتابعة")
            self.cfg_force_lbl.setStyleSheet("color: #FBBF24; font-size: 12.2px; font-weight: 800; background: transparent;")
        else:
            self.cfg_force_lbl.setText("تحديث اختياري (يمكن للمستخدم التأجيل)")
            self.cfg_force_lbl.setStyleSheet("color: #6EE7B7; font-size: 12.2px; font-weight: 700; background: transparent;")

    # --------------------- Page 5: Connection & Settings ---------------------

    def _build_settings_page(self) -> QScrollArea:
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(22, 18, 22, 26)
        lay.setSpacing(16)

        conn_card, c_lay = _make_card(
            "إعدادات الاتصال بسيرفر Cloudflare",
            "تُحفظ محلياً فقط على جهازك في AppData ولا تُرفع أبداً إلى GitHub",
        )

        l1 = QLabel("رابط Cloudflare Worker API:")
        l1.setStyleSheet("font-size: 12.2px; font-weight: 700; color: #CBD5E1; background: transparent;")
        c_lay.addWidget(l1)
        self.set_url_input = QLineEdit(self._settings.worker_url)
        self.set_url_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        c_lay.addWidget(self.set_url_input)

        l2 = QLabel("كلمة مرور الإدارة (ADMIN_PASSWORD):")
        l2.setStyleSheet("font-size: 12.2px; font-weight: 700; color: #CBD5E1; background: transparent;")
        c_lay.addWidget(l2)
        pw_row = QHBoxLayout()
        pw_row.setSpacing(8)
        self.set_pw_input = QLineEdit(self._settings.admin_password)
        self.set_pw_input.setEchoMode(QLineEdit.EchoMode.Password)
        self.set_pw_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        pw_row.addWidget(self.set_pw_input, 1)
        self.set_pw_toggle = QPushButton("إظهار")
        self.set_pw_toggle.setFixedWidth(74)
        self.set_pw_toggle.setCursor(Qt.CursorShape.PointingHandCursor)
        self.set_pw_toggle.clicked.connect(self._toggle_settings_pw)
        pw_row.addWidget(self.set_pw_toggle)
        c_lay.addLayout(pw_row)

        # Animated toggle row for Remember Password
        rem_box = QFrame()
        rem_box.setObjectName("ToggleRowBox")
        r_lay = QHBoxLayout(rem_box)
        r_lay.setContentsMargins(13, 9, 13, 9)
        r_lay.setSpacing(12)
        self.set_remember_sw = AnimatedToggleSwitch(checked=self._settings.remember_password)
        r_lay.addWidget(self.set_remember_sw)
        r_lbl = QLabel("تذكّر كلمة المرور محلياً على هذا الجهاز لتسجيل الدخول التلقائي")
        r_lbl.setStyleSheet("color: #CBD5E1; font-size: 12.2px; font-weight: 700; background: transparent;")
        r_lay.addWidget(r_lbl, 1)
        c_lay.addWidget(rem_box)

        l3 = QLabel("معدل التحديث التلقائي للوحة:")
        l3.setStyleSheet("font-size: 12.2px; font-weight: 700; color: #CBD5E1; background: transparent;")
        c_lay.addWidget(l3)
        self.set_refresh_combo = QComboBox()
        for label, sec in [
            ("إيقاف التحديث التلقائي (يدوي فقط)", 0),
            ("كل 30 ثانية", 30),
            ("كل دقيقة (موصى به)", 60),
            ("كل 3 دقائق", 180),
            ("كل 5 دقائق", 300),
        ]:
            self.set_refresh_combo.addItem(label, sec)
        idx = self.set_refresh_combo.findData(self._settings.auto_refresh_seconds)
        self.set_refresh_combo.setCurrentIndex(idx if idx >= 0 else 2)
        c_lay.addWidget(self.set_refresh_combo)

        btn_row = QHBoxLayout()
        save_conn_btn = QPushButton("حفظ واختبار الاتصال")
        save_conn_btn.setProperty("class", "primaryBtn")
        save_conn_btn.setIcon(make_icon("shield", "#FFFFFF", 16))
        save_conn_btn.setIconSize(QSize(16, 16))
        save_conn_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        save_conn_btn.clicked.connect(self._save_local_settings)
        btn_row.addWidget(save_conn_btn)
        btn_row.addStretch()
        c_lay.addLayout(btn_row)
        lay.addWidget(conn_card)

        # Quick Link Tiles Card (2x2 Grid)
        links_card, l_lay = _make_card(
            "روابط إدارة سحابية سريعة",
            "افتح لوحة Cloudflare لإدارة مفاتيح Gemini المشفّرة أو تابع بناءات GitHub Actions",
        )
        grid = QGridLayout()
        grid.setSpacing(12)
        quick_links = [
            ("globe", "#38BDF8", "لوحة الويب المباشرة (/admin)", f"{self._settings.worker_url}/admin"),
            ("shield", "#10B981", "Cloudflare Dashboard (الأسرار و D1)", "https://dash.cloudflare.com/"),
            ("rocket", "#A855F7", "GitHub Releases (ملفات APK)", "https://github.com/Ahmedemaddx/PromptCraft-Gemini-Android/releases"),
            ("layers", "#F59E0B", "GitHub Actions (بناءات الأندرويد)", "https://github.com/Ahmedemaddx/PromptCraft-Gemini-Android/actions"),
        ]
        for i, (ico, col, title, url) in enumerate(quick_links):
            tile = QPushButton(f"  {title}")
            tile.setProperty("class", "linkTile")
            tile.setIcon(make_icon(ico, col, 18))
            tile.setIconSize(QSize(18, 18))
            tile.setCursor(Qt.CursorShape.PointingHandCursor)
            tile.clicked.connect(lambda checked=False, u=url: webbrowser.open(u))
            grid.addWidget(tile, i // 2, i % 2)
        l_lay.addLayout(grid)
        lay.addWidget(links_card)

        lay.addStretch()
        return _wrap_scroll(page)

    # ===================== Navigation & Auth =====================

    def _switch_page(self, index: int) -> None:
        self.stack.setCurrentIndex(index)
        self.header_title.setText(self._page_titles[index])
        for i, btn in enumerate(self._nav_buttons):
            btn.set_active(i == index)

    def _bootstrap_connection(self) -> None:
        if not self._settings.admin_password:
            self._prompt_login()
        else:
            self.refresh_data()

    def _prompt_login(self, error_text: str = "") -> None:
        dlg = LoginDialog(self._settings, error_text=error_text, parent=self)
        if dlg.exec() == QDialog.DialogCode.Accepted:
            self._settings = dlg.result_settings(self._settings)
            save_settings(self._settings)
            self.set_url_input.setText(self._settings.worker_url)
            self.set_pw_input.setText(self._settings.admin_password)
            self.set_remember_sw.setChecked(self._settings.remember_password, animate=False)
            self.refresh_data()
        else:
            self.sidebar_pulse.set_color("#F59E0B")
            self.sidebar_status_lbl.setText("بانتظار تسجيل الدخول")
            self.sidebar_status_lbl.setStyleSheet("color: #FBBF24; font-size: 12px; font-weight: 800; background: transparent;")

    def _apply_auto_refresh_timer(self) -> None:
        sec = self._settings.auto_refresh_seconds
        if sec > 0:
            self._refresh_timer.start(sec * 1000)
            self.auto_refresh_lbl.setText(f"تحديث تلقائي: {sec}ث")
        else:
            self._refresh_timer.stop()
            self.auto_refresh_lbl.setText("تحديث يدوي")

    # ===================== Live Data Fetching =====================

    def refresh_data(self) -> None:
        if not self._settings.admin_password:
            self._prompt_login()
            return
        if self._stats_worker is not None and self._stats_worker.isRunning():
            return

        self.refresh_btn.setEnabled(False)
        self.refresh_btn.setText("جاري التحديث...")
        self.sidebar_pulse.set_color("#38BDF8")
        self.sidebar_status_lbl.setText("جاري المزامنة...")
        self.sidebar_status_lbl.setStyleSheet("color: #7DD3FC; font-size: 12px; font-weight: 800; background: transparent;")

        worker = StatsWorker(self._settings.worker_url, self._settings.admin_password, self)
        worker.loaded.connect(self._on_stats_loaded)
        worker.failed.connect(self._on_stats_failed)
        worker.finished.connect(self._on_stats_finished)
        self._stats_worker = worker
        worker.start()

    def _on_stats_finished(self) -> None:
        self.refresh_btn.setEnabled(True)
        self.refresh_btn.setText("تحديث البيانات")

    def _on_stats_failed(self, msg: str, status_code: int) -> None:
        self.sidebar_pulse.set_color("#EF4444")
        self.sidebar_status_lbl.setText("تعذّر الاتصال بالسحابة")
        self.sidebar_status_lbl.setStyleSheet("color: #FCA5A5; font-size: 12px; font-weight: 800; background: transparent;")
        self.header_sub.setText(f"خطأ في الاتصال: {msg}")
        self.hero_banner.update_meta(keys_count=0, daily_limit=4, release_tag="", next_reset_utc_iso="", online=False)
        self.toast.show_message(f"تعذّر التحديث: {msg}", kind="error")
        if status_code == 401:
            self._prompt_login(error_text=msg)

    def _on_stats_loaded(self, data: dict[str, Any]) -> None:
        self._last_data = data
        now_str = datetime.now().strftime("%I:%M:%S %p")
        host = self._settings.worker_url.replace("https://", "").replace("http://", "")
        self.title_bar.host_lbl.setText(host)
        self.header_sub.setText(f"متصل بسيرفر Cloudflare Edge · آخر تحديث: {now_str}")

        self.sidebar_pulse.set_color("#10B981")
        self.sidebar_status_lbl.setText("متصل بالسحابة (Live)")
        self.sidebar_status_lbl.setStyleSheet("color: #6EE7B7; font-size: 12px; font-weight: 800; background: transparent;")

        keys_cnt = int(data.get("configured_keys_count", 0) or 0)
        p_day = str(data.get("pacific_day", "-"))
        cfg = data.get("config") or {}
        try:
            limit_val = int(cfg.get("daily_free_limit") or data.get("default_daily_limit") or 4)
        except Exception:
            limit_val = 4

        live_rel = data.get("live_release") or {}
        rel_tag = str(live_rel.get("tag_name") or "").strip()

        self.sidebar_keys_lbl.setText(f"المفاتيح المفعّلة: {keys_cnt} · الحصة: {limit_val}/يوم")
        self.sidebar_day_lbl.setText(f"يوم الحصة (PT): {p_day}")
        self.sidebar_sync_lbl.setText(f"آخر مزامنة: {now_str}")

        self.hero_banner.update_meta(
            keys_count=keys_cnt,
            daily_limit=limit_val,
            release_tag=rel_tag,
            next_reset_utc_iso=str(data.get("next_reset_utc") or ""),
            online=True,
        )

        # Populate Hero KPIs + Sparklines + Secondary Tiles
        s = data.get("summary") or {}
        total_dev = int(s.get("total_devices", 0) or 0)
        dau = int(s.get("dau", 0) or 0)
        wau = int(s.get("wau", 0) or 0)
        mau = int(s.get("mau", 0) or 0)
        ext = int(s.get("total_extracts", 0) or 0)
        fus = int(s.get("total_fusions", 0) or 0)
        ref = int(s.get("total_refines", 0) or 0)
        pk = int(s.get("personal_key_users", 0) or 0)
        new24 = int(s.get("new_last_24h", 0) or 0)
        t_ext = int(s.get("today_extracts", 0) or 0)
        t_fus = int(s.get("today_fusions", 0) or 0)
        t_ref = int(s.get("today_refines", 0) or 0)

        daily = data.get("daily_series") or []
        sp_active = [float(d.get("active_devices", 0) or 0) for d in daily]
        sp_ext = [float(d.get("extract_count", d.get("extracts", 0)) or 0) for d in daily]
        sp_fus = [float(d.get("fusion_count", d.get("fusions", 0)) or 0) for d in daily]

        self.kpi_total.set_data(total_dev, f"+{new24:,} جديد آخر 24 ساعة", sp_active)
        self.kpi_dau.set_data(dau, f"يوم PT: {p_day}", sp_active)
        self.kpi_extracts.set_data(ext, f"توليدات اليوم: +{t_ext:,}", sp_ext)
        self.kpi_fusions.set_data(fus, f"دمج اليوم: +{t_fus:,}", sp_fus)

        self.tile_wau.set_value(wau, "آخر 7 أيام")
        self.tile_mau.set_value(mau, "آخر 30 يوماً")
        self.tile_refines.set_value(ref, f"اليوم: +{t_ref:,}")
        pk_pct = int(round((pk / max(1, total_dev)) * 100)) if total_dev else 0
        self.tile_personal.set_value(pk, f"{pk_pct}% من الإجمالي")

        # Update Sidebar live pills
        if len(self._nav_buttons) >= 4:
            self._nav_buttons[2].set_badge(f"{total_dev:,}" if total_dev else "")
            self._nav_buttons[3].set_badge(f"v{rel_tag}" if rel_tag else "")

        # 14-Day Interactive Chart
        self.activity_chart.set_data(daily)

        # Countries, Cities, ABI, Versions, Models, Android SDKs
        countries_raw = data.get("countries") or []
        countries_items = [
            (format_country_ar(str(c.get("country", "XX"))), int(c.get("cnt", 0) or 0))
            for c in countries_raw
        ]
        self.ov_countries_donut.set_items(countries_items, total_override=total_dev)
        self.geo_countries_bars.set_items(countries_items, total_override=total_dev)

        cities_raw = data.get("cities") or []
        cities_items = [
            (
                f"{c.get('city', '')} · {format_country_name_only(str(c.get('country', 'XX')))}",
                int(c.get("cnt", 0) or 0),
            )
            for c in cities_raw
        ]
        self.geo_cities_bars.set_items(cities_items)

        self.geo_tile_countries.set_value(len(countries_items), "دولة")
        self.geo_tile_cities.set_value(len(cities_items), "مدينة")
        if countries_items:
            top_name, top_cnt = countries_items[0]
            self.geo_tile_top_country.set_value(top_cnt, top_name)
        else:
            self.geo_tile_top_country.set_value(0, "لا بيانات بعد")

        abis_raw = data.get("abi_breakdown") or []
        abi_items = [
            (format_abi_label(str(a.get("abi", ""))), int(a.get("cnt", 0) or 0))
            for a in abis_raw
        ]
        self.ov_abi_donut.set_items(abi_items, total_override=total_dev)

        vers_raw = data.get("app_versions") or []
        ver_items = [
            (f"v{v.get('app_version', '?')}  (بناء #{v.get('build_number', 0)})", int(v.get("cnt", 0) or 0))
            for v in vers_raw
        ]
        self.ov_versions_list.set_items(ver_items, total_override=total_dev)

        models_raw = data.get("device_models") or []
        self.geo_models_bars.set_items([
            (str(m.get("device_model") or "غير معروف"), int(m.get("cnt", 0) or 0))
            for m in models_raw
        ])

        sdks_raw = data.get("android_versions") or []
        self.geo_sdk_bars.set_items([
            (format_android_version(x.get("android_sdk")), int(x.get("cnt", 0) or 0))
            for x in sdks_raw
        ])

        # Devices Table & Country Filter
        self._all_devices = data.get("recent_devices") or []
        prev_country = self.dev_country_filter.currentData() or ""
        self.dev_country_filter.blockSignals(True)
        self.dev_country_filter.clear()
        self.dev_country_filter.addItem("كل الدول", "")
        seen_c: set[str] = set()
        for c in countries_raw:
            code = str(c.get("country", "XX")).upper()
            if code not in seen_c:
                seen_c.add(code)
                self.dev_country_filter.addItem(format_country_ar(code), code)
        restore_idx = self.dev_country_filter.findData(prev_country)
        self.dev_country_filter.setCurrentIndex(restore_idx if restore_idx >= 0 else 0)
        self.dev_country_filter.blockSignals(False)
        self._apply_device_filters()

        # Remote Control & Release APK Chips
        while self.release_chips_row.count():
            child = self.release_chips_row.takeAt(0)
            w = child.widget()
            if w is not None:
                w.hide()
                w.setParent(None)
                w.deleteLater()

        if rel_tag:
            self.live_release_title.setText(f"أحدث إصدار حي على GitHub Releases:  v{rel_tag}")
            assets = live_rel.get("assets") or []
            if assets:
                for a in assets:
                    name = str(a.get("name") or "")
                    mb = format_mb(a.get("size", 0))
                    if "arm64" in name:
                        chip = PillBadge(f"64-bit · {mb}", "#7DD3FC", "rgba(56,189,248,0.16)", "rgba(56,189,248,0.40)")
                    elif "armeabi" in name:
                        chip = PillBadge(f"32-bit · {mb}", "#FCD34D", "rgba(245,158,11,0.16)", "rgba(245,158,11,0.40)")
                    else:
                        chip = PillBadge(f"Universal · {mb}", "#C4B5FD", "rgba(139,92,246,0.16)", "rgba(139,92,246,0.40)")
                    self.release_chips_row.addWidget(chip)
            else:
                self.release_chips_row.addWidget(
                    PillBadge("جاهز للتحميل التلقائي", "#6EE7B7", "rgba(16,185,129,0.16)", "rgba(16,185,129,0.40)")
                )
            self.release_chips_row.addStretch()
        else:
            self.live_release_title.setText("لم يتم اكتشاف Release عام على GitHub حالياً")
            self.release_chips_row.addWidget(
                PillBadge("يمكنك تعيين الرابط يدوياً بالأسفل", "#FCD34D", "rgba(245,158,11,0.16)", "rgba(245,158,11,0.40)")
            )
            self.release_chips_row.addStretch()

        self.cfg_limit_spin.setValue(max(1, min(50, limit_val)))
        is_forced = cfg.get("force_update") == "true"
        self.cfg_force_switch.setChecked(is_forced, animate=False)
        self._update_force_label(is_forced)
        self.cfg_ver_input.setText(str(cfg.get("latest_version") or ""))
        self.cfg_build_input.setText(str(cfg.get("latest_build") or ""))
        self.cfg_notes_ar.setPlainText(str(cfg.get("release_notes_ar") or ""))
        self.cfg_notes_en.setPlainText(str(cfg.get("release_notes_en") or ""))
        self.cfg_apk_input.setText(str(cfg.get("apk_universal_url") or ""))

    # ===================== Devices Filtering, Inspector & CSV =====================

    def _apply_device_filters(self) -> None:
        q = self.dev_search.text().strip().lower()
        c_code = str(self.dev_country_filter.currentData() or "").upper()
        abi_tok = str(self.dev_abi_filter.currentData() or "").lower()
        key_mode = str(self.dev_key_filter.currentData() or "")

        filtered: list[dict[str, Any]] = []
        for dev in self._all_devices:
            if c_code and str(dev.get("country", "")).upper() != c_code:
                continue
            if abi_tok and abi_tok not in str(dev.get("abi", "")).lower():
                continue
            uses_pk = bool(dev.get("uses_personal_key"))
            if key_mode == "personal" and not uses_pk:
                continue
            if key_mode == "free" and uses_pk:
                continue
            if q:
                hay = " ".join([
                    str(dev.get("device_model", "")),
                    str(dev.get("city", "")),
                    str(dev.get("country", "")),
                    str(dev.get("device_id", "")),
                    str(dev.get("app_version", "")),
                ]).lower()
                if q not in hay:
                    continue
            filtered.append(dev)

        self._filtered_devices = filtered
        self.dev_count_lbl.setText(
            f"عرض {len(filtered):,} من إجمالي {len(self._all_devices):,} جهاز (أحدث 100 جهاز نشط)"
        )

        tbl = self.devices_table
        tbl.setSortingEnabled(False)
        tbl.setRowCount(len(filtered))

        for row, dev in enumerate(filtered):
            model = str(dev.get("device_model") or "غير معروف")
            c_txt = format_country_ar(str(dev.get("country", "XX")))
            city = str(dev.get("city") or "").strip()
            geo = f"{c_txt} · {city}" if city else c_txt
            sdk_full = format_android_version(dev.get("android_sdk"))
            sdk_txt = sdk_full.split(" (")[0] if " (" in sdk_full else sdk_full
            raw_abi = str(dev.get("abi") or "").lower()
            ver_txt = f"v{dev.get('app_version') or '?'}"
            ext_n = int(dev.get("total_extracts", 0) or 0)
            uses_pk = bool(dev.get("uses_personal_key"))
            last_rel = format_relative_time_ar(str(dev.get("last_seen_at") or ""))

            # Col 0: Model (+ store full dev dict in UserRole)
            it_model = QTableWidgetItem(model)
            it_model.setData(Qt.ItemDataRole.UserRole, dev)
            it_model.setForeground(QColor("#FFFFFF"))
            tbl.setItem(row, 0, it_model)

            # Col 1: Geo
            tbl.setItem(row, 1, QTableWidgetItem(geo))

            # Col 2: Android SDK
            it_sdk = QTableWidgetItem(sdk_txt)
            it_sdk.setForeground(QColor("#CBD5E1"))
            tbl.setItem(row, 2, it_sdk)

            # Col 3: ABI PillBadge
            tbl.setItem(row, 3, QTableWidgetItem(""))
            if "arm64" in raw_abi:
                abi_pill = PillBadge("64-bit", "#7DD3FC", "rgba(56,189,248,0.14)", "rgba(56,189,248,0.36)")
            elif "armeabi" in raw_abi or "v7a" in raw_abi:
                abi_pill = PillBadge("32-bit", "#FCD34D", "rgba(245,158,11,0.14)", "rgba(245,158,11,0.38)")
            elif "x86" in raw_abi:
                abi_pill = PillBadge("x86", "#C4B5FD", "rgba(139,92,246,0.16)", "rgba(139,92,246,0.40)")
            else:
                abi_pill = PillBadge(raw_abi or "—", "#94A3B8", "rgba(148,163,184,0.12)", "rgba(148,163,184,0.28)")
            tbl.setCellWidget(row, 3, _make_pill_cell(abi_pill))

            # Col 4: Version PillBadge
            tbl.setItem(row, 4, QTableWidgetItem(""))
            ver_pill = PillBadge(ver_txt, "#C4B5FD", "rgba(99,102,241,0.16)", "rgba(99,102,241,0.42)")
            tbl.setCellWidget(row, 4, _make_pill_cell(ver_pill))

            # Col 5: Extracts count (numeric sort)
            it_ext = QTableWidgetItem()
            it_ext.setData(Qt.ItemDataRole.DisplayRole, ext_n)
            it_ext.setTextAlignment(Qt.AlignmentFlag.AlignCenter)
            it_ext.setForeground(QColor("#38BDF8"))
            tbl.setItem(row, 5, it_ext)

            # Col 6: Key Mode PillBadge
            tbl.setItem(row, 6, QTableWidgetItem(""))
            if uses_pk:
                key_pill = PillBadge("مفتاح خاص", "#6EE7B7", "rgba(16,185,129,0.15)", "rgba(16,185,129,0.40)")
            else:
                key_pill = PillBadge("حصة البرنامج", "#93C5FD", "rgba(59,130,246,0.14)", "rgba(59,130,246,0.36)")
            tbl.setCellWidget(row, 6, _make_pill_cell(key_pill))

            # Col 7: Last Seen
            it_last = QTableWidgetItem(last_rel)
            it_last.setForeground(QColor("#94A3B8"))
            tbl.setItem(row, 7, it_last)

        tbl.setSortingEnabled(True)

        if filtered:
            tbl.selectRow(0)
            self._populate_inspector(filtered[0])
        else:
            self._clear_inspector()

    def _on_device_selected(self) -> None:
        rows = self.devices_table.selectionModel().selectedRows()
        if not rows:
            return
        r = rows[0].row()
        item = self.devices_table.item(r, 0)
        if item is not None:
            dev = item.data(Qt.ItemDataRole.UserRole)
            if isinstance(dev, dict):
                self._populate_inspector(dev)

    def _populate_inspector(self, dev: dict[str, Any]) -> None:
        self._selected_device = dev
        model = str(dev.get("device_model") or "جهاز غير معروف")
        c_txt = format_country_ar(str(dev.get("country", "XX")))
        city = str(dev.get("city") or "").strip()
        self.insp_model.setText(model)
        self.insp_geo.setText(f"{c_txt} · {city}" if city else c_txt)

        raw_abi = str(dev.get("abi") or "").lower()
        if "arm64" in raw_abi:
            self.insp_abi_pill.setText("64-bit")
            self.insp_abi_pill.set_tone("#7DD3FC", "rgba(56,189,248,0.15)", "rgba(56,189,248,0.38)")
        elif "armeabi" in raw_abi or "v7a" in raw_abi:
            self.insp_abi_pill.setText("32-bit")
            self.insp_abi_pill.set_tone("#FCD34D", "rgba(245,158,11,0.15)", "rgba(245,158,11,0.38)")
        else:
            self.insp_abi_pill.setText(raw_abi or "—")
            self.insp_abi_pill.set_tone("#C4B5FD", "rgba(139,92,246,0.15)", "rgba(139,92,246,0.38)")

        self.insp_ver_pill.setText(f"v{dev.get('app_version') or '?'} (#{dev.get('build_number') or 0})")

        uses_pk = bool(dev.get("uses_personal_key"))
        if uses_pk:
            self.insp_key_pill.setText("مفتاح خاص")
            self.insp_key_pill.set_tone("#6EE7B7", "rgba(16,185,129,0.16)", "rgba(16,185,129,0.40)")
        else:
            self.insp_key_pill.setText("حصة البرنامج")
            self.insp_key_pill.set_tone("#93C5FD", "rgba(59,130,246,0.15)", "rgba(59,130,246,0.38)")

        self.insp_ext_val.setText(f"{int(dev.get('total_extracts', 0) or 0):,}")
        self.insp_fus_val.setText(f"{int(dev.get('total_fusions', 0) or 0):,}")
        self.insp_ref_val.setText(f"{int(dev.get('total_refines', 0) or 0):,}")

        self.insp_kv["android"].setText(format_android_version(dev.get("android_sdk")))
        lang_code = str(dev.get("app_lang") or "ar").lower()
        self.insp_kv["lang"].setText("العربية (AR)" if lang_code.startswith("ar") else f"English ({lang_code.upper()})")
        self.insp_kv["first"].setText(format_local_time(str(dev.get("first_seen_at") or "")))
        last_iso = str(dev.get("last_seen_at") or "")
        self.insp_kv["last"].setText(f"{format_relative_time_ar(last_iso)}")

        dev_id = str(dev.get("device_id") or "—")
        self.insp_id_lbl.setText(dev_id)
        self.copy_id_btn.setEnabled(bool(dev_id and dev_id != "—"))

    def _clear_inspector(self) -> None:
        self._selected_device = None
        self.insp_model.setText("لا توجد أجهزة مطابقة")
        self.insp_geo.setText("جرّب تغيير خيارات البحث أو الفلترة")
        self.insp_abi_pill.setText("—")
        self.insp_ver_pill.setText("—")
        self.insp_key_pill.setText("—")
        self.insp_ext_val.setText("0")
        self.insp_fus_val.setText("0")
        self.insp_ref_val.setText("0")
        for lbl in self.insp_kv.values():
            lbl.setText("—")
        self.insp_id_lbl.setText("—")
        self.copy_id_btn.setEnabled(False)

    def _copy_selected_device_id(self) -> None:
        if not self._selected_device:
            return
        dev_id = str(self._selected_device.get("device_id") or "")
        if not dev_id:
            return
        cb = QApplication.clipboard()
        if cb is not None:
            cb.setText(dev_id)
        self.toast.show_message("تم نسخ معرّف الجهاز إلى الحافظة", kind="ok")

    def _export_csv(self) -> None:
        if not self._filtered_devices:
            self.toast.show_message("لا توجد بيانات أجهزة لتصديرها حالياً", kind="info")
            return
        default_name = f"prompt_gemini_users_{datetime.now().strftime('%Y-%m-%d')}.csv"
        path, _ = QFileDialog.getSaveFileName(
            self,
            "حفظ تقرير المستخدمين (CSV)",
            default_name,
            "CSV Files (*.csv)",
        )
        if not path:
            return
        try:
            count = export_devices_csv(self._filtered_devices, path)
            self.toast.show_message(f"تم تصدير {count:,} جهاز بنجاح إلى ملف CSV", kind="ok")
        except Exception as e:
            self.toast.show_message(f"فشل التصدير: {e}", kind="error")

    # ===================== Remote Config Save =====================

    def _save_remote_config(self) -> None:
        if self._save_worker is not None and self._save_worker.isRunning():
            return

        payload = {
            "daily_free_limit": str(self.cfg_limit_spin.value()),
            "force_update": "true" if self.cfg_force_switch.isChecked() else "false",
            "latest_version": self.cfg_ver_input.text().strip(),
            "latest_build": self.cfg_build_input.text().strip(),
            "release_notes_ar": self.cfg_notes_ar.toPlainText().strip(),
            "release_notes_en": self.cfg_notes_en.toPlainText().strip(),
            "apk_universal_url": self.cfg_apk_input.text().strip(),
        }

        self.save_cfg_btn.setEnabled(False)
        self.save_cfg_btn.setText("جاري الحفظ...")
        self.cfg_feedback_lbl.setText("")

        worker = ConfigSaveWorker(
            self._settings.worker_url,
            self._settings.admin_password,
            payload,
            self,
        )
        worker.saved.connect(self._on_cfg_saved)
        worker.failed.connect(self._on_cfg_failed)
        worker.finished.connect(self._on_cfg_finished)
        self._save_worker = worker
        worker.start()

    def _on_cfg_finished(self) -> None:
        self.save_cfg_btn.setEnabled(True)
        self.save_cfg_btn.setText("حفظ الإعدادات السحابية الآن")

    def _on_cfg_saved(self) -> None:
        self.cfg_feedback_lbl.setStyleSheet("color: #34D399; font-size: 12.2px; font-weight: 800; background: transparent;")
        self.cfg_feedback_lbl.setText("تم الحفظ في السحابة بنجاح")
        self.toast.show_message("تم حفظ الإعدادات السحابية وستنعكس فوراً على جميع المستخدمين", kind="ok")
        self.refresh_data()

    def _on_cfg_failed(self, msg: str, status_code: int) -> None:
        self.cfg_feedback_lbl.setStyleSheet("color: #FCA5A5; font-size: 12.2px; font-weight: 800; background: transparent;")
        self.cfg_feedback_lbl.setText(f"فشل الحفظ: {msg}")
        self.toast.show_message(f"فشل الحفظ: {msg}", kind="error")
        if status_code == 401:
            self._prompt_login(error_text=msg)

    # ===================== Local Settings =====================

    def _toggle_settings_pw(self) -> None:
        hidden = self.set_pw_input.echoMode() == QLineEdit.EchoMode.Password
        self.set_pw_input.setEchoMode(
            QLineEdit.EchoMode.Normal if hidden else QLineEdit.EchoMode.Password
        )
        self.set_pw_toggle.setText("إخفاء" if hidden else "إظهار")

    def _save_local_settings(self) -> None:
        url = self.set_url_input.text().strip().rstrip("/") or DEFAULT_WORKER_URL
        pw = self.set_pw_input.text().strip()
        rem = self.set_remember_sw.isChecked()
        sec = int(self.set_refresh_combo.currentData() or 0)
        self._settings = AdminSettings(
            worker_url=url,
            admin_password=pw,
            remember_password=rem,
            auto_refresh_seconds=sec,
        )
        save_settings(self._settings)
        self._apply_auto_refresh_timer()
        self.toast.show_message("تم حفظ إعدادات الاتصال وجارٍ تحديث البيانات...", kind="info")
        self.refresh_data()

    @staticmethod
    def _repolish(widget: QWidget) -> None:
        widget.style().unpolish(widget)
        widget.style().polish(widget)

    def closeEvent(self, event) -> None:  # type: ignore[override]
        self._refresh_timer.stop()
        self.hero_banner._tick_timer.stop()
        self.hero_banner.pulse_dot._timer.stop()
        self.sidebar_pulse._timer.stop()
        for worker in (self._stats_worker, self._save_worker):
            if worker is not None and worker.isRunning():
                worker.wait(1500)
        super().closeEvent(event)
