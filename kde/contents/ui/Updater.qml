pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: updater
    required property bool opened
    property string state:"idle"
    property string version:""
    property string sha:""
    property bool confirm:false
    property double checkedAt:0
    property bool dismissed:false
    readonly property bool busy:state==="checking" || state==="installing"
    readonly property bool banner:!dismissed && ["available","installing","failed","installed"].includes(state)
    function check() {
        if (!opened || busy || state==="installed") return
        if (Date.now()-checkedAt<90000 && Date.now()>=checkedAt) return
        checkedAt=Date.now()
        state="checking"
        helper.active=true
        if (helper.item) {
            deadline.interval=30000
            deadline.restart()
            helper.item.run("","")
        } else state="error"
    }
    function install() {
        if (!helper.item || !confirm || (state!=="available" && state!=="failed")) return
        confirm=false
        state="installing"
        deadline.interval=510000
        deadline.restart()
        helper.item.run(version,sha)
    }
    function finish(output) {
        const installing=state==="installing"
        if (!busy) return
        deadline.stop()
        let result={}
        try {result=JSON.parse(output)} catch(e) {}
        if (installing) {
            state=result.state==="installed" ? "installed" : "failed"
            return
        }
        if (result.state==="available" && /^[0-9]+\.[0-9]+\.[0-9]+$/.test(result.version) && /^[0-9a-f]{64}$/.test(result.sha)) {
            version=result.version
            sha=result.sha
            state="available"
        } else state=result.state==="current" || result.state==="local" ? result.state : "error"
    }
    Loader {id:helper; active:false; source:"UpdateTransport.qml"}
    Connections {
        target:helper.item
        function onFinished(output) {updater.finish(output)}
    }
    Timer {id:deadline; onTriggered:updater.finish("")}
    onOpenedChanged: {
        if (opened) {
            dismissed=false
            Qt.callLater(check)
        } else confirm=false
    }
    Component.onCompleted:Qt.callLater(check)
}
