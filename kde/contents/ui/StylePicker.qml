pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Fusion as PC
import "Colors.js" as Colors

ColumnLayout {
    id: picker
    required property var prefs
    property string mode:prefs.look
    property string surface:prefs.surface
    property string accent:prefs.accent
    readonly property bool valid: mode!=="custom" || (Colors.valid(surface) && Colors.valid(accent))
    readonly property var draft:Colors.palette(mode,surface,accent,prefs.mapOptions)
    spacing:8
    PC.Label { text:"Тема вікна" }
    PanelCombo {
        Layout.fillWidth:true
        Accessible.name:"Тема вікна"
        model:["Як на мапі","Світла","Темна","Власна"]
        currentIndex:Math.max(0,Colors.modes.indexOf(picker.mode))
        onActivated:i=>picker.mode=Colors.modes[i]
    }
    component Swatches: ColumnLayout {
        id: row
        required property string title
        required property var options
        required property string value
        signal picked(string code)
        Layout.fillWidth:true
        RowLayout {
            Layout.fillWidth:true
            PC.Label { text:row.title; Layout.fillWidth:true }
            PC.TextField {
                Accessible.name:row.title+" · код кольору"
                Layout.preferredWidth:114
                text:row.value
                maximumLength:7
                placeholderText:"#112233"
                color:Colors.valid(text)?palette.text:"#dd5a54"
                onTextEdited:row.picked(text)
            }
        }
        RowLayout {
            Layout.fillWidth:true
            spacing:5
            Repeater {
                model:row.options
                delegate:PC.Button {
                    id:swatch
                    required property string modelData
                    Accessible.name:row.title+" "+modelData
                    Layout.fillWidth:true
                    Layout.preferredWidth:32
                    Layout.preferredHeight:29
                    onClicked:row.picked(modelData)
                    background:Rectangle {
                        color:swatch.modelData
                        radius:6
                        border.width:swatch.visualFocus?2:1
                        border.color:swatch.visualFocus?swatch.palette.highlight:Qt.alpha(swatch.palette.windowText,0.25)
                    }
                    contentItem:Text {
                        text:swatch.modelData===row.value.toLowerCase()?"✓":""
                        color:Colors.ink(swatch.modelData)
                        font.bold:true
                        horizontalAlignment:Text.AlignHCenter
                        verticalAlignment:Text.AlignVCenter
                    }
                }
            }
        }
    }
    Swatches {
        visible:picker.mode==="custom"
        title:"Тло вікна"
        options:Colors.surfaces
        value:picker.surface
        onPicked:code=>picker.surface=code
    }
    Swatches {
        visible:picker.mode==="custom"
        title:"Акцент"
        options:Colors.accents
        value:picker.accent
        onPicked:code=>picker.accent=code
    }
    Rectangle {
        Layout.fillWidth:true
        implicitHeight:54
        radius:8
        color:picker.draft.bg
        border.color:picker.draft.edge
        RowLayout {
            anchors.fill:parent
            anchors.margins:10
            Text { text:"Зразок теми"; color:picker.draft.text; font.bold:true; Layout.fillWidth:true }
            Rectangle {
                color:picker.draft.accent
                implicitWidth:94
                implicitHeight:29
                radius:5
                Text { anchors.centerIn:parent; text:"Графіки"; color:picker.draft.onAccent }
            }
        }
    }
    PC.Label {
        Layout.fillWidth:true
        wrapMode:Text.Wrap
        text:!picker.valid ? "Введіть два кольори у форматі #112233." :
             "Тема діє на всіх вкладках. Палітру самої мапи можна змінити в її меню. Кольори тривог зберігають своє значення."
        opacity:0.86
    }
}
