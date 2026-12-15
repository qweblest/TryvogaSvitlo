import QtQuick
import QtQuick.Controls.Fusion

ComboBox {
    id: combo
    background: Rectangle {
        implicitHeight: 30
        radius: 5
        border.color: combo.visualFocus || combo.hovered ? combo.palette.highlight : combo.palette.mid
        color: combo.palette.button
    }
}
