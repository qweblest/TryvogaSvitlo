pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Fusion as PC
import org.kde.kirigami as Kirigami
import "EventPolicy.js" as Policy

Item {
    id: page
    required property Updater updates
    required property bool windows
    required property Monitor feed
    required property var prefs
    property int actionSpace:0
    required property bool opened
    required property PowerMonitor power
    required property bool schedules
    signal selectTab(bool isPower)
    signal localMap()
    signal configure()
    readonly property int u: Kirigami.Units.gridUnit
    readonly property bool wide: width>=26*u
    readonly property bool supported: Policy.canHost(Qt.application.name)
    readonly property var web: engine.item
    readonly property string issue: !supported ?
        "Мапа подій працює в оболонці Plasma. Додайте віджет на панель KDE." :
        session.status===Loader.Error || engine.status===Loader.Error ?
            "Для мапи подій потрібен Qt WebEngine. У Kali встановіть модуль і повторно увійдіть у сеанс Plasma." :
        web ? web.problem : ""
    function retry() {
        if (web) web.retry()
        else {
            session.active=false
            session.active=true
        }
    }

    // Keep one profile per applet. Closing the popup releases the page and its
    // network activity, while rapid reopenings reuse the same storage handle.
    Loader {
        id: session
        active: false
        source: "MapSession.qml"
    }
    // A hidden tab keeps its document, zoom, open panel and scroll position.
    // Release WebEngine when the entire popup closes, also on Windows.
    property bool visited: false
    property bool powerVisited:false
    readonly property bool showingPower:opened && visible && schedules
    onShowingPowerChanged:if(showingPower)powerVisited=true
    readonly property bool showingMap: opened && visible && !schedules
    function ensureSession() {
        if (!opened) { visited=false;powerVisited=false }
        else if (showingPower) powerVisited=true
        else if (showingMap && supported) {
            visited=true
            session.active=true
        }
    }
    onShowingMapChanged: ensureSession()
    onOpenedChanged: ensureSession()
    Component.onCompleted: ensureSession()

    Connections {
        target: page.web
        function onRefused() { notice.restart() }
    }
    Timer { id: notice; interval: 3400 }
    ColumnLayout {
        anchors.fill:parent
        anchors.margins:page.u*0.4
        spacing:Kirigami.Units.smallSpacing*1.5
        RowLayout {
            Layout.fillWidth:true
            Layout.rightMargin:page.actionSpace
            PC.TabBar { background: Item {}
                Layout.preferredWidth:Math.min(page.width*0.67,14*page.u)
                currentIndex:page.schedules ? 1 : 0
                PanelTab { text:"Мапа"; onClicked:page.selectTab(false) }
                PanelTab { text:"Графіки"; onClicked:page.selectTab(true) }
            }
            PC.Label {
                Layout.fillWidth:true
                horizontalAlignment:Text.AlignRight
                opacity:0.75
                text:page.wide ? (page.schedules ? "Київський час" : "alerts.in.ua") : ""
                elide:Text.ElideRight
            }
            PC.ToolButton {
                icon.name:"view-refresh"
                Accessible.name:page.schedules ? "Оновити графіки" : "Оновити мапу подій"
                text:page.wide ? "Оновити" : "↻"
                enabled:page.schedules ? page.power.canRefresh : !!page.web && !page.web.loading
                onClicked:page.schedules ? page.power.refresh() : page.retry()
            }
        }
        UpdateBar { updater:page.updates; windows:page.windows; Layout.fillWidth:true }
        Loader {
            Layout.fillWidth:true
            Layout.fillHeight:true
            visible:page.schedules
            active:page.opened && page.powerVisited
            sourceComponent:PowerPage {
                monitor:page.power
                prefs:page.prefs
                onConfigure:page.configure()
            }
        }
        Item {
            visible:!page.schedules
            Layout.fillWidth:true
            Layout.fillHeight:true
            clip:true
            Loader {
                id: engine
                anchors.fill:parent
                active:page.opened && page.visited && session.status===Loader.Ready
                sourceComponent:session.item ? session.item.pageComponent : null
                asynchronous:false
                visible:!page.issue
                focus:active && page.showingMap
                onLoaded:item.start(page.prefs)
            }
            PC.ProgressBar {
                anchors.top:parent.top
                anchors.left:parent.left
                anchors.right:parent.right
                visible:!!page.web && page.web.loading
                value:page.web ? page.web.loadProgress/100 : 0
            }
            ColumnLayout {
                anchors.centerIn:parent
                width:Math.min(parent.width-24,25*page.u)
                spacing:12
                visible:!!page.issue
                PC.Label {
                    text:"Мапа подій недоступна"
                    font.bold:true
                    Layout.fillWidth:true
                    horizontalAlignment:Text.AlignHCenter
                    wrapMode:Text.Wrap
                }
                PC.Label {
                    text:page.issue
                    Layout.fillWidth:true
                    horizontalAlignment:Text.AlignHCenter
                    wrapMode:Text.Wrap
                }
                PC.TextField {
                    visible:session.status===Loader.Error || engine.status===Loader.Error
                    text:"sudo apt install qml6-module-qtwebengine"
                    readOnly:true
                    selectByMouse:true
                    Layout.fillWidth:true
                }
                PanelButton {
                    Layout.alignment:Qt.AlignHCenter
                    text:"Повторити"
                    visible:page.supported
                    onClicked:page.retry()
                }
                PanelButton {
                    Layout.alignment:Qt.AlignHCenter
                    text:"Відкрити резервну мапу"
                    onClicked:page.localMap()
                }
            }
        }
        Rectangle { implicitHeight:1; color:palette.mid; Layout.fillWidth:true }
        RowLayout {
            Layout.fillWidth:true
            spacing:page.u*0.6
            Badge {
                Layout.preferredWidth:page.u*1.8
                Layout.preferredHeight:page.u*1.8
                condition:page.feed.condition
            }
            ColumnLayout {
                Layout.fillWidth:true
                spacing:1
                PC.Label {
                    Layout.fillWidth:true
                    font.bold:true
                    text:notice.running ? "Зовнішнє посилання заблоковано" :
                          page.feed.area ? page.feed.displayedHeading : "Сповіщення для регіону"
                    elide:Text.ElideRight
                }
                PC.Label {
                    Layout.fillWidth:true
                    text:page.feed.area && !page.feed.multiple && page.feed.condition==="unknown" ? page.feed.info :
                         page.feed.area ? page.feed.place + (page.feed.notifications?"":" · вимкнено") :
                           "Виберіть територію в налаштуваннях"
                    font.pixelSize:page.u*0.68
                    elide:Text.ElideRight
                    HoverHandler { id:placeHover }
                    PC.ToolTip.visible:placeHover.hovered && page.feed.multiple && !!page.feed.detail
                    PC.ToolTip.delay:350
                    PC.ToolTip.text:page.feed.detail
                    textFormat:Text.PlainText
                }
            }
            PanelButton {
                text:"Налаштування"
                icon.name:"configure"
                onClicked:page.configure()
            }
        }
    }
}
