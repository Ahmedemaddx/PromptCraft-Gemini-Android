"""Modern animated PyQt6 widgets: Toggle Switch, Pulsing Dot, Pill Badges, Hero Banner, Floating Toast."""

from __future__ import annotations

from datetime import datetime, timezone

from PyQt6.QtCore import QEasingCurve, QPointF, QRectF, Qt, QTimer, QVariantAnimation, pyqtSignal
from PyQt6.QtGui import (
    QBrush,
    QColor,
    QLinearGradient,
    QPainter,
    QPainterPath,
    QPen,
    QRadialGradient,
)
from PyQt6.QtWidgets import (
    QFrame,
    QGraphicsOpacityEffect,
    QHBoxLayout,
    QLabel,
    QSizePolicy,
    QVBoxLayout,
    QWidget,
)

from .icons import make_pixmap


class AnimatedToggleSwitch(QWidget):
    """Smooth modern iOS / WinUI 3 sliding toggle switch."""

    toggled = pyqtSignal(bool)

    def __init__(self, checked: bool = False, parent: QWidget | None = None) -> None:
        super().__init__(parent)
        self._checked = checked
        self._pos = 1.0 if checked else 0.0
        self.setFixedSize(48, 26)
        self.setCursor(Qt.CursorShape.PointingHandCursor)

        self._anim = QVariantAnimation(self)
        self._anim.setDuration(180)
        self._anim.setEasingCurve(QEasingCurve.Type.OutCubic)
        self._anim.valueChanged.connect(self._on_anim_val)

    def isChecked(self) -> bool:
        return self._checked

    def setChecked(self, state: bool, animate: bool = True) -> None:
        state = bool(state)
        if state == self._checked:
            return
        self._checked = state
        if animate:
            self._anim.stop()
            self._anim.setStartValue(self._pos)
            self._anim.setEndValue(1.0 if state else 0.0)
            self._anim.start()
        else:
            self._pos = 1.0 if state else 0.0
            self.update()
        self.toggled.emit(state)

    def _on_anim_val(self, val: float) -> None:
        self._pos = float(val)
        self.update()

    def mouseReleaseEvent(self, event) -> None:  # type: ignore[override]
        if event.button() == Qt.MouseButton.LeftButton:
            self.setChecked(not self._checked, animate=True)
        super().mouseReleaseEvent(event)

    def paintEvent(self, event) -> None:  # type: ignore[override]
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
        w, h = self.width(), self.height()

        # Track interpolation
        off_col = QColor("#1D2A42")
        on_start = QColor("#3B82F6")
        on_end = QColor("#10B981")

        track_path = QPainterPath()
        track_path.addRoundedRect(QRectF(0.5, 0.5, w - 1, h - 1), h / 2.0, h / 2.0)

        if self._pos <= 0.01:
            p.fillPath(track_path, off_col)
            p.setPen(QPen(QColor("#2E4166"), 1.0))
            p.drawPath(track_path)
        else:
            grad = QLinearGradient(0, 0, w, 0)
            c1 = QColor(
                int(off_col.red() + (on_start.red() - off_col.red()) * self._pos),
                int(off_col.green() + (on_start.green() - off_col.green()) * self._pos),
                int(off_col.blue() + (on_start.blue() - off_col.blue()) * self._pos),
            )
            c2 = QColor(
                int(off_col.red() + (on_end.red() - off_col.red()) * self._pos),
                int(off_col.green() + (on_end.green() - off_col.green()) * self._pos),
                int(off_col.blue() + (on_end.blue() - off_col.blue()) * self._pos),
            )
            grad.setColorAt(0.0, c1)
            grad.setColorAt(1.0, c2)
            p.fillPath(track_path, QBrush(grad))

        # Thumb
        r = h - 6
        x = 3.0 + (w - r - 6.0) * self._pos
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(QColor("#FFFFFF"))
        p.drawEllipse(QRectF(x, 3.0, r, r))


class PulsingStatusDot(QWidget):
    """Subtle glowing animated status indicator dot."""

    def __init__(self, color: str = "#10B981", parent: QWidget | None = None) -> None:
        super().__init__(parent)
        self._color = QColor(color)
        self._phase = 0.0
        self.setFixedSize(16, 16)

        self._timer = QTimer(self)
        self._timer.timeout.connect(self._tick)
        self._timer.start(60)

    def set_color(self, hex_color: str) -> None:
        self._color = QColor(hex_color)
        self.update()

    def _tick(self) -> None:
        self._phase = (self._phase + 0.045) % 1.0
        self.update()

    def paintEvent(self, event) -> None:  # type: ignore[override]
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
        cx, cy = self.width() / 2.0, self.height() / 2.0

        ring_r = 3.5 + self._phase * 4.5
        ring_alpha = int((1.0 - self._phase) * 140)
        ring_col = QColor(self._color)
        ring_col.setAlpha(max(0, ring_alpha))
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(ring_col)
        p.drawEllipse(QPointF(cx, cy), ring_r, ring_r)

        p.setBrush(self._color)
        p.drawEllipse(QPointF(cx, cy), 3.6, 3.6)


class PillBadge(QLabel):
    """Crisp colored glass pill badge for status, architecture, versions, and key modes."""

    def __init__(
        self,
        text: str,
        fg: str = "#93C5FD",
        bg: str = "rgba(59,130,246,0.16)",
        border: str = "rgba(59,130,246,0.40)",
        parent: QWidget | None = None,
    ) -> None:
        super().__init__(text, parent)
        self.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self.setSizePolicy(QSizePolicy.Policy.Maximum, QSizePolicy.Policy.Fixed)
        self.set_tone(fg, bg, border)

    def set_tone(self, fg: str, bg: str, border: str) -> None:
        self.setStyleSheet(
            f"background-color: {bg}; color: {fg}; border: 1px solid {border};"
            "border-radius: 10px; padding: 3px 10px; font-size: 11.5px; font-weight: 700;"
        )


class HeroStatusBanner(QWidget):
    """Ambient Aurora glass hero header with live Pacific quota reset countdown & edge badges."""

    def __init__(self, parent: QWidget | None = None) -> None:
        super().__init__(parent)
        self._next_reset_utc: datetime | None = None
        self.setMinimumHeight(96)
        self.setSizePolicy(QSizePolicy.Policy.Expanding, QSizePolicy.Policy.Fixed)

        lay = QHBoxLayout(self)
        lay.setContentsMargins(22, 16, 22, 16)
        lay.setSpacing(16)

        # Right side (RTL): Brand headline + live pulse badge
        left_col = QVBoxLayout()
        left_col.setSpacing(5)

        top_row = QHBoxLayout()
        top_row.setSpacing(8)
        self.pulse_dot = PulsingStatusDot("#10B981")
        top_row.addWidget(self.pulse_dot)

        self.status_lbl = QLabel("متصل مباشرة بسحابة Cloudflare Edge")
        self.status_lbl.setStyleSheet("color: #6EE7B7; font-size: 12px; font-weight: 800; background: transparent; border: none;")
        top_row.addWidget(self.status_lbl)
        top_row.addStretch()
        left_col.addLayout(top_row)

        self.headline_lbl = QLabel("لوحة متابعة مستخدمي Prompt Gemini")
        self.headline_lbl.setStyleSheet("color: #FFFFFF; font-size: 19px; font-weight: 900; background: transparent; border: none;")
        left_col.addWidget(self.headline_lbl)

        self.sub_lbl = QLabel("إحصائيات حية بدون تأخير · مفاتيح مشفّرة بالكامل · تحديث مباشر داخل التطبيق")
        self.sub_lbl.setStyleSheet("color: #94A3B8; font-size: 12px; font-weight: 600; background: transparent; border: none;")
        left_col.addWidget(self.sub_lbl)
        lay.addLayout(left_col, 1)

        # Left side (RTL): Live Quota Countdown + Active Keys + Live Release pills
        right_col = QVBoxLayout()
        right_col.setSpacing(8)
        right_col.setAlignment(Qt.AlignmentFlag.AlignVCenter | Qt.AlignmentFlag.AlignLeft)

        countdown_box = QFrame()
        countdown_box.setObjectName("CountdownBox")
        cd_lay = QHBoxLayout(countdown_box)
        cd_lay.setContentsMargins(12, 7, 12, 7)
        cd_lay.setSpacing(8)

        clk_icon = QLabel()
        clk_icon.setStyleSheet("background: transparent; border: none;")
        clk_icon.setPixmap(make_pixmap("clock", "#38BDF8", 16))
        cd_lay.addWidget(clk_icon)

        self.countdown_lbl = QLabel("تجديد الحصة اليومية بعد:  --:--:--")
        self.countdown_lbl.setStyleSheet(
            "color: #E0F2FE; font-size: 12.5px; font-weight: 800; background: transparent; border: none;"
        )
        cd_lay.addWidget(self.countdown_lbl)
        right_col.addWidget(countdown_box)

        pills_row = QHBoxLayout()
        pills_row.setSpacing(8)
        self.keys_pill = PillBadge("3 مفاتيح مشفّرة", "#6EE7B7", "rgba(16,185,129,0.16)", "rgba(16,185,129,0.42)")
        self.limit_pill = PillBadge("4 صور / يوم", "#C4B5FD", "rgba(139,92,246,0.18)", "rgba(139,92,246,0.45)")
        self.release_pill = PillBadge("الإصدار الحي: —", "#7DD3FC", "rgba(14,165,233,0.16)", "rgba(14,165,233,0.42)")
        pills_row.addWidget(self.keys_pill)
        pills_row.addWidget(self.limit_pill)
        pills_row.addWidget(self.release_pill)
        right_col.addLayout(pills_row)

        lay.addLayout(right_col)

        self._tick_timer = QTimer(self)
        self._tick_timer.timeout.connect(self._update_countdown)
        self._tick_timer.start(1000)

    def update_meta(
        self,
        *,
        keys_count: int,
        daily_limit: int,
        release_tag: str,
        next_reset_utc_iso: str,
        online: bool = True,
    ) -> None:
        self.keys_pill.setText(f"{keys_count} مفاتيح سحابية")
        self.limit_pill.setText(f"{daily_limit} صور / يوم")
        self.release_pill.setText(f"الإصدار الحي: v{release_tag}" if release_tag else "الإصدار الحي: —")
        if online:
            self.pulse_dot.set_color("#10B981")
            self.status_lbl.setText("متصل مباشرة بسحابة Cloudflare Edge")
            self.status_lbl.setStyleSheet("color: #6EE7B7; font-size: 12px; font-weight: 800; background: transparent; border: none;")
        else:
            self.pulse_dot.set_color("#EF4444")
            self.status_lbl.setText("تعذّر الاتصال بالسحابة")
            self.status_lbl.setStyleSheet("color: #FCA5A5; font-size: 12px; font-weight: 800; background: transparent; border: none;")

        if next_reset_utc_iso:
            try:
                self._next_reset_utc = datetime.fromisoformat(
                    next_reset_utc_iso.replace("Z", "+00:00")
                ).astimezone(timezone.utc)
            except Exception:
                self._next_reset_utc = None
        self._update_countdown()

    def _update_countdown(self) -> None:
        if not self._next_reset_utc:
            return
        now = datetime.now(timezone.utc)
        secs = max(0, int((self._next_reset_utc - now).total_seconds()))
        h = secs // 3600
        m = (secs % 3600) // 60
        s = secs % 60
        self.countdown_lbl.setText(f"تجديد الحصة اليومية (PT) بعد:  {h:02d}:{m:02d}:{s:02d}")

    def paintEvent(self, event) -> None:  # type: ignore[override]
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
        rect = QRectF(0.5, 0.5, self.width() - 1, self.height() - 1)
        path = QPainterPath()
        path.addRoundedRect(rect, 20, 20)

        # Deep Aurora obsidian gradient
        bg = QLinearGradient(0, 0, self.width(), self.height())
        bg.setColorAt(0.0, QColor("#121A34"))
        bg.setColorAt(0.5, QColor("#0E172E"))
        bg.setColorAt(1.0, QColor("#0B1A2B"))
        p.fillPath(path, QBrush(bg))

        # Subtle luminous corner orbs clipped to rounded banner
        p.save()
        p.setClipPath(path)

        orb1 = QRadialGradient(QPointF(self.width() * 0.88, self.height() * 0.15), self.width() * 0.35)
        orb1.setColorAt(0.0, QColor(139, 92, 246, 56))
        orb1.setColorAt(1.0, QColor(139, 92, 246, 0))
        p.fillRect(rect, QBrush(orb1))

        orb2 = QRadialGradient(QPointF(self.width() * 0.14, self.height() * 0.85), self.width() * 0.32)
        orb2.setColorAt(0.0, QColor(6, 182, 212, 48))
        orb2.setColorAt(1.0, QColor(6, 182, 212, 0))
        p.fillRect(rect, QBrush(orb2))
        p.restore()

        # Subtle glowing gradient border
        b_grad = QLinearGradient(0, 0, self.width(), 0)
        b_grad.setColorAt(0.0, QColor(56, 189, 248, 120))
        b_grad.setColorAt(0.5, QColor(99, 102, 241, 110))
        b_grad.setColorAt(1.0, QColor(139, 92, 246, 130))
        p.setPen(QPen(QBrush(b_grad), 1.1))
        p.drawPath(path)


class FloatingToast(QFrame):
    """Non-blocking sleek glass toast notification overlay."""

    def __init__(self, parent: QWidget) -> None:
        super().__init__(parent)
        self.setObjectName("ToastShell")
        self.setVisible(False)
        self.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents, True)

        self._opacity = QGraphicsOpacityEffect(self)
        self._opacity.setOpacity(0.0)
        self.setGraphicsEffect(self._opacity)

        lay = QHBoxLayout(self)
        lay.setContentsMargins(16, 10, 16, 10)
        lay.setSpacing(10)

        self._icon_lbl = QLabel()
        self._icon_lbl.setFixedSize(18, 18)
        self._icon_lbl.setStyleSheet("background: transparent; border: none;")
        lay.addWidget(self._icon_lbl)

        self._text_lbl = QLabel("")
        self._text_lbl.setStyleSheet("color: #F8FAFC; font-size: 13px; font-weight: 700; background: transparent; border: none;")
        lay.addWidget(self._text_lbl)

        self._fade = QVariantAnimation(self)
        self._fade.setDuration(220)
        self._fade.valueChanged.connect(lambda v: self._opacity.setOpacity(float(v)))

        self._hide_timer = QTimer(self)
        self._hide_timer.setSingleShot(True)
        self._hide_timer.timeout.connect(self._fade_out)

    def show_message(self, text: str, kind: str = "ok", duration_ms: int = 3200) -> None:
        if kind == "error":
            bg, border, icon_name, icon_col = "#2A0F15", "#DC2626", "close", "#FCA5A5"
        elif kind == "info":
            bg, border, icon_name, icon_col = "#101E3A", "#3B82F6", "sparkles", "#93C5FD"
        else:
            bg, border, icon_name, icon_col = "#07261E", "#10B981", "check", "#6EE7B7"

        self.setStyleSheet(
            f"QFrame#ToastShell {{ background-color: {bg}; border: 1px solid {border}; border-radius: 14px; }}"
        )
        self._icon_lbl.setPixmap(make_pixmap(icon_name, icon_col, 17))
        self._text_lbl.setText(text)
        self.adjustSize()
        self.reposition()
        self.setVisible(True)
        self.raise_()

        self._hide_timer.stop()
        self._fade.stop()
        self._fade.setStartValue(self._opacity.opacity())
        self._fade.setEndValue(1.0)
        self._fade.start()
        self._hide_timer.start(duration_ms)

    def reposition(self) -> None:
        if self.parentWidget() is None:
            return
        pw = self.parentWidget().width()
        ph = self.parentWidget().height()
        x = max(16, (pw - self.width()) // 2)
        y = max(16, ph - self.height() - 26)
        self.move(x, y)

    def _fade_out(self) -> None:
        self._fade.stop()
        self._fade.setStartValue(self._opacity.opacity())
        self._fade.setEndValue(0.0)
        self._fade.start()
        QTimer.singleShot(240, lambda: self.setVisible(False) if self._opacity.opacity() <= 0.05 else None)
