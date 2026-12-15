pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Fusion as PC
import org.kde.kirigami as Kirigami
import "Archive.js" as Archive

Item {
    id: page
    signal back()
    signal day(string place)
    property string backText:"‹  Мапа"
    required property string region
    required property string district
    readonly property int u: Kirigami.Units.gridUnit
    property bool whole: !district
    readonly property string target: whole ? region : district
    property string message: ""
    property var rows: []
    property var request: null

    function cancel() {
        timeout.stop()
        const old=request
        request=null
        if (old) old.abort()
    }
    function fetch() {
        cancel()
        rows=[]
        const key=Archive.id(target)
        if (!key) {
            message="Для цієї території немає окремого архіву." +
                    (district && !whole ? " Перегляньте історію області." : "")
            return
        }
        message="Завантажуємо історію…"
        const xhr=new XMLHttpRequest()
        request=xhr
        xhr.onreadystatechange=function() {
            if (xhr.readyState!==XMLHttpRequest.DONE || page.request!==xhr) return
            timeout.stop()
            page.request=null
            try {
                if (xhr.status!==200 || xhr.responseText.length>524288) throw Error("HTTP")
                page.rows=Archive.parse(xhr.responseText,key)
                page.message=page.rows.length ? "" : "В останніх записах немає повітряних тривог."
            } catch (e) {
                page.message="Не вдалося отримати історію. Спробуйте ще раз."
            }
        }
        xhr.open("GET",Archive.base+key)
        timeout.start()
        xhr.send()
    }
    Timer {
        id: timeout
        interval: 10000
        onTriggered: { page.cancel(); page.message="Архів не відповідає. Спробуйте ще раз." }
    }
    Component.onCompleted: fetch()
    Component.onDestruction: cancel()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: page.u*0.5
        spacing: page.u*0.45
        RowLayout {
            PanelButton { text: page.backText; onClicked: page.back() }
            PC.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                font.bold: true
                text: "Історія тривог"
            }
            PanelButton {text:"За датою";onClicked:page.day(page.target)}
            PC.ToolButton {
                text: "Оновити"
                enabled: !page.request && !!Archive.id(page.target)
                onClicked: page.fetch()
            }
        }
        PC.Label {
            font.pixelSize: Math.round(page.u*1.08)
            font.bold: true
            Layout.fillWidth: true
            text: page.target
            wrapMode: Text.Wrap
        }
        RowLayout {
            visible: !!page.district
            PanelButton {
                text: "Район"
                highlighted: !page.whole
                onClicked: if (page.whole) { page.whole=false; page.fetch() }
            }
            PanelButton {
                text: page.region
                Layout.fillWidth: true
                highlighted: page.whole
                onClicked: if (!page.whole) { page.whole=true; page.fetch() }
            }
        }
        PC.Label {
            text: "Початок і відбій за місцевим часом"
            opacity: 0.78
            font.pixelSize: page.u*0.68
        }
        Rectangle { implicitHeight:1; color:palette.mid; Layout.fillWidth: true }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            PC.Label {
                anchors.centerIn: parent
                horizontalAlignment: Text.AlignHCenter
                width: parent.width*0.92
                wrapMode: Text.Wrap
                text: page.message
            }
            ListView {
                id: list
                anchors.fill: parent
                clip: true
                model: page.rows
                boundsBehavior: Flickable.StopAtBounds
                spacing: 4
                onModelChanged: positionViewAtBeginning()
                PC.ScrollBar.vertical: PC.ScrollBar {}
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property var record: modelData
                    width: list.width-page.u*0.85
                    height: labels.implicitHeight+page.u*1.1
                    radius: 7
                    color: Qt.rgba(0.46,0.55,0.70,0.11)
                    Rectangle {
                        height: parent.height-page.u*0.9
                        x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        radius: 1.5
                        color: row.record.ongoing ? "#f4546b" : "#25ac91"
                    }
                    ColumnLayout {
                        id: labels
                        anchors.verticalCenter: parent.verticalCenter
                        x: page.u
                        width: parent.width-1.65*page.u
                        spacing: 3
                        PC.Label {
                            Layout.fillWidth: true
                            font.bold: true
                            wrapMode: Text.Wrap
                            text: Qt.formatDateTime(new Date(row.record.start),"dd.MM.yyyy HH:mm") + "  →  " +
                                  (row.record.ongoing ? "Триває за даними архіву" :
                                   Qt.formatDateTime(new Date(row.record.end),"dd.MM.yyyy HH:mm"))
                        }
                        PC.Label {
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            text: (row.record.ongoing ? "" : Archive.duration(row.record.start,row.record.end)+"   ·   ") +
                                  (row.record.name || page.target)
                            opacity: 0.82
                        }
                    }
                }
            }
        }
        PC.Label {
            Layout.fillWidth: true
            font.pixelSize: page.u*0.64
            opacity: 0.76
            wrapMode: Text.Wrap
            text: "Останні записи map.ukrainealarm.com. Дані архіву можуть надходити із затримкою."
        }
    }
}
