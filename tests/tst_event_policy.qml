import QtQuick
import QtTest
import "../kde/contents/ui/MapTheme.js" as Theme
import "../kde/contents/ui/EventPolicy.js" as Policy

TestCase {
    name: "EventPolicy"
    function test_mapNavigation() {
        for (const address of ["https://alerts.in.ua/", "https://alerts.in.ua",
                              "https://alerts.in.ua/en?map=1", "https://alerts.in.ua/#history"])
            verify(Policy.allowed(address))
        for (const address of ["http://alerts.in.ua/", "https://example.org/", "file:///tmp/item",
                              "https://alerts.in.ua.example.org/", "https://alerts.in.ua@example.org",
                              "https://alerts.in.ua:444/", "https://example.org/alerts.in.ua",
                              "javascript:void(0)", "mailto:test@example.org", ""])
            verify(!Policy.allowed(address))
    }
    function test_quickTheme() {
        const data = {darkMode: "true", themeMode: '"auto"', autoSwitchDarkMode: "true",
                      autoWatchMode: "true", showNeighbourRegions: "true"}
        const storage = {
            getItem: key => data[key],
            setItem: (key, value) => { data[key] = value }
        }
        Theme.rememberQuickTheme(storage, "true")
        compare(data.themeMode, '"auto"')
        compare(data.autoSwitchDarkMode, "true")
        Theme.rememberQuickTheme(storage, "false")
        compare(data.themeMode, '"dark"')
        compare(data.autoSwitchDarkMode, "false")
        data.darkMode = "false"
        Theme.rememberQuickTheme(storage, "true")
        compare(data.themeMode, '"light"')
        data.darkMode = null
        Theme.rememberQuickTheme(storage, "false")
        compare(data.themeMode, '"light"')
        compare(data.autoWatchMode, "true")
        compare(data.showNeighbourRegions, "true")
    }
    function test_shellGuard() {
        verify(Policy.canHost("plasmashell"))
        verify(!Policy.canHost("plasmoidviewer"))
        verify(!Policy.canHost("qmltestrunner"))
    }
}
