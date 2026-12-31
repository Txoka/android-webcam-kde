#include <QtDBus>
#include <QtQml>

namespace {
const QString service = "org.freedesktop.systemd1";
const QString manager = service + ".Manager";
const QString root = "/org/freedesktop/systemd1";
const QString unit = "android-webcam.service";
const QString path = root + "/unit/android_2dwebcam_2eservice";
const QString properties = "org.freedesktop.DBus.Properties";

QDBusMessage request(const QString &method) {
    return QDBusMessage::createMethodCall(service, root, manager, method);
}
}

class Controller : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString state READ state NOTIFY changed)
    QDBusConnection bus = QDBusConnection::sessionBus();
    QString current = "loading";
    int generation = 0;

    void update(const QString &value) {
        if (current != value) {
            current = value;
            emit changed();
        }
    }

    void report(const QString &error) {
        QProcess::startDetached("notify-send", {"Android Webcam", error});
    }

public:
    Controller() {
        bus.connect(service, path, properties, "PropertiesChanged", this,
                    SLOT(propertiesChanged(QString,QVariantMap,QStringList)));
        bus.connect(service, root, manager, "UnitRemoved", this, SLOT(unitRemoved(QString)));
        bus.asyncCall(request("Subscribe"));
        refresh();
    }
    QString state() const { return current; }

    Q_INVOKABLE QStringList usbDevices() const {
        return QDir("/dev/v4l/by-id").entryList({"usb-*-video-index0"}, QDir::Files | QDir::System);
    }

    Q_INVOKABLE void scan(const QString &serial) {
        auto process = new QProcess(this);
        connect(process, &QProcess::finished, this, [this, process](int code) {
            auto result = QJsonDocument::fromJson(process->readAllStandardOutput());
            emit scanned(code == 0 ? result.array().toVariantList() : QVariantList{});
            process->deleteLater();
        });
        connect(process, &QProcess::errorOccurred, this, [this, process](auto error) {
            if (error == QProcess::FailedToStart) {
                emit scanned({});
                process->deleteLater();
            }
        });
        QString helper = QDir::homePath() + "/.local/lib/android-webcam-kde/webcam.py";
        if (!QFile::exists(helper))
            helper = "/usr/lib/android-webcam-kde/webcam.py";
        process->start("/usr/bin/python3", {helper, "--list", serial.trimmed()});
    }

    Q_INVOKABLE void toggle(const QString &facing, const QString &size, int fps,
                            const QString &serial, const QString &usb = QString()) {
        if (current == "loading" || current == "deactivating")
            return;
        const bool start = current == "inactive";
        if (start) {
            QSaveFile file(QDir::homePath() + "/.config/android-webcam-kde.json");
            QJsonObject config{{"facing", facing}, {"size", size}, {"fps", fps},
                               {"serial", serial.trimmed()}, {"usb", usb}};
            auto data = QJsonDocument(config).toJson();
            if (!file.open(QIODevice::WriteOnly) ||
                !file.setPermissions(QFile::ReadOwner | QFile::WriteOwner) ||
                file.write(data) != data.size() || !file.commit()) {
                report("Cannot save camera settings.");
                return;
            }
        }
        // Acknowledge a failed attempt without launching another camera process.
        const bool reset = current == "failed";
        auto call = request(reset ? "ResetFailedUnit" : start ? "StartUnit" : "StopUnit");
        call << unit;
        if (!reset)
            call << QString("replace");
        auto watcher = new QDBusPendingCallWatcher(bus.asyncCall(call), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
            if (watcher->isError())
                report(watcher->error().message());
            watcher->deleteLater();
            refresh();
        });
    }
signals:
    void changed();
    void scanned(QVariantList cameras);

private slots:
    void unitRemoved(const QString &name) {
        if (name == unit) {
            ++generation;
            update("inactive");
        }
    }
    void propertiesChanged(const QString &, const QVariantMap &values,
                           const QStringList &invalidated) {
        if (values.contains("ActiveState") || values.contains("StatusText") ||
            invalidated.contains("ActiveState") || invalidated.contains("StatusText"))
            refresh();
    }
private:
    void refresh() {
        // Read both interfaces in one snapshot. The supervisor stays active while
        // waiting for ADB, but only a confirmed V4L2 producer is live.
        auto call = QDBusMessage::createMethodCall(service, path, properties, "GetAll");
        call << QString();
        auto watcher = new QDBusPendingCallWatcher(bus.asyncCall(call), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this,
                [this, watcher, epoch = ++generation] {
            QDBusPendingReply<QVariantMap> reply = *watcher;
            watcher->deleteLater();
            if (epoch != generation)
                return;
            const auto snapshot = reply.value();
            const auto state = snapshot.value("ActiveState", "inactive").toString();
            if (state == "active" && snapshot.value("StatusText") == "Waiting for phone")
                update("waiting");
            else
                update(state);
        });
    }
};

class WebcamPlugin : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override {
        qmlRegisterType<Controller>(uri, 1, 0, "WebcamController");
    }
};
#include "controller.moc"
