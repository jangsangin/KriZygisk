# KriZygisk

## v2.7

- 🛟 Boot guard: after two boots in a row that do not finish, the next one starts without Zygisk (safe mode) instead of the root manager disabling the module. WebUI → "Try again" or a reinstall brings it back.
- 📱 Android 16 QPR2 / 17: correct Zygote arguments on AOSP-based ROMs (the OneUI layout only on Samsung); 16 KB page kernels supported.
- 🔒 No fd leaks in the daemon, no busy-wait in the config watcher, YukiPLT 192e931; unloadable ZN targets marked unsupported.
- 🍃 Lighter at rest: freed memory goes back to the system, one parked worker instead of two, 256 KiB stacks; smaller daemon and install.
- 🔐 Safe resetprop on supported OnePlus runs by itself once per boot (the same four keys), never in safe mode.
- 🎛 WebUI: Device, Diagnostics and Active modules open on tap; "Log to dmesg" lives in Diagnostics; colours match the cover; language menu in the header.
- 🧰 Action: one verdict first, then short checks, modules and the log tail.
- 🔑 Every root manager: KernelSU and all its forks, APatch/FolkPatch, Magisk/Kitsune Mask/Magisk Alpha.

⚠️ Remove other Zygisk providers and reboot before installing.

---

- 🛟 Защита от бутлупа: после двух незавершённых загрузок подряд следующая идёт без Zygisk (безопасный режим), а не отключение модуля root-менеджером. WebUI → «Попробовать снова» или переустановка возвращают Zygisk.
- 📱 Android 16 QPR2 / 17: верные аргументы Zygote на прошивках AOSP (раскладка OneUI — только на Samsung); поддержка ядер со страницами 16 КБ.
- 🔒 Демон без утечек дескрипторов, наблюдатель конфига без холостого цикла, YukiPLT 192e931; незагружаемые цели ZN помечены неподдерживаемыми.
- 🍃 Легче в простое: память возвращается системе, один ждущий поток вместо двух, стеки 256 КиБ; меньше демон и установка.
- 🔐 Безопасный resetprop на поддерживаемых OnePlus выполняется сам раз за загрузку (те же четыре ключа), в безопасном режиме — никогда.
- 🎛 WebUI: «Устройство», «Диагностика» и «Активные модули» открываются по нажатию; «Логи в dmesg» — в диагностике; цвета в тон обложке; меню языка в шапке.
- 🧰 «Действие»: сначала один итог, затем короткие проверки, модули и хвост лога.
- 🔑 Любой root-менеджер: KernelSU и все его форки, APatch/FolkPatch, Magisk/Kitsune Mask/Magisk Alpha.

⚠️ Перед установкой удалите другие Zygisk-провайдеры и перезагрузитесь.

Full notes / полные заметки: https://github.com/krilikd-factory/KriZygisk/releases
