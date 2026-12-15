import QtQuick
import QtMultimedia

Item {
    id: player
    property bool unavailable:false
    function ring(kind) {
        unavailable=false
        tone.stop()
        tone.source=Qt.resolvedUrl("sounds/"+(kind==="power"?"power":"alert")+".wav")
        tone.play()
    }
    SoundEffect {
        id:tone
        volume:0.80
        onStatusChanged: if (status===SoundEffect.Error) player.unavailable=true
    }
}
