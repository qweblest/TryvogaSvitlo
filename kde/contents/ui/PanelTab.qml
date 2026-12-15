import QtQuick
import QtQuick.Controls.Fusion

TabButton {
    id: tab
    implicitHeight: 34
    background: Rectangle {
        color: tab.hovered || tab.visualFocus ? Qt.alpha(tab.palette.highlight,0.12) : "transparent"
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width-6
            anchors.horizontalCenter: parent.horizontalCenter
            height: 3
            color: tab.palette.highlight
            visible: tab.checked
        }
    }
}
