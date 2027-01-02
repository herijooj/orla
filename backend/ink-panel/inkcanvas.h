#pragma once

#include <QByteArray>
#include <QList>
#include <QPointer>
#include <QQuickPaintedItem>

class QMouseEvent;
class QPointingDevice;
class QQuickWindow;

class InkCanvas : public QQuickPaintedItem
{
    Q_OBJECT
    Q_PROPERTY(QColor inkColor MEMBER m_inkColor NOTIFY inkColorChanged)
    Q_PROPERTY(bool hasInk READ hasInk NOTIFY inkChanged)
    Q_PROPERTY(bool mouseEnabled READ mouseEnabled WRITE setMouseEnabled NOTIFY mouseEnabledChanged)

public:
    explicit InkCanvas(QQuickItem *parent = nullptr);

    bool hasInk() const;
    bool mouseEnabled() const;
    void setMouseEnabled(bool enabled);
    Q_INVOKABLE void undo();
    Q_INVOKABLE void clear();
    QByteArray csv() const;
    void paint(QPainter *painter) override;

signals:
    void inkColorChanged();
    void inkChanged();
    void wrapRequested();
    void drawingStarted();
    void mouseEnabledChanged();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseDoubleClickEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseUngrabEvent() override;

private:
    using Stroke = QList<QPointF>;
    enum class Input { None, Pen, Mouse };

    void watchWindow(QQuickWindow *window);
    void beginStroke(Input input, const QPointF &point);
    void addPoint(const QPointF &point);
    void finishStroke();
    void discardStroke();

    QPointer<QQuickWindow> m_watchedWindow;
    const QPointingDevice *m_pen = nullptr;
    QList<Stroke> m_strokes;
    Stroke m_current;
    Input m_input = Input::None;
    QColor m_inkColor;
    bool m_mouseEnabled = false;
};
