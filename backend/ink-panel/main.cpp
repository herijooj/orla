// SPDX-License-Identifier: GPL-3.0-or-later
#include "inkcanvas.h"
#include <LayerShellQt/Window>
#include <QFile>
#include <QGuiApplication>
#include <QFileSystemWatcher>
#include <QFileInfo>
#include <QJsonDocument>
#include <QStandardPaths>
#include <QProcess>
#include <QQmlContext>
#include <QQuickView>
#include <QSignalSpy>
#include <QSocketNotifier>
#include <unistd.h>
#include <QTest>
#include <QTimer>

class Preview : public QObject {
    Q_OBJECT
    QProcess *active = nullptr;
    QByteArray candidate;
    bool attached;
public:
    explicit Preview(bool attached) : attached(attached) {}
    Q_INVOKABLE bool send(const QString &action) {
        if (!attached) return false;
        QByteArray line;
        if ((action == "insert" || action == "draft") && !candidate.isEmpty() && candidate.size() <= 3000)
            line = (action == "draft" ? "draft: " : "insert ") + candidate.toBase64();
        else if (action == "space" || action == "backspace" || action == "enter" ||
                 action == "cancel" || action == "finish" || action == "word")
            line = action.toLatin1();
        else return false;
        line += '\n';
        return ::write(STDOUT_FILENO, line.constData(), line.size()) == line.size();
    }
    Q_INVOKABLE void cancel() {
        candidate.clear();
        if (!active) return;
        auto *old = active;
        active = nullptr;
        old->kill();
    }
    Q_INVOKABLE void recognize(InkCanvas *canvas, QString locale, int height) {
        run(canvas->csv(), locale, height);
    }
    void run(const QByteArray &csv, QString locale, int height) {
        cancel();
        auto *job = new QProcess(this);
        active = job;
        auto finish = [this, job](bool ok, bool unavailable = false) {
            job->deleteLater();
            if (active != job) return;
            active = nullptr;
            if (unavailable) {
                emit result(tr("Cannot start WritePad — check installation"), false);
            } else if (ok) {
                candidate = job->readAllStandardOutput().trimmed();
                emit result(QString::fromUtf8(candidate), !candidate.isEmpty() && candidate.size() <= 3000);
            } else {
                const auto error = job->readAllStandardError();
                if (error.contains("failed to load"))
                    emit result(tr("Could not load dictionary"), false);
                else if (error.contains("no recognition result") || error.contains("no vertical extent"))
                    emit result(QString(), false);
                else
                    emit result(tr("Recognition failed — try clearing the line"), false);
            }
        };
        connect(job, &QProcess::finished, this, [finish](int code, QProcess::ExitStatus status) {
            finish(status == QProcess::NormalExit && code == 0);
        });
        connect(job, &QProcess::errorOccurred, this, [finish](QProcess::ProcessError error) {
            if (error == QProcess::FailedToStart) finish(false, true);
        });
        QTimer::singleShot(5000, job, [job] { job->kill(); });
        // Keep the store path in UTF-8 so Nix can discover the runtime dependency.
        job->start(QString::fromUtf8(RECOGNIZER), {locale, QString::number(height)});
        job->write(csv);
        job->closeWriteChannel();
    }
signals:
    void result(QString text, bool canInsert);
};

int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    const bool smoke = app.arguments().contains("--smoke-test");
    qmlRegisterType<InkCanvas>("Orla.Ink", 1, 0, "InkCanvas");
    const bool attached = !smoke && app.arguments().contains("--stevia");
    // Stevia holds stdin open for the lifetime of this input context.
    if (attached) {
        auto *pipe = new QSocketNotifier(STDIN_FILENO, QSocketNotifier::Read, &app);
        QObject::connect(pipe, &QSocketNotifier::activated, &app, &QCoreApplication::quit);
    }
    Preview preview(attached);
    QQuickView view;
    view.setTitle("Orla · Handwriting");
    auto read = [](const QString &path) {
        if (path.isEmpty()) return QByteArray();
        QFile file(path);
        return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
    };
    auto profile = [&](const QString &path) {
        return QJsonDocument::fromJson(read(path)).toVariant().toMap();
    };
    auto *context = view.rootContext();
    context->setContextProperty("baseStyle", profile(":/style.json"));
    context->setContextProperty("hostStyle", profile(qEnvironmentVariable("ORLA_PROFILE")));
    context->setContextProperty("userStyle", profile(qEnvironmentVariable("ORLA_CONFIG",
        QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/orla/settings.json")));
    const auto state = QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation);
    const auto theme = qEnvironmentVariable("TABLET_THEME", state + "/orla-theme");
    QFileSystemWatcher watcher;
    auto loadTheme = [&] {
        if (!watcher.files().contains(theme)) watcher.addPath(theme);
        context->setContextProperty("lightTheme", read(theme).trimmed() == "light");
    };
    watcher.addPath(QFileInfo(theme).absolutePath());
    QObject::connect(&watcher, &QFileSystemWatcher::fileChanged, &view, loadTheme);
    QObject::connect(&watcher, &QFileSystemWatcher::directoryChanged, &view, loadTheme);
    loadTheme();
    const int heightIndex = app.arguments().indexOf("--keyboard-height");
    const int height = heightIndex > 0 ? app.arguments().value(heightIndex + 1).toInt() : 0;
    context->setContextProperty("keyboardHeight", attached && height >= 180 ? height : 330);
    view.setResizeMode(QQuickView::SizeRootObjectToView);
    view.rootContext()->setContextProperty("worker", &preview);
    view.rootContext()->setContextProperty("attachedToStevia", attached);
    context->setContextProperty("allowFlow", attached && !app.arguments().contains("--manual-only"));
    view.rootContext()->setContextProperty("allowMouse", !app.arguments().contains("--pen-only"));
    if (app.platformName().startsWith("wayland")) {
        using Layer = LayerShellQt::Window;
        auto *layer = Layer::get(&view);
        layer->setScope("orla-ink-preview");
        layer->setAnchors(Layer::Anchors(Layer::AnchorBottom) | Layer::AnchorLeft | Layer::AnchorRight);
        layer->setLayer(Layer::LayerOverlay);
        layer->setExclusiveZone(attached ? -1 : 0);
        layer->setKeyboardInteractivity(Layer::KeyboardInteractivityNone);
    }
    view.setSource(QUrl("qrc:/Panel.qml"));
    if (view.status() != QQuickView::Ready) return 1;
    view.show();
    if (smoke) {
        if (!QTest::qWaitForWindowExposed(&view)) return 2;
        auto *canvas = view.rootObject()->findChild<InkCanvas *>();
        if (!canvas) return 3;
        QPoint p = canvas->mapToScene({40, 30}).toPoint();
        QTest::mousePress(&view, Qt::LeftButton, {}, p);
        QTest::mouseMove(&view, p + QPoint(10, 50));
        QTest::mouseRelease(&view, Qt::LeftButton, {}, p + QPoint(20, 90));
        if (!canvas->hasInk() || canvas->csv().isEmpty()) return 4;
        QSignalSpy reply(&preview, &Preview::result);
        if (!reply.wait(6000)) return 8;
        canvas->undo();
        if (canvas->hasInk()) return 5;
        QFile sample;
        if (!sample.open(stdin, QIODevice::ReadOnly)) return 6;
        QObject::connect(&preview, &Preview::result, &app, [&](QString text) {
            app.exit(text.contains("pen", Qt::CaseInsensitive) ? 0 : 7);
        });
        preview.run(sample.readAll(), "en-US", 50);
    }
    return app.exec();
}
#include "main.moc"
