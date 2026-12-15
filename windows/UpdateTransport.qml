import QtQuick

Item {
    signal finished(string output)
    function run(version,digest) { TrayBridge.updateRelease(version,digest) }
    Connections {
        target: TrayBridge
        function onReleaseResult(output) { finished(output) }
    }
}
