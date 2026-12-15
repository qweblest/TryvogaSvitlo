pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Fusion as PC
import org.kde.kirigami as Kirigami
import "Power.js" as Power

Item {
    id: page
    required property PowerMonitor monitor
    signal configure()
    readonly property int u:Kirigami.Units.gridUnit
    readonly property bool wide:width>=25*u
    readonly property int firstColumn:monitor.secondId?5.5*u:3.3*u
    readonly property color planned:"#e45c4a"
    readonly property color possible:"#edac37"
    property bool tomorrow:false
    required property var prefs
    readonly property bool onlyMine:prefs.onlyMyGroup
    property bool noteOpen:false
    readonly property string day:tomorrow ? monitor.tomorrow : monitor.today
    readonly property var feeds:onlyMine ? [monitor.chosen] : monitor.feeds
    function errorOf(f) { return f===monitor.mainFeed ? monitor.mainIssue : monitor.otherIssue }
    readonly property string warning: {
        const items=[]
        for (const f of feeds) {
            const err=errorOf(f)
            if (err) items.push((monitor.secondId?Power.sourceName(f.sourceId)+": ":"")+err)
            else if (f.schedule && !tomorrow && f.schedule.note) items.push((monitor.secondId?Power.sourceName(f.sourceId)+": ":"")+f.schedule.note)
            else if (monitor.secondId && f.schedule && !f.schedule.days[day]) items.push(Power.sourceName(f.sourceId)+" · немає графіка")
        }
        return items.join("  ·  ")
    }
    readonly property var groups: {
        const out=[]
        for (const f of feeds) {
            if (!f.schedule || errorOf(f)) continue
            const daily=f.schedule.days[day]
            if (!daily) continue
            for (const group of f.schedule.groups) {
                const mine=f.sourceId===monitor.place.source && group===monitor.place.group
                if ((!onlyMine || mine) && daily[group]!==undefined)
                    out.push({name:(monitor.secondId ? Power.sourceName(f.sourceId)+" " : "")+group,
                              mine:mine, runs:daily[group]})
            }
        }
        return out
    }
    onDayChanged: if (rows) rows.positionViewAtBeginning()
    onOnlyMineChanged: if (rows) rows.positionViewAtBeginning()
    Component.onCompleted:monitor.updateClock()

    ColumnLayout {
        visible:!page.monitor.enabledChoice
        anchors.centerIn:parent
        width:Math.min(23*page.u,parent.width-26)
        spacing:page.u*0.8
        PC.Label {
            text:"Графіки відключень світла"
            font.bold:true
            font.pixelSize:page.u*1.08
            wrapMode:Text.Wrap
            Layout.fillWidth:true
            horizontalAlignment:Text.AlignHCenter
        }
        PC.Label {
            text:"Виберіть область, місто й групу в налаштуваннях. Тут з’являться всі доступні групи, а біля щита — час для вашої."
            horizontalAlignment:Text.AlignHCenter
            wrapMode:Text.Wrap
            Layout.fillWidth:true
            opacity:0.84
        }
        PanelButton {
            Layout.alignment:Qt.AlignHCenter
            text:"Налаштувати графіки"
            highlighted:true
            onClicked:page.configure()
        }
    }
    ColumnLayout {
        anchors.fill:parent
        visible:page.monitor.enabledChoice
        spacing:page.u*0.37
        Rectangle {
            Layout.fillWidth:true
            implicitHeight:summary.implicitHeight+16
            radius:7
            color:Qt.alpha(page.palette.highlight,0.105)
            RowLayout {
                id:summary
                anchors.left:parent.left
                anchors.right:parent.right
                anchors.margins:11
                anchors.verticalCenter:parent.verticalCenter
                ColumnLayout {
                    Layout.fillWidth:true
                    spacing:2
                    PC.Label {
                        Layout.fillWidth:true
                        text:page.monitor.place.city+(Power.sourceName(page.monitor.place.source) ? "  ·  "+Power.sourceName(page.monitor.place.source) : "")+"  ·  Група "+page.monitor.place.group
                        font.bold:true
                        font.pixelSize:page.u
                        elide:Text.ElideRight
                    }
                    PC.Label {
                        Layout.fillWidth:true
                        text:(page.tomorrow ? "Зараз  ·  " : "")+page.monitor.upcoming.description
                        wrapMode:Text.Wrap
                        font.pixelSize:page.u*0.78
                    }
                }
                PanelButton {
                    text:page.onlyMine?"Усі групи":"Моя група"
                    highlighted:page.onlyMine
                    onClicked:page.prefs.onlyMyGroup=!page.onlyMine
                }
            }
        }
        RowLayout {
            Layout.fillWidth:true
            PC.TabBar { background: Item {}
                Layout.preferredWidth:page.wide ? 14*page.u : 9*page.u
                currentIndex:page.tomorrow?1:0
                PanelTab {
                    text:page.wide ? "Сьогодні  "+Power.shortDate(page.monitor.today) : "Сьогодні"
                    onClicked:page.tomorrow=false
                }
                PanelTab {
                    text:page.wide ? "Завтра  "+Power.shortDate(page.monitor.tomorrow) : "Завтра"
                    onClicked:page.tomorrow=true
                }
            }
            Item { Layout.fillWidth:true }
            Rectangle { implicitWidth:10; implicitHeight:10; radius:3; color:page.planned }
            PC.Label { text:"План"; font.pixelSize:12 }
            Rectangle { implicitWidth:10; implicitHeight:10; radius:3; color:page.possible }
            PC.Label { text:"Можливо"; font.pixelSize:12 }
        }
        PC.Label {
            visible:!!page.warning
            Layout.fillWidth:true
            text:"ⓘ  "+page.warning
            textFormat:Text.PlainText
            wrapMode:Text.Wrap
            maximumLineCount:page.noteOpen ? 5 : 2
            elide:Text.ElideRight
            font.pixelSize:12
            MouseArea {
                anchors.fill:parent
                cursorShape:Qt.PointingHandCursor
                onClicked:page.noteOpen=!page.noteOpen
            }
        }
        Item {
            Layout.fillWidth:true
            visible:page.groups.length>0
            implicitHeight:page.u
            PC.Label {
                text:"Група"
                x:6
                font.pixelSize:12
                opacity:0.8
            }
            Item {
                x:page.firstColumn
                width:parent.width-x-22
                height:parent.height
                Repeater {
                    model:5
                    PC.Label {
                        required property int index
                        text:Power.pad(index*6)
                        x:(parent.width-width)*index/4
                        opacity:0.8
                        font.pixelSize:12
                    }
                }
            }
        }
        Item {
            Layout.fillWidth:true
            Layout.fillHeight:true
            Layout.minimumHeight:page.u*3
            PC.Label {
                visible:!page.groups.length
                anchors.centerIn:parent
                width:parent.width-18
                horizontalAlignment:Text.AlignHCenter
                wrapMode:Text.Wrap
                text:page.monitor.busy ? "Завантаження графіків…" :
                     page.tomorrow ? "На завтра немає підтвердженого графіка" :
                     "Немає підтверджених даних на сьогодні"
            }
            ListView {
                id:rows
                anchors.fill:parent
                clip:true
                spacing:3
                model:page.groups
                boundsBehavior:Flickable.StopAtBounds
                PC.ScrollBar.vertical:PC.ScrollBar {}
                delegate:Rectangle {
                    id:line
                    required property var modelData
                    required property int index
                    width:rows.width-13
                    height:Math.max(46,caption.implicitHeight+28)
                    radius:5
                    color:modelData.mine ? Qt.alpha(page.palette.highlight,0.14) :
                          Qt.alpha(page.palette.windowText,index%2?0.055:0.025)
                    border.width:modelData.mine?1:0
                    border.color:page.palette.highlight
                    PC.Label {
                        x:6
                        width:page.firstColumn-10
                        anchors.verticalCenter:parent.verticalCenter
                        text:line.modelData.name
                        font.bold:line.modelData.mine
                        font.pixelSize:14
                        minimumPixelSize:10
                        fontSizeMode:Text.HorizontalFit
                    }
                    Rectangle {
                        id:track
                        x:page.firstColumn
                        y:8
                        height:10
                        width:parent.width-x-9
                        radius:3
                        visible:!!line.modelData.runs
                        color:Qt.alpha(page.palette.windowText,0.13)
                        Repeater {
                            model:line.modelData.runs||[]
                            Rectangle {
                                required property var modelData
                                x:track.width*modelData.from/1440
                                width:track.width*(modelData.to-modelData.from)/1440
                                height:track.height
                                radius:2
                                color:modelData.possible?page.possible:page.planned
                            }
                        }
                        Repeater {
                            model:23
                            Rectangle {
                                required property int index
                                x:(index+1)*track.width/24
                                width:1
                                height:track.height
                                color:Qt.alpha(page.palette.window,(index+1)%6?0.3:0.85)
                            }
                        }
                        Rectangle {
                            visible:!page.tomorrow
                            x:track.width*page.monitor.minute/1440
                            y:-3
                            width:2
                            height:track.height+6
                            color:page.palette.windowText
                        }
                    }
                    PC.Label {
                        id:caption
                        x:track.x
                        y:21
                        width:track.width
                        wrapMode:Text.Wrap
                        font.pixelSize:12
                        text:line.modelData.runs ? Power.formatRuns(line.modelData.runs) : "Неповні дані"
                    }
                }
            }
        }
        PC.Label {
            Layout.fillWidth:true
            text:(page.monitor.place.zone==="kyiv" ? "Київ" : page.monitor.secondId ? "ДТЕК і ЦЕК" :
                 (Power.regions[Power.ids.indexOf(page.monitor.place.zone)] || "")+" · спільні групи")+
                 "   ·   План може змінюватися"+(page.monitor.chosen.checked ?
                 "   ·   Перевірено "+Power.hhmm(Power.clock(page.monitor.chosen.checked)) : "")
            wrapMode:Text.Wrap
            font.pixelSize:12
            opacity:0.83
        }
    }
}
