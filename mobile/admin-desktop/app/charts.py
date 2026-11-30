"""Ultra-modern QPainter analytics components: Sparkline KPI cards, Dual Area/Bar chart, Donut ring, Progress lists."""

from __future__ import annotations

import math
from datetime import date, timedelta
from typing import Any

from PyQt6.QtCore import QEasingCurve, QPointF, QRectF, Qt, QVariantAnimation
from PyQt6.QtGui import (
    QBrush,
    QColor,
    QFont,
    QFontMetrics,
    QLinearGradient,
    QPainter,
    QPainterPath,
    QPen,
    QRadialGradient,
)
from PyQt6.QtWidgets import (
    QFrame,
    QHBoxLayout,
    QLabel,
    QSizePolicy,
    QVBoxLayout,
    QWidget,
)

from .icons import make_pixmap

DONUT_PALETTE = [
    "#38BDF8",  # Sky
    "#8B5CF6",  # Violet
    "#10B981",  # Emerald
    "#F59E0B",  # Amber
    "#EC4899",  # Pink
    "#6366F1",  # Indigo
]


def _smooth_bezier_path(points: list[QPointF], baseline_y: float) -> QPainterPath:
    """Builds a smooth, overshoot-clamped cubic Bezier curve through points."""
    path = QPainterPath()
    if not points:
        return path
    path.moveTo(points[0])
    if len(points) == 1:
        return path
    for i in range(len(points) - 1):
        p0 = points[i]
        p1 = points[i + 1]
        dx = (p1.x() - p0.x()) * 0.42
        c1 = QPointF(p0.x() + dx, min(baseline_y, p0.y()))
        c2 = QPointF(p1.x() - dx, min(baseline_y, p1.y()))
        path.cubicTo(c1, c2, p1)
    return path


class _SparklineCanvas(QWidget):
    """Minimal glowing Bezier sparkline rendered at the footer of a ModernKpiCard."""

    def __init__(self, accent_hex: str, parent: QWidget | None = None) -> None:
        super().__init__(parent)
        self._accent = QColor(accent_hex)
        self._values: list[float] = []
        self.setFixedHeight(34)
        self.setSizePolicy(QSizePolicy.Policy.Expanding, QSizePolicy.Policy.Fixed)

    def set_series(self, values: list[float]) -> None:
        self._values = [float(v) for v in values] if values else []
        self.update()

    def paintEvent(self, event) -> None:  # type: ignore[override]
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
        w, h = float(self.width()), float(self.height())
        pad_x = 4.0
        pad_top = 5.0
        pad_bot = 4.0
        plot_w = max(10.0, w - pad_x * 2)
        plot_h = max(8.0, h - pad_top - pad_bot)
        base_y = h - pad_bot

        vals = list(self._values)
        if not vals:
            vals = [0.0] * 10
        elif len(vals) < 10:
            vals = [0.0] * (10 - len(vals)) + vals

        max_v = max(vals)
        min_v = min(vals)
        span = max_v - min_v

        pts: list[QPointF] = []
        n = len(vals)
        for i, v in enumerate(vals):
            x = pad_x + (plot_w * i / max(1, n - 1))
            if span <= 0.0001:
                y = base_y - (plot_h * 0.22 if max_v == 0 else plot_h * 0.55)
            else:
                norm = (v - min_v) / span
                y = base_y - (norm * plot_h * 0.85 + plot_h * 0.08)
            pts.append(QPointF(x, y))

        curve = _smooth_bezier_path(pts, base_y)

        # Translucent vertical area fill
        fill_path = QPainterPath(curve)
        fill_path.lineTo(pts[-1].x(), base_y)
        fill_path.lineTo(pts[0].x(), base_y)
        fill_path.closeSubpath()

        fill_grad = QLinearGradient(0, pad_top, 0, base_y)
        c_top = QColor(self._accent)
        c_top.setAlpha(68)
        c_bot = QColor(self._accent)
        c_bot.setAlpha(0)
        fill_grad.setColorAt(0.0, c_top)
        fill_grad.setColorAt(1.0, c_bot)
        p.fillPath(fill_path, QBrush(fill_grad))

        # Subtle glow under-stroke
        glow_col = QColor(self._accent)
        glow_col.setAlpha(60)
        p.setPen(QPen(glow_col, 4.4, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap))
        p.drawPath(curve)

        # Crisp core line
        p.setPen(QPen(self._accent, 2.0, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap))
        p.drawPath(curve)

        # Glowing end point
        last = pts[-1]
        halo = QColor(self._accent)
        halo.setAlpha(95)
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(halo)
        p.drawEllipse(last, 5.0, 5.0)
        p.setBrush(QColor("#FFFFFF"))
        p.drawEllipse(last, 2.4, 2.4)


class ModernKpiCard(QWidget):
    """Glassmorphic hero KPI card with radial corner glow, vector squircle, count-up, and sparkline."""

    def __init__(
        self,
        title: str,
        hint: str = "",
        accent_hex: str = "#38BDF8",
        icon_name: str = "activity",
        parent: QWidget | None = None,
    ) -> None:
        super().__init__(parent)
        self._accent = QColor(accent_hex)
        self._accent_hex = accent_hex
        self._hovered = False
        self._current_num = 0
        self._target_num = 0

        self.setMinimumHeight(144)
        self.setSizePolicy(QSizePolicy.Policy.Expanding, QSizePolicy.Policy.Fixed)
        self.setAttribute(Qt.WidgetAttribute.WA_Hover, True)

        lay = QVBoxLayout(self)
        lay.setContentsMargins(18, 16, 18, 12)
        lay.setSpacing(6)

        # Top Row: Title + Value vs Vector Icon Squircle
        top_row = QHBoxLayout()
        top_row.setSpacing(10)

        txt_col = QVBoxLayout()
        txt_col.setSpacing(3)

        self.title_lbl = QLabel(title)
        self.title_lbl.setStyleSheet("color: #94A3B8; font-size: 12.5px; font-weight: 700; background: transparent;")
        txt_col.addWidget(self.title_lbl)

        self.value_lbl = QLabel("0")
        self.value_lbl.setStyleSheet("color: #FFFFFF; font-size: 28px; font-weight: 900; background: transparent;")
        txt_col.addWidget(self.value_lbl)

        top_row.addLayout(txt_col, 1)

        icon_box = QLabel()
        icon_box.setFixedSize(40, 40)
        icon_box.setAlignment(Qt.AlignmentFlag.AlignCenter)
        icon_box.setPixmap(make_pixmap(icon_name, accent_hex, 20, stroke=1.95))
        r, g, b, _ = self._accent.getRgb()
        icon_box.setStyleSheet(
            f"background-color: rgba({r},{g},{b},0.14);"
            f"border: 1px solid rgba({r},{g},{b},0.38);"
            "border-radius: 12px;"
        )
        top_row.addWidget(icon_box, 0, Qt.AlignmentFlag.AlignTop)
        lay.addLayout(top_row)

        # Hint pill row
        self.hint_lbl = QLabel(hint)
        self.hint_lbl.setStyleSheet(
            f"color: {accent_hex}; font-size: 11.5px; font-weight: 700; background: transparent;"
        )
        lay.addWidget(self.hint_lbl)

        # Embedded Sparkline
        self.sparkline = _SparklineCanvas(accent_hex)
        lay.addWidget(self.sparkline)

        self._anim = QVariantAnimation(self)
        self._anim.setDuration(420)
        self._anim.setEasingCurve(QEasingCurve.Type.OutCubic)
        self._anim.valueChanged.connect(self._on_anim_value)

    def _on_anim_value(self, val: Any) -> None:
        self._current_num = int(round(float(val)))
        self.value_lbl.setText(f"{self._current_num:,}")

    def set_data(
        self,
        value: int,
        hint: str | None = None,
        sparkline: list[float] | None = None,
        animate: bool = True,
    ) -> None:
        target = int(value or 0)
        if hint is not None:
            self.hint_lbl.setText(hint)
        if sparkline is not None:
            self.sparkline.set_series(sparkline)

        if animate and target != self._current_num:
            self._anim.stop()
            self._anim.setStartValue(float(self._current_num))
            self._anim.setEndValue(float(target))
            self._anim.start()
        else:
            self._anim.stop()
            self._current_num = target
            self.value_lbl.setText(f"{target:,}")
        self._target_num = target

    def enterEvent(self, event) -> None:  # type: ignore[override]
        self._hovered = True
        self.update()
        super().enterEvent(event)

    def leaveEvent(self, event) -> None:  # type: ignore[override]
        self._hovered = False
        self.update()
        super().leaveEvent(event)

    def paintEvent(self, event) -> None:  # type: ignore[override]
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
        rect = QRectF(0.5, 0.5, self.width() - 1, self.height() - 1)
        path = QPainterPath()
        path.addRoundedRect(rect, 18, 18)

        # Deep obsidian glass gradient
        bg = QLinearGradient(0, 0, 0, self.height())
        bg.setColorAt(0.0, QColor("#11192D" if self._hovered else "#0E1525"))
        bg.setColorAt(1.0, QColor("#0B1120"))
        p.fillPath(path, QBrush(bg))

        # Ambient radial glow clipped inside card
        p.save()
        p.setClipPath(path)
        glow_center = QPointF(self.width() * 0.14, self.height() * 0.16)
        glow = QRadialGradient(glow_center, max(self.width(), self.height()) * 0.72)
        c0 = QColor(self._accent)
        c0.setAlpha(46 if self._hovered else 28)
        c1 = QColor(self._accent)
        c1.setAlpha(0)
        glow.setColorAt(0.0, c0)
        glow.setColorAt(1.0, c1)
        p.fillRect(rect, QBrush(glow))
        p.restore()

        # Crisp border (illuminates gently on hover)
        border_col = QColor(self._accent) if self._hovered else QColor("#1B2740")
        if self._hovered:
            border_col.setAlpha(135)
        p.setPen(QPen(border_col, 1.1))
        p.drawPath(path)


class CompactMetricTile(QFrame):
    """Sleek secondary metric tile for WAU / MAU / Refines / Personal Keys."""

    def __init__(
        self,
        title: str,
        hint: str = "",
        accent_hex: str = "#8B5CF6",
        icon_name: str = "layers",
        parent: QWidget | None = None,
    ) -> None:
        super().__init__(parent)
        self.setProperty("class", "subMetricCard")
        self.setFixedHeight(78)

        lay = QHBoxLayout(self)
        lay.setContentsMargins(14, 12, 14, 12)
        lay.setSpacing(12)

        col = QColor(accent_hex)
        r, g, b, _ = col.getRgb()
        icon_lbl = QLabel()
        icon_lbl.setFixedSize(38, 38)
        icon_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        icon_lbl.setPixmap(make_pixmap(icon_name, accent_hex, 19))
        icon_lbl.setStyleSheet(
            f"background-color: rgba({r},{g},{b},0.14);"
            f"border: 1px solid rgba({r},{g},{b},0.35);"
            "border-radius: 11px;"
        )
        lay.addWidget(icon_lbl)

        txt_col = QVBoxLayout()
        txt_col.setSpacing(1)
        t_lbl = QLabel(title)
        t_lbl.setStyleSheet("color: #94A3B8; font-size: 11.8px; font-weight: 700; background: transparent;")
        txt_col.addWidget(t_lbl)

        val_row = QHBoxLayout()
        val_row.setSpacing(8)
        self.value_lbl = QLabel("0")
        self.value_lbl.setStyleSheet("color: #F8FAFC; font-size: 20px; font-weight: 900; background: transparent;")
        val_row.addWidget(self.value_lbl)

        self.hint_lbl = QLabel(hint)
        self.hint_lbl.setStyleSheet(
            f"color: {accent_hex}; font-size: 11px; font-weight: 700; background: transparent;"
        )
        val_row.addWidget(self.hint_lbl)
        val_row.addStretch()
        txt_col.addLayout(val_row)

        lay.addLayout(txt_col, 1)

    def set_value(self, value: int, hint: str | None = None) -> None:
        self.value_lbl.setText(f"{int(value or 0):,}")
        if hint is not None:
            self.hint_lbl.setText(hint)


class ModernActivityChart(QWidget):
    """Interactive 14-day dual-mode chart (Smooth Bezier Area Spline OR Grouped Rounded Bars)
    with vertical dashed hover crosshair & in-canvas floating glass tooltip."""

    SERIES = [
        ("extracts", "استخراج", "#38BDF8"),
        ("fusions", "دمج الهوية", "#A855F7"),
        ("active_devices", "أجهزة نشطة", "#10B981"),
    ]

    def __init__(self, parent: QWidget | None = None) -> None:
        super().__init__(parent)
        self._series: list[dict[str, Any]] = []
        self._mode: str = "area"  # "area" | "bar"
        self._hover_idx: int = -1
        self._x_centers: list[float] = []
        self.setMinimumHeight(255)
        self.setMouseTracking(True)
        self.setSizePolicy(QSizePolicy.Policy.Expanding, QSizePolicy.Policy.Fixed)

    def set_mode(self, mode: str) -> None:
        if mode in ("area", "bar") and mode != self._mode:
            self._mode = mode
            self.update()

    def set_data(self, daily_series: list[dict[str, Any]]) -> None:
        raw = list(daily_series or [])
        by_day: dict[str, dict[str, Any]] = {}
        latest_date: date | None = None
        for entry in raw:
            ds = str(entry.get("pacific_day") or entry.get("day") or "").strip()
            if not ds:
                continue
            normalized = {
                "day": ds[:10],
                "active_devices": int(entry.get("active_devices", 0) or 0),
                "extracts": int(entry.get("extract_count", entry.get("extracts", 0)) or 0),
                "fusions": int(entry.get("fusion_count", entry.get("fusions", 0)) or 0),
                "refines": int(entry.get("refine_count", entry.get("refines", 0)) or 0),
            }
            by_day[ds[:10]] = normalized
            try:
                parsed = date.fromisoformat(ds[:10])
                if latest_date is None or parsed > latest_date:
                    latest_date = parsed
            except Exception:
                pass

        if by_day and latest_date is not None:
            filled: list[dict[str, Any]] = []
            for offset in range(13, -1, -1):
                d_str = (latest_date - timedelta(days=offset)).isoformat()
                filled.append(
                    by_day.get(
                        d_str,
                        {
                            "day": d_str,
                            "active_devices": 0,
                            "extracts": 0,
                            "fusions": 0,
                            "refines": 0,
                        },
                    )
                )
            self._series = filled
        else:
            self._series = list(by_day.values())
        self._hover_idx = -1
        self.update()

    def mouseMoveEvent(self, event) -> None:  # type: ignore[override]
        if not self._series or not self._x_centers:
            return
        mx = float(event.position().x())
        best_i = -1
        best_d = 1e9
        for i, cx in enumerate(self._x_centers):
            d = abs(mx - cx)
            if d < best_d:
                best_d = d
                best_i = i
        step = (
            abs(self._x_centers[1] - self._x_centers[0])
            if len(self._x_centers) > 1
            else 80.0
        )
        new_hover = best_i if best_d <= max(28.0, step * 0.6) else -1
        if new_hover != self._hover_idx:
            self._hover_idx = new_hover
            self.update()

    def leaveEvent(self, event) -> None:  # type: ignore[override]
        if self._hover_idx != -1:
            self._hover_idx = -1
            self.update()
        super().leaveEvent(event)

    def paintEvent(self, event) -> None:  # type: ignore[override]
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)

        w = float(self.width())
        h = float(self.height())
        pad_top = 34.0
        pad_bottom = 34.0
        pad_left = 42.0
        pad_right = 18.0
        plot_w = max(40.0, w - pad_left - pad_right)
        plot_h = max(40.0, h - pad_top - pad_bottom)
        base_y = pad_top + plot_h

        # Top inline legend (right-aligned for clean Arabic RTL readability)
        legend_font = QFont("Segoe UI", 9)
        legend_font.setBold(True)
        p.setFont(legend_font)
        fm = QFontMetrics(legend_font)
        rx = w - pad_right
        for _, label, col_hex in self.SERIES:
            tw_lbl = fm.horizontalAdvance(label) + 4
            # Colored dot on right of Arabic label
            p.setPen(Qt.PenStyle.NoPen)
            p.setBrush(QColor(col_hex))
            p.drawEllipse(QPointF(rx - 5.0, 13.0), 4.2, 4.2)
            p.setPen(QColor("#CBD5E1"))
            p.drawText(
                QRectF(rx - 14.0 - tw_lbl, 3.0, tw_lbl, 20.0),
                Qt.AlignmentFlag.AlignRight | Qt.AlignmentFlag.AlignVCenter,
                label,
            )
            rx -= (tw_lbl + 32.0)

        if not self._series:
            p.setPen(QColor("#64748B"))
            p.drawText(QRectF(pad_left, pad_top, plot_w, plot_h), Qt.AlignmentFlag.AlignCenter, "لا توجد بيانات نشاط خلال آخر 14 يوماً بعد")
            return

        # Compute clean integer max_val
        raw_max = 1
        for d in self._series:
            raw_max = max(
                raw_max,
                int(d.get("extracts", 0) or 0),
                int(d.get("fusions", 0) or 0),
                int(d.get("active_devices", 0) or 0),
            )
        # Round nicely to a clean step multiple of 4
        step_y = max(1, math.ceil(raw_max / 4.0))
        max_val = step_y * 4

        # Subtle dashed horizontal gridlines + Y labels
        grid_pen = QPen(QColor("#172238"), 1.0, Qt.PenStyle.DashLine)
        axis_font = QFont("Segoe UI", 8)
        p.setFont(axis_font)
        for i in range(5):
            val = i * step_y
            gy = base_y - (plot_h * (val / max_val))
            p.setPen(QPen(QColor("#1F2E49"), 1.0) if i == 0 else grid_pen)
            p.drawLine(QPointF(pad_left, gy), QPointF(pad_left + plot_w, gy))
            p.setPen(QColor("#64748B"))
            p.drawText(QRectF(0, gy - 9, pad_left - 8, 18), Qt.AlignmentFlag.AlignRight | Qt.AlignmentFlag.AlignVCenter, str(val))

        n = len(self._series)
        self._x_centers = []
        if self._mode == "area":
            for i in range(n):
                cx = pad_left + (plot_w * i / max(1, n - 1)) if n > 1 else pad_left + plot_w / 2.0
                self._x_centers.append(cx)
        else:
            slot_w = plot_w / max(1, n)
            for i in range(n):
                self._x_centers.append(pad_left + slot_w * (i + 0.5))

        # Hover column highlight
        if 0 <= self._hover_idx < n:
            hx = self._x_centers[self._hover_idx]
            if self._mode == "bar":
                slot_w = plot_w / max(1, n)
                p.setPen(Qt.PenStyle.NoPen)
                p.setBrush(QColor(56, 189, 248, 18))
                p.drawRoundedRect(QRectF(hx - slot_w * 0.44, pad_top, slot_w * 0.88, plot_h), 8, 8)
            else:
                cross_pen = QPen(QColor(56, 189, 248, 130), 1.2, Qt.PenStyle.DashLine)
                p.setPen(cross_pen)
                p.drawLine(QPointF(hx, pad_top), QPointF(hx, base_y))

        # Draw data series
        if self._mode == "area":
            # Draw back-to-front so primary Extracts sits crisply on top
            for key, _, col_hex in reversed(self.SERIES):
                col = QColor(col_hex)
                pts: list[QPointF] = []
                for i, d in enumerate(self._series):
                    v = float(d.get(key, 0) or 0)
                    y = base_y - (v / max_val) * plot_h
                    pts.append(QPointF(self._x_centers[i], y))

                curve = _smooth_bezier_path(pts, base_y)
                fill_path = QPainterPath(curve)
                fill_path.lineTo(pts[-1].x(), base_y)
                fill_path.lineTo(pts[0].x(), base_y)
                fill_path.closeSubpath()

                grad = QLinearGradient(0, pad_top, 0, base_y)
                c_top = QColor(col)
                c_top.setAlpha(62)
                c_bot = QColor(col)
                c_bot.setAlpha(3)
                grad.setColorAt(0.0, c_top)
                grad.setColorAt(1.0, c_bot)
                p.fillPath(fill_path, QBrush(grad))

                # Glow + crisp line (explicit NoBrush so drawPath never fills the chord!)
                p.setBrush(Qt.BrushStyle.NoBrush)
                glow = QColor(col)
                glow.setAlpha(52)
                p.setPen(QPen(glow, 5.2, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap))
                p.drawPath(curve)
                p.setPen(QPen(col, 2.3, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap))
                p.drawPath(curve)

                # Data nodes (subtle normally, glowing on hovered day)
                for i, pt in enumerate(pts):
                    is_h = i == self._hover_idx
                    if is_h:
                        hcol = QColor(col)
                        hcol.setAlpha(90)
                        p.setPen(Qt.PenStyle.NoPen)
                        p.setBrush(hcol)
                        p.drawEllipse(pt, 7.5, 7.5)
                        p.setBrush(QColor("#FFFFFF"))
                        p.setPen(QPen(col, 2.2))
                        p.drawEllipse(pt, 3.8, 3.8)
                    elif float(self._series[i].get(key, 0) or 0) > 0:
                        p.setPen(QPen(QColor("#0E1525"), 1.5))
                        p.setBrush(col)
                        p.drawEllipse(pt, 2.8, 2.8)
        else:
            slot_w = plot_w / max(1, n)
            bar_w = max(4.0, min(12.0, (slot_w - 10.0) / 3.2))
            gap = 2.5
            group_w = bar_w * 3 + gap * 2
            for i, d in enumerate(self._series):
                gx = self._x_centers[i] - group_w / 2.0
                for j, (key, _, col_hex) in enumerate(self.SERIES):
                    v = float(d.get(key, 0) or 0)
                    bh = (v / max_val) * plot_h
                    bx = gx + j * (bar_w + gap)
                    if bh > 0.5:
                        rect = QRectF(bx, base_y - bh, bar_w, bh)
                        grad = QLinearGradient(bx, base_y - bh, bx, base_y)
                        c_top = QColor(col_hex)
                        c_bot = QColor(col_hex)
                        c_bot.setAlpha(130)
                        grad.setColorAt(0.0, c_top)
                        grad.setColorAt(1.0, c_bot)
                        p.setPen(Qt.PenStyle.NoPen)
                        p.setBrush(QBrush(grad))
                        p.drawRoundedRect(rect, min(4.0, bar_w / 2.0), min(4.0, bar_w / 2.0))
                    else:
                        p.setPen(Qt.PenStyle.NoPen)
                        p.setBrush(QColor("#1A263E"))
                        p.drawRoundedRect(QRectF(bx, base_y - 2.0, bar_w, 2.0), 1, 1)

        # X-axis Date labels (skip every other if narrow)
        step_lbl = 1 if plot_w / max(1, n) >= 42 else 2
        for i, d in enumerate(self._series):
            is_h = i == self._hover_idx
            if not is_h and i % step_lbl != 0 and i != n - 1:
                continue
            day_short = str(d.get("day", ""))[5:]
            cx = self._x_centers[i]
            f = QFont("Segoe UI", 8)
            f.setBold(is_h)
            p.setFont(f)
            p.setPen(QColor("#F8FAFC") if is_h else QColor("#64748B"))
            p.drawText(
                QRectF(cx - 24, base_y + 7, 48, 20),
                Qt.AlignmentFlag.AlignCenter,
                day_short,
            )

        # In-Canvas Floating Glass Tooltip Card
        if 0 <= self._hover_idx < n:
            self._paint_tooltip(p, self._series[self._hover_idx], self._x_centers[self._hover_idx], pad_top, w)

    def _paint_tooltip(self, p: QPainter, d: dict[str, Any], hx: float, pad_top: float, width: float) -> None:
        tw, th = 182.0, 114.0
        tx = hx + 14.0
        if tx + tw > width - 10.0:
            tx = hx - tw - 14.0
        tx = max(10.0, tx)
        ty = pad_top + 6.0

        rect = QRectF(tx, ty, tw, th)
        path = QPainterPath()
        path.addRoundedRect(rect, 12, 12)

        # Soft dark-glass fill (reset brush before stroking border!)
        p.fillPath(path, QColor(9, 14, 28, 244))
        p.setBrush(Qt.BrushStyle.NoBrush)
        p.setPen(QPen(QColor("#2E4B7C"), 1.2))
        p.drawPath(path)

        # Date header
        hdr_f = QFont("Segoe UI", 9)
        hdr_f.setBold(True)
        p.setFont(hdr_f)
        p.setPen(QColor("#F8FAFC"))
        p.drawText(QRectF(tx + 12, ty + 8, tw - 24, 18), Qt.AlignmentFlag.AlignRight | Qt.AlignmentFlag.AlignVCenter, str(d.get("day", "")))

        p.setPen(QPen(QColor("#1B2B47"), 1.0))
        p.drawLine(QPointF(tx + 10, ty + 30), QPointF(tx + tw - 10, ty + 30))

        rows = [
            ("أجهزة نشطة", int(d.get("active_devices", 0) or 0), "#10B981"),
            ("استخراج", int(d.get("extracts", 0) or 0), "#38BDF8"),
            ("دمج الهوية", int(d.get("fusions", 0) or 0), "#A855F7"),
            ("تحسين", int(d.get("refines", 0) or 0), "#F59E0B"),
        ]
        rf = QFont("Segoe UI")
        rf.setPointSizeF(8.5)
        rf_b = QFont("Segoe UI")
        rf_b.setPointSizeF(8.5)
        rf_b.setBold(True)
        ry = ty + 36.0
        for lbl, val, c_hex in rows:
            p.setPen(Qt.PenStyle.NoPen)
            p.setBrush(QColor(c_hex))
            p.drawEllipse(QPointF(tx + tw - 16, ry + 8), 3.3, 3.3)

            p.setFont(rf)
            p.setPen(QColor("#94A3B8"))
            p.drawText(QRectF(tx + 60, ry, tw - 84, 17), Qt.AlignmentFlag.AlignRight | Qt.AlignmentFlag.AlignVCenter, lbl)

            p.setFont(rf_b)
            p.setPen(QColor("#FFFFFF"))
            p.drawText(QRectF(tx + 12, ry, 44, 17), Qt.AlignmentFlag.AlignLeft | Qt.AlignmentFlag.AlignVCenter, f"{val:,}")
            ry += 18.0


class _DonutRingCanvas(QWidget):
    """Custom-painted interactive circular donut ring with rounded caps and center counter."""

    def __init__(self, center_subtitle: str = "إجمالي", parent: QWidget | None = None) -> None:
        super().__init__(parent)
        self._slices: list[tuple[str, int, str]] = []  # (label, count, color)
        self._total = 0
        self._center_subtitle = center_subtitle
        self._hover_idx = -1
        self._angles: list[tuple[float, float]] = []  # (start_deg, span_deg) clockwise from top
        self.setFixedSize(166, 166)
        self.setMouseTracking(True)

    def set_slices(self, slices: list[tuple[str, int, str]], total_override: int | None = None) -> None:
        self._slices = slices
        self._total = total_override if (total_override is not None and total_override > 0) else sum(v for _, v, _ in slices)
        self._hover_idx = -1
        self.update()

    def mouseMoveEvent(self, event) -> None:  # type: ignore[override]
        if not self._slices or not self._angles:
            return
        cx, cy = self.width() / 2.0, self.height() / 2.0
        dx = float(event.position().x()) - cx
        dy = float(event.position().y()) - cy
        dist = math.hypot(dx, dy)
        if 38.0 <= dist <= 78.0:
            # Angle clockwise from 12 o'clock (0..360)
            ang = (math.degrees(math.atan2(dy, dx)) + 90.0) % 360.0
            found = -1
            for i, (st, sp) in enumerate(self._angles):
                if st <= ang <= st + sp:
                    found = i
                    break
            if found != self._hover_idx:
                self._hover_idx = found
                self.update()
        elif self._hover_idx != -1:
            self._hover_idx = -1
            self.update()

    def leaveEvent(self, event) -> None:  # type: ignore[override]
        if self._hover_idx != -1:
            self._hover_idx = -1
            self.update()
        super().leaveEvent(event)

    def paintEvent(self, event) -> None:  # type: ignore[override]
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
        cx, cy = self.width() / 2.0, self.height() / 2.0
        radius = 58.0

        # Background track ring
        track_rect = QRectF(cx - radius, cy - radius, radius * 2, radius * 2)
        p.setPen(QPen(QColor("#172238"), 14.0))
        p.setBrush(Qt.BrushStyle.NoBrush)
        p.drawEllipse(track_rect)

        total_slices = sum(v for _, v, _ in self._slices)
        self._angles = []

        if self._slices and total_slices > 0:
            gap_deg = 4.0 if len(self._slices) > 1 else 0.0
            cur_deg = 0.0
            for idx, (_, val, col_hex) in enumerate(self._slices):
                raw_span = (val / total_slices) * 360.0
                span = max(3.0, raw_span - gap_deg) if raw_span > gap_deg else raw_span
                self._angles.append((cur_deg, raw_span))

                is_h = idx == self._hover_idx
                r_draw = radius + (2.5 if is_h else 0.0)
                rect = QRectF(cx - r_draw, cy - r_draw, r_draw * 2, r_draw * 2)
                # Qt angles: 0 is 3 o'clock, counter-clockwise in 1/16 deg
                qt_start = int(round((90.0 - cur_deg) * 16))
                qt_span = int(round(-span * 16))

                if is_h:
                    glow = QColor(col_hex)
                    glow.setAlpha(70)
                    p.setPen(QPen(glow, 21.0, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap))
                    p.drawArc(rect, qt_start, qt_span)

                p.setPen(QPen(QColor(col_hex), 15.5 if is_h else 13.5, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap))
                p.drawArc(rect, qt_start, qt_span)
                cur_deg += raw_span

        # Center counter readout
        if 0 <= self._hover_idx < len(self._slices):
            lbl, val, col_hex = self._slices[self._hover_idx]
            pct = int(round((val / max(1, total_slices)) * 100))
            big_txt = f"{pct}%"
            sub_txt = f"{val:,} · {lbl[:12]}"
            big_col = QColor(col_hex)
        else:
            big_txt = f"{self._total:,}"
            sub_txt = self._center_subtitle
            big_col = QColor("#FFFFFF")

        bf = QFont("Segoe UI", 18)
        bf.setBold(True)
        p.setFont(bf)
        p.setPen(big_col)
        p.drawText(QRectF(cx - 46, cy - 22, 92, 28), Qt.AlignmentFlag.AlignCenter, big_txt)

        sf = QFont("Segoe UI")
        sf.setPointSizeF(8.5)
        sf.setBold(True)
        p.setFont(sf)
        p.setPen(QColor("#94A3B8"))
        p.drawText(QRectF(cx - 48, cy + 6, 96, 18), Qt.AlignmentFlag.AlignCenter, sub_txt)


class ModernDonutChart(QWidget):
    """Side-by-side glowing Donut ring + aligned legend with counts and percentage badges."""

    def __init__(
        self,
        center_subtitle: str = "جهاز",
        empty_text: str = "لا توجد بيانات بعد",
        colors: list[str] | None = None,
        parent: QWidget | None = None,
    ) -> None:
        super().__init__(parent)
        self._colors = colors or DONUT_PALETTE
        self._empty_text = empty_text

        lay = QHBoxLayout(self)
        lay.setContentsMargins(0, 4, 0, 4)
        lay.setSpacing(16)

        self.ring = _DonutRingCanvas(center_subtitle=center_subtitle)
        lay.addWidget(self.ring, 0, Qt.AlignmentFlag.AlignVCenter)

        self.legend_box = QVBoxLayout()
        self.legend_box.setSpacing(8)
        self.legend_box.setAlignment(Qt.AlignmentFlag.AlignVCenter)
        lay.addLayout(self.legend_box, 1)

        self.set_items([])

    def set_items(self, items: list[tuple[str, int]], total_override: int | None = None) -> None:
        while self.legend_box.count():
            child = self.legend_box.takeAt(0)
            w = child.widget()
            if w is not None:
                w.hide()
                w.setParent(None)
                w.deleteLater()

        clean = [(lbl, int(val or 0)) for lbl, val in items if int(val or 0) > 0]
        if not clean:
            self.ring.set_slices([], total_override=0)
            empty = QLabel(self._empty_text)
            empty.setStyleSheet("color: #64748B; font-size: 12.5px; padding: 12px 0;")
            self.legend_box.addWidget(empty)
            return

        # Group tail into "أخرى" if > 5 slices
        top = clean[:5]
        if len(clean) > 5:
            other_sum = sum(v for _, v in clean[5:])
            top.append(("أخرى", other_sum))

        total_ref = total_override if (total_override is not None and total_override > 0) else sum(v for _, v in top)
        slices: list[tuple[str, int, str]] = []
        for idx, (lbl, val) in enumerate(top):
            c_hex = self._colors[idx % len(self._colors)]
            slices.append((lbl, val, c_hex))
            pct = int(round((val / max(1, total_ref)) * 100))

            row_w = QWidget()
            r_lay = QHBoxLayout(row_w)
            r_lay.setContentsMargins(0, 1, 0, 1)
            r_lay.setSpacing(8)

            dot = QLabel()
            dot.setFixedSize(9, 9)
            dot.setStyleSheet(f"background-color: {c_hex}; border-radius: 4.5px;")
            r_lay.addWidget(dot)

            name_lbl = QLabel(lbl)
            name_lbl.setStyleSheet("color: #E2E8F0; font-size: 12.2px; font-weight: 700;")
            r_lay.addWidget(name_lbl, 1)

            val_lbl = QLabel(f"{val:,}")
            val_lbl.setStyleSheet("color: #FFFFFF; font-size: 12.2px; font-weight: 800;")
            r_lay.addWidget(val_lbl)

            pct_lbl = QLabel(f"{pct}%")
            pct_lbl.setFixedWidth(40)
            pct_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
            pct_lbl.setStyleSheet(
                "background-color: #131D33; color: #94A3B8; border-radius: 7px;"
                "padding: 2px 5px; font-size: 11px; font-weight: 700;"
            )
            r_lay.addWidget(pct_lbl)
            self.legend_box.addWidget(row_w)

        self.ring.set_slices(slices, total_override=total_ref)


class _CapsuleBar(QWidget):
    """Thin 7px glowing capsule gradient progress bar."""

    def __init__(self, ratio: float, start_hex: str, end_hex: str, parent: QWidget | None = None) -> None:
        super().__init__(parent)
        self._ratio = max(0.0, min(1.0, ratio))
        self._start = QColor(start_hex)
        self._end = QColor(end_hex)
        self.setFixedHeight(7)

    def paintEvent(self, event) -> None:  # type: ignore[override]
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
        w, h = float(self.width()), float(self.height())
        r = h / 2.0

        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(QColor("#141E33"))
        p.drawRoundedRect(QRectF(0, 0, w, h), r, r)

        fw = max(h, w * self._ratio) if self._ratio > 0 else 0.0
        if fw > 0:
            grad = QLinearGradient(w - fw, 0, w, 0)
            grad.setColorAt(0.0, self._end)
            grad.setColorAt(1.0, self._start)
            p.setBrush(QBrush(grad))
            # Right-aligned fill for RTL elegance
            p.drawRoundedRect(QRectF(w - fw, 0, fw, h), r, r)


class ModernProgressList(QWidget):
    """Sleek ranked horizontal gradient capsule bars with count & percentage pills."""

    def __init__(
        self,
        empty_text: str = "لا توجد بيانات بعد",
        start_hex: str = "#38BDF8",
        end_hex: str = "#8B5CF6",
        parent: QWidget | None = None,
    ) -> None:
        super().__init__(parent)
        self._empty_text = empty_text
        self._start_hex = start_hex
        self._end_hex = end_hex

        self._layout = QVBoxLayout(self)
        self._layout.setContentsMargins(0, 2, 0, 2)
        self._layout.setSpacing(11)
        self.set_items([])

    def set_items(self, items: list[tuple[str, int]], total_override: int | None = None) -> None:
        while self._layout.count():
            child = self._layout.takeAt(0)
            w = child.widget()
            if w is not None:
                w.hide()
                w.setParent(None)
                w.deleteLater()

        if not items:
            empty = QLabel(self._empty_text)
            empty.setStyleSheet("color: #64748B; font-size: 12.5px; padding: 14px 4px;")
            self._layout.addWidget(empty)
            return

        total = total_override if (total_override is not None and total_override > 0) else max(1, sum(v for _, v in items))
        max_v = max(1, max(v for _, v in items))

        for label, count in items:
            pct = int(round((count / total) * 100)) if total else 0
            row_w = QWidget()
            r_lay = QVBoxLayout(row_w)
            r_lay.setContentsMargins(0, 0, 0, 0)
            r_lay.setSpacing(5)

            top = QHBoxLayout()
            top.setSpacing(8)
            lbl = QLabel(label)
            lbl.setStyleSheet("color: #E2E8F0; font-size: 12.5px; font-weight: 700;")
            top.addWidget(lbl, 1)

            val_lbl = QLabel(f"{count:,}")
            val_lbl.setStyleSheet("color: #FFFFFF; font-size: 12.5px; font-weight: 800;")
            top.addWidget(val_lbl)

            pct_pill = QLabel(f"{pct}%")
            pct_pill.setFixedWidth(42)
            pct_pill.setAlignment(Qt.AlignmentFlag.AlignCenter)
            pct_pill.setStyleSheet(
                "background-color: #131E36; color: #7DD3FC; border: 1px solid #1F3257;"
                "border-radius: 7px; padding: 1px 6px; font-size: 11px; font-weight: 800;"
            )
            top.addWidget(pct_pill)
            r_lay.addLayout(top)

            r_lay.addWidget(_CapsuleBar(count / max_v, self._start_hex, self._end_hex))
            self._layout.addWidget(row_w)
