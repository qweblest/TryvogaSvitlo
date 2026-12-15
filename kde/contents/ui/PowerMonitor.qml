pragma ComponentBehavior: Bound
import QtQuick
import "Power.js" as Power
import "Summary.js" as Time

Item {
    id: power
    required property string selection
    property int lead:0
    property bool soundEnabled:false
    readonly property bool soundError:reminders.soundError
    function previewSound() { reminders.ring("power") }
    property string previousReminder:""
    signal reminded(string key)
    property string sent:""
    readonly property string mainIssue:primary.problem(now)
    readonly property string otherIssue:secondary.problem(now)
    Notifier { id:reminders }
    function evaluateReminder() {
        if (!chosen || !enabledChoice || !lead || chosen.problem(now) || !chosen.schedule || chosen.schedule.id!==place.source) return
        const event=Power.reminder(chosen.schedule, place.group, now, lead)
        if (!event) return
        const key=selection+"|"+event.key
        if (key===previousReminder || key===sent) return
        sent=key
        if (soundEnabled) previewSound()
        reminders.send("Планове відключення світла",label+" · "+event.message+" за Києвом. Звірте графік оператора.",false,false)
        reminded(key)
    }
    readonly property var place: Power.readChoice(selection)
    readonly property bool enabledChoice: !!place.group
    readonly property string secondId: Power.extra(place.zone,place.city)
    readonly property var mainFeed: primary
    readonly property var otherFeed: secondary
    readonly property var chosen: place.source===secondId ? secondary : primary
    readonly property var feeds: secondId ? [primary,secondary] : [primary]
    readonly property bool canRefresh: primary.canRefresh || secondary.canRefresh
    readonly property bool busy: primary.busy || secondary.busy
    property double now: Date.now()
    readonly property string today: Time.today(now)
    readonly property string tomorrow: Time.shift(today,1)
    readonly property int minute: Power.clock(now)
    readonly property string label: enabledChoice ? place.city+"  ·  "+Power.groupLabel(place.source,place.group) : ""
    readonly property var upcoming: Power.next(chosen.schedule,place.group,now,chosen.problem(now))
    PowerFeed { id: primary; sourceId:power.place.zone }
    PowerFeed { id: secondary; sourceId:power.secondId }
    function refresh() {
        now=Date.now()
        primary.refresh()
        secondary.refresh()
    }
    function updateClock() {
        now=Date.now()
        primary.tick(now)
        secondary.tick(now)
        evaluateReminder()
    }
    Timer { running:power.enabledChoice; interval:10000; repeat:true; onTriggered:power.updateClock() }
    onSelectionChanged: now=Date.now()
    onLeadChanged: Qt.callLater(evaluateReminder)
    Connections {
        target:power.chosen
        function onCheckedChanged() { Qt.callLater(power.evaluateReminder) }
    }
}
