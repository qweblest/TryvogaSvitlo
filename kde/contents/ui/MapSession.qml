pragma ComponentBehavior: Bound
import QtQuick
import QtWebEngine
import org.kde.plasma.plasmoid

// The map persists its own display preferences in localStorage. Keep each
// applet isolated from other instances and the user's normal browser.
WebEngineProfile {
    id: session
    storageName: "ua.airwatch.plasma-" + Plasmoid.id
    offTheRecord: storageName.length === 0
    httpCacheType: WebEngineProfile.MemoryHttpCache
    persistentCookiesPolicy: WebEngineProfile.NoPersistentCookies
    onDownloadRequested: download => download.cancel()
    readonly property Component pageComponent: Component {
        EventWeb { profile: session }
    }
}
