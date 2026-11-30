"""Main PyQt6 Desktop Admin Console window for Prompt Gemini."""

from __future__ import annotations

import sys
import webbrowser
from datetime import datetime
from pathlib import Path
from typing import Any

from PyQt6.QtCore import Qt, QTimer
from PyQt6.QtGui import QColor, QIcon, QPixmap
from PyQt6.QtWidgets import (
    QAbstractItemView,
    QCheckBox,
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
from .charts import ActivityChartWidget, BreakdownBarList, KpiCard
from .config_store import AdminSettings, DEFAULT_WORKER_URL, load_settings, save_settings
from .formatters import (
    export_devices_csv,
    format_abi_label,
    format_android_version,
    format_country_ar,
    format_int,
    format_local_time,
    format_mb,
    format_relative_time_ar,
)


def _find_logo_path() -> Path | None:
    meipass = getattr(sys, "_MEIPASS", None)
    here = Path(__file__).resolve()
    candidates = [
        *( [Path(meipass) / "assets" / "branding" / "logo.png"] if meipass else [] ),
        here.parents[2] / "assets" / "branding" / "logo.png",
        here.parents[3] / "LOGO.png",
    ]
    for c in candidates:
        if c.exists():
            return c
    return None


def _make_card(title: str | None = None, subtitle: str | None = None) -> tuple[QFrame, QVBoxLayout]:
    frame = QFrame()
    frame.setProperty("class", "card")
    lay = QVBoxLayout(frame)
    lay.setContentsMargins(18, 16, 18, 16)
    lay.setSpacing(12)
    if title:
        header = QVBoxLayout()
        header.setSpacing(2)
        lbl = QLabel(title)
        lbl.setStyleSheet("font-size: 15px; font-weight: 800; color: #F8FAFC;")
        header.addWidget(lbl)
        if subtitle:
            sub = QLabel(subtitle)
            sub.setStyleSheet("font-size: 12px; color: #94A3B8;")
            header.addWidget(sub)
        lay.addLayout(header)
    return frame, lay


def _wrap_scroll(content: QWidget) -> QScrollArea:
    content.setObjectName("PageCanvas")
    scroll = QScrollArea()
    scroll.setWidgetResizable(True)
    scroll.setFrameShape(QFrame.Shape.NoFrame)
    scroll.viewport().setStyleSheet("background-color: #090D16;")
    scroll.setWidget(content)
    return scroll


class LoginDialog(QDialog):
    """Clean RTL login dialog when Admin Password is missing or rejected."""

    def __init__(self, settings: AdminSettings, error_text: str = "", parent=None) -> None:
        super().__init__(parent)
        self.setWindowTitle("تسجيل الدخول — لوحة تحكم Prompt Gemini")
        self.setLayoutDirection(Qt.LayoutDirection.RightToLeft)
        self.setFixedWidth(440)
        self.setModal(True)

        lay = QVBoxLayout(self)
        lay.setContentsMargins(24, 24, 24, 22)
        lay.setSpacing(14)

        brand = QHBoxLayout()
        brand.setSpacing(12)
        logo_lbl = QLabel("PG")
        logo_lbl.setFixedSize(46, 46)
        logo_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        logo_path = _find_logo_path()
        if logo_path:
            pix = QPixmap(str(logo_path)).scaled(
                44, 44, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation
            )
            logo_lbl.setPixmap(pix)
        else:
            logo_lbl.setStyleSheet(
                "background: qlineargradient(x1:0,y1:0,x2:1,y2:1,stop:0 #8B5CF6,stop:1 #0EA5E9);"
                "border-radius: 12px; font-size: 18px; font-weight: 900; color: white;"
            )
        brand.addWidget(logo_lbl)

        title_col = QVBoxLayout()
        title_col.setSpacing(2)
        t1 = QLabel("لوحة تحكم Prompt Gemini")
        t1.setStyleSheet("font-size: 17px; font-weight: 900; color: #F8FAFC;")
        t2 = QLabel("ByteAhmed · Cloudflare Workers + D1")
        t2.setStyleSheet("font-size: 12px; color: #94A3B8;")
        title_col.addWidget(t1)
        title_col.addWidget(t2)
        brand.addLayout(title_col)
        brand.addStretch()
        lay.addLayout(brand)

        if error_text:
            err_lbl = QLabel(error_text)
            err_lbl.setWordWrap(True)
            err_lbl.setStyleSheet(
                "background: #311015; color: #FCA5A5; border: 1px solid #B91C1C;"
                "border-radius: 10px; padding: 9px 12px; font-size: 12.5px; font-weight: 700;"
            )
            lay.addWidget(err_lbl)

        lbl_url = QLabel("رابط سيرفر Cloudflare Worker")
        lbl_url.setStyleSheet("font-size: 12px; font-weight: 700; color: #94A3B8;")
        lay.addWidget(lbl_url)
        self.url_input = QLineEdit(settings.worker_url or DEFAULT_WORKER_URL)
        self.url_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        lay.addWidget(self.url_input)

        lbl_pw = QLabel("كلمة مرور الإدارة (ADMIN_PASSWORD)")
        lbl_pw.setStyleSheet("font-size: 12px; font-weight: 700; color: #94A3B8;")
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
        self.toggle_btn.clicked.connect(self._toggle_pw)
        pw_row.addWidget(self.toggle_btn)
        lay.addLayout(pw_row)

        self.remember_chk = QCheckBox("حفظ كلمة المرور بأمان على هذا الجهاز")
        self.remember_chk.setChecked(settings.remember_password)
        lay.addWidget(self.remember_chk)

        btn_row = QHBoxLayout()
        btn_row.setSpacing(10)
        login_btn = QPushButton("دخول ومتابعة البيانات")
        login_btn.setProperty("class", "primaryBtn")
        login_btn.setDefault(True)
        login_btn.clicked.connect(self._on_submit)
        btn_row.addWidget(login_btn, 1)

        cancel_btn = QPushButton("إغلاق")
        cancel_btn.clicked.connect(self.reject)
        btn_row.addWidget(cancel_btn)
        lay.addLayout(btn_row)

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
            remember_password=self.remember_chk.isChecked(),
            auto_refresh_seconds=base.auto_refresh_seconds,
        )


class AdminMainWindow(QMainWindow):
    """Full-featured PyQt6 Arabic RTL Desktop Analytics & Remote Control Console."""

    def __init__(self) -> None:
        super().__init__()
        self.setWindowTitle("Prompt Gemini — لوحة متابعة المستخدمين والتحكم السحابي")
        self.setLayoutDirection(Qt.LayoutDirection.RightToLeft)
        self.resize(1320, 840)
        self.setMinimumSize(1020, 680)

        logo_path = _find_logo_path()
        if logo_path:
            self.setWindowIcon(QIcon(str(logo_path)))

        self._settings: AdminSettings = load_settings()
        self._last_data: dict[str, Any] = {}
        self._all_devices: list[dict[str, Any]] = []
        self._filtered_devices: list[dict[str, Any]] = []
        self._stats_worker: StatsWorker | None = None
        self._save_worker: ConfigSaveWorker | None = None
        self._nav_buttons: list[QPushButton] = []

        self._refresh_timer = QTimer(self)
        self._refresh_timer.timeout.connect(self.refresh_data)

        self._build_ui(logo_path)
        self._apply_auto_refresh_timer()

        # Defer initial auth / fetch until event loop starts cleanly
        QTimer.singleShot(120, self._bootstrap_connection)

    # ===================== UI Construction =====================

    def _build_ui(self, logo_path: Path | None) -> None:
        central = QWidget()
        self.setCentralWidget(central)
        outer = QHBoxLayout(central)
        outer.setContentsMargins(0, 0, 0, 0)
        outer.setSpacing(0)

        # Right-side RTL Navigation Sidebar
        sidebar = self._build_sidebar(logo_path)
        outer.addWidget(sidebar)

        # Main Content Area (Top Header + Stacked Pages)
        right_col = QWidget()
        right_lay = QVBoxLayout(right_col)
        right_lay.setContentsMargins(0, 0, 0, 0)
        right_lay.setSpacing(0)

        right_lay.addWidget(self._build_header())

        self.stack = QStackedWidget()
        self.stack.addWidget(self._build_overview_page())
        self.stack.addWidget(self._build_geo_page())
        self.stack.addWidget(self._build_devices_page())
        self.stack.addWidget(self._build_control_page())
        self.stack.addWidget(self._build_settings_page())
        right_lay.addWidget(self.stack, 1)

        outer.addWidget(right_col, 1)
        self._switch_page(0)

    def _build_sidebar(self, logo_path: Path | None) -> QFrame:
        sidebar = QFrame()
        sidebar.setObjectName("SidebarFrame")
        sidebar.setFixedWidth(252)

        lay = QVBoxLayout(sidebar)
        lay.setContentsMargins(14, 18, 14, 16)
        lay.setSpacing(8)

        # Brand Header
        brand_row = QHBoxLayout()
        brand_row.setSpacing(10)
        logo_lbl = QLabel("PG")
        logo_lbl.setFixedSize(44, 44)
        logo_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        if logo_path:
            pix = QPixmap(str(logo_path)).scaled(
                42, 42, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation
            )
            logo_lbl.setPixmap(pix)
        else:
            logo_lbl.setStyleSheet(
                "background: qlineargradient(x1:0,y1:0,x2:1,y2:1,stop:0 #8B5CF6,stop:1 #0EA5E9);"
                "border-radius: 12px; font-size: 17px; font-weight: 900; color: white;"
            )
        brand_row.addWidget(logo_lbl)

        b_txt = QVBoxLayout()
        b_txt.setSpacing(1)
        b_title = QLabel("Prompt Gemini")
        b_title.setStyleSheet("font-size: 16px; font-weight: 900; color: #F8FAFC;")
        b_sub = QLabel("لوحة الإدارة · ByteAhmed")
        b_sub.setStyleSheet("font-size: 11.5px; color: #94A3B8; font-weight: 600;")
        b_txt.addWidget(b_title)
        b_txt.addWidget(b_sub)
        brand_row.addLayout(b_txt)
        brand_row.addStretch()
        lay.addLayout(brand_row)

        sep = QFrame()
        sep.setFrameShape(QFrame.Shape.HLine)
        sep.setStyleSheet("background-color: #1F2D45; max-height: 1px; margin: 8px 0;")
        lay.addWidget(sep)

        nav_items = [
            ("📊   نظرة عامة", "نظرة عامة والإحصائيات الحية"),
            ("🌍   الدول والمدن", "التوزيع الجغرافي للمستخدمين"),
            ("📱   الأجهزة والمستخدمون", "سجل الأجهزة النشطة والبحث"),
            ("🚀   التحديثات والتحكم", "التحكم عن بُعد والتحديث المباشر"),
            ("⚙️   الاتصال والإعدادات", "إعدادات السيرفر والربط السحابي"),
        ]
        self._page_titles = [t for _, t in nav_items]

        for idx, (label, _) in enumerate(nav_items):
            btn = QPushButton(label)
            btn.setProperty("class", "navBtn")
            btn.setCursor(Qt.CursorShape.PointingHandCursor)
            btn.clicked.connect(lambda checked=False, i=idx: self._switch_page(i))
            self._nav_buttons.append(btn)
            lay.addWidget(btn)

        lay.addStretch()

        # Live Cloud Status Box at bottom of sidebar
        status_box, s_lay = _make_card()
        s_lay.setContentsMargins(12, 12, 12, 12)
        s_lay.setSpacing(7)

        self.sidebar_status_pill = QLabel("⏳  جاري الاتصال...")
        self.sidebar_status_pill.setProperty("class", "pillBlue")
        self.sidebar_status_pill.setAlignment(Qt.AlignmentFlag.AlignCenter)
        s_lay.addWidget(self.sidebar_status_pill)

        self.sidebar_keys_lbl = QLabel("المفاتيح السحابية: —")
        self.sidebar_keys_lbl.setStyleSheet("font-size: 12px; color: #CBD5E1; font-weight: 700;")
        s_lay.addWidget(self.sidebar_keys_lbl)

        self.sidebar_day_lbl = QLabel("يوم الحصة (PT): —")
        self.sidebar_day_lbl.setStyleSheet("font-size: 11.5px; color: #94A3B8;")
        s_lay.addWidget(self.sidebar_day_lbl)

        self.sidebar_release_lbl = QLabel("أحدث إصدار حي: —")
        self.sidebar_release_lbl.setStyleSheet("font-size: 11.5px; color: #38BDF8; font-weight: 700;")
        s_lay.addWidget(self.sidebar_release_lbl)

        lay.addWidget(status_box)
        return sidebar

    def _build_header(self) -> QFrame:
        bar = QFrame()
        bar.setObjectName("HeaderBar")
        bar.setFixedHeight(66)
        lay = QHBoxLayout(bar)
        lay.setContentsMargins(22, 0, 22, 0)
        lay.setSpacing(12)

        title_col = QVBoxLayout()
        title_col.setSpacing(1)
        self.header_title = QLabel("نظرة عامة والإحصائيات الحية")
        self.header_title.setStyleSheet("font-size: 17px; font-weight: 900; color: #F8FAFC;")
        self.header_sub = QLabel("Cloudflare Workers + D1 · تحديث فوري")
        self.header_sub.setStyleSheet("font-size: 11.5px; color: #94A3B8;")
        title_col.addWidget(self.header_title)
        title_col.addWidget(self.header_sub)
        lay.addLayout(title_col)

        lay.addStretch()

        self.auto_refresh_pill = QLabel("تحديث تلقائي: 60ث")
        self.auto_refresh_pill.setProperty("class", "pillBlue")
        self.auto_refresh_pill.setFixedHeight(32)
        self.auto_refresh_pill.setAlignment(Qt.AlignmentFlag.AlignCenter)
        lay.addWidget(self.auto_refresh_pill)

        self.refresh_btn = QPushButton("↻  تحديث البيانات")
        self.refresh_btn.setProperty("class", "primaryBtn")
        self.refresh_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.refresh_btn.clicked.connect(self.refresh_data)
        lay.addWidget(self.refresh_btn)

        return bar

    # --------------------- Page 1: Overview ---------------------

    def _build_overview_page(self) -> QScrollArea:
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(22, 18, 22, 24)
        lay.setSpacing(16)

        # 8 KPI Cards (2 rows x 4 cols)
        grid = QGridLayout()
        grid.setSpacing(12)

        self.kpi_total = KpiCard("إجمالي المستخدمين", "أجهزة فريدة مسجّلة", "#3B82F6", "👥")
        self.kpi_dau = KpiCard("نشط اليوم (DAU)", "بتوقيت المحيط الهادئ", "#0EA5E9", "⚡")
        self.kpi_wau = KpiCard("نشط آخر 7 أيام", "Weekly Active", "#8B5CF6", "📅")
        self.kpi_mau = KpiCard("نشط آخر 30 يوماً", "Monthly Active", "#10B981", "📈")

        self.kpi_extracts = KpiCard("استخراج البرومبت", "اليوم: 0", "#38BDF8", "✨")
        self.kpi_fusions = KpiCard("دمج الهوية (صورتين)", "اليوم: 0", "#A78BFA", "🎭")
        self.kpi_refines = KpiCard("تحسينات البرومبت", "اليوم: 0", "#F59E0B", "🪄")
        self.kpi_personal = KpiCard("مستخدمو المفتاح الخاص", "0% من المستخدمين", "#10B981", "🔑")

        cards = [
            self.kpi_total, self.kpi_dau, self.kpi_wau, self.kpi_mau,
            self.kpi_extracts, self.kpi_fusions, self.kpi_refines, self.kpi_personal,
        ]
        for idx, c in enumerate(cards):
            grid.addWidget(c, idx // 4, idx % 4)
        lay.addLayout(grid)

        # 14-day Interactive Chart Card
        chart_card, chart_lay = _make_card(
            "النشاط اليومي خلال آخر 14 يوماً",
            "مرّر المؤشر فوق أي يوم لعرض التفاصيل الدقيقة للنشاط والتوليدات",
        )
        self.activity_chart = ActivityChartWidget()
        chart_lay.addWidget(self.activity_chart)
        lay.addWidget(chart_card)

        # 3-Column Breakdown Row
        row3 = QHBoxLayout()
        row3.setSpacing(14)

        c_card, c_lay = _make_card("أعلى الدول استخداماً")
        self.ov_countries_list = BreakdownBarList(start_hex="#3B82F6", end_hex="#0EA5E9")
        c_lay.addWidget(self.ov_countries_list)
        row3.addWidget(c_card, 1)

        a_card, a_lay = _make_card("معمارية الهواتف (64-bit / 32-bit)")
        self.ov_abi_list = BreakdownBarList(start_hex="#8B5CF6", end_hex="#3B82F6")
        a_lay.addWidget(self.ov_abi_list)
        row3.addWidget(a_card, 1)

        v_card, v_lay = _make_card("إصدارات التطبيق المثبّتة")
        self.ov_versions_list = BreakdownBarList(start_hex="#10B981", end_hex="#0EA5E9")
        v_lay.addWidget(self.ov_versions_list)
        row3.addWidget(v_card, 1)

        lay.addLayout(row3)
        lay.addStretch()
        return _wrap_scroll(page)

    # --------------------- Page 2: Geo Analytics ---------------------

    def _build_geo_page(self) -> QScrollArea:
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(22, 18, 22, 24)
        lay.setSpacing(16)

        row = QHBoxLayout()
        row.setSpacing(16)

        countries_card, c_lay = _make_card(
            "توزيع المستخدمين حسب الدولة",
            "يُكتشف تلقائياً عبر شبكة Cloudflare Edge بدون جمع بيانات شخصية",
        )
        self.geo_countries_bars = BreakdownBarList(start_hex="#3B82F6", end_hex="#0EA5E9")
        c_lay.addWidget(self.geo_countries_bars)
        row.addWidget(countries_card, 1)

        cities_card, ci_lay = _make_card(
            "أكثر المدن نشاطاً",
            "أعلى 25 مدينة على مستوى العالم",
        )
        self.geo_cities_bars = BreakdownBarList(
            empty_text="ستظهر المدن هنا فور اتصال المستخدمين",
            start_hex="#8B5CF6",
            end_hex="#EC4899",
        )
        ci_lay.addWidget(self.geo_cities_bars)
        row.addWidget(cities_card, 1)

        lay.addLayout(row)

        # Hardware / OS Breakdown Row
        row2 = QHBoxLayout()
        row2.setSpacing(16)

        models_card, m_lay = _make_card("أكثر موديلات الهواتف شيوعاً")
        self.geo_models_bars = BreakdownBarList(start_hex="#10B981", end_hex="#3B82F6")
        m_lay.addWidget(self.geo_models_bars)
        row2.addWidget(models_card, 1)

        sdk_card, sdk_lay = _make_card("إصدارات نظام Android")
        self.geo_sdk_bars = BreakdownBarList(start_hex="#F59E0B", end_hex="#EF4444")
        sdk_lay.addWidget(self.geo_sdk_bars)
        row2.addWidget(sdk_card, 1)

        lay.addLayout(row2)
        lay.addStretch()
        return _wrap_scroll(page)

    # --------------------- Page 3: Devices & Users ---------------------

    def _build_devices_page(self) -> QWidget:
        page = QWidget()
        page.setObjectName("PageCanvas")
        lay = QVBoxLayout(page)
        lay.setContentsMargins(22, 18, 22, 18)
        lay.setSpacing(12)

        # Filter Toolbar Card
        toolbar_card, t_lay = _make_card()
        t_lay.setContentsMargins(14, 12, 14, 12)
        f_row = QHBoxLayout()
        f_row.setSpacing(10)

        self.dev_search = QLineEdit()
        self.dev_search.setPlaceholderText("🔍  ابحث بالموديل أو المدينة أو معرّف الجهاز...")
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
        self.dev_key_filter.addItem("حصة البرنامج (4/يوم)", "free")
        self.dev_key_filter.addItem("مفتاح شخصي", "personal")
        self.dev_key_filter.currentIndexChanged.connect(self._apply_device_filters)
        f_row.addWidget(self.dev_key_filter, 1)

        export_btn = QPushButton("⬇  تصدير CSV")
        export_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        export_btn.clicked.connect(self._export_csv)
        f_row.addWidget(export_btn)

        t_lay.addLayout(f_row)

        self.dev_count_lbl = QLabel("عرض 0 جهاز")
        self.dev_count_lbl.setStyleSheet("color: #94A3B8; font-size: 12px; font-weight: 700;")
        t_lay.addWidget(self.dev_count_lbl)

        lay.addWidget(toolbar_card)

        # Live Devices Table
        self.devices_table = QTableWidget(0, 9)
        self.devices_table.setHorizontalHeaderLabels([
            "موديل الهاتف",
            "الدولة / المدينة",
            "نظام Android",
            "المعمارية",
            "إصدار التطبيق",
            "الاستخراج",
            "الدمج",
            "وضع المفتاح",
            "آخر نشاط",
        ])
        self.devices_table.setAlternatingRowColors(True)
        self.devices_table.setEditTriggers(QAbstractItemView.EditTrigger.NoEditTriggers)
        self.devices_table.setSelectionBehavior(QAbstractItemView.SelectionBehavior.SelectRows)
        self.devices_table.setSortingEnabled(True)
        self.devices_table.verticalHeader().setVisible(False)
        hdr = self.devices_table.horizontalHeader()
        hdr.setSectionResizeMode(QHeaderView.ResizeMode.Interactive)
        hdr.setStretchLastSection(True)
        self.devices_table.setColumnWidth(0, 180)
        self.devices_table.setColumnWidth(1, 185)
        self.devices_table.setColumnWidth(2, 140)
        self.devices_table.setColumnWidth(3, 145)
        self.devices_table.setColumnWidth(4, 110)
        self.devices_table.setColumnWidth(5, 80)
        self.devices_table.setColumnWidth(6, 75)
        self.devices_table.setColumnWidth(7, 115)

        lay.addWidget(self.devices_table, 1)
        return page

    # --------------------- Page 4: Remote Control & Updates ---------------------

    def _build_control_page(self) -> QScrollArea:
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(22, 18, 22, 24)
        lay.setSpacing(16)

        # Live GitHub Release Banner
        rel_card = QFrame()
        rel_card.setProperty("class", "infoBanner")
        rel_lay = QHBoxLayout(rel_card)
        rel_lay.setContentsMargins(16, 14, 16, 14)
        rel_lay.setSpacing(12)

        rel_txt_col = QVBoxLayout()
        rel_txt_col.setSpacing(3)
        self.live_release_title = QLabel("أحدث إصدار منشور على GitHub Releases: جاري الفحص...")
        self.live_release_title.setStyleSheet("font-size: 14px; font-weight: 800; color: #93C5FD;")
        self.live_release_assets = QLabel("سيتم توزيع النسخة المناسبة لكل جهاز (64-bit / 32-bit / Universal) تلقائياً.")
        self.live_release_assets.setStyleSheet("font-size: 12px; color: #CBD5E1;")
        self.live_release_assets.setWordWrap(True)
        rel_txt_col.addWidget(self.live_release_title)
        rel_txt_col.addWidget(self.live_release_assets)
        rel_lay.addLayout(rel_txt_col, 1)

        open_gh_btn = QPushButton("فتح GitHub Releases ↗")
        open_gh_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        open_gh_btn.clicked.connect(
            lambda: webbrowser.open("https://github.com/Ahmedemaddx/PromptCraft-Gemini-Android/releases")
        )
        rel_lay.addWidget(open_gh_btn)
        lay.addWidget(rel_card)

        # Remote Config Form Card
        cfg_card, c_lay = _make_card(
            "التحكم السحابي الفوري في التطبيق",
            "أي تعديل تحفظه هنا ينعكس فوراً على جميع هواتف المستخدمين دون إعادة بناء التطبيق أو الـ Worker",
        )

        form_grid = QGridLayout()
        form_grid.setSpacing(10)

        # Row 0: Daily Quota + Force Update
        lbl_q = QLabel("الحصة اليومية المجانية للبرنامج (عدد الصور/يوم):")
        lbl_q.setStyleSheet("font-size: 12.5px; font-weight: 700; color: #CBD5E1;")
        self.cfg_limit_spin = QSpinBox()
        self.cfg_limit_spin.setRange(1, 50)
        self.cfg_limit_spin.setValue(4)
        form_grid.addWidget(lbl_q, 0, 0)
        form_grid.addWidget(self.cfg_limit_spin, 1, 0)

        lbl_f = QLabel("تحديث إجباري للمستخدمين (Force Update):")
        lbl_f.setStyleSheet("font-size: 12.5px; font-weight: 700; color: #CBD5E1;")
        self.cfg_force_combo = QComboBox()
        self.cfg_force_combo.addItem("لا — تحديث اختياري (يمكن للمستخدم التأجيل)", "false")
        self.cfg_force_combo.addItem("نعم — تحديث إجباري (يُلزم المستخدم بالتحديث)", "true")
        form_grid.addWidget(lbl_f, 0, 1)
        form_grid.addWidget(self.cfg_force_combo, 1, 1)

        # Row 2: Manual version + build overrides
        lbl_v = QLabel("تجاوز رقم الإصدار يدوياً (اختياري — اتركه فارغاً للقراءة التلقائية من GitHub):")
        lbl_v.setStyleSheet("font-size: 12.5px; font-weight: 700; color: #CBD5E1;")
        self.cfg_ver_input = QLineEdit()
        self.cfg_ver_input.setPlaceholderText("اتركه فارغاً للتلقائي — أو مثال: 2.2.0")
        self.cfg_ver_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        form_grid.addWidget(lbl_v, 2, 0)
        form_grid.addWidget(self.cfg_ver_input, 3, 0)

        lbl_b = QLabel("رقم البناء الأحدث (Latest Build Number — اختياري):")
        lbl_b.setStyleSheet("font-size: 12.5px; font-weight: 700; color: #CBD5E1;")
        self.cfg_build_input = QLineEdit()
        self.cfg_build_input.setPlaceholderText("اتركه فارغاً للتلقائي — أو مثال: 4")
        self.cfg_build_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        form_grid.addWidget(lbl_b, 2, 1)
        form_grid.addWidget(self.cfg_build_input, 3, 1)

        # Row 4: Arabic & English release notes
        lbl_nar = QLabel("ملاحظات التحديث بالعربية (تظهر للمستخدم داخل نافذة التحديث):")
        lbl_nar.setStyleSheet("font-size: 12.5px; font-weight: 700; color: #CBD5E1;")
        self.cfg_notes_ar = QPlainTextEdit()
        self.cfg_notes_ar.setMinimumHeight(82)
        self.cfg_notes_ar.setMaximumHeight(110)
        self.cfg_notes_ar.setPlaceholderText("• تحسينات في السرعة...\n• إصلاحات مهمة...")
        form_grid.addWidget(lbl_nar, 4, 0)
        form_grid.addWidget(self.cfg_notes_ar, 5, 0)

        lbl_nen = QLabel("Release Notes (English):")
        lbl_nen.setStyleSheet("font-size: 12.5px; font-weight: 700; color: #CBD5E1;")
        self.cfg_notes_en = QPlainTextEdit()
        self.cfg_notes_en.setMinimumHeight(82)
        self.cfg_notes_en.setMaximumHeight(110)
        self.cfg_notes_en.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        self.cfg_notes_en.setPlaceholderText("• Performance improvements...\n• Bug fixes...")
        form_grid.addWidget(lbl_nen, 4, 1)
        form_grid.addWidget(self.cfg_notes_en, 5, 1)

        # Row 6: Custom APK URL
        lbl_apk = QLabel("رابط APK مخصص (اختياري — اتركه فارغاً لاختيار ARM64/32-bit تلقائياً من GitHub Releases):")
        lbl_apk.setStyleSheet("font-size: 12.5px; font-weight: 700; color: #CBD5E1;")
        self.cfg_apk_input = QLineEdit()
        self.cfg_apk_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        self.cfg_apk_input.setPlaceholderText("اتركه فارغاً للتحميل الذكي التلقائي من GitHub Releases")
        form_grid.addWidget(lbl_apk, 6, 0, 1, 2)
        form_grid.addWidget(self.cfg_apk_input, 7, 0, 1, 2)

        c_lay.addLayout(form_grid)

        actions_row = QHBoxLayout()
        actions_row.setSpacing(10)
        self.save_cfg_btn = QPushButton("💾  حفظ الإعدادات السحابية الآن")
        self.save_cfg_btn.setProperty("class", "successBtn")
        self.save_cfg_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.save_cfg_btn.clicked.connect(self._save_remote_config)
        actions_row.addWidget(self.save_cfg_btn)

        self.cfg_feedback_lbl = QLabel("")
        self.cfg_feedback_lbl.setStyleSheet("font-size: 12.5px; font-weight: 700;")
        actions_row.addWidget(self.cfg_feedback_lbl, 1)
        c_lay.addLayout(actions_row)

        lay.addWidget(cfg_card)
        lay.addStretch()
        return _wrap_scroll(page)

    # --------------------- Page 5: Connection & Settings ---------------------

    def _build_settings_page(self) -> QScrollArea:
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(22, 18, 22, 24)
        lay.setSpacing(16)

        conn_card, c_lay = _make_card(
            "إعدادات الاتصال بسيرفر Cloudflare",
            "تُحفظ محلياً فقط على جهازك في مجلد AppData ولا تُشارك مع أي جهة",
        )

        l1 = QLabel("رابط Cloudflare Worker API:")
        l1.setStyleSheet("font-size: 12.5px; font-weight: 700; color: #CBD5E1;")
        c_lay.addWidget(l1)
        self.set_url_input = QLineEdit(self._settings.worker_url)
        self.set_url_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        c_lay.addWidget(self.set_url_input)

        l2 = QLabel("كلمة مرور الإدارة (ADMIN_PASSWORD):")
        l2.setStyleSheet("font-size: 12.5px; font-weight: 700; color: #CBD5E1;")
        c_lay.addWidget(l2)
        pw_row = QHBoxLayout()
        self.set_pw_input = QLineEdit(self._settings.admin_password)
        self.set_pw_input.setEchoMode(QLineEdit.EchoMode.Password)
        self.set_pw_input.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        pw_row.addWidget(self.set_pw_input, 1)
        self.set_pw_toggle = QPushButton("إظهار")
        self.set_pw_toggle.setFixedWidth(72)
        self.set_pw_toggle.clicked.connect(self._toggle_settings_pw)
        pw_row.addWidget(self.set_pw_toggle)
        c_lay.addLayout(pw_row)

        self.set_remember_chk = QCheckBox("تذكّر كلمة المرور على هذا الجهاز تلقائياً")
        self.set_remember_chk.setChecked(self._settings.remember_password)
        c_lay.addWidget(self.set_remember_chk)

        l3 = QLabel("معدل التحديث التلقائي للوحة:")
        l3.setStyleSheet("font-size: 12.5px; font-weight: 700; color: #CBD5E1;")
        c_lay.addWidget(l3)
        self.set_refresh_combo = QComboBox()
        refresh_opts = [
            ("إيقاف التحديث التلقائي (يدوي فقط)", 0),
            ("كل 30 ثانية", 30),
            ("كل دقيقة (موصى به)", 60),
            ("كل 3 دقائق", 180),
            ("كل 5 دقائق", 300),
        ]
        for label, sec in refresh_opts:
            self.set_refresh_combo.addItem(label, sec)
        idx = self.set_refresh_combo.findData(self._settings.auto_refresh_seconds)
        self.set_refresh_combo.setCurrentIndex(idx if idx >= 0 else 2)
        c_lay.addWidget(self.set_refresh_combo)

        btn_row = QHBoxLayout()
        save_conn_btn = QPushButton("حفظ واختبار الاتصال")
        save_conn_btn.setProperty("class", "primaryBtn")
        save_conn_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        save_conn_btn.clicked.connect(self._save_local_settings)
        btn_row.addWidget(save_conn_btn)
        btn_row.addStretch()
        c_lay.addLayout(btn_row)
        lay.addWidget(conn_card)

        # Quick External Links Card
        links_card, l_lay = _make_card(
            "روابط إدارة سريعة",
            "افتح لوحة Cloudflare لإدارة مفاتيح Gemini الـ 3 أو تغيير كلمة المرور",
        )
        links_row = QHBoxLayout()
        links_row.setSpacing(10)

        for text, url in [
            ("🌐  لوحة الويب (/admin)", f"{self._settings.worker_url}/admin"),
            ("☁️  Cloudflare Dashboard", "https://dash.cloudflare.com/"),
            ("📦  GitHub Releases", "https://github.com/Ahmedemaddx/PromptCraft-Gemini-Android/releases"),
            ("⚙️  GitHub Actions", "https://github.com/Ahmedemaddx/PromptCraft-Gemini-Android/actions"),
        ]:
            b = QPushButton(text)
            b.setCursor(Qt.CursorShape.PointingHandCursor)
            b.clicked.connect(lambda checked=False, u=url: webbrowser.open(u))
            links_row.addWidget(b)
        l_lay.addLayout(links_row)
        lay.addWidget(links_card)

        lay.addStretch()
        return _wrap_scroll(page)

    # ===================== Navigation & Auth =====================

    def _switch_page(self, index: int) -> None:
        self.stack.setCurrentIndex(index)
        self.header_title.setText(self._page_titles[index])
        for i, btn in enumerate(self._nav_buttons):
            btn.setProperty("active", "true" if i == index else "false")
            btn.style().unpolish(btn)
            btn.style().polish(btn)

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
            self.set_remember_chk.setChecked(self._settings.remember_password)
            self.refresh_data()
        else:
            self.sidebar_status_pill.setText("🔒  بانتظار تسجيل الدخول")
            self.sidebar_status_pill.setProperty("class", "pillWarn")
            self.sidebar_status_pill.style().unpolish(self.sidebar_status_pill)
            self.sidebar_status_pill.style().polish(self.sidebar_status_pill)

    def _apply_auto_refresh_timer(self) -> None:
        sec = self._settings.auto_refresh_seconds
        if sec > 0:
            self._refresh_timer.start(sec * 1000)
            self.auto_refresh_pill.setText(f"تحديث تلقائي: {sec}ث")
        else:
            self._refresh_timer.stop()
            self.auto_refresh_pill.setText("تحديث يدوي")

    # ===================== Live Data Fetching =====================

    def refresh_data(self) -> None:
        if not self._settings.admin_password:
            self._prompt_login()
            return
        if self._stats_worker is not None and self._stats_worker.isRunning():
            return

        self.refresh_btn.setEnabled(False)
        self.refresh_btn.setText("⏳  جاري التحديث...")
        self.sidebar_status_pill.setText("⏳  جاري المزامنة...")
        self.sidebar_status_pill.setProperty("class", "pillBlue")
        self._repolish(self.sidebar_status_pill)

        worker = StatsWorker(self._settings.worker_url, self._settings.admin_password, self)
        worker.loaded.connect(self._on_stats_loaded)
        worker.failed.connect(self._on_stats_failed)
        worker.finished.connect(self._on_stats_finished)
        self._stats_worker = worker
        worker.start()

    def _on_stats_finished(self) -> None:
        self.refresh_btn.setEnabled(True)
        self.refresh_btn.setText("↻  تحديث البيانات")

    def _on_stats_failed(self, msg: str, status_code: int) -> None:
        self.sidebar_status_pill.setText("⚠️  تعذّر الاتصال")
        self.sidebar_status_pill.setProperty("class", "pillDanger")
        self._repolish(self.sidebar_status_pill)
        self.header_sub.setText(f"خطأ في الاتصال: {msg}")
        if status_code == 401:
            self._prompt_login(error_text=msg)

    def _on_stats_loaded(self, data: dict[str, Any]) -> None:
        self._last_data = data
        now_str = datetime.now().strftime("%I:%M:%S %p")
        self.header_sub.setText(f"متصل بسيرفر Cloudflare · آخر تحديث: {now_str}")

        self.sidebar_status_pill.setText("●  متصل بالسحابة")
        self.sidebar_status_pill.setProperty("class", "pillOk")
        self._repolish(self.sidebar_status_pill)

        keys_cnt = int(data.get("configured_keys_count", 0) or 0)
        p_day = str(data.get("pacific_day", "-"))
        self.sidebar_keys_lbl.setText(f"المفاتيح السحابية المفعّلة: {keys_cnt}")
        self.sidebar_day_lbl.setText(f"يوم الحصة (PT): {p_day}")

        live_rel = data.get("live_release") or {}
        rel_tag = str(live_rel.get("tag_name") or "").strip()
        self.sidebar_release_lbl.setText(
            f"أحدث إصدار حي: v{rel_tag}" if rel_tag else "أحدث إصدار حي: غير متاح"
        )

        # Populate KPIs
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

        self.kpi_total.set_value(format_int(total_dev), f"+{new24:,} مستخدم جديد آخر 24 ساعة")
        self.kpi_dau.set_value(format_int(dau), f"يوم PT: {p_day}")
        self.kpi_wau.set_value(format_int(wau), "نشط خلال آخر 7 أيام")
        self.kpi_mau.set_value(format_int(mau), "نشط خلال آخر 30 يوماً")

        self.kpi_extracts.set_value(format_int(ext), f"اليوم: +{t_ext:,}")
        self.kpi_fusions.set_value(format_int(fus), f"اليوم: +{t_fus:,}")
        self.kpi_refines.set_value(format_int(ref), f"اليوم: +{t_ref:,}")
        pk_pct = int(round((pk / max(1, total_dev)) * 100)) if total_dev else 0
        self.kpi_personal.set_value(format_int(pk), f"{pk_pct}% يستخدمون مفتاحهم الخاص")

        # 14-Day Chart
        self.activity_chart.set_data(data.get("daily_series") or [])

        # Breakdowns (Overview + Geo)
        countries_raw = data.get("countries") or []
        countries_items = [
            (format_country_ar(str(c.get("country", "XX"))), int(c.get("cnt", 0) or 0))
            for c in countries_raw
        ]
        self.ov_countries_list.set_items(countries_items[:6], total_override=total_dev)
        self.geo_countries_bars.set_items(countries_items, total_override=total_dev)

        cities_raw = data.get("cities") or []
        cities_items = [
            (
                f"{format_country_ar(str(c.get('country', 'XX'))).split(' ')[0]}  {c.get('city', '')}",
                int(c.get("cnt", 0) or 0),
            )
            for c in cities_raw
        ]
        self.geo_cities_bars.set_items(cities_items)

        abis_raw = data.get("abi_breakdown") or []
        abi_items = [
            (format_abi_label(str(a.get("abi", ""))), int(a.get("cnt", 0) or 0))
            for a in abis_raw
        ]
        self.ov_abi_list.set_items(abi_items, total_override=total_dev)

        vers_raw = data.get("app_versions") or []
        ver_items = [
            (
                f"v{v.get('app_version', '?')}  (بناء #{v.get('build_number', 0)})",
                int(v.get("cnt", 0) or 0),
            )
            for v in vers_raw
        ]
        self.ov_versions_list.set_items(ver_items, total_override=total_dev)

        models_raw = data.get("device_models") or []
        model_items = [
            (str(m.get("device_model") or "غير معروف"), int(m.get("cnt", 0) or 0))
            for m in models_raw
        ]
        self.geo_models_bars.set_items(model_items)

        sdks_raw = data.get("android_versions") or []
        sdk_items = [
            (format_android_version(x.get("android_sdk")), int(x.get("cnt", 0) or 0))
            for x in sdks_raw
        ]
        self.geo_sdk_bars.set_items(sdk_items)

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

        # Remote Control & Live Release Banner
        if rel_tag:
            assets = live_rel.get("assets") or []
            asset_summary = "  ·  ".join(
                f"{a.get('name', '')} ({format_mb(a.get('size', 0))})" for a in assets
            )
            self.live_release_title.setText(f"✅  أحدث إصدار حي على GitHub Releases:  v{rel_tag}")
            self.live_release_assets.setText(
                asset_summary or "الإصدار منشور وجاهز للتحميل التلقائي."
            )
        else:
            self.live_release_title.setText("ℹ️  لم يتم اكتشاف Release عام على GitHub حالياً")
            self.live_release_assets.setText(
                "يمكنك تحديد الإصدار ورابط الـ APK يدوياً من الحقول بالأسفل."
            )

        cfg = data.get("config") or {}
        try:
            limit_val = int(cfg.get("daily_free_limit") or data.get("default_daily_limit") or 4)
        except Exception:
            limit_val = 4
        self.cfg_limit_spin.setValue(max(1, min(50, limit_val)))
        self.cfg_force_combo.setCurrentIndex(1 if cfg.get("force_update") == "true" else 0)
        self.cfg_ver_input.setText(str(cfg.get("latest_version") or ""))
        self.cfg_build_input.setText(str(cfg.get("latest_build") or ""))
        self.cfg_notes_ar.setPlainText(str(cfg.get("release_notes_ar") or ""))
        self.cfg_notes_en.setPlainText(str(cfg.get("release_notes_en") or ""))
        self.cfg_apk_input.setText(str(cfg.get("apk_universal_url") or ""))

    # ===================== Devices Filtering & CSV =====================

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

            sdk_txt = format_android_version(dev.get("android_sdk"))
            abi_txt = format_abi_label(str(dev.get("abi") or ""))
            ver_txt = f"v{dev.get('app_version') or '?'} (#{dev.get('build_number') or 0})"
            ext_n = int(dev.get("total_extracts", 0) or 0)
            fus_n = int(dev.get("total_fusions", 0) or 0)
            uses_pk = bool(dev.get("uses_personal_key"))
            key_txt = "🔑 مفتاح خاص" if uses_pk else "✨ حصة البرنامج"
            last_iso = str(dev.get("last_seen_at") or "")
            last_rel = format_relative_time_ar(last_iso)

            vals: list[Any] = [model, geo, sdk_txt, abi_txt, ver_txt, ext_n, fus_n, key_txt, last_rel]
            for col, val in enumerate(vals):
                item = QTableWidgetItem()
                if col in (5, 6):
                    item.setData(Qt.ItemDataRole.DisplayRole, int(val))
                    item.setTextAlignment(Qt.AlignmentFlag.AlignCenter)
                else:
                    item.setText(str(val))
                if col == 7:
                    item.setForeground(QColor("#34D399" if uses_pk else "#93C5FD"))
                if col == 8:
                    item.setToolTip(
                        f"آخر ظهور: {format_local_time(last_iso)}\n"
                        f"أول ظهور: {format_local_time(str(dev.get('first_seen_at') or ''))}\n"
                        f"معرّف الجهاز: {dev.get('device_id', '')}"
                    )
                tbl.setItem(row, col, item)
        tbl.setSortingEnabled(True)

    def _export_csv(self) -> None:
        if not self._filtered_devices:
            QMessageBox.information(self, "تصدير CSV", "لا توجد بيانات أجهزة لتصديرها حالياً.")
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
            QMessageBox.information(
                self,
                "تم التصدير بنجاح",
                f"تم تصدير {count:,} جهاز بنجاح إلى:\n{path}",
            )
        except Exception as e:
            QMessageBox.critical(self, "خطأ في التصدير", str(e))

    # ===================== Remote Config Save =====================

    def _save_remote_config(self) -> None:
        if self._save_worker is not None and self._save_worker.isRunning():
            return

        payload = {
            "daily_free_limit": str(self.cfg_limit_spin.value()),
            "force_update": str(self.cfg_force_combo.currentData() or "false"),
            "latest_version": self.cfg_ver_input.text().strip(),
            "latest_build": self.cfg_build_input.text().strip(),
            "release_notes_ar": self.cfg_notes_ar.toPlainText().strip(),
            "release_notes_en": self.cfg_notes_en.toPlainText().strip(),
            "apk_universal_url": self.cfg_apk_input.text().strip(),
        }

        self.save_cfg_btn.setEnabled(False)
        self.save_cfg_btn.setText("⏳  جاري الحفظ...")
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
        self.save_cfg_btn.setText("💾  حفظ الإعدادات السحابية الآن")

    def _on_cfg_saved(self) -> None:
        self.cfg_feedback_lbl.setStyleSheet("color: #34D399; font-size: 12.5px; font-weight: 800;")
        self.cfg_feedback_lbl.setText("✅  تم حفظ الإعدادات السحابية بنجاح وستنعكس فوراً على جميع المستخدمين!")
        self.refresh_data()

    def _on_cfg_failed(self, msg: str, status_code: int) -> None:
        self.cfg_feedback_lbl.setStyleSheet("color: #FCA5A5; font-size: 12.5px; font-weight: 800;")
        self.cfg_feedback_lbl.setText(f"❌  فشل الحفظ: {msg}")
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
        rem = self.set_remember_chk.isChecked()
        sec = int(self.set_refresh_combo.currentData() or 0)
        self._settings = AdminSettings(
            worker_url=url,
            admin_password=pw,
            remember_password=rem,
            auto_refresh_seconds=sec,
        )
        save_settings(self._settings)
        self._apply_auto_refresh_timer()
        self.refresh_data()
        QMessageBox.information(self, "تم الحفظ", "تم حفظ إعدادات الاتصال وجارٍ تحديث البيانات الآن.")

    @staticmethod
    def _repolish(widget: QWidget) -> None:
        widget.style().unpolish(widget)
        widget.style().polish(widget)

    def closeEvent(self, event) -> None:  # type: ignore[override]
        self._refresh_timer.stop()
        for worker in (self._stats_worker, self._save_worker):
            if worker is not None and worker.isRunning():
                worker.wait(1500)
        super().closeEvent(event)
