.pragma library

// Only allow the embedded map to navigate within its own HTTPS origin.
// Subresource requests are handled by WebEngine as in a regular page.
function allowed(url) {
    return /^https:\/\/alerts\.in\.ua(?:[/?#]|$)/i.test(String(url))
}

function canHost(application) {
    // Plasmashell sets Qt::AA_ShareOpenGLContexts before creating QGuiApplication.
    // Generic QML viewers (including plasmoidviewer) may not do that.
    return application === "plasmashell"
}
