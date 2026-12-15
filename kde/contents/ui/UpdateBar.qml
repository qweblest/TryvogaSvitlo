pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Fusion as PC

RowLayout {
    id: bar
    required property Updater updater
    required property bool windows
    visible:updater.banner
    PanelButton {
        Layout.fillWidth:true
        highlighted:!bar.updater.busy
        enabled:!bar.updater.busy && bar.updater.state!=="installed"
        text:bar.updater.state==="installed" ? "Встановлено v"+bar.updater.version+" · перезайдіть у Plasma" :
             bar.updater.state==="installing" ? "Завантаження й перевірка v"+bar.updater.version+"…" :
             bar.updater.confirm ? (bar.windows ? "Встановити й перезапустити програму" : "Встановити для наступного входу в Plasma") :
             bar.updater.state==="failed" ? "Оновлення не вдалося · Повторити" :
             "Доступна нова версія v"+bar.updater.version
        onClicked: {
            if (bar.updater.confirm) bar.updater.install()
            else bar.updater.confirm=true
        }
    }
    PanelButton {
        visible:!bar.updater.busy
        text:bar.updater.state==="installed" ? "Гаразд" : "Пізніше"
        onClicked:{ bar.updater.confirm=false;bar.updater.dismissed=true }
    }
}
