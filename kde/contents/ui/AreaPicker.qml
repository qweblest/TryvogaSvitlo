pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Fusion as PC
import QtQuick.Layouts
import "Regions.js" as Regions
import "Watch.js" as Watch

ColumnLayout {
    id: picker
    required property Monitor feed
    property var chosen: feed.keys.slice()
    readonly property string value: Watch.encode(chosen)
    property string region: ""
    property string district: ""
    readonly property var districts: Regions.districts[region] || []
    readonly property bool duplicate: chosen.includes(region+"|"+district)
    readonly property bool replace: !!region && !duplicate &&
        (district ? chosen.includes(region+"|") : chosen.some(k=>k.startsWith(region+"|")))
    spacing:6

    RowLayout {
        Layout.fillWidth:true
        PC.Label { text:"Території для сповіщень"; font.bold:true; Layout.fillWidth:true }
        PC.Label { text:"Вибрано · "+picker.chosen.length; opacity:0.8 }
    }
    PanelCombo {
        Layout.fillWidth:true
        model:["Виберіть область або місто"].concat(Regions.names)
        currentIndex:Regions.names.indexOf(picker.region)+1
        Accessible.name:"Область або місто"
        onActivated:i=>{ picker.region=Regions.names[i-1] || ""; picker.district="" }
    }
    RowLayout {
        Layout.fillWidth:true
        PanelCombo {
            visible:picker.districts.length>0
            Layout.fillWidth:true
            model:["Уся область"].concat(picker.districts)
            currentIndex:picker.districts.indexOf(picker.district)+1
            Accessible.name:"Уся область або район"
            onActivated:i=>picker.district=picker.districts[i-1] || ""
        }
        PanelButton {
            Layout.fillWidth:!picker.districts.length
            Layout.minimumWidth:105
            text:picker.duplicate ? "Вже додано" : picker.replace ? "Замінити" : "+  Додати"
            enabled:!!picker.region && !picker.duplicate
            onClicked:picker.chosen=Watch.add(picker.chosen,picker.region,picker.district)
        }
    }
    PC.Label {
        Layout.fillWidth:true
        visible:picker.replace || !picker.chosen.length
        wrapMode:Text.Wrap
        font.pixelSize:12
        opacity:0.85
        text:picker.replace ? (picker.district ? "Цей район замінить усю область у списку." :
               "Уся область замінить вибрані в ній райони.") :
               "Додайте одну або кілька областей, міст чи районів."
    }
    Repeater {
        model:picker.chosen
        delegate:Rectangle {
            id: row
            required property string modelData
            readonly property string status:picker.feed.stateOf(modelData)
            readonly property bool active:status==="active" || status==="partial"
            Layout.fillWidth:true
            implicitHeight:Math.max(35, name.implicitHeight+9)
            color:Qt.alpha(palette.windowText,0.065)
            radius:6
            RowLayout {
                anchors.fill:parent
                anchors.leftMargin:10
                anchors.rightMargin:3
                spacing:8
                Rectangle {
                    implicitWidth:8; implicitHeight:8; radius:4
                    color:row.active ? "#ef5966" : row.status==="clear" ? "#23b58f" :
                          row.status==="unknown" ? "#eda638" : Qt.alpha(palette.windowText,0.45)
                }
                PC.Label {
                    id: name
                    Layout.fillWidth:true
                    Layout.minimumWidth:60
                    text:Watch.label(row.modelData)
                    wrapMode:Text.Wrap
                    textFormat:Text.PlainText
                }
                PC.Label {
                    opacity:0.86
                    font.pixelSize:11
                    text:row.status==="partial" ? "Частково" : row.active ? "Тривога" :
                         row.status==="clear" ? "Без тривоги" : row.status==="unknown" ? "Без даних" :
                         row.status==="waiting" ? "Перевірка…" : "Додано"
                }
                PC.ToolButton {
                    id: remove
                    implicitHeight:30; implicitWidth:30
                    Accessible.name:"Прибрати "+name.text
                    text:"×"
                    font.pixelSize:19
                    contentItem: Text {
                        text:remove.text; font:remove.font
                        color:remove.hovered ? "#ffffff":remove.palette.windowText
                        horizontalAlignment:Text.AlignHCenter
                        verticalAlignment:Text.AlignVCenter
                    }
                    background:Rectangle { color:remove.hovered ? "#be3d4d" : "transparent";radius:5 }
                    onClicked:picker.chosen=picker.chosen.filter(k=>k!==row.modelData)
                }
            }
        }
    }
}
