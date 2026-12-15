pragma ComponentBehavior: Bound
import QtQuick
import QtWebEngine
import "EventPolicy.js" as Policy
import "MapOptions.js" as Options

// MapSession owns the profile. This document survives tab changes.
WebEngineView {
    id: web
    readonly property url home: "https://alerts.in.ua/"
    property string problem: ""
    signal refused()
    property int attempts:0
    function failed(message) {
        problem=message
        if (attempts<2) {
            attempts++
            autoRetry.interval=attempts===1 ? 5000 : 20000
            autoRetry.restart()
        }
    }
    Timer { id:autoRetry; onTriggered:web.retry() }
    property var prefs: null
    property var recovery: null
    property bool reloading:false
    function retry() {
        autoRetry.stop()
        if (reloading) return
        reloading=true
        // Capture even an immediate palette change before a manual reload.
        reloadDeadline.restart()
        capture(true)
    }
    Timer { id:reloadDeadline; interval:1000; onTriggered:web.reloadNow() }
    function reloadNow() {
        if (!reloading) return
        reloadDeadline.stop()
        reloading=false
        problem=""
        if (web.url.toString()===home.toString()) web.reload()
        else web.url=home
    }
    settings.localStorageEnabled: true
    audioMuted: true
    settings.javascriptCanOpenWindows: false
    settings.javascriptCanAccessClipboard: false
    settings.javascriptCanPaste: false
    settings.localContentCanAccessFileUrls: false
    settings.localContentCanAccessRemoteUrls: false
    settings.fullScreenSupportEnabled: false
    settings.pdfViewerEnabled: false
    settings.pluginsEnabled: false
    settings.errorPageEnabled: false
    settings.webRTCPublicInterfacesOnly: true
    settings.unknownUrlSchemePolicy: WebEngineSettings.DisallowUnknownUrlSchemes
    onNavigationRequested: request => {
        if (request.isMainFrame && !Policy.allowed(request.url)) {
            request.reject()
            web.refused()
        }
    }
    // Never delegate popups, navigation or permissions to another application.
    onNewWindowRequested: request => web.refused()
    onContextMenuRequested: request => { request.accepted=true }
    onPermissionRequested: request => request.deny()
    onCertificateError: error => error.rejectCertificate()
    onFileDialogRequested: request => { request.accepted=true; request.dialogReject() }
    onAuthenticationDialogRequested: request => { request.accepted=true; request.dialogReject() }
    onJavaScriptDialogRequested: request => { request.accepted=true; request.dialogReject() }
    onRenderProcessTerminated: {
        web.failed("Перегляд мапи зупинився. Спробуйте завантажити її ще раз.")
    }
    onLoadingChanged: info => {
        if (info.status===WebEngineLoadingInfo.LoadStartedStatus) {
            web.problem=""
            timeout.restart()
        } else {
            timeout.stop()
            if (info.status===WebEngineLoadingInfo.LoadFailedStatus)
                web.failed("Не вдалося завантажити alerts.in.ua. Перевірте з’єднання.")
            else if (info.status===WebEngineLoadingInfo.LoadSucceededStatus) {
                autoRetry.stop()
                web.attempts=0
                web.problem=""
            }
        }
    }
    Timer {
        id: timeout
        interval: 30000
        onTriggered: {
            // Third-party assets can still be pending after the map has rendered.
            web.runJavaScript("!!document.querySelector('svg .country-border, .map-track-line, .maplibregl-canvas')", present=>{
                if (web && web.loading && !present) {
                    web.stop()
                    web.failed("Мапа завантажується надто довго. Спробуйте ще раз.")
                }
            })
        }
    }
    function prepareRecovery(value) {
        if (recovery) web.userScripts.remove(recovery)
        recovery=null
        const code=Options.restoreScript(value)
        if (!code) return
        const script=WebEngine.script()
        script.name="Tryvoha display preferences"
        script.injectionPoint=WebEngineScript.DocumentCreation
        script.worldId=WebEngineScript.ApplicationWorld
        script.runsOnSubFrames=false
        script.sourceCode=code
        web.userScripts.insert(script)
        recovery=script
    }
    function capture(thenReload) {
        if (!prefs || !Policy.allowed(web.url)) {
            if (thenReload) reloadNow()
            return
        }
        web.runJavaScript(Options.readScript, WebEngineScript.ApplicationWorld, result=>{
            if (!web || !web.prefs) return
            const value=Options.normalize(result)
            if (value && value!==web.prefs.mapOptions) {
                web.prefs.mapOptions=value
                web.prepareRecovery(value)
            }
            if (thenReload) web.reloadNow()
        })
    }
    Timer {
        interval:750
        running:web.visible && !web.problem && !!web.prefs && !web.loading
        repeat:true
        triggeredOnStart:true
        onTriggered:web.capture(false)
    }
    onVisibleChanged: if (!visible && prefs && !loading) capture(false)
    function installQuickTheme() {
        const theme = WebEngine.script()
        theme.name = "Tryvoha quick theme"
        theme.injectionPoint = WebEngineScript.DocumentReady
        theme.worldId = WebEngineScript.ApplicationWorld
        theme.runsOnSubFrames = false
        theme.sourceUrl = Qt.resolvedUrl("MapTheme.js")
        web.userScripts.insert(theme)
    }
    function start(config) {
        prefs=config
        try {
            web.installQuickTheme()
            prepareRecovery(config.mapOptions)
        } catch (error) {
            console.warn("Tryvoha: quick theme unavailable", error)
        }
        web.url = web.home
    }
}
