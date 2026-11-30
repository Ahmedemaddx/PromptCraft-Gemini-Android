"""Custom high-DPI PyQt6 QPainter widgets: KPI cards, 14-day activity bar chart, and ranked bars."""

from __future__ import annotations

from typing import Any

from PyQt6.QtCore import QPointF, QRectF, Qt
from PyQt6.QtGui import QBrush, QColor, QFont, QLinearGradient, QPainter, QPainterPath, QPen
from PyQt6.QtWidgets import (
    QFrame,
    QHBoxLayout,
    QLabel,
    QSizePolicy,
    QToolTip,
    QVBoxLayout,
    QWidget,
)


class KpiCard(QFrame):
    """Sleek analytics KPI card with colored accent strip, icon badge, bold number, and hint."""

    def __init__(
        self,
        title: str,
        hint: str,
        accent_hex: str,
        icon_text: str,
        parent: QWidget | None = None,
    ) -> None:
        super().__init__(parent)
        self.setProperty("class", "kpiCard")
        self.setSizePolicy(QSizePolicy.Policy.Expanding, QSizePolicy.Policy.Fixed)
        self.setMinimumHeight(112)

        root = QVBoxLayout(self)
        root.setContentsMargins(16, 14, 16, 14)
        root.setSpacing(6)

        top = QHBoxLayout()
        top.setSpacing(8)

        lbl_title = QLabel(title)
        lbl_title.setStyleSheet("color: #94A3B8; font-size: 12.5px; font-weight: 700;")
        top.addWidget(lbl_title)
        top.addStretch()

        badge = QLabel(icon_text)
        badge.setAlignment(Qt.AlignmentFlag.AlignCenter)
        badge.setFixedSize(30, 30)
        badge.setStyleSheet(
            f"background-color: {accent_hex}24; color: {accent_hex}; "
            f"border: 1px solid {accent_hex}66; border-radius: 9px; "
            f"font-size: 14px; font-weight: 800;"
        )
        top.addWidget(badge)
        root.addLayout(top)

        self.value_label = QLabel("—")
        self.value_label.setStyleSheet(
            "color: #F8FAFC; font-size: 27px; font-weight: 900; padding-top: 2px;"
        )
        root.addWidget(self.value_label)

        self.hint_label = QLabel(hint)
        self.hint_label.setStyleSheet(f"color: {accent_hex}; font-size: 11.5px; font-weight: 700;")
        root.addWidget(self.hint_label)

    def set_value(self, value_text: str, hint_text: str | None = None) -> None:
        self.value_label.setText(value_text)
        if hint_text is not None:
            self.hint_label.setText(hint_text)


class ActivityChartWidget(QWidget):
    """Interactive 14-day dual-bar chart (Active Users & Total Prompt Generations) via QPainter."""

    def __init__(self, parent: QWidget | None = None) -> None:
        super().__init__(parent)
        self._series: list[dict[str, Any]] = []
        self._hover_index: int = -1
        self._bar_rects: list[QRectF] = []
        self.setMinimumHeight(230)
        self.setMouseTracking(True)

    def set_data(self, daily_series: list[dict[str, Any]]) -> None:
        # API returns newest-first; plot chronologically left -> right
        self._series = list(reversed(daily_series or []))
        self._hover_index = -1
        self.update()

    def mouseMoveEvent(self, event) -> None:  # type: ignore[override]
        pos = event.position()
        hit = -1
        for i, rect in enumerate(self._bar_rects):
            if rect.contains(pos):
                hit = i
                break
        if hit != self._hover_index:
            self._hover_index = hit
            self.update()
        if hit >= 0 and hit < len(self._series):
            d = self._series[hit]
            day = str(d.get("pacific_day", ""))
            act = int(d.get("active_devices", 0) or 0)
            ext = int(d.get("extract_count", 0) or 0)
            fus = int(d.get("fusion_count", 0) or 0)
            ref = int(d.get("refine_count", 0) or 0)
            tip = (
                f"اليوم (PT): {day}\n"
                f"مستخدمون نشطون: {act:,}\n"
                f"استخراج برومبت: {ext:,}\n"
                f"دمج الهوية: {fus:,}\n"
                f"تحسينات: {ref:,}"
            )
            QToolTip.showText(event.globalPosition().toPoint(), tip, self)
        else:
            QToolTip.hideText()

    def leaveEvent(self, event) -> None:  # type: ignore[override]
        self._hover_index = -1
        self.update()

    def paintEvent(self, event) -> None:  # type: ignore[override]
        painter = QPainter(self)
        painter.setRenderHint(QPainter.RenderHint.Antialiasing, True)
        w = self.width()
        h = self.height()
        self._bar_rects = []

        if not self._series:
            painter.setPen(QColor("#64748B"))
            painter.setFont(QFont("Segoe UI", 11))
            painter.drawText(
                QRectF(0, 0, w, h),
                Qt.AlignmentFlag.AlignCenter,
                "ستظهر بيانات النشاط اليومي لآخر 14 يوماً هنا تلقائياً فور استخدام التطبيق",
            )
            return

        left_pad = 42
        right_pad = 16
        top_pad = 30
        bottom_pad = 34
        plot_w = max(40, w - left_pad - right_pad)
        plot_h = max(60, h - top_pad - bottom_pad)

        # Compute max value across active_devices and total generations
        max_val = 1
        for d in self._series:
            act = int(d.get("active_devices", 0) or 0)
            gens = int(d.get("extract_count", 0) or 0) + int(d.get("fusion_count", 0) or 0)
            max_val = max(max_val, act, gens)

        # Horizontal grid lines
        grid_pen = QPen(QColor("#1F2D45"), 1, Qt.PenStyle.DashLine)
        label_font = QFont("Segoe UI", 9)
        painter.setFont(label_font)
        for step in range(5):
            ratio = step / 4.0
            y = top_pad + plot_h * (1.0 - ratio)
            painter.setPen(grid_pen)
            painter.drawLine(QPointF(left_pad, y), QPointF(w - right_pad, y))
            val_lbl = str(int(round(max_val * ratio)))
            painter.setPen(QColor("#64748B"))
            painter.drawText(
                QRectF(0, y - 9, left_pad - 8, 18),
                Qt.AlignmentFlag.AlignRight | Qt.AlignmentFlag.AlignVCenter,
                val_lbl,
            )

        # Legend at top right
        legend_y = 8
        painter.setPen(Qt.PenStyle.NoPen)
        painter.setBrush(QColor("#0EA5E9"))
        painter.drawRoundedRect(QRectF(w - 255, legend_y + 2, 10, 10), 3, 3)
        painter.setPen(QColor("#CBD5E1"))
        painter.drawText(QRectF(w - 240, legend_y - 2, 95, 18), Qt.AlignmentFlag.AlignLeft, "نشطون")

        painter.setPen(Qt.PenStyle.NoPen)
        painter.setBrush(QColor("#8B5CF6"))
        painter.drawRoundedRect(QRectF(w - 135, legend_y + 2, 10, 10), 3, 3)
        painter.setPen(QColor("#CBD5E1"))
        painter.drawText(QRectF(w - 120, legend_y - 2, 105, 18), Qt.AlignmentFlag.AlignLeft, "توليدات الصور")

        n = len(self._series)
        slot_w = plot_w / max(1, n)
        pair_w = min(44.0, slot_w * 0.72)
        bar_w = max(6.0, (pair_w - 4.0) / 2.0)

        for i, d in enumerate(self._series):
            cx = left_pad + slot_w * i + slot_w / 2.0
            slot_rect = QRectF(left_pad + slot_w * i, top_pad, slot_w, plot_h)
            self._bar_rects.append(slot_rect)

            if i == self._hover_index:
                painter.setPen(Qt.PenStyle.NoPen)
                painter.setBrush(QColor(59, 130, 246, 26))
                painter.drawRoundedRect(slot_rect.adjusted(2, 0, -2, 0), 8, 8)

            act = int(d.get("active_devices", 0) or 0)
            gens = int(d.get("extract_count", 0) or 0) + int(d.get("fusion_count", 0) or 0)

            h_act = max(3.0, (act / max_val) * plot_h) if act > 0 else 2.0
            h_gen = max(3.0, (gens / max_val) * plot_h) if gens > 0 else 2.0

            x1 = cx - bar_w - 2.0
            x2 = cx + 2.0

            # Active devices bar (Cyan -> Blue)
            grad1 = QLinearGradient(x1, top_pad + plot_h - h_act, x1, top_pad + plot_h)
            grad1.setColorAt(0.0, QColor("#38BDF8"))
            grad1.setColorAt(1.0, QColor("#2563EB"))
            r1 = QRectF(x1, top_pad + plot_h - h_act, bar_w, h_act)
            p1 = QPainterPath()
            p1.addRoundedRect(r1, 4, 4)
            painter.fillPath(p1, QBrush(grad1))

            # Generations bar (Violet)
            grad2 = QLinearGradient(x2, top_pad + plot_h - h_gen, x2, top_pad + plot_h)
            grad2.setColorAt(0.0, QColor("#A78BFA"))
            grad2.setColorAt(1.0, QColor("#7C3AED"))
            r2 = QRectF(x2, top_pad + plot_h - h_gen, bar_w, h_gen)
            p2 = QPainterPath()
            p2.addRoundedRect(r2, 4, 4)
            painter.fillPath(p2, QBrush(grad2))

            # Day label (MM-DD)
            day_lbl = str(d.get("pacific_day", ""))[5:]
            painter.setPen(QColor("#F8FAFC") if i == self._hover_index else QColor("#94A3B8"))
            painter.drawText(
                QRectF(cx - slot_w / 2.0, top_pad + plot_h + 6, slot_w, 20),
                Qt.AlignmentFlag.AlignCenter,
                day_lbl,
            )


class GradientProgressBar(QWidget):
    """Crisp rounded gradient progress bar for ranked breakdowns."""

    def __init__(
        self,
        ratio: float,
        start_hex: str = "#8B5CF6",
        end_hex: str = "#3B82F6",
        parent: QWidget | None = None,
    ) -> None:
        super().__init__(parent)
        self._ratio = max(0.0, min(1.0, ratio))
        self._start = QColor(start_hex)
        self._end = QColor(end_hex)
        self.setFixedHeight(8)
        self.setMinimumWidth(80)

    def paintEvent(self, event) -> None:  # type: ignore[override]
        painter = QPainter(self)
        painter.setRenderHint(QPainter.RenderHint.Antialiasing, True)
        w = self.width()
        h = self.height()

        bg_path = QPainterPath()
        bg_path.addRoundedRect(QRectF(0, 0, w, h), h / 2.0, h / 2.0)
        painter.fillPath(bg_path, QColor("#172033"))

        fill_w = max(h, w * self._ratio) if self._ratio > 0 else 0.0
        if fill_w > 0:
            grad = QLinearGradient(0, 0, fill_w, 0)
            grad.setColorAt(0.0, self._start)
            grad.setColorAt(1.0, self._end)
            fg_path = QPainterPath()
            fg_path.addRoundedRect(QRectF(0, 0, fill_w, h), h / 2.0, h / 2.0)
            painter.fillPath(fg_path, QBrush(grad))


class BreakdownBarList(QWidget):
    """Reusable ranked horizontal breakdown list (Countries, Cities, ABIs, Versions)."""

    def __init__(
        self,
        empty_text: str = "لا توجد بيانات بعد",
        start_hex: str = "#8B5CF6",
        end_hex: str = "#0EA5E9",
        parent: QWidget | None = None,
    ) -> None:
        super().__init__(parent)
        self._empty_text = empty_text
        self._start_hex = start_hex
        self._end_hex = end_hex
        self._layout = QVBoxLayout(self)
        self._layout.setContentsMargins(0, 0, 0, 0)
        self._layout.setSpacing(10)
        self.set_items([])

    def set_items(self, items: list[tuple[str, int]], total_override: int | None = None) -> None:
        while self._layout.count():
            child = self._layout.takeAt(0)
            if child.widget() is not None:
                child.widget().deleteLater()

        if not items:
            lbl = QLabel(self._empty_text)
            lbl.setStyleSheet("color: #64748B; font-size: 12.5px; padding: 12px 0;")
            lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
            self._layout.addWidget(lbl)
            return

        total = total_override if (total_override and total_override > 0) else max(
            1, sum(cnt for _, cnt in items)
        )
        for label, count in items:
            pct = (count / total) * 100.0
            row_box = QWidget()
            v = QVBoxLayout(row_box)
            v.setContentsMargins(0, 0, 0, 0)
            v.setSpacing(4)

            top = QHBoxLayout()
            top.setContentsMargins(0, 0, 0, 0)
            lbl_name = QLabel(label)
            lbl_name.setStyleSheet("color: #E2E8F0; font-size: 12.5px; font-weight: 700;")
            top.addWidget(lbl_name)
            top.addStretch()

            lbl_val = QLabel(f"{count:,}  ({pct:.0f}%)")
            lbl_val.setStyleSheet("color: #94A3B8; font-size: 12px; font-weight: 700;")
            top.addWidget(lbl_val)
            v.addLayout(top)

            v.addWidget(GradientProgressBar(count / total, self._start_hex, self._end_hex))
            self._layout.addWidget(row_box)

        self._layout.addStretch()
