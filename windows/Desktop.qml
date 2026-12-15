pragma ComponentBehavior: Bound
import QtQuick
import QtCore
import QtQuick.Controls.Fusion as PC

Window {
    id: root
    visible: true
    flags:Qt.Window | Qt.FramelessWindowHint
    readonly property bool isWindows:true
    property bool launchAtLogin:TrayBridge.enabledAtLogin()
    function setLogin(enabled) {
        if (enabled===launchAtLogin) return true
        if (!TrayBridge.changeLogin(enabled)) return false
        launchAtLogin=enabled
        return true
    }
    readonly property bool homeView:view==="events" || view==="power"
    title: "Тривога · Мапа та графіки"
    minimumWidth: 490
    minimumHeight: 455
    width: 732
    height: 624
    color:body.scheme.bg
    property bool reportsOpen: false
    readonly property bool desktop: false
    readonly property bool expanded: visible && visibility !== Window.Minimized
    property string view: "events"
    property string fromSettings: "events"
    function settings() {
        fromSettings = view
        view = "settings"
    }
    onClosing: close => {
        if (TrayBridge.available) {
            close.accepted = false
            hide()
        }
    }
    onVisibilityChanged: if (root.visibility === Window.Minimized && TrayBridge.available) hide()
    onExpandedChanged: if (expanded && watts) watts.updateClock()
    onViewChanged: if (view !== "settings" && cfg) Qt.callLater(cfg.sync)

    Settings {
        id: cfg
        location: settingsUrl
        property string area: ""
        property string mapOptions:""
        property string look:"map"
        property string surface:"#161d29"
        property string accent:"#58d8cd"
        property bool alertSound:true
        property bool powerSound:true
        property bool onlyMyGroup:false
        property bool notify: true
        property bool labels: true
        property bool light: false
        property string electricity: ""
        property int remindMinutes: 0
        property string lastReminder: ""
    }
    Updater { id: updater; opened:root.expanded || root.desktop }
    readonly property alias updates:updater
    PowerMonitor {
        id: watts
        soundEnabled:cfg.powerSound
        selection: cfg.electricity
        lead: cfg.remindMinutes
        previousReminder: cfg.lastReminder
        onReminded: key => { cfg.lastReminder=key; cfg.sync() }
    }
    Monitor {
        id: alerts
        soundEnabled:cfg.alertSound
        area: cfg.area
        notifications: cfg.notify
        mapOpen: root.expanded && (root.view==="map" || (root.view==="reports" && root.reportsOpen))
    }
    WidgetBody {
        id:body
        actionSpace:38
        anchors.rightMargin:root.homeView || root.view==="settings" ? 6 : 42
        anchors.fill: parent
        anchors.margins: 6
        shell: root
        prefs: cfg
        monitor: alerts
        electricity: watts
    }
    // Put window controls on the existing tab row. A separate title bar
    // would reduce the map height. The top edge also works on subpages.
    MouseArea {
        x:root.homeView ? 270 : 45
        y:5
        width:Math.max(0,parent.width-x-(root.homeView ? 140 : 53))
        height:root.homeView || root.view==="settings" ? 39 : 6
        cursorShape:Qt.SizeAllCursor
        onPressed:root.startSystemMove()
    }
    PC.ToolButton {
        anchors.top:parent.top
        anchors.right:parent.right
        anchors.rightMargin:10
        anchors.topMargin:12
        width:32
        height:32
        text:"×"
        font.pixelSize:22
        Accessible.name:TrayBridge.available?"Сховати у трей":"Закрити"
        onClicked:root.close()
        contentItem:Text {
            color:parent.hovered?"#ffffff":body.scheme.text
            text:parent.text
            font:parent.font
            horizontalAlignment:Text.AlignHCenter
            verticalAlignment:Text.AlignVCenter
        }
        background:Rectangle { radius:7; color:parent.hovered?"#bd3545":"transparent" }
    }
    Shortcut {
        sequence:"Escape"
        enabled:root.visible && root.homeView
        onActivated:root.close()
    }
    Repeater {
        model:[Qt.LeftEdge,Qt.RightEdge,Qt.TopEdge,Qt.BottomEdge,
               Qt.TopEdge|Qt.LeftEdge,Qt.TopEdge|Qt.RightEdge,
               Qt.BottomEdge|Qt.LeftEdge,Qt.BottomEdge|Qt.RightEdge]
        delegate:MouseArea {
            required property int modelData
            readonly property int side:modelData & (Qt.LeftEdge|Qt.RightEdge)
            readonly property int endSide:modelData & (Qt.TopEdge|Qt.BottomEdge)
            x:side===Qt.RightEdge ? parent.width-width:0
            y:endSide===Qt.BottomEdge ? parent.height-height:0
            width:side ? (endSide?9:5) : parent.width
            height:endSide ? (side?9:5) : parent.height
            cursorShape:!side ? Qt.SizeVerCursor : !endSide ? Qt.SizeHorCursor :
                        (side===Qt.LeftEdge)===(endSide===Qt.TopEdge) ? Qt.SizeFDiagCursor:Qt.SizeBDiagCursor
            onPressed:root.startSystemResize(modelData)
        }
    }
    // Compute these from the same models as Plasma, even with the window hidden.
    readonly property var indicators: [
        alerts.condition, alerts.displayedHeading+"\n"+alerts.place+
            (!alerts.notifications ? " · сповіщення вимкнено" : "")+"\n"+alerts.info,
        watts.enabledChoice ? watts.upcoming.value : "",
        watts.label+"\n"+watts.upcoming.description+" (Київ)",
        watts.upcoming.label
    ]
    function syncTray() {
        if (root.indicators) TrayBridge.update(...root.indicators)
    }
    onIndicatorsChanged: Qt.callLater(syncTray)
    Component.onCompleted: syncTray()
}
