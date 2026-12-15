import QtQuick
import QtQuick.Controls.Fusion

Button {
    id: button
    leftPadding: 10
    rightPadding: 10
    topPadding: 6
    bottomPadding: 6
    contentItem: Text {
        text: button.text
        font: button.font
        color: button.highlighted ? button.palette.highlightedText : button.palette.buttonText
        opacity: button.enabled ? 1 : 0.6
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    background: Rectangle {
        implicitHeight: 30
        radius: 5
        border.color: button.visualFocus || button.hovered ? button.palette.highlight : button.palette.mid
        color: button.highlighted ? button.palette.highlight : button.palette.button
        opacity:button.down?0.76:1
    }
}
