import QtQuick

QtObject {
    property bool failed: false
    property bool soundError:false
    function ring(kind) { soundError=!TrayBridge.sound(kind) }
    function send(title, body, critical, isTest) {
        failed = !TrayBridge.notify(title,body,critical)
    }
    function test() {
        send("Тест сповіщень", "Віджет може надсилати сповіщення Windows. Це лише перевірка.", false, true)
    }
}
