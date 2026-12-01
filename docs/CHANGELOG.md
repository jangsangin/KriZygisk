# KriZygisk

## v2.7

- 🛟 Boot guard: after two boots in a row that do not finish, the next one starts without Zygisk (safe mode) instead of the root manager disabling the module. WebUI → "Try again" or a reinstall brings it back.
- 🍃 Lighter at rest: freed memory goes back to the system when idle, one parked worker instead of two, 256 KiB stacks for the daemon's own threads; the WebUI shows KriZygisk's own memory.
- 📦 Smaller install: minified WebUI, one script instead of two, comment-free scripts, no spoof-props.sh shim.
- 🎛 WebUI: device and modules are two buttons in one row under the settings, the PLT engine comes first, the language is a header menu, the tab says "Apps", the monitor reads "Exec gate" with the KRILIKD kernel, the experimental switches say what they cost.
- 🔑 Every root manager: KernelSU and all its forks (KernelSU Next, SukiSU Ultra, ReSukiSU, YukiSU, WildKSU…), APatch/FolkPatch, Magisk/Kitsune Mask/Magisk Alpha.
- 🏷 Short version (v2.7), update channel and banner; managedFeatures, updateJson and banner stay separate lines in module.prop (the monitor used to fold the line after an empty description into it).

⚠️ Remove other Zygisk providers and reboot before installing.

---

- 🛟 Защита от бутлупа: после двух незавершённых загрузок подряд следующая идёт без Zygisk (безопасный режим), а не отключение модуля root-менеджером. WebUI → «Попробовать снова» или переустановка возвращают Zygisk.
- 🍃 Легче в простое: освободившаяся память возвращается системе, один ждущий поток вместо двух, стеки служебных потоков 256 КиБ; WebUI показывает память KriZygisk.
- 📦 Меньше после установки: сжатый WebUI, один скрипт вместо двух, скрипты без комментариев, без прокладки spoof-props.sh.
- 🎛 WebUI: устройство и модули — две кнопки в ряд под настройками, движок PLT первым, язык — меню в шапке, вкладка «Приложения», с ядром KRILIKD монитор показан как «Шлюз exec», экспериментальные переключатели говорят, чего стоят.
- 🔑 Любой root-менеджер: KernelSU и все его форки (KernelSU Next, SukiSU Ultra, ReSukiSU, YukiSU, WildKSU…), APatch/FolkPatch, Magisk/Kitsune Mask/Magisk Alpha.
- 🏷 Короткая версия (v2.7), канал обновлений и баннер; managedFeatures, updateJson и banner остаются отдельными строками module.prop (монитор раньше вклеивал строку после пустого описания в само описание).

⚠️ Перед установкой удалите другие Zygisk-провайдеры и перезагрузитесь.

Full notes / полные заметки: https://github.com/krilikd-factory/KriZygisk/releases
