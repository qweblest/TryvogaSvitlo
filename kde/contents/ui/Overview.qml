pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Fusion as PC
import org.kde.kirigami as Kirigami
import "Summary.js" as Summary

Item {
    id: page
    required property Monitor feed
    required property bool labels
    required property bool light
    signal report(int index)
    signal configure()
    signal events()
    signal inspect(string region, string district)
    property bool byRegion: false
    readonly property int u: Kirigami.Units.gridUnit
    readonly property bool wide: width >= 25*u
    readonly property string timeCaption: feed.mapTime ? "Дані на " + feed.mapTime :
                                          feed.mapProblem ? "Немає даних" : "Оновлення…"
    readonly property string focusArea: map.current ?
        (!byRegion && map.current[1] ? map.current[1] + ", " : "") + map.current[0] : ""

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: page.u*0.4
        spacing: Kirigami.Units.smallSpacing * 1.5
        RowLayout {
            Layout.fillWidth: true
            PC.Label {
                Layout.fillWidth: true
                font.bold: true
                font.pixelSize: Math.round(page.u*0.97)
                text: width > 200 ? "Мапа тривог України" : "Мапа тривог"
                elide: Text.ElideRight
            }
            PC.Label {
                visible: page.wide
                opacity: 0.8
                text: page.timeCaption
            }
            PanelButton {
                text: page.byRegion ? "Області" : "Райони"
                Accessible.name: "Перемкнути між історією області й району"
                onClicked: page.byRegion=!page.byRegion
            }
            PC.ToolButton {
                icon.name: "view-refresh"
                text: "Оновити"
                enabled: page.feed.canRefresh
                onClicked: page.feed.refresh()
            }
        }
        Ukraine {
            id: map
            feed: page.feed
            unitSize: page.u
            byRegion: page.byRegion
            labels:page.labels
            light:page.light
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 7*page.u
            onPicked: (region, district) => page.inspect(region, page.byRegion ? "" : district)
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.minimumHeight: page.u*1.5
            PC.Label {
                Layout.fillWidth: true
                font.pixelSize: Math.round(page.u*0.68)
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: page.feed.mapProblem || (map.current ?
                    page.focusArea + "  ·  " + Summary.describe(Summary.liveInfo(page.feed.snapshot,map.current[0],page.byRegion?"":map.current[1]),Date.now()) :
                    page.wide ? "Натисніть на мапу, щоб відкрити історію тривог." : page.timeCaption)
                opacity: map.current || page.feed.mapProblem ? 1 : 0.83
                font.bold: !!map.current
            }
            PanelButton {
                icon.name:"view-map"
                text:page.wide ? "Події · alerts.in.ua" : "Події"
                onClicked:page.events()
            }
        }
        RowLayout {
            Layout.fillWidth:true
            Repeater {
                model:page.wide ? ["Список","Статистика","Історія за день","Мапа дня"] : ["Список","Графік","Історія","За день"]
                delegate: PanelButton {
                    required property string modelData
                    required property int index
                    Layout.fillWidth:true
                    text:modelData
                    onClicked:page.report(index)
                }
            }
        }
        Rectangle { implicitHeight:1; color:palette.mid; Layout.fillWidth: true }
        RowLayout {
            Layout.fillWidth: true
            spacing: page.u*0.6
            Badge {
                Layout.preferredWidth: page.u*1.8
                Layout.preferredHeight: page.u*1.8
                condition: page.feed.condition
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                PC.Label {
                    Layout.fillWidth: true
                    font.bold: true
                    text: page.feed.area ? page.feed.displayedHeading : "Сповіщення для регіону"
                    wrapMode: Text.Wrap
                }
                PC.Label {
                    Layout.fillWidth: true
                    text: page.feed.area ? page.feed.place + (page.feed.notifications ? "" : " · вимкнено") :
                          "Область, місто або район"
                    font.pixelSize: Math.round(page.u*0.66)
                    wrapMode: Text.Wrap
                    HoverHandler { id:placeHover }
                    PC.ToolTip.visible:placeHover.hovered && page.feed.multiple && !!page.feed.detail
                    PC.ToolTip.delay:350
                    PC.ToolTip.text:page.feed.detail
                    textFormat: Text.PlainText
                    opacity: 0.83
                }
            }
            PanelButton {
                text: "Налаштування"
                icon.name: "configure"
                onClicked: page.configure()
            }
        }
    }
}
