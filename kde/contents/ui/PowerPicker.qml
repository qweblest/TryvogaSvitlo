pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Fusion as PC
import "Power.js" as Power

ColumnLayout {
    id: picker
    required property PowerMonitor monitor
    property int minutes:monitor.lead
    property string zone: monitor.place.zone
    property string city: monitor.place.city
    property string sourceId: monitor.place.source
    property string group: monitor.place.group
    readonly property var cities: Power.cities(zone)
    readonly property string secondId: Power.extra(zone,city)
    readonly property var primary: monitor.place.zone===zone ? monitor.mainFeed : preview
    readonly property var secondary: secondId===monitor.secondId ? monitor.otherFeed : extra
    readonly property var choices: {
        const options=[]
        for (const feed of secondId ? [primary,secondary] : [primary]) {
            if (!feed || !feed.schedule || feed.sourceId!==feed.schedule.id) continue
            for (const g of feed.schedule.groups)
                options.push({id:feed.sourceId, group:g, title:Power.groupLabel(feed.sourceId,g)})
        }
        if (group && sourceId && !options.some(x=>x.id===sourceId && x.group===group))
            options.unshift({id:sourceId,group:group,title:Power.groupLabel(sourceId,group)+"  ·  збережено"})
        return options
    }
    readonly property string value: zone && city && group ? [zone,city,sourceId,group].join("|") : ""
    readonly property bool valid: !zone || !!value
    readonly property bool waiting: primary.busy || (!!secondId && secondary.busy)
    function clearGroup() { sourceId=""; group="" }
    function chooseRegion(i) {
        clearGroup()
        city=""
        zone=i>0 ? Power.ids[i-1] : ""
        if (cities.length===1) city=cities[0]
    }
    PowerFeed {
        id: preview
        visible:false
        sourceId:picker.visible && picker.city && picker.zone!==picker.monitor.place.zone ? picker.zone : ""
    }
    PowerFeed {
        id: extra
        visible:false
        sourceId:picker.visible && picker.secondId!==picker.monitor.secondId ? picker.secondId : ""
    }
    PC.Label { text:"Область або Київ" }
    PanelCombo {
        Layout.fillWidth:true
        Accessible.name:"Область для графіків"
        model:["Не показувати час на панелі"].concat(Power.regions)
        currentIndex:Power.ids.indexOf(picker.zone)+1
        onActivated:i=>picker.chooseRegion(i)
    }
    PC.Label { text:"Місто"; visible:!!picker.zone }
    PanelCombo {
        Layout.fillWidth:true
        visible:!!picker.zone
        Accessible.name:"Місто"
        model:picker.cities
        currentIndex:picker.cities.indexOf(picker.city)
        displayText:picker.city || "Виберіть місто"
        onActivated:i=>{
            if (picker.city!==picker.cities[i]) picker.clearGroup()
            picker.city=picker.cities[i]
        }
    }
    PC.Label { text:picker.secondId?"Оператор та група":"Група відключень"; visible:!!picker.zone }
    PanelCombo {
        visible:!!picker.zone
        enabled:!!picker.city && picker.choices.length>0
        Layout.fillWidth:true
        Accessible.name:"Група відключень"
        model:picker.choices.map(x=>x.title)
        currentIndex:picker.choices.findIndex(x=>x.id===picker.sourceId && x.group===picker.group)
        displayText:currentIndex>=0 ? model[currentIndex] : picker.waiting ? "Завантаження…" : "Виберіть групу"
        onActivated:i=>{
            const choice=picker.choices[i]
            if (choice) { picker.sourceId=choice.id; picker.group=choice.group }
        }
    }
    PC.Label { text:"Нагадати про планове відключення"; visible:!!picker.zone }
    PanelCombo {
        visible:!!picker.zone
        Layout.fillWidth:true
        Accessible.name:"Нагадати про відключення"
        model:Power.leadLabels
        currentIndex:Math.max(0,Power.leads.indexOf(picker.minutes))
        onActivated:i=>picker.minutes=Power.leads[i]
    }
    PC.Label {
        Layout.fillWidth:true
        wrapMode:Text.Wrap
        opacity:0.83
        text:!picker.zone ? "Виберіть область, місто й групу, щоб бачити час відключення біля щита." :
             picker.city && !picker.waiting && !picker.choices.length ? "Групи недоступні. Спробуйте оновити дані." :
             picker.secondId ? "У Дніпрі є черги ДТЕК і ЦЕК. Виберіть свого оператора та групу за адресою." :
             picker.zone==="kyiv" ? "Виберіть групу, яку ДТЕК вказує для вашої адреси." :
             "Графік спільний для області. Звірте групу й оператора за своєю адресою."
    }
    PanelButton {
        visible:!!picker.city && !picker.waiting && (!picker.choices.length || !!picker.primary.error ||
                (!!picker.secondId && !!picker.secondary.error))
        enabled:picker.primary.canRefresh || (!!picker.secondId && picker.secondary.canRefresh)
        text:"Оновити групи"
        onClicked:{ picker.primary.refresh(); if (picker.secondId) picker.secondary.refresh() }
    }
}
