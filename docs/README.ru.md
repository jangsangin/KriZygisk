<p align="center">
  <a href="../README.md"><img src="https://img.shields.io/badge/🇬🇧%20English-1f2937?style=flat-square" alt="English"></a>
  <a href="README.ru.md"><img src="https://img.shields.io/badge/🇷🇺%20Русский-16a34a?style=flat-square" alt="Русский"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/krilikd-factory/KriZygisk/master/module/src/webroot/icon.svg" alt="KriZygisk" width="96">
</p>

<h1 align="center">KriZygisk</h1>

<p align="center"><strong>Один Zygisk для обоих API модулей — тихий в простое и честный в статусе.</strong></p>
<p align="center">Zygisk на основе ptrace для KernelSU, APatch и Magisk. Это форк <a href="https://github.com/JingMatrix/NeoZygisk">NeoZygisk</a> (через <a href="https://github.com/HSSkyBoy/NyaZygisk">NyaZygisk</a>).</p>

<p align="center">
  <img src="https://img.shields.io/badge/ZYGISK_API-v5-16a34a?style=for-the-badge" alt="Zygisk API v5">
  <img src="https://img.shields.io/badge/ZYGISK_NEXT_API-v4-0f766e?style=for-the-badge" alt="Zygisk Next API v4">
  <img src="https://img.shields.io/badge/КОНФИГ-ПО_СОБЫТИЯМ-0ea5e9?style=for-the-badge" alt="Конфиг по событиям">
  <img src="https://img.shields.io/badge/WEBUI-RU_%2F_AMOLED_%2F_GLASS-f59e0b?style=for-the-badge" alt="Русский WebUI: AMOLED, светлая, Liquid Glass">
  <img src="https://img.shields.io/badge/PLT_HOOKS-HOST--TESTED-7c3aed?style=for-the-badge" alt="PLT-хуки с хост-тестами">
  <img src="https://img.shields.io/badge/ЛИЦЕНЗИЯ-GPL--3.0-dc2626?style=for-the-badge" alt="GPL-3.0">
</p>

<p align="center">
  <a href="https://github.com/krilikd-factory/KriZygisk/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/krilikd-factory/KriZygisk/ci.yml?branch=master&style=for-the-badge&logo=github&label=CI" alt="CI"></a>
  <a href="https://github.com/krilikd-factory/KriZygisk/stargazers"><img src="https://img.shields.io/github/stars/krilikd-factory/KriZygisk?style=for-the-badge&logo=github&label=Звёзды" alt="Звёзды GitHub"></a>
</p>

<p align="center">
  <a href="https://github.com/krilikd-factory/KriZygisk/actions/workflows/ci.yml?query=branch%3Amaster"><img src="https://img.shields.io/badge/⬇️_Скачать_(CI)-16a34a?style=for-the-badge&logo=github&logoColor=white" alt="Скачать"></a>
  <a href="../UPSTREAM.md"><img src="https://img.shields.io/badge/🧬_Происхождение_и_отличия-0f766e?style=for-the-badge&logo=github&logoColor=white" alt="Происхождение и отличия"></a>
  <a href="https://t.me/AutoSystemBoost/3425"><img src="https://img.shields.io/badge/Telegram-229ED9?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram"></a>
</p>

## ⚡ Что такое KriZygisk

KriZygisk внедряется в Zygote через `ptrace`. Он загружает модули **Magisk Zygisk API** (например, LSPosed) и модули **Zygisk Next API** (`zn_modules.txt`) одной реализацией. Он может заменить и встроенный Zygisk Magisk.

Всё, что умела основа, сохранено: поддержка ZN API и очистка следов от NyaZygisk поверх NeoZygisk. KriZygisk добавляет следующее:

> 🍃 **Тихий в простое.** Изменения исключений ловятся через Linux inotify, без опроса раз в секунду.
>
> 🧾 **Честный.** Битый конфиг не стирает ваш список исключений. WebUI показывает реальное состояние наблюдателя, в том числе деградацию.
>
> 🛡 **Без скрытой подмены.** Ничто не переписывает системные свойства у вас за спиной.
>
> 🪝 **Надёжные PLT-хуки.** ZN-модули хукают именно ту библиотеку, которую просили, получают оригинал, рабочий с первого вызова, и не оставляют следов после последнего снятия хука.
>
> 🤝 **Сделан для ASB.** AutoSystemBoost точно распознаёт KriZygisk, а WebUI KriZygisk показывает ASB прямо в карточке устройства.

## ✨ Возможности

| Область | Что вы получаете |
|:---|:---|
| 🧩 **Два API модулей** | Magisk Zygisk API v5 и Zygisk Next API v4 (inline-хуки через Dobby, PLT-хуки через YukiPLT, ByteHook или LSPlt, компаньоны), а также HyperOS Runtime API v1. |
| 🚫 **Исключение приложений** | Выбранные пользовательские приложения не загружают модули Zygisk; по желанию для них отключаются монтирования, как в DenyList. Пакеты с общим UID переключаются вместе, системные приложения не затрагиваются. |
| 🍃 **Конфиг по событиям** | inotify на каталог конфига, пачки изменений сливаются в одно перечитывание, восстановление после удаления каталога и переполнения очереди. В простое демон не просыпается вовсе. |
| 🧾 **Транзакционное перечитывание** | Чтение с проверкой и ограничением размера. Последний корректный список переживает битый или недописанный файл, а защита поколений не пускает устаревшие ответы в кеш флагов. |
| 🟢 **Статус с первого взгляда** | Карточка модуля показывает `[🟢 KriZygisk · 🛰️ Monitor ✅ · 🧬 Zygote 64-bit ✅]`. В WebUI видны также режим наблюдателя, счётчики перечитываний и код последней ошибки. |
| 🧪 **Безопасный resetprop для OnePlus** | Только по вашему выбору, **по умолчанию выключен**. Четыре разрешённых свойства, проверка устройства OnePlus и окончания загрузки. Лишних записей и созданий свойств нет. |
| 🪝 **PLT-хуки для ZN-модулей** | Каждая загруженная библиотека — отдельная цель, даже две библиотеки внутри одного APK. Перезагрузка после `dlclose` распознаётся. `*original` можно вызывать сразу, как только он выдан. Импорты в упакованных `DT_ANDROID_REL(A)` находятся. Каждое исправление подтверждено хост-тестами под ASan/UBSan. |
| 🎨 **WebUI** | Стиль ASB: тумблеры-капсулы, мятно-бирюзовые акценты, «стеклянные» карточки. Темы: тёмная AMOLED, светлая и **Liquid Glass**, страница на весь экран. три языка: русский (по умолчанию), китайский и арабский с зеркальной раскладкой справа налево; кнопки от 44 px, никаких фоновых обновлений. |
| 🤝 **Связка с ASB** | Документированный интерфейс статуса (только чтение) для AutoSystemBoost и плитка ASB в карточке устройства: версия, состояние и установлена ли Zygisk-часть ASB. |
| 🛡 **Безопасная установка** | Только один Zygisk: если включена другая реализация, установщик останавливается и ничего не меняет. |
| 📱 **Платформы** | KernelSU (включая LKM late-load и эмулированный soft reboot), APatch, Magisk · `arm64-v8a`, `armeabi-v7a`, `x86_64`, `riscv64` · Android 7.1+ · HyperOS `hyos_spawner`. |

## 🆕 Что меняет KriZygisk

Всё, что умеет NyaZygisk, сохранено. Сверху добавлено:

| | NyaZygisk | **KriZygisk** |
|:---|:---|:---|
| 📂 Изменения исключений | `stat()` раз в секунду | **inotify**, блокирующий `poll()`, без таймера |
| 🧾 Битый `config.prop` | список может потеряться | **последний корректный сохраняется**, кеш защищён поколениями |
| 🏷 Системные свойства | весь `spoof.prop` при загрузке | **по умолчанию ничего**; безопасный resetprop для OnePlus по выбору |
| 🪝 PLT-хуки ZN | ключ — только файл | **ключ — загруженный образ**; учёт перезагрузки; оригинал рабочий сразу; LSPlt `a89012e` |
| 🧹 После последнего unhook | без execmem копия GOT от LSPlt могла остаться | **страницы восстановлены**, проверено самотестом жизненного цикла |
| 🛡 Установка | — | **останавливается**, если включён другой Zygisk, ничего не меняя |
| 🎨 WebUI | китайский/английский, тема как в системе | **русский, китайский, арабский (RTL)**, AMOLED / светлая / Liquid Glass, стиль и док ASB, на весь экран |
| 🤝 AutoSystemBoost | распознаётся как NyaZygisk | **распознаётся как KriZygisk**, интерфейс статуса, плитка ASB в WebUI |
| 🪶 Логи при запуске | логи каждого процесса в release | **только в debug**; предупреждения и ошибки сохранены |

Полный список с исходниками и тестами — в [UPSTREAM.md](../UPSTREAM.md).

## 🆚 Сравнение

| | Zygisk Next | **KriZygisk** | NeoZygisk | ReZygisk | ZNNext |
| :--- | :---: | :---: | :---: | :---: | :---: |
| Лицензия | закрытый | **GPL-3.0** | GPL-3.0 | AGPL-3.0 | GPL-3.0 |
| Magisk Zygisk API | ✅ | ✅ v5 | ✅ v5 | ✅ v5 | ❌ |
| Zygisk Next API | ✅ | ✅ v4 | ❌ | ❌ | ✅ v4 |
| HyperOS Runtime API | ✅ | ✅ v1 | ❌ | ❌ | ✅ |
| Оба API в одном модуле | ✅ | ✅ | ❌ | ❌ | ❌ |

Колонка NyaZygisk в исходном сравнении относится и к KriZygisk. Подробное сравнение на традиционном китайском — на [nkbe.top](https://www.nkbe.top/posts/zygisk-implementations-compare/).

## 🚀 Установка

| Шаг | |
|:---:|:---|
| 1️⃣ | Скачайте ZIP из [артефактов CI](https://github.com/krilikd-factory/KriZygisk/actions/workflows/ci.yml?query=branch%3Amaster). `release` — для повседневного использования, `debug` — только для сбора логов. У каждого ZIP есть файл `.sha256`. |
| 2️⃣ | Установите из KernelSU, APatch или Magisk (в Magisk встроенный Zygisk должен быть **выключен**). |
| 3️⃣ | Перезагрузитесь и проверьте карточку: `🟢 KriZygisk · 🛰️ Monitor ✅ · 🧬 Zygote ✅`. |

| Требование | Минимум |
|:---|:---|
| Android | 7.1 (API 25) |
| KernelSU | ядро 10940, ksud 11425 |
| APatch | 10762 |
| Magisk | 26402, встроенный Zygisk выключен |

> [!IMPORTANT]
> **Одновременно — только одна реализация Zygisk.** KriZygisk сохраняет общий id семейства `zygisksu`, поэтому заменяет установленный Zygisk Next, NeoZygisk или NyaZygisk. У ReZygisk, BreZygisk, YukiZygisk и OnyxZygisk свои id; пока один из них включён, установщик останавливается и ничего не меняет. Сначала выключите его.

## 🎛 WebUI

- **Обзор.** Состояние монитора, Zygote и демона; root, прошивка, ядро и ABI; активные модули с метками `Zygisk` / `ZN`, целями и компаньонами.
- **Модуль ASB.** В карточке устройства: версия и состояние AutoSystemBoost (включён, выключен, будет удалён или не установлен) и установлена ли его Zygisk-часть или отложена. Только чтение.
- **Тема.** Переключатель в шапке: тёмная (AMOLED), светлая или Liquid Glass. Выбор запоминается; пока он не сделан, страница следует системной теме. Тумблеры, акценты и карточки — в стиле ASB.
- **Навигация.** Парящий док как в ASB: капсула над нижним краем, активная вкладка — в мятно-бирюзовой «пилюле».
- **Настройки.** Анонимная память, собственный компоновщик, движок PLT-хуков и язык (Русский, 中文, العربية). Хранятся в `/data/system_de/nyazygisk/config.prop` и действуют для приложений, запущенных после изменения.
- **Исключение приложений.** Поиск и фильтр. Приложения с общим UID сгруппированы, требующие перезапуска — отмечены.
- **Наблюдение за config.prop.** Режим (`inotify` / деградация), состояние наблюдения, перечитывания и последняя ошибка.
- **Безопасный resetprop для OnePlus.** Переключатель, предпросмотр и ручное применение с подтверждением.

Статус читается при открытии страницы и по кнопке «Обновить»; в фоне ничего не обновляется. Рабочий каталог сохранил унаследованное имя: это пространство хранения и протокола, общее для демона, инжектора, монитора и WebUI.

### ⚗️ Экспериментальные опции

Обе **по умолчанию выключены**.

- **Анонимная память** (`anonymous_memory=1`) превращает отображения модулей в `/proc/self/maps` в анонимные. Если не запускается системный интерфейс или карточка показывает `🛰️ Monitor ❌`, выключите её первой.
- **Собственный компоновщик** (`custom_linker=1`) грузит модули встроенным ELF-загрузчиком, поэтому они не попадают в solist системного компоновщика. При необходимости он откатывается на системный.

## 🪝 PLT-хуки для ZN-модулей

ZN-модули хукают импорты через `pltHook`. Движком по умолчанию остаётся YukiPLT, ByteHook и LSPlt выбираются в WebUI, а менеджер цепочек вокруг них стал строже:

| Случай | Было | KriZygisk |
|:---|:---|:---|
| Две библиотеки в одном APK | второй хук цеплялся к цепочке первой, её собственный GOT не патчился | у каждой загрузки своя цепочка |
| Библиотеку выгрузили и загрузили снова | новый хук цеплялся к устаревшей цепочке и не вызывался | устаревшая цепочка отбрасывается без записи, хук ставится |
| Поток уже внутри обработчика | мог прыгнуть в пустой оригинал | трамплин заполняется до публикации `*original` |
| Образ, который LSPlt не может сопоставить | запрос оставался в очереди с мёртвым указателем | сопоставляется в том же вызове или отклоняется |
| Импорт в упакованной `DT_ANDROID_RELA` | LSPlt не находил | находится (LSPlt `a89012e`) |
| Анонимный образ / образ custom linker | непонятная ошибка | явное «не поддерживается» |

`loader/test/zn_hook_host` собирает настоящий `zn_hook.cpp` с настоящими LSPlt и YukiPLT и прогоняет 38 случаев — в обычной сборке и под ASan/UBSan. Это хост-тесты, не проверка на телефоне. Окно между двумя `mremap` при первом патче LSPlt — известное ограничение апстрима; у YukiPLT (по умолчанию) такого окна нет.

## 🧪 Безопасный resetprop для OnePlus

KriZygisk **не применяет** `spoof.prop`. NyaZygisk применял при загрузке каждую его строку: загрузчик, verified boot, vbmeta, гарантия, OEM unlock, свойства сборки, плюс случайный vbmeta digest. Старый `spoof.prop` остаётся на диске, но не читается.

Единственный, кто пишет свойства, — этот необязательный профиль, **по умолчанию выключенный**:

| Ключ | Значение | Пишется, только если |
|:---|:---:|:---|
| `ro.debuggable` | `0` | свойство есть и отличается |
| `ro.secure` | `1` | свойство есть и отличается |
| `ro.adb.secure` | `1` | свойство есть и отличается |
| `ro.force.debuggable` | `0` | свойство есть и отличается |

- ✅ Срабатывает один раз за загрузку после `sys.boot_completed=1` или по ручному применению. **Предпросмотр** показывает каждый ключ без записи.
- ✅ Нужны минимум два системных свойства (только чтение), которые согласно говорят «OnePlus»; иначе ничего не записывается. Пока модель не подтверждена, она помечена как *непроверенная*.
- ✅ Никогда не создаёт свойство, не переписывает правильное и перечитывает каждую запись.
- ❌ Никогда не трогает `ro.boot.*`, vbmeta, verified boot, гарантию, OEM unlock, идентичность сборки и `persist.*`.
- ❌ Это **не** способ скрыть root, Zygisk или разблокированный загрузчик и **не** обход аттестации, проверок банков или античитов.

## 🤝 ASB + KriZygisk

KriZygisk — Zygisk-провайдер, которого [AutoSystemBoost](https://github.com/krilikd-factory/AutoSystemBoost) распознаёт по имени:

- **Точное распознавание.** Реестр провайдеров ASB знает `zygisksu` + `KriZygisk`, поэтому Zygisk-библиотеки ASB включаются для него без догадок.
- **Реальное состояние.** Страница диагностики ASB и `asbdiag` читают документированные файлы статуса KriZygisk и показывают «работает / частично / не работает», наблюдение за конфигом и безопасный resetprop. Файл с прошлой загрузки помечается как устаревший, а не текущий.
- **Легче на каждом запуске приложения.** Логи установки хуков и плана ZN-модулей в release-сборке только отладочные; предупреждения и ошибки сохранены.
- **ASB в WebUI KriZygisk.** Карточка устройства показывает, установлен ли и включён ASB, его версию и на месте ли его Zygisk-часть или она отложена. Сам статус связи показывается в ASB.

Интерфейс статуса (только чтение, только фиксированные коды) в рабочем каталоге `/data/system_de/nyazygisk/`:

| Файл | Поля |
|:---|:---|
| `module.prop` | `name=KriZygisk`, `monitor_status`, `zygote_<abi>_status`, `daemon_<abi>_status` |
| `watcher.status` | `watcher_mode`, `watcher_watch_state`, `last_result`, `last_error`, счётчики |
| `safe-resetprop.status` | `state`, `applied`, `already_ok`, `skipped_absent`, `errors` |

Рекомендуемая связка на OnePlus: **KernelSU Next** + KriZygisk + ASB. APatch, Magisk и другие сборки KernelSU по-прежнему поддерживаются.

## 🕶 Как работает DenyList

Systemless root монтирует оверлеи вместо изменения разделов. DenyList скрывает их, управляя пространством монтирования каждого приложения.

| Состояние приложения | Видит | Для чего |
|:---|:---|:---|
| **Выдан root** | монтирования root и модулей | приложения, которым нужен root |
| **В DenyList** | чистое пространство | приложения, проверяющие root |

KriZygisk снимает следы root **с самого Zygote** — после проверки безопасности, которая отменяет снятие, если модуль даёт критичные ресурсы, например оверлей в `/product`. Иначе он **переключает** порождённое приложение в заранее сохранённое чистое пространство через `setns`.

- **APatch / KernelSU:** включите **Umount modules** для приложения.
- **Magisk:** используйте **Configure DenyList**.

> [!IMPORTANT]
> Держите **Enforce DenyList** в Magisk выключенным. Это собственный механизм Magisk, отдельный от KriZygisk; он может с ним конфликтовать.

**Известное ограничение:** в Zygisk Next и ZNNext ZN-модули могут целиться в любой процесс, запущенный init. KriZygisk, как и NyaZygisk, перехватывает только Zygote и `hyos_spawner`.

## 🛠 Сборка

Нужны JDK 21, Android SDK 37 с NDK `27.2.12479018` и CMake 4.1.2, а также Rust nightly с `rust-src` и [`cargo-ndk`](https://github.com/bbqsrc/cargo-ndk).

```sh
./gradlew zipRelease zipDebug                  # -> module/build/outputs/release/KriZygisk-*.zip (+ .sha256)
(cd zygiskd/hosttest && cargo test)            # наблюдатель конфига, перечитывание, порядок кеша (хост)
sh module/test/safe-resetprop/run.sh           # безопасный resetprop с подменным resetprop
node module/test/webui/run.js                  # WebUI в Chromium (Playwright)
loader/test/zn_hook_host/run.sh                # ZN pltHook с настоящими LSPlt + YukiPLT (хост, обычная сборка + ASan/UBSan)
```

## 🙏 Благодарности

- [NeoZygisk](https://github.com/JingMatrix/NeoZygisk) от JingMatrix — исходный проект, на котором построен форк.
- [NyaZygisk](https://github.com/HSSkyBoy/NyaZygisk) от NkBe — прямой родитель (Zygisk Next API, очистка следов).
- [Magisk](https://github.com/topjohnwu/Magisk) и [Zygisk Next](https://github.com/Dr-TSNG/ZygiskNext) — Zygisk и ZN API.
- [ZNNext](https://github.com/VeryBaaad/ZNNext), [Dobby](https://github.com/LSPosed/Dobby), [rv64hook](https://github.com/eirv/riscv64-inline-hook), [YukiPLT](https://github.com/Rouyashiki/YukiPLT), [LSPlt](https://github.com/LSPosed/LSPlt), [xz-embedded](https://github.com/tukaani-project/xz-embedded).

KriZygisk — не релиз upstream и не одобрен авторами upstream. Основа, ссылки на upstream и все намеренные отличия — в [UPSTREAM.md](../UPSTREAM.md).

## ⚖️ Лицензия

[GNU General Public License v3.0](../LICENSE), как у NeoZygisk и NyaZygisk.
