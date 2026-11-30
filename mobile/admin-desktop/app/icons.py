"""Crisp 2x HiDPI Lucide-style custom vector icons rendered via QPainter (zero external assets)."""

from __future__ import annotations

from PyQt6.QtCore import QPointF, QRectF, Qt
from PyQt6.QtGui import QColor, QIcon, QPainter, QPainterPath, QPen, QPixmap


def make_pixmap(name: str, color: str = "#F8FAFC", size: int = 20, stroke: float = 1.85) -> QPixmap:
    """Renders a razor-sharp 2x HiDPI vector icon onto a transparent QPixmap."""
    dpr = 2
    px = size * dpr
    pm = QPixmap(px, px)
    pm.setDevicePixelRatio(dpr)
    pm.fill(Qt.GlobalColor.transparent)

    p = QPainter(pm)
    p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
    p.scale(size / 24.0, size / 24.0)

    pen = QPen(QColor(color), stroke, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin)
    p.setPen(pen)
    p.setBrush(Qt.BrushStyle.NoBrush)

    if name == "dashboard":
        p.drawRoundedRect(QRectF(3, 3, 7.5, 8.5), 2, 2)
        p.drawRoundedRect(QRectF(13.5, 3, 7.5, 5.5), 2, 2)
        p.drawRoundedRect(QRectF(13.5, 11.5, 7.5, 9.5), 2, 2)
        p.drawRoundedRect(QRectF(3, 14.5, 7.5, 6.5), 2, 2)

    elif name == "globe":
        p.drawEllipse(QRectF(3, 3, 18, 18))
        p.drawLine(QPointF(3, 12), QPointF(21, 12))
        p.drawEllipse(QRectF(8, 3, 8, 18))

    elif name == "devices":
        p.drawRoundedRect(QRectF(6, 2.5, 12, 19), 2.5, 2.5)
        p.drawLine(QPointF(10.5, 18), QPointF(13.5, 18))
        p.drawLine(QPointF(10, 5.5), QPointF(14, 5.5))

    elif name == "rocket":
        path = QPainterPath()
        path.moveTo(12, 2.5)
        path.cubicTo(16.5, 5.5, 18, 10.5, 16.5, 15.5)
        path.lineTo(12, 17.5)
        path.lineTo(7.5, 15.5)
        path.cubicTo(6, 10.5, 7.5, 5.5, 12, 2.5)
        p.drawPath(path)
        p.drawEllipse(QRectF(10.3, 8.3, 3.4, 3.4))
        p.drawLine(QPointF(7.5, 13.5), QPointF(4.5, 16.5))
        p.drawLine(QPointF(16.5, 13.5), QPointF(19.5, 16.5))
        p.drawLine(QPointF(12, 17.5), QPointF(12, 21.5))

    elif name == "settings":
        p.drawLine(QPointF(4, 7), QPointF(20, 7))
        p.drawLine(QPointF(4, 17), QPointF(20, 17))
        p.setBrush(QColor("#0E1525"))
        p.drawEllipse(QRectF(7, 4.5, 5, 5))
        p.drawEllipse(QRectF(12, 14.5, 5, 5))

    elif name == "users":
        p.drawEllipse(QRectF(6, 4, 6, 6))
        path = QPainterPath()
        path.moveTo(3, 20)
        path.cubicTo(3, 15.5, 15, 15.5, 15, 20)
        p.drawPath(path)
        p.drawEllipse(QRectF(14.5, 5.5, 4.5, 4.5))
        path2 = QPainterPath()
        path2.moveTo(16.5, 15.5)
        path2.cubicTo(19.5, 16, 21, 17.8, 21, 20)
        p.drawPath(path2)

    elif name == "activity":
        path = QPainterPath()
        path.moveTo(2.5, 12)
        path.lineTo(6.5, 12)
        path.lineTo(9.5, 4.5)
        path.lineTo(14.5, 19.5)
        path.lineTo(17.5, 12)
        path.lineTo(21.5, 12)
        p.drawPath(path)

    elif name == "sparkles":
        path = QPainterPath()
        path.moveTo(12, 2.5)
        path.quadTo(12.8, 11.2, 21.5, 12)
        path.quadTo(12.8, 12.8, 12, 21.5)
        path.quadTo(11.2, 12.8, 2.5, 12)
        path.quadTo(11.2, 11.2, 12, 2.5)
        p.drawPath(path)

    elif name == "key":
        p.drawEllipse(QRectF(3.5, 9, 7, 7))
        p.drawLine(QPointF(10.5, 12.5), QPointF(20.5, 12.5))
        p.drawLine(QPointF(17, 12.5), QPointF(17, 16))
        p.drawLine(QPointF(20, 12.5), QPointF(20, 15.5))

    elif name == "layers":
        p1 = QPainterPath()
        p1.moveTo(12, 3)
        p1.lineTo(21, 7.5)
        p1.lineTo(12, 12)
        p1.lineTo(3, 7.5)
        p1.closeSubpath()
        p.drawPath(p1)
        p2 = QPainterPath()
        p2.moveTo(3, 12)
        p2.lineTo(12, 16.5)
        p2.lineTo(21, 12)
        p.drawPath(p2)
        p3 = QPainterPath()
        p3.moveTo(3, 16.5)
        p3.lineTo(12, 21)
        p3.lineTo(21, 16.5)
        p.drawPath(p3)

    elif name == "refresh":
        p.drawArc(QRectF(4, 4, 16, 16), 35 * 16, 285 * 16)
        p.drawLine(QPointF(18.5, 4.5), QPointF(19.5, 8.8))
        p.drawLine(QPointF(19.5, 8.8), QPointF(15.2, 8.8))

    elif name == "export":
        p.drawLine(QPointF(12, 4), QPointF(12, 15))
        p.drawLine(QPointF(8, 11.5), QPointF(12, 15.5))
        p.drawLine(QPointF(16, 11.5), QPointF(12, 15.5))
        path = QPainterPath()
        path.moveTo(4, 16.5)
        path.lineTo(4, 19.5)
        path.lineTo(20, 19.5)
        path.lineTo(20, 16.5)
        p.drawPath(path)

    elif name == "search":
        p.drawEllipse(QRectF(4, 4, 13, 13))
        p.drawLine(QPointF(15.5, 15.5), QPointF(20.5, 20.5))

    elif name == "shield":
        path = QPainterPath()
        path.moveTo(12, 2.5)
        path.lineTo(19.5, 5.5)
        path.lineTo(19.5, 11.5)
        path.cubicTo(19.5, 16.5, 16, 19.5, 12, 21.5)
        path.cubicTo(8, 19.5, 4.5, 16.5, 4.5, 11.5)
        path.lineTo(4.5, 5.5)
        path.closeSubpath()
        p.drawPath(path)
        p.drawLine(QPointF(9, 12), QPointF(11.2, 14.2))
        p.drawLine(QPointF(11.2, 14.2), QPointF(15.5, 9.8))

    elif name == "external":
        path = QPainterPath()
        path.moveTo(14, 4)
        path.lineTo(20, 4)
        path.lineTo(20, 10)
        p.drawPath(path)
        p.drawLine(QPointF(11, 13), QPointF(20, 4))
        p2 = QPainterPath()
        p2.moveTo(17, 13.5)
        p2.lineTo(17, 19.5)
        p2.lineTo(4.5, 19.5)
        p2.lineTo(4.5, 7)
        p2.lineTo(10.5, 7)
        p.drawPath(p2)

    elif name == "copy":
        p.drawRoundedRect(QRectF(8.5, 8.5, 11.5, 11.5), 2, 2)
        path = QPainterPath()
        path.moveTo(5.5, 15.5)
        path.lineTo(4.5, 15.5)
        path.lineTo(4.5, 4.5)
        path.lineTo(15.5, 4.5)
        path.lineTo(15.5, 5.5)
        p.drawPath(path)

    elif name == "save":
        p.drawRoundedRect(QRectF(4, 4, 16, 16), 2.5, 2.5)
        p.drawRect(QRectF(8, 4, 8, 5.5))
        p.drawRoundedRect(QRectF(7.5, 13, 9, 7), 1.5, 1.5)

    elif name == "clock":
        p.drawEllipse(QRectF(3.5, 3.5, 17, 17))
        p.drawLine(QPointF(12, 7.5), QPointF(12, 12.2))
        p.drawLine(QPointF(12, 12.2), QPointF(15.5, 14))

    elif name == "chart_area":
        path = QPainterPath()
        path.moveTo(3.5, 17.5)
        path.cubicTo(7, 11, 10, 14, 13.5, 8.5)
        path.cubicTo(16, 5, 18.5, 9, 20.5, 6.5)
        p.drawPath(path)
        p.drawLine(QPointF(3.5, 19.5), QPointF(20.5, 19.5))

    elif name == "chart_bar":
        p.drawRoundedRect(QRectF(4, 12, 3.8, 8), 1.2, 1.2)
        p.drawRoundedRect(QRectF(10.1, 6, 3.8, 14), 1.2, 1.2)
        p.drawRoundedRect(QRectF(16.2, 9.5, 3.8, 10.5), 1.2, 1.2)

    elif name == "minimize":
        p.drawLine(QPointF(6, 12), QPointF(18, 12))

    elif name == "maximize":
        p.drawRoundedRect(QRectF(5.5, 5.5, 13, 13), 2, 2)

    elif name == "restore":
        p.drawRoundedRect(QRectF(5, 8, 10.5, 10.5), 1.8, 1.8)
        path = QPainterPath()
        path.moveTo(8.5, 8)
        path.lineTo(8.5, 5.5)
        path.lineTo(19, 5.5)
        path.lineTo(19, 15.5)
        path.lineTo(15.5, 15.5)
        p.drawPath(path)

    elif name == "close":
        p.drawLine(QPointF(6, 6), QPointF(18, 18))
        p.drawLine(QPointF(18, 6), QPointF(6, 18))

    elif name == "check":
        p.drawLine(QPointF(5, 12.5), QPointF(10, 17.5))
        p.drawLine(QPointF(10, 17.5), QPointF(19.5, 7))

    p.end()
    return pm


def make_icon(name: str, color: str = "#F8FAFC", size: int = 18, stroke: float = 1.85) -> QIcon:
    return QIcon(make_pixmap(name, color=color, size=size, stroke=stroke))
