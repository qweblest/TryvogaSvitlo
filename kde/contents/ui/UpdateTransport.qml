import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

// Only the packaged Python helper can be started. Remote URLs and release
// messages never become shell arguments.
Plasma5Support.DataSource {
    id: transport
    engine: "executable"
    connectedSources: []
    property string pending:""
    signal finished(string output)
    function run(version,digest) {
        if (pending) return
        const path=decodeURIComponent(Qt.resolvedUrl("../code/updates.py").toString().slice(7))
        if (!path.startsWith("/") || /['\r\n]/.test(path) ||
                (version && (!/^[0-9]{1,7}\.[0-9]{1,7}\.[0-9]{1,7}$/.test(version) || !/^[0-9a-f]{64}$/.test(digest)))) {
            finished("")
            return
        }
        pending="/usr/bin/python3 -I -B '"+path+"' "+(version ? "install "+version+" "+digest : "check")
        connectSource(pending)
    }
    onNewData:(sourceName,data)=>{
        if (sourceName!==pending || !("exit code" in data)) return
        disconnectSource(sourceName)
        pending=""
        finished(String(data.stdout || ""))
    }
}
