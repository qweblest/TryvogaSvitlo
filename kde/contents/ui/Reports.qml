pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Fusion as PC
import org.kde.kirigami as Kirigami
import "Summary.js" as S
import "Status.js" as Status

Item {
    id: page
    required property Monitor feed
    required property bool labels
    required property bool light
    signal back()
    signal inspect(string region,string district)
    readonly property int u: Kirigami.Units.gridUnit
    property double now: Date.now()
    readonly property string today: S.today(now)
    property string day: ""
    property int mode: 0
    property bool live: mode===0
    property var daily: null
    property string detail: ""
    property string error: ""
    property var request: null
    readonly property var selected: daily && detail ? daily.rows[detail] : null
    readonly property bool byDistrict: scope.currentIndex===1
    readonly property int metric: measure.currentIndex
    readonly property bool recent:mode===2 && order.currentIndex===1
    readonly property var items: !visible ? [] : live ?
        S.live(feed.snapshot,filter.currentIndex===1,search.text,sort.currentIndex===1,["","","yellow","red"][filter.currentIndex]) :
        recent ? S.recent(daily,byDistrict,search.text) :
        S.rank(daily,byDistrict,search.text,mode===2?0:metric)
    readonly property real highest: !live && items.length ? Math.max(1,S.metric(items[0],metric)) : 1
    function cancel() {
        const xhr=request
        request=null
        timeout.stop()
        if (xhr) xhr.abort()
    }
    function open(index,place) {
        mode=index
        detail=place||""
        search.clear()
        scope.currentIndex=measure.currentIndex=sort.currentIndex=filter.currentIndex=order.currentIndex=0
        now=Date.now()
        if (!live) load(today)
    }
    function load(value) {
        if (!S.valid(value,today)) {entry.text=day;return}
        cancel()
        day=value
        entry.text=value
        error=""
        daily=null
        const xhr=new XMLHttpRequest()
        request=xhr
        xhr.onreadystatechange=function(){
            if (xhr.readyState!==XMLHttpRequest.DONE || page.request!==xhr) return
            timeout.stop()
            page.request=null
            try {
                if (xhr.status!==200 || xhr.responseText.length>2097152) throw Error("HTTP")
                page.daily=S.parse(xhr.responseText,value)
            } catch(e) { page.error="Архів за цей день недоступний. Спробуйте іншу дату." }
        }
        xhr.open("GET",S.endpoint+value)
        timeout.restart()
        xhr.send()
    }
    onVisibleChanged: if (!visible) cancel()
    Component.onDestruction: cancel()
    Timer {id:timeout;interval:12000;onTriggered:{page.cancel();page.error="Архів не відповідає."}}
    Timer {interval:1000;running:page.visible;repeat:true;onTriggered:page.now=Date.now()}
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: page.u*0.48
        spacing: 7
        RowLayout {
            PanelButton {
                text: page.detail ? "‹ Назад" : "‹ Мапа"
                onClicked: if (page.detail) page.detail=""; else page.back()
            }
            PC.Label {
                text: page.detail || ["Список тривог","Статистика","Історія за день","Мапа дня"][page.mode]
                font.bold:true
                elide:Text.ElideRight
                Layout.fillWidth:true
                horizontalAlignment:Text.AlignHCenter
            }
            PC.ToolButton {
                text:"Оновити"
                enabled:page.live ? page.feed.canRefresh : !page.request
                onClicked: if (page.live) page.feed.refresh(); else page.load(page.day)
            }
        }
        RowLayout {
            visible: !page.live
            PanelButton {
                text:"‹"
                Accessible.name:"Попередній день"
                enabled: page.day>S.first
                onClicked:page.load(S.shift(page.day,-1))
            }
            PC.TextField {
                id:entry
                Accessible.name:"Дата у форматі РРРР-ММ-ДД"
                placeholderText:"РРРР-ММ-ДД"
                Layout.fillWidth:true
                Layout.minimumWidth:100
                maximumLength:10
                horizontalAlignment:Text.AlignHCenter
                onAccepted:page.load(text)
                onEditingFinished:if (text!==page.day) page.load(text)
            }
            PanelButton {
                text:"›"; Accessible.name:"Наступний день"
                enabled:page.day<page.today
                onClicked:page.load(S.shift(page.day,1))
            }
            PanelButton {text:"Сьогодні";onClicked:page.load(page.today)}
            PanelButton {text:"Вчора";onClicked:page.load(S.shift(page.today,-1))}
        }
        RowLayout {
            visible:!page.detail
            PC.TextField {
                id:search
                visible:page.mode!==3
                Layout.fillWidth:true
                Layout.minimumWidth:64
                placeholderText:"Пошук області або району"
                Accessible.name:"Пошук території"
            }
            PanelCombo {id:filter;visible:page.live;model:["Активні","Усі","Жовтий","Червоний"];Accessible.name:"Стан"}
            PanelCombo {id:sort;visible:page.live;model:["За часом","За областю"];Accessible.name:"Порядок"}
            PanelCombo {id:scope;visible:!page.live;model:["Області","Райони"];Accessible.name:"Території"}
            PanelCombo {id:order;visible:page.mode===2;model:["За часом доби","Нещодавні"];Accessible.name:"Режим історії"}
            PanelCombo {id:measure;visible:page.mode===1 || page.mode===3;model:["Тривалість","Кількість","Середня"];Accessible.name:"Показник"}
            PanelButton {
                visible:!page.live
                text:page.mode===1?"Мапа дня":"Графік"
                onClicked:page.mode=page.mode===1?3:1
            }
        }
        PC.Label {
            Layout.fillWidth:true
            visible: !page.live && !!page.daily && (!!page.selected || !page.detail)
            wrapMode:Text.Wrap
            text: page.selected ? "Періодів — "+page.selected.count+"     Разом — "+S.elapsed(page.selected.total)+"     Середня — "+(page.selected.count?S.elapsed(page.selected.mean):"—") :
                page.recent ? "Періоди за початком, від пізніших до ранніх · час за Києвом" :
                page.mode===2 ? "Час за Києвом     00:00     ·     06:00     ·     12:00     ·     18:00     ·     24:00" :
                page.mode===3 ? (page.metric===1 ? "Періоди за день · що темніше червоне, то більше" : "Час за день · що темніше червоне, то довше") :
                "Періоди з тривогою за добу · натисніть на рядок для деталей"
            font.pixelSize:page.u*0.74
        }
        PC.Label {
            visible:page.live && !!page.feed.snapshot
            text:"Територій у списку — "+page.items.length+"     Дані на "+page.feed.mapTime
            opacity:0.8
        }
        Item {
            Layout.fillWidth:true
            Layout.fillHeight:true
            Ukraine {
                id:heat
                anchors.fill:parent
                visible:page.mode===3 && !!page.daily && !page.detail
                feed:page.feed
                labels:page.labels
                dayData:page.daily
                metric:page.metric
                byRegion:!page.byDistrict
                unitSize:page.u
                onPicked:(r,d)=>page.detail=byRegion?r:d||r
            }
            ListView {
                id:list
                onModelChanged:positionViewAtBeginning()
                anchors.fill:parent
                visible:!heat.visible
                clip:true
                spacing:4
                model:page.detail ? (page.selected?page.selected.spans.slice().reverse():[]) : page.items
                PC.ScrollBar.vertical:PC.ScrollBar {}
                boundsBehavior:Flickable.StopAtBounds
                delegate:Rectangle {
                    id:cell
                    required property var modelData
                    readonly property var v:modelData
                    readonly property bool single:!!page.detail
                    readonly property var info: v.info || ({state:"unknown",level:""})
                    width:list.width-page.u*0.8
                    height:page.u*3.05
                    color:mouse.containsMouse ? Qt.rgba(0.32,0.62,0.94,0.22) : Qt.rgba(0.46,0.55,0.70,0.13)
                    radius:7
                    Rectangle {
                        x:8; y:9; width:4; height:parent.height-18; radius:2
                        color:cell.single ? "#f3a44f" : !page.live ? "#64b6fc" :
                               cell.info.level==="yellow" ? "#ffca46" :
                               Status.alerting(cell.info.state) ? "#ef5866" : cell.info.state==="clear" ? "#25ac91" : "#8395a7"
                    }
                    ColumnLayout {
                        anchors.verticalCenter:parent.verticalCenter
                        x:page.u; width:parent.width-1.7*page.u
                        spacing:4
                        RowLayout {
                            PC.Label {
                                Layout.fillWidth:true
                                font.bold:true
                                elide:Text.ElideRight
                                text:cell.single ? cell.v.start+"  –  "+cell.v.end+(cell.v.ongoing?"  ·  на момент знімка тривала":"") :
                                    (cell.v.name||"")+(cell.v.district?"   ·   "+cell.v.region:"")
                            }
                            PC.Label {
                                text:cell.single ? S.elapsed(cell.v.b-cell.v.a) : page.live ? "" :
                                      cell.v.period ? cell.v.period.start+" – "+cell.v.period.end+(cell.v.period.ongoing?" …":"") : page.mode===2 ? cell.v.count+" пер." : page.metric===2 && !cell.v.count ? "—" : S.value(cell.v,page.metric)
                                font.bold:true
                            }
                        }
                        PC.Label {
                            visible:page.live
                            font.pixelSize:page.u*0.75
                            text: S.describe(cell.info,page.now)+(cell.info.since?"   ·   з "+Qt.formatDateTime(new Date(cell.info.since),"dd.MM HH:mm"):"")
                            opacity:0.88
                            elide:Text.ElideRight
                            Layout.fillWidth:true
                        }
                        Rectangle {
                            Layout.fillWidth:true
                            id:track; height:9;radius:3
                            color:"#307996ab"; visible:!page.live
                            Rectangle {
                                visible:page.mode===1 && !cell.single
                                width:visible ? parent.width*S.metric(cell.v,page.metric)/page.highest : 0
                                height:parent.height;radius:3;color:"#468fda"
                            }
                            Repeater {
                                model:cell.single ? [cell.v] : page.mode===2 ? cell.v.spans||[] : []
                                delegate:Rectangle {
                                    required property var modelData
                                    x:track.width*modelData.x/1440
                                    width:Math.max(2,track.width*(modelData.y-modelData.x)/1440)
                                    height:track.height;radius:2;color:"#ed7759"
                                }
                            }
                        }
                    }
                    MouseArea {
                        id:mouse
                        anchors.fill:parent
                        enabled:!cell.single
                        hoverEnabled:true
                        cursorShape:Qt.PointingHandCursor
                        onClicked:if (page.live) page.inspect(cell.v.region,cell.v.district);else page.detail=cell.v.name
                    }
                }
            }
            PC.Label {
                visible:!heat.visible && !list.count
                anchors.centerIn:parent
                width:parent.width*0.95
                horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap
                text:page.live ? (!page.feed.snapshot ? "Немає актуальних даних" : "Збігів за цим фільтром немає") :
                     page.request ? "Завантажуємо архів…" : page.error ||
                     (page.detail && !page.selected?"Для цієї території немає окремого архіву.":"Немає записів за цим фільтром.")
            }
        }
        PC.Label {
            Layout.fillWidth:true
            font.pixelSize:page.u*0.68
            wrapMode:Text.Wrap
            opacity:0.86
            text:page.live ? "Час комп’ютера · натисніть на територію для перегляду історії." :
                heat.visible && heat.current ? (heat.byRegion?heat.current[0]:heat.current[1]||heat.current[0])+"   ·   "+heat.value :
                "Архів за київським часом. Перетини об’єднано. Межі доби можуть обрізати події."
        }
    }
}
