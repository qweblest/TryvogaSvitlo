pragma ComponentBehavior: Bound
import QtQuick
import "Colors.js" as Colors
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Item {
    id: content
    required property var shell
    required property var prefs
    property int actionSpace:0
    readonly property var scheme:Colors.palette(prefs.look,prefs.surface,prefs.accent,prefs.mapOptions)
    palette.window:scheme.bg
    palette.windowText:scheme.text
    palette.button:scheme.face
    palette.buttonText:scheme.button
    palette.base:scheme.face
    palette.text:scheme.button
    palette.highlight:scheme.accent
    palette.highlightedText:scheme.onAccent
    palette.link:scheme.link
    palette.mid:scheme.edge
    Rectangle {
        // Plasma puts a small frame around the applet. Extend just the
        // background into its inset, leaving the interactive area unchanged.
        readonly property var popup:content.panel && !content.shell.isWindows ? content.Window.window : null
        readonly property real dx:popup ? (popup.width-content.width)/2 : 0
        readonly property real dy:popup ? (popup.height-content.height)/2 : 0
        anchors.fill:parent
        anchors.margins:dx>0 && dy>0 && dx<=24 && dy<=24 ? -Math.min(dx,dy) : 0
        radius:anchors.margins<0 ? Math.min(10,-anchors.margins) : 0
        color:content.scheme.bg
    }
    required property Monitor monitor
    required property PowerMonitor electricity
    readonly property int u: Kirigami.Units.gridUnit
    readonly property bool panel: !content.shell.desktop
    implicitWidth: (panel ? 40 : 25) * u
    implicitHeight: (panel ? 34 : 25) * u
    Layout.minimumWidth: (panel ? 26 : 19) * u
    Layout.minimumHeight: (panel ? 24 : 21) * u
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight

    property string region: ""
    property string district: ""
    property string origin: "map"
    function history(r,d) {
        origin=content.shell.view
        region=r
        district=d
        content.shell.view="history"
    }
    function report(index,place) {
        content.shell.view="reports"
        reports.open(index,place)
    }
    Reports {
        id:reports
        anchors.fill:parent
        visible:content.shell.view==="reports"
        feed:monitor
        labels:content.prefs.labels
        light:content.prefs.light
        onBack:content.shell.view="map"
        onInspect:(r,d)=>content.history(r,d)
    }
    Binding {target:content.shell;property:"reportsOpen";value:reports.live}
    Events {
        updates:content.shell.updates
        windows:content.shell.isWindows
        prefs:content.prefs
        actionSpace:content.actionSpace
        anchors.fill:parent
        feed:monitor
        visible:content.shell.view==="events" || content.shell.view==="power"
        power:electricity
        schedules:content.shell.view==="power"
        onSelectTab:isPower=>content.shell.view=isPower?"power":"events"
        opened:content.shell.desktop || content.shell.expanded
        onLocalMap:content.shell.view="map"
        onConfigure:content.shell.settings()
    }
    Overview {
        anchors.fill: parent
        visible: content.shell.view==="map"
        feed: monitor
        onConfigure:content.shell.settings()
        onEvents:content.shell.view="events"
        labels:content.prefs.labels
        light:content.prefs.light
        onReport:index=>content.report(index,"")
        onInspect:(r,d)=>content.history(r,d)
    }
    Loader {
        anchors.fill: parent
        active: content.shell.view==="history"
        sourceComponent: History {
            region: content.region
            district: content.district
            onDay:place=>content.report(2,place)
            backText:content.origin==="map"?"‹  Мапа":"‹  Список"
            onBack: content.shell.view=content.origin
        }
    }
    Loader {
        anchors.fill: parent
        active: content.shell.view==="settings"
        sourceComponent: Dashboard {
            prefs:content.prefs
            host:content.shell
            power:electricity
            showPower:content.shell.fromSettings==="power"
            feed: monitor
            onBack:content.shell.view=content.shell.fromSettings
            fallback: content.shell.fromSettings==="map"
            labels:content.prefs.labels
            light:content.prefs.light
            onSave: (area, enabled, labels, light, selection, minutes, options) => {
                content.prefs.look=options.look
                content.prefs.surface=options.surface
                content.prefs.accent=options.accent
                content.prefs.alertSound=options.alertSound
                content.prefs.powerSound=options.powerSound
                content.prefs.remindMinutes=minutes
                content.prefs.electricity=selection
                content.prefs.labels=labels
                content.prefs.light=light
                content.prefs.area=area
                content.prefs.notify=enabled
                content.shell.view=content.shell.fromSettings
            }
        }
    }
}
