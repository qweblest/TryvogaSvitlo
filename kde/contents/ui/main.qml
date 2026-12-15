pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

PlasmoidItem {
    id: root
    readonly property bool isWindows:false
    readonly property bool launchAtLogin:false
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool desktop: Plasmoid.formFactor === PlasmaCore.Types.Planar
    property bool reportsOpen: false
    property string view: "events"
    property string fromSettings: "events"
    function settings() {
        fromSettings=view
        view="settings"
    }
    onExpandedChanged: {
        if (!root.desktop) root.view="events"
        if (root.expanded) powerMonitor.updateClock()
    }
    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar ? fullRepresentation : compactRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.icon: "notifications"
    Plasmoid.status: alertMonitor.alerting ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus
    toolTipMainText: alertMonitor.displayedHeading
    toolTipSubText: (alertMonitor.place ? alertMonitor.place + "\n" : "") + alertMonitor.info +
                    (alertMonitor.updated ? "\nДані мапи на " + alertMonitor.updated : "") +
                    (!alertMonitor.notifications ? "\nСповіщення вимкнено" : "") +
                    (powerMonitor.enabledChoice ? "\n\n"+powerMonitor.label+"\n"+powerMonitor.upcoming.description+" (Київ)" : "")
    toolTipTextFormat: Text.PlainText

    Updater { id: updater; opened:root.expanded || root.desktop }
    readonly property alias updates:updater
    PowerMonitor {
        id: powerMonitor
        soundEnabled:Plasmoid.configuration.powerSound
        selection:Plasmoid.configuration.electricity || ""
        lead:Plasmoid.configuration.remindMinutes
        previousReminder:Plasmoid.configuration.lastReminder || ""
        onReminded:key=>Plasmoid.configuration.lastReminder=key
    }
    Monitor {
        id: alertMonitor
        soundEnabled:Plasmoid.configuration.alertSound
        area: Plasmoid.configuration.area || ""
        mapOpen: (root.view === "map" || (root.view === "reports" && reportsOpen)) && (root.desktop || root.expanded)
        notifications: Plasmoid.configuration.notify
    }
    compactRepresentation: MouseArea {
        id: compact
        readonly property real edge:root.vertical ? width : height
        readonly property real extra:powerMonitor.enabledChoice ? (root.vertical ? 36 : Math.max(76, 4.4*Kirigami.Units.gridUnit)) : 0
        Layout.minimumWidth:root.vertical ? 0 : height+extra
        Layout.maximumWidth:root.vertical ? Infinity : height+extra
        Layout.minimumHeight:root.vertical ? width+extra : 0
        Layout.maximumHeight:root.vertical ? width+extra : Infinity
        hoverEnabled: true
        activeFocusOnTab: true
        Accessible.name: root.toolTipMainText+(powerMonitor.enabledChoice ? ". "+powerMonitor.upcoming.description : "")
        Accessible.role: Accessible.Button
        Accessible.onPressAction: root.expanded = !root.expanded
        onClicked: root.expanded = !root.expanded
        Keys.onSpacePressed: root.expanded = !root.expanded
        Keys.onReturnPressed: root.expanded = !root.expanded
        Badge {
            width:Math.max(1,Math.round(compact.edge*(compact.containsMouse ? 1 : 0.9)))
            x:(compact.edge-width)/2
            y:x
            height:width
            condition:alertMonitor.condition
        }
        Item {
            x:root.vertical?0:compact.edge
            y:root.vertical?compact.edge:0
            width:root.vertical?compact.width:compact.extra
            height:root.vertical?compact.extra:compact.height
            visible:powerMonitor.enabledChoice
            Column {
                anchors.centerIn:parent
                width:parent.width
                PC.Label {
                    width:parent.width
                    height:Math.min(15,parent.parent.height*0.44)
                    horizontalAlignment:Text.AlignHCenter
                    font.pixelSize:12
                    minimumPixelSize:7
                    fontSizeMode:Text.Fit
                    text:powerMonitor.upcoming.label
                }
                PC.Label {
                    width:parent.width
                    height:Math.min(20,parent.parent.height*0.56)
                    horizontalAlignment:Text.AlignHCenter
                    font.bold:true
                    font.pixelSize:16
                    minimumPixelSize:8
                    fontSizeMode:Text.Fit
                    text:powerMonitor.upcoming.value
                }
            }
        }
    }
    fullRepresentation: WidgetBody {
        shell:root
        prefs:Plasmoid.configuration
        monitor:alertMonitor
        electricity:powerMonitor
    }
}
