pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Fusion as PC
import org.kde.kirigami as Kirigami

Item {
    id: page
    required property Monitor feed
    required property var prefs
    required property var host
    property int tab:showPower?1:0
    property bool loginError:false
    onTabChanged:if (scroll) scroll.contentY=0
    required property PowerMonitor power
    required property bool labels
    required property bool light
    required property bool fallback
    required property bool showPower
    signal save(string area, bool notify, bool showNames, bool lightMap, string electricity, int minutes, var options)
    signal back()
    readonly property int u: Kirigami.Units.gridUnit
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(page.u*0.6, (parent.height - 26*page.u)/2)
        width: Math.min(parent.width-page.u*1.3,24*page.u)
        height: Math.min(implicitHeight,parent.height-y-page.u*0.6)
        spacing: page.u*0.55
        RowLayout {
            Layout.fillWidth:true
            PC.Label { font.pixelSize:page.u; font.bold:true; text:"Налаштування"; Layout.fillWidth:true }
            PC.Label {
                text:"Created by itz.dmtro"
                font.pixelSize:12
                opacity:0.72
            }
        }
        PC.TabBar { background: Item {}
            Layout.fillWidth:true
            currentIndex:page.tab
            PanelTab { text:"Тривоги"; onClicked:page.tab=0 }
            PanelTab { text:"Світло"; onClicked:page.tab=1 }
            PanelTab { text:"Вигляд"; onClicked:page.tab=2 }
            PanelTab { text:"Звуки"; onClicked:page.tab=3 }
        }
        Flickable {
            id: scroll
            Layout.fillWidth:true
            Layout.preferredHeight:form.implicitHeight
            Layout.minimumHeight:page.u*4
            contentHeight:form.implicitHeight
            clip:true
            boundsBehavior:Flickable.StopAtBounds
            PC.ScrollBar.vertical: PC.ScrollBar {}
            ColumnLayout {
                id: form
                width:scroll.width-(scroll.contentHeight>scroll.height+1 ? 13 : 0)
                spacing:page.u*0.42
                StylePicker {
                    id: stylePicker
                    Layout.fillWidth:true
                    visible:page.tab===2
                    prefs:page.prefs
                }
                ColumnLayout {
                    visible:page.tab===3
                    Layout.fillWidth:true
                    spacing:10
                    RowLayout {
                        PC.Switch {id:alarmTone; Layout.fillWidth:true; checked:page.prefs.alertSound; text:"Початок тривоги"}
                        PanelButton { text:"Послухати"; onClicked:page.feed.previewSound() }
                    }
                    RowLayout {
                        PC.Switch {id:powerTone; Layout.fillWidth:true; checked:page.prefs.powerSound; text:"Відключення світла"}
                        PanelButton { text:"Послухати"; onClicked:page.power.previewSound() }
                    }
                    PC.Label {
                        Layout.fillWidth:true
                        wrapMode: Text.Wrap
                        text:page.feed.soundError || page.power.soundError ?
                              page.host.isWindows ? "Не вдалося відтворити звук. Перевірте пристрій виведення." :
                              "Перевірте звук і наявність модуля qml6-module-qtmultimedia." :
                              "Для тривоги ввімкніть сповіщення у вкладці «Тривоги». Час нагадування про світло задайте у вкладці «Світло»."
                    }
                }
                PowerPicker {
                    id: picker
                    visible:page.tab===1
                    monitor:page.power
                    Layout.fillWidth:true
                }
                ColumnLayout {
                    visible:page.tab===0
                    Layout.fillWidth:true
                    AreaPicker {
                        id: territories
                        Layout.fillWidth:true
                        feed:page.feed
                    }
                    RowLayout {
                        PC.Switch {
                            id: notify
                            Layout.fillWidth: true
                            text: "Сповіщення"
                            checked: page.feed.notifications
                        }
                        PanelButton { text: "Тест"; onClicked: page.feed.test() }
                    }
                    PC.Switch {
                        id:login
                        visible:page.host.isWindows
                        text:"Запускати під час входу у Windows"
                        checked:page.host.launchAtLogin
                    }
                    RowLayout {
                        visible:page.fallback
                        PC.CheckBox { id:names; checked:page.labels; text:"Назви міст" }
                        PC.CheckBox { id:lightMap; checked:page.light; text:"Світла мапа" }
                    }
                    PC.Label {
                        Layout.fillWidth: true
                        text: page.feed.notificationError ? "KDE не прийняло сповіщення." :
                            "Віджет доповнює офіційні оповіщення. Дані можуть запізнюватися."
                        wrapMode: Text.Wrap
                        opacity: 0.8
                    }
                }
            }
        }
        PC.Label {
            visible:page.loginError || (!picker.valid && page.tab!==1) || (!stylePicker.valid && page.tab!==2)
            Layout.fillWidth:true
            wrapMode:Text.Wrap
            text:page.loginError ? "Не вдалося змінити автозапуск Windows. Перевірте права на папку автозапуску." :
                 !stylePicker.valid ? "Перевірте кольори на вкладці «Вигляд»." :
                 "Завершіть вибір у розділі «Світло» або вимкніть показ часу."
        }
        RowLayout {
            PanelButton { text:"Скасувати"; onClicked:page.back() }
            PanelButton {
                Layout.fillWidth:true
                text:"Зберегти"
                highlighted:true
                enabled:picker.valid && stylePicker.valid
                onClicked:{
                    if (page.host.isWindows && !page.host.setLogin(login.checked)) {
                        page.loginError=true
                        return
                    }
                    page.save(territories.value,notify.checked,names.checked,
                              lightMap.checked,picker.value,picker.value ? picker.minutes : 0,
                              {look:stylePicker.mode,surface:stylePicker.surface,accent:stylePicker.accent,
                               alertSound:alarmTone.checked,powerSound:powerTone.checked})
                }
            }
        }
    }
}
