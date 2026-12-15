pragma ValueTypeBehavior: Addressable

import QtQuick
import org.kde.plasma.workspace.dbus as DBus

QtObject {
    id: notifier
    property bool failed: false
    property bool soundError:sound.status===Loader.Error || (!!sound.item && sound.item.unavailable)
    property Loader sound: Loader {
        active:false
        source:"AudioCue.qml"
    }
    function ring(kind) {
        sound.active=true
        if (sound.item) sound.item.ring(kind)
    }
    property var requests: []
    property int statusId: 0
    function send(title, body, critical, isTest) {
        const service = "org.freedesktop.Notifications"
        const reply = DBus.SessionBus.asyncCall({
            service: service, path: "/org/freedesktop/Notifications",
            iface: service, member: "Notify",
            arguments: ["Повітряна тривога", isTest ? 0 : statusId,
                        critical ? "dialog-warning" : "notifications",
                        title, body, [], {urgency: new DBus.byte(critical ? 2 : 1)}, -1]
        })
        requests.push(reply)
        const finish = function() {
            notifier.requests = notifier.requests.filter(request => request !== reply)
            notifier.failed = reply.isError
            if (!isTest && !reply.isError) notifier.statusId = Number(reply.value)
        }
        if (reply.isFinished) finish()
        else reply.finished.connect(finish)
    }
    function test() {
        send("Тест сповіщень", "Віджет може надсилати сповіщення KDE. Це лише перевірка.", false, true)
    }
}
