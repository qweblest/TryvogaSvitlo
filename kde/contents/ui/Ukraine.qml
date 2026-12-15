pragma ComponentBehavior: Bound

import QtQuick
import "Geometry.js" as Geo
import "Summary.js" as S
import "Atlas.js" as Atlas
import "Status.js" as Status

Rectangle {
    id: chart
    required property Monitor feed
    required property int unitSize
    property bool byRegion: false
    property bool labels:true
    property bool light:false
    property var dayData:null
    property int metric:0
    readonly property var hoverRow:dayData && current ? dayData.rows[byRegion?current[0]:current[1]||current[0]] : null
    readonly property string value:hoverRow ? S.value(hoverRow,metric) : "Немає даних"
    onByRegionChanged: layer.requestPaint()
    signal picked(string region, string district)
    readonly property var paletteMap: ({"active":"#de465b","clear":"#22786f","unknown":"#596b81"})
    readonly property var states: Atlas.states(feed.snapshot)
    readonly property var colors: Geo.districts.map((piece,i)=>{
        if (dayData) return S.heat(dayData.rows[byRegion?piece[0]:piece[1]||piece[0]],metric)
        if (states[i]==="active") {
            const level=S.liveInfo(feed.snapshot,piece[0],piece[1]).level
            return level==="yellow" ? "#e6ab32" : "#d63e52"
        }
        if (states[i]==="clear" && light) return "#b1d9cf"
        return paletteMap[states[i]]
    })
    readonly property var current: focusIndex >= 0 ? Geo.districts[focusIndex] : null
    readonly property string currentState: current ? (byRegion ? Status.lookup(feed.snapshot,current[0],"").state || "unknown" : states[focusIndex]) : ""
    property int focusIndex: -1
    readonly property real zoom: Math.min((width-1.6*unitSize)/Geo.width,(height-1.4*unitSize)/Geo.height)
    readonly property bool large: layer.width >= 540 && layer.width >= 30*unitSize
    readonly property int labelSize: Math.round(Math.min(unitSize*0.72,Math.max(9,layer.width/53)))
    color: light && !dayData ? "#e7eff8" : "#102033"
    radius: unitSize * 0.65
    clip: true
    onColorsChanged: layer.requestPaint()
    onFocusIndexChanged: layer.requestPaint()
    onVisibleChanged: {
        focusIndex = -1
        if (visible) layer.requestPaint()
    }
    Connections {
        target: chart.feed
        function onAreaChanged() { layer.requestPaint() }
    }

    Canvas {
        id: layer
        antialiasing: true
        anchors.centerIn: parent
        width: Math.max(1, Math.round(Geo.width*chart.zoom))
        height: Math.max(1, Math.round(Geo.height*chart.zoom))
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: Atlas.paint(layer,chart.colors,chart.focusIndex,chart.feed.keys,chart.byRegion)
    }
    Repeater {
        model: Geo.labels
        delegate: Item {
            id: point
            required property var modelData
            readonly property string city: modelData[0]
            readonly property bool east: ["Сімферополь"].includes(city)
            readonly property bool west: ["Севастополь","Луцьк","Луганськ","Одеса","Миколаїв"].includes(city)
            readonly property bool lower: ["Рівне","Вінниця","Ів.-Франківськ","Херсон","Хмельницький","Ужгород"].includes(city)
            x: layer.x + modelData[1]*layer.width/Geo.width
            y: layer.y + modelData[2]*layer.height/Geo.height
            visible: chart.labels && (chart.large || ["Київ","Львів","Чернігів","Житомир","Луцьк","Ужгород","Суми","Одеса","Дніпро","Донецьк","Харків","Вінниця","Чернівці","Полтава","Херсон","Сімферополь"].includes(city))
            Rectangle {
                anchors.centerIn: parent
                width: point.city === "Київ" ? 7 : 5
                height: width
                radius: width
                color: "#ffffff"
                border.color: "#142534"
            }
            Text {
                text: point.city
                font.pixelSize: chart.labelSize + (point.city==="Київ" ? 2 : 0)
                font.weight: Font.DemiBold
                color: "#ffffff"
                style: Text.Outline
                styleColor: "#1e3344"
                x: point.city==="Ужгород" ? -Math.min(width/2, point.x - 4) :
                   point.city==="Ів.-Франківськ" ? -width*0.56 :
                   point.east ? 4 : point.west ? -width-4 : -width/2
                y: point.city==="Ужгород" ? height :
                   point.east || point.west ? -height/2 : point.lower ? 3 : -height-3
            }
        }
    }
    Rectangle {
        anchors.left:legend.left
        anchors.bottom:legend.bottom
        anchors.leftMargin:-6
        anchors.bottomMargin:-5
        visible:legend.visible
        width:legend.width+12;height:legend.height+10
        radius:5;color:"#da102033"
    }
    Column {
        id: legend
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 0.85*chart.unitSize
        spacing: 0.32*chart.unitSize
        visible: chart.height >= 155
        Repeater {
            model:chart.dayData ? [[S.scale[0],"0"],[S.scale[1],chart.metric===1?"1":"до 30 хв"],[S.scale[2],chart.metric===1?"2–3":"30 хв – 2 год"],[S.scale[3],chart.metric===1?"4–7":"2–6 год"],[S.scale[4],chart.metric===1?"від 8":"від 6 год"],["#596b81","Немає даних"]] :
                [["#d63e52","Тривога"],["#e6ab32","Жовтий рівень"],[chart.light?"#b1d9cf":"#22786f","Без тривоги"],["#596b81","Немає даних"]]
            delegate: Row {
                id: entry
                required property var modelData
                spacing: chart.unitSize*0.4
                Rectangle {
                    width: Math.round(0.63*chart.unitSize)
                    height: width
                    anchors.verticalCenter: parent.verticalCenter
                    color: entry.modelData[0]
                    border.color: "#50ffffff"
                    radius: 2
                }
                Text {
                    text: entry.modelData[1]
                    color: "#e7f0fa"
                    font.pixelSize: Math.round(chart.unitSize*0.65)
                }
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: chart.focusIndex>=0 ? Qt.PointingHandCursor : Qt.ArrowCursor
        function at(x,y) {
            return Atlas.hit((x-layer.x)*Geo.width/layer.width, (y-layer.y)*Geo.height/layer.height)
        }
        onPositionChanged: mouse => chart.focusIndex = at(mouse.x,mouse.y)
        onExited: chart.focusIndex = -1
        onClicked: mouse => {
            const i=at(mouse.x,mouse.y)
            if (i<0) return
            const item=Geo.districts[i]
            chart.picked(item[0], item[1])
        }
    }
}
