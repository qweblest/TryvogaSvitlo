# Встановлення на Kali Linux

Потрібні KDE Plasma 6.3+ і Qt 6.8+. Завантажте файл `.plasmoid` з [останнього релізу](https://github.com/qweblest/TryvogaSvitlo/releases/latest).

Відкрийте термінал у папці із завантаженим файлом і виконайте команди.

```sh
sudo apt update
sudo apt install kpackagetool6 qml6-module-qtwebengine qml6-module-qtquick-controls \
  qml6-module-qtmultimedia qml6-module-org-kde-plasma-plasma5support python3
kpackagetool6 -t Plasma/Applet -i ./tryvoha-1.8.0.plasmoid
```

Якщо віджет уже встановлено, в останній команді замініть `-i` на `-u`.

Вийдіть із сеансу Plasma й увійдіть знову. У режимі редагування панелі натисніть **Додати віджети**, знайдіть **Повітряна тривога** й перетягніть віджет на панель.
