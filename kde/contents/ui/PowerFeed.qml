import QtQuick
import "Power.js" as Power

Item {
    id: feed
    property string sourceId: ""
    property var schedule: null
    property var request: null
    property string error: ""
    property double lastRequest: 0
    property double checked: 0
    property bool ready: false
    readonly property bool busy: request!==null
    readonly property bool canRefresh: !!sourceId && !busy && !cooldown.running
    function stop() {
        deadline.stop()
        const old=request
        request=null
        if (old) old.abort()
    }
    function reset() {
        stop()
        cooldown.stop()
        schedule=null
        error=""
        lastRequest=checked=0
        if (sourceId) refresh()
    }
    function refresh() {
        const id=sourceId
        const address=Power.url(id)
        // Source changes fire before derived bindings such as canRefresh settle.
        if (!address || request!==null || cooldown.running) return
        lastRequest=Date.now()
        cooldown.start()
        const xhr=new XMLHttpRequest()
        request=xhr
        xhr.onreadystatechange=function() {
            if (xhr.readyState!==XMLHttpRequest.DONE || feed.request!==xhr || id!==feed.sourceId) return
            deadline.stop()
            feed.request=null
            if (xhr.status!==200) {
                feed.error="Не вдалося оновити графік. Перевірте з’єднання."
                return
            }
            try {
                const fresh=Power.parse(xhr.responseText,id,Date.now())
                if (feed.schedule && fresh.stamp<feed.schedule.stamp) throw Error("older schedule")
                feed.schedule=fresh
                feed.checked=Date.now()
                feed.error=""
            } catch (e) { feed.error="Джерело повернуло некоректний графік" }
        }
        xhr.open("GET",address)
        deadline.start()
        xhr.send()
    }
    function tick(now) {
        if (!sourceId || busy) return
        const age=now-lastRequest
        if (age<0 || age>=(error ? 120000 : 600000)) refresh()
    }
    function problem(now) {
        if (!sourceId) return ""
        if (error) return error
        if (!schedule) return busy ? "Завантаження графіка…" : "Немає даних"
        if (now-checked>900000 || now<checked-300000) return "Потрібне оновлення графіка"
        return Power.issue(schedule,now)
    }
    Timer { id: cooldown; interval: 20000 }
    Timer {
        id: deadline
        interval: 14000
        onTriggered: { feed.stop(); feed.error="Джерело графіків не відповідає" }
    }
    onSourceIdChanged: if (ready) reset()
    Component.onCompleted: { ready=true; reset() }
    Component.onDestruction: stop()
}
