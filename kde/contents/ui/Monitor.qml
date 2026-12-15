import QtQuick
import "Status.js" as Status
import "Watch.js" as Watch

Item {
    id: monitor
    required property string area
    required property bool notifications
    property bool soundEnabled:false
    readonly property bool soundError:notifier.soundError
    function previewSound() { notifier.ring("alert") }
    property bool mapOpen: false
    readonly property var keys: Watch.decode(area)
    readonly property bool polling: keys.length>0 || mapOpen
    property var readings: []
    readonly property var summary: Watch.summary(readings)
    readonly property bool multiple: keys.length>1
    readonly property string place: condition==="waiting" ? Watch.names(keys.map(k=>({key:k})),2) : summary.place
    readonly property string detail: condition==="waiting" ? "" :
        readings.slice(0,10).map(r=>Watch.label(r.key)+" — "+Status.heading(r.state)).join("\n") +
        (readings.length>10 ? "\nЩе "+(readings.length-10)+" · повний список у налаштуваннях" : "")
    function stateOf(key) {
        const r = readings.find(row=>row.key===key)
        return condition==="waiting" ? "waiting" : r ? r.state : ""
    }
    property var snapshot: null
    property double latest: 0
    property string mapProblem: ""
    property bool retrying:false
    readonly property string displayedHeading:retrying && snapshot ?
        "Останні дані "+updated+" · "+heading : heading
    readonly property string mapTime: snapshot ? Qt.formatTime(new Date(snapshot.stamp), "HH:mm:ss") : ""
    readonly property bool busy: activeRequest !== null
    readonly property bool alerting: Status.alerting(condition)
    readonly property string heading: condition==="waiting" ? Status.heading(condition) : summary.heading
    readonly property string updated: lastStamp
        ? Qt.formatDateTime(new Date(lastStamp), condition === "unknown" ? "dd.MM HH:mm" : "HH:mm:ss") : ""
    readonly property bool canRefresh: !busy && !cooldown.running
    readonly property string info: {
        if (retrying) return "Не вдалося оновити дані. Повторюємо запит."
        if (condition === "setup") return "Натисніть, щоб відкрити мапу. Регіон можна вибрати в налаштуваннях."
        if (condition === "waiting") return "Отримуємо дані з мапи."
        if (condition === "unknown") return problem
        if (multiple && summary.missing.length) return "Без даних — " + Watch.names(summary.missing,2) + ". Перевірте офіційні сповіщення."
        if (multiple && alerting) return "Перевірте стан кожної території в налаштуваннях."
        if (condition === "partial") return "Районів із тривогою: " + count + ". Уточніть свій район."
        if (condition === "active") return "Прямуйте до найближчого укриття."
        return "За даними мапи повітряних тривог."
    }
    property string monitoredArea: ""
    property string condition: "setup"
    property string problem: ""
    property double lastStamp: 0
    property double requestedAt: 0
    property int count: 0
    property var activeRequest: null
    property int failures: 0
    property bool started: false
    property alias notificationError: notifier.failed

    Notifier { id: notifier }
    function test() { notifier.test() }
    function announce(enabledNow) {
        if (!notifications) return
        const notice=Watch.message(readings,enabledNow)
        if (!notice) return
        if (soundEnabled && notice.sound) previewSound()
        notifier.send(notice.title,notice.body,notice.critical,false)
    }
    function observe(next) {
        readings=Watch.scan(keys,next,readings)
        condition=summary.state
        problem=summary.missing.length ? summary.missing[0].error : ""
        count=readings.length===1 ? readings[0].count : summary.active.length
        if (next.stamp && summary.missing.length<readings.length) lastStamp=next.stamp
        announce(false)
    }
    // Bridge one transient fetch failure, never a malformed/conflicting payload.
    // Do not emit a clear or extend the original timestamp while retrying.
    function transientFailure(reason) {
        const now=Date.now()
        if (!retrying && Status.reusable(snapshot,now) && condition!=="unknown") {
            retrying=true
            mapProblem=reason
            retry.restart()
            return
        }
        offline(reason)
        if (failures===1) retry.restart()
    }
    function offline(reason) {
        retrying=false
        snapshot = null
        mapProblem = reason
        if (keys.length) {
            failures++
            observe({error:reason})
        }
    }
    function accept(next) {
        if (next.error) {
            offline(next.error)
            return
        }
        retry.stop()
        retrying=false
        failures=0
        if (keys.length) observe(next)
        latest = next.stamp
        // Never paint a contradictory all-clear on the fallback map.
        if (summary.missing.some(r=>r.conflict)) {
            snapshot = null
            mapProblem = "Суперечливі дані. Перевірте офіційні сповіщення."
        } else {
            snapshot = next
            mapProblem = ""
        }
    }
    function cancel() {
        const old = activeRequest
        activeRequest = null
        timeout.stop()
        if (old) old.abort()
    }
    function restart() {
        cancel()
        retry.stop()
        retrying=false
        monitoredArea = area
        lastStamp = 0
        // Keep event history for retained places, including across list edits.
        readings = readings.filter(row=>keys.includes(row.key))
        failures = 0
        condition = keys.length ? "waiting" : "setup"
        if (snapshot && Status.fresh(snapshot.stamp, Date.now()) && Date.now() - requestedAt < 35000) {
            if (keys.length) observe(snapshot)
        } else {
            snapshot = null
            requestedAt = 0
            if (polling) refresh()
        }
    }
    function refresh() {
        if (!polling || activeRequest!==null) return
        const now = Date.now()
        if (now >= requestedAt && now - requestedAt < 5000) return
        requestedAt = now
        cooldown.restart()
        const request = new XMLHttpRequest()
        activeRequest = request
        request.onreadystatechange = function() {
            if (request.readyState !== XMLHttpRequest.DONE || monitor.activeRequest !== request) return
            timeout.stop()
            monitor.activeRequest = null
            if (request.status !== 200) {
                monitor.transientFailure(request.status ? "Джерело тривог повернуло HTTP "+request.status : "Джерело тривог недоступне. Повторюємо запит.")
                return
            }
            monitor.accept(Status.parse(request.responseText, request.getResponseHeader("Last-Modified"),
                                        Date.now(), monitor.latest))
        }
        request.open("GET", Status.url)
        request.setRequestHeader("Cache-Control", "no-cache")
        timeout.start()
        request.send()
    }

    Timer { id:retry; interval:5200; onTriggered:monitor.refresh() }
    Timer { id: cooldown; interval: 5000 }
    Timer {
        id: timeout
        interval: 14000
        onTriggered: {
            monitor.cancel()
            monitor.transientFailure("Джерело тривог не відповідає. Повторюємо запит.")
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: monitor.polling
        onTriggered: {
            const now = Date.now()
            const gap = now - monitor.requestedAt
            if (gap < 0 || gap > 35000) {
                monitor.cancel()
                monitor.retrying=false
                monitor.snapshot = null
                if (monitor.keys.length) monitor.condition = "waiting"
            } else if (monitor.retrying && !Status.reusable(monitor.snapshot, now)) {
                monitor.offline("Зв’язок із джерелом втрачено. Повторюємо запит.")
            } else if (monitor.snapshot && !Status.fresh(monitor.snapshot.stamp, now)) {
                monitor.offline("Дані застаріли. Перевірте офіційні сповіщення.")
            }
            if (gap < 0 || gap >= Status.pollMs) monitor.refresh()
        }
    }
    onMapOpenChanged: {
        if (started && mapOpen) {
            const now = Date.now()
            if (snapshot && (!Status.fresh(snapshot.stamp, now) || now - requestedAt > 35000))
                snapshot = null
            if (!snapshot || now - requestedAt >= Status.pollMs) refresh()
        }
    }
    onAreaChanged: {
        // Apply the cached snapshot once the new selection has settled.
        if (started) {
            cancel()
            Qt.callLater(monitor.restart)
        }
    }
    onNotificationsChanged: {
        if (started && notifications) {
            if (area===monitoredArea && alerting) announce(true)
            else if (area!==monitoredArea) readings=[]
        }
    }
    Component.onCompleted: { started = true; restart() }
    Component.onDestruction: cancel()
}
