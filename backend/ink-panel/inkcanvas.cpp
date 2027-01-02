#include "inkcanvas.h"

#include <QMouseEvent>
#include <QPainter>
#include <QPointingDevice>
#include <QQuickWindow>
#include <QTabletEvent>

#include <cmath>
#include <utility>

namespace {
bool realMouse(const QMouseEvent *event)
{
    // Qt Wayland may label the seat's wl_pointer as a touchpad. Do not
    // accept synthesized touchscreen events (a palm is not a pen).
    using Device = QInputDevice::DeviceType;
    return event->source() == Qt::MouseEventNotSynthesized
        && (event->deviceType() == Device::Mouse || event->deviceType() == Device::TouchPad);
}

bool finite(const QPointF &point)
{
    return std::isfinite(point.x()) && std::isfinite(point.y());
}
}

InkCanvas::InkCanvas(QQuickItem *parent) : QQuickPaintedItem(parent)
{
    setFillColor(Qt::transparent);
    connect(this, &InkCanvas::inkColorChanged, this, [this] { update(); });
    setAcceptedMouseButtons(Qt::NoButton);
    setAcceptTouchEvents(false);
    connect(this, &QQuickItem::windowChanged, this, &InkCanvas::watchWindow);
    watchWindow(window());
}

bool InkCanvas::hasInk() const
{
    return !m_strokes.isEmpty();
}

bool InkCanvas::mouseEnabled() const
{
    return m_mouseEnabled;
}

void InkCanvas::setMouseEnabled(bool enabled)
{
    if (m_mouseEnabled == enabled)
        return;
    m_mouseEnabled = enabled;
    setAcceptedMouseButtons(enabled ? Qt::LeftButton : Qt::NoButton);
    if (!enabled && m_input == Input::Mouse)
        finishStroke();
    emit mouseEnabledChanged();
}

void InkCanvas::undo()
{
    if (m_input != Input::None) {
        discardStroke();
        return;
    }
    if (m_strokes.isEmpty())
        return;
    m_strokes.removeLast();
    update();
    emit inkChanged();
}

void InkCanvas::clear()
{
    discardStroke();
    if (m_strokes.isEmpty())
        return;
    m_strokes.clear();
    update();
    emit inkChanged();
}

QByteArray InkCanvas::csv() const
{
    QByteArray result;
    for (const auto &stroke : m_strokes) {
        if (!result.isEmpty())
            result += "-1,-1\n";
        for (const auto &point : stroke) {
            result += QByteArray::number(point.x(), 'g', 17);
            result += ',';
            result += QByteArray::number(point.y(), 'g', 17);
            result += '\n';
        }
    }
    return result;
}

void InkCanvas::paint(QPainter *painter)
{
    painter->setRenderHint(QPainter::Antialiasing);
    painter->setPen(QPen(m_inkColor, 2.5, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    const auto draw = [painter](const Stroke &stroke) {
        if (stroke.size() == 1)
            painter->drawPoint(stroke.front());
        else if (!stroke.isEmpty())
            painter->drawPolyline(stroke.constData(), stroke.size());
    };
    for (const auto &stroke : std::as_const(m_strokes))
        draw(stroke);
    draw(m_current);
}

void InkCanvas::watchWindow(QQuickWindow *window)
{
    if (window == m_watchedWindow)
        return;
    if (m_watchedWindow)
        m_watchedWindow->removeEventFilter(this);
    m_watchedWindow = window;
    if (window)
        window->installEventFilter(this);
    finishStroke();
}

bool InkCanvas::eventFilter(QObject *watched, QEvent *event)
{
    if (watched != m_watchedWindow)
        return false;
    switch (event->type()) {
    case QEvent::Hide:
    case QEvent::WindowDeactivate:
        finishStroke();
        return false;
    case QEvent::TabletPress:
    case QEvent::TabletMove:
    case QEvent::TabletRelease:
        break;
    default:
        return false;
    }

    // The window sees native tablet events before Quick can synthesize mouse input.
    auto *tablet = static_cast<QTabletEvent *>(event);
    const auto *device = tablet->pointingDevice();
    if (!device || device->pointerType() != QPointingDevice::PointerType::Pen)
        return false;
    const QPointF local = mapFromScene(tablet->position());
    if (event->type() == QEvent::TabletPress) {
        if (m_input == Input::Pen && m_pen == device) {
            tablet->accept();
            return true;
        }
        if (m_input != Input::None || !isVisible() || !isEnabled()
            || (tablet->button() != Qt::LeftButton && tablet->pressure() <= 0)
            || !finite(local) || !contains(local))
            return false;
        tablet->accept();
        m_pen = device;
        beginStroke(Input::Pen, local);
    } else {
        if (m_input != Input::Pen || m_pen != device)
            return false;
        tablet->accept();
        if (event->type() == QEvent::TabletRelease) {
            if (tablet->buttons().testFlag(Qt::LeftButton))
                return true;
            addPoint(local);
            finishStroke();
        } else if (tablet->pressure() > 0 || tablet->buttons().testFlag(Qt::LeftButton)) {
            addPoint(local);
        }
    }
    return true;
}

void InkCanvas::mousePressEvent(QMouseEvent *event)
{
    if (!m_mouseEnabled || !realMouse(event) || event->button() != Qt::LeftButton
        || m_input != Input::None || !finite(event->position()) || !contains(event->position())) {
        event->ignore();
        return;
    }
    event->accept();
    beginStroke(Input::Mouse, event->position());
}

void InkCanvas::mouseDoubleClickEvent(QMouseEvent *event)
{
    mousePressEvent(event);
}

void InkCanvas::mouseMoveEvent(QMouseEvent *event)
{
    if (m_input != Input::Mouse || !realMouse(event) || !event->buttons().testFlag(Qt::LeftButton)) {
        event->ignore();
        return;
    }
    event->accept();
    addPoint(event->position());
}

void InkCanvas::mouseReleaseEvent(QMouseEvent *event)
{
    if (m_input != Input::Mouse || !realMouse(event) || event->button() != Qt::LeftButton) {
        event->ignore();
        return;
    }
    event->accept();
    addPoint(event->position());
    finishStroke();
}

void InkCanvas::mouseUngrabEvent()
{
    if (m_input == Input::Mouse)
        finishStroke();
}

void InkCanvas::beginStroke(Input input, const QPointF &point)
{
    // A return to the left after reaching the far edge can start a new
    // segment. Keep high strokes (dots, tildes, accents) on the old line.
    if (!m_strokes.isEmpty() && point.x() < width() * .16 && point.y() >= height() * .32
        && m_strokes.last().last().x() > width() * .80) {
        const auto *pen = m_pen;
        emit wrapRequested(); // May clear the completed strokes synchronously.
        m_pen = pen;
    }
    m_input = input;
    addPoint(point);
    emit drawingStarted();
}

void InkCanvas::addPoint(const QPointF &point)
{
    if (!finite(point))
        return;
    // Keeping a captured stroke in bounds also reserves (-1, -1) for CSV separators.
    const QPointF bounded(qBound(qreal(0), point.x(), qMax(qreal(0), width())),
                          qBound(qreal(0), point.y(), qMax(qreal(0), height())));
    if (m_current.isEmpty() || m_current.back() != bounded) {
        m_current.append(bounded);
        update();
    }
}

void InkCanvas::finishStroke()
{
    m_input = Input::None;
    m_pen = nullptr;
    if (m_current.isEmpty())
        return;
    m_strokes.append(std::exchange(m_current, Stroke{}));
    update();
    emit inkChanged();
}

void InkCanvas::discardStroke()
{
    m_input = Input::None;
    m_pen = nullptr;
    if (m_current.isEmpty())
        return;
    m_current.clear();
    update();
}
