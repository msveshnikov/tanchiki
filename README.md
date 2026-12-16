<div align="center">

<img src="store/play/icon512.png" width="128" alt="Иконка игры">

# Танчики · Янтарная долина

**Танковые бои 5 на 5 за точки захвата в осенней деревне, которую можно разнести по брёвнышку**

[![Играть в браузере](https://img.shields.io/badge/▶_Играть-в_браузере-2ea44f?style=for-the-badge)](https://maxims.top/tanks/)
[![Android](https://img.shields.io/badge/Android-APK_ARM64-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://maxims.top/tanks/Tanchiki.apk)
[![Windows](https://img.shields.io/badge/Windows-x64_EXE-0078D4?style=for-the-badge&logo=windows&logoColor=white)](https://maxims.top/tanks/Tanchiki.exe)

![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)
![Blender 5.2](https://img.shields.io/badge/Blender-5.2-F5792A?logo=blender&logoColor=white)
![Версия 1.2.3](https://img.shields.io/badge/версия-1.2.3-blue)
![EN / RU](https://img.shields.io/badge/язык-EN_%2F_RU-lightgrey)

<img src="store/play/feature.png" width="100%" alt="Мельница в Янтарной долине">

</div>

## Об игре

Командная аркада на Godot 4.8. Вы и четыре союзника в бирюзовых машинах воюете против пятерых красных за три точки в деревне с мельницей, садами и домиками. Играть можно одному против ботов, а можно с живым соперником через интернет. Windows, браузер и Android играют в одной очереди.

- 🎯 **Захват точек.** Три круга A, B и C и золотой бонус ×2, который переезжает каждые 45 секунд.
- 🛡️ **Три машины.** У каждой свой навык: рывок, быстрая перезарядка или щит.
- 💥 **Разрушаемая деревня.** Заборы, ящики и стога сминаются с ходу. Стены и дома обрушиваются по частям и открывают новые линии огня.
- 🌐 **Быстрый бой онлайн.** Двое игроков, у каждого четыре бота.
- 🎮 **Простое управление.** Танк сам разворачивается и едет туда, куда вы смотрите.
- 🎻 **Оркестровый саундтрек** «Гром над долиной», без рекламы и покупок.

<table>
<tr>
<td><img src="store/play/ru_07_battle.png" alt="Захват точки B у мельницы"></td>
<td><img src="store/play/ru_10_demolition.png" alt="Разрушение домов"></td>
</tr>
<tr>
<td><img src="store/play/ru_09_mill.png" alt="Бой у мельницы"></td>
<td><img src="store/play/ru_08_valley.png" alt="Вид на долину"></td>
</tr>
</table>

## Машины

<img src="renders/vehicles_front.png" width="100%" alt="Стриж, Шмель и Монолит">

| | Машина | Характер | Навык (клавиша E, перезарядка 19 с) |
| --- | --- | --- | --- |
| 1 | **Стриж** / Swift | Лёгкий и манёвренный, быстро копит заряд | Рывок вперёд |
| 2 | **Шмель** / Hornet | Универсальный | Быстрая перезарядка |
| 3 | **Монолит** / Monolith | Тяжёлый, держит больше попаданий | Щит, который гасит почти весь урон |

Машина выбирается в меню мышью или клавишами 1, 2, 3.

## Правила

- Заезжайте в круг. Пока в нём нет соперника, идёт захват.
- Каждая ваша точка приносит 1 очко в секунду, бонусная ×2 — два очка.
- За выбитую машину команда получает 7 очков.
- Побеждает команда, первой набравшая **420 очков** или ведущая через **4 минуты**. При равном счёте объявляется ничья.
- Подбитый игрок возвращается в бой через 5 секунд и 2,5 секунды неуязвим.

Красный прицел означает, что противник в захвате. Белый конус на миникарте показывает, куда вы смотрите. Настройки и статистика матчей сохраняются в `user://preferences.cfg`.

## Управление

<table>
<tr><th>⌨️ Клавиатура и мышь</th><th>📱 Сенсорный экран</th></tr>
<tr><td valign="top">

| Клавиши | Действие |
| --- | --- |
| **W** / ↑ | Танк разворачивается туда, куда смотрит камера, и едет |
| **S** / ↓ | Задний ход |
| **A D** / ← → | Поворот корпуса вместе с камерой |
| Мышь | Обзор и башня, по вертикали меняется высота камеры |
| ЛКМ / пробел | Огонь, удерживайте для серии |
| ПКМ | Приближение, пока кнопка нажата |
| **E** | Навык машины |
| **C** | Вернуть взгляд по курсу |
| Esc | Пауза и настройки |
| M / F11 | Музыка / полный экран |
| R / Enter | Ещё бой после результата |

</td><td valign="top">

- Держите телефон горизонтально.
- Слева джойстик, справа кнопки огня, зума и навыка.
- Свайп меняет обзор, в том числе при удержании огня.
- Пауза находится слева вверху.
- Веб-версия сама попросит полный экран. Если строка браузера осталась, коснитесь игры или нажмите **Fullscreen**.

<img src="renders/touch/07_battle.png" alt="Сенсорный интерфейс">

</td></tr>
</table>

Интерфейс по умолчанию английский. Язык переключается в правом верхнем углу меню и паузы.

## Как сыграть вдвоём

1. На двух устройствах откройте игру версии 1.2.0 или новее.
2. Выберите машины и нажмите **Quick Match / Быстрый бой** или **Q**.
3. Игра соединит двух первых свободных игроков. Соперник отмечен золотой подписью и кольцом на миникарте.

Это открытый подбор без приглашений, поэтому соперником может оказаться кто-то другой. **Esc** отменяет поиск. В сетевом бою пауза не останавливает матч, держите окно активным до конца. Если кто-то вышел или пропала связь, бой не засчитывается. Кнопка **Новый поиск** снова ставит вас в очередь.

Одиночный бой запускается кнопкой **Vs Bots / С ботами** или клавишей **Enter**. Установленной игре интернет для него не нужен.

## Музыка

Две инструментальные версии «Грома над долиной», сделанные в Suno, лежат в `assets/audio/thunder1.mp3` и `thunder2.mp3`. В меню играет второй трек, в боях треки чередуются, начиная с первого. Если браузер не дал звуку стартовать сам, щёлкните по карточке машины. Как добавить свои MP3 в Windows, описано в [music/README.md](music/README.md).

---

## Для разработчиков

<details>
<summary><b>Устройство проекта</b></summary>

| Путь | Что там |
| --- | --- |
| `scripts/match.gd` | Детерминированная симуляция матча с шагом 1/60 с и ИИ ботов |
| `scripts/world.gd` | Сборка сцены, состояния игры, управление, сглаживание кадров |
| `scripts/ui.gd` | HUD, меню, миникарта |
| `scripts/effects.gd`, `scripts/sound.gd` | Эффекты и звук |
| `scripts/duel.gd`, `scripts/duel_state.gd` | Сетевой бой: подбор, формат сообщений, сглаживание |
| `blender/*.blend`, `blender/scripts/` | Редактируемые исходники и генераторы ландшафта, деревни, машин и сцены |
| `assets/levels/valley_layout.json` | Экземпляры glTF, габариты, прочность, маркеры, свет |
| `assets/levels/valley_population.json` | Команды, машины, имена, стартовые точки |
| `concept/`, `renders/` | Концепты и проверочные снимки |
| `store/` | Тексты, графика и политика конфиденциальности для Google Play |

Тексты запросов к концептам собраны в «Танчики — concept art and tasks.md». Проверки и ограничения описаны в `report_task*.md` и `issues.md`, авторы ассетов перечислены в `assets/CREDITS.md`. Решения по проекту записаны в [decisions.md](decisions.md), заметки для агентов в [AGENTS.md](AGENTS.md).

</details>

<details>
<summary><b>Сеть</b></summary>

Первый участник рассчитывает матч и поведение восьми ботов. Второй отправляет управление и получает состояние мира и события боя. Используется WebSocket-релей Морского боя `wss://maxims.top/village-ws`. Комнаты `tanks-v1-quick` и `tanks-v1-<случайный номер>` отделены от других игр. Сервер не проверяет честность симуляции.

Проверка через релей после сборки: `node blender/test_duel.cjs`. Вариант с ключом `--web-host` меняет ведущего. Тест использует отдельную очередь, ускоряет матч и сверяет у обоих игроков счёт, победителя, время, разрушения и число выстрелов. Для двух экземпляров Godot передайте после `--` параметры `--net-test --queue=demo --tank=0` и `--net-test --queue=demo --tank=2`. Ключ `--disconnect` проверяет выход соперника, `--realtime` оставляет обычный темп.

</details>

<details>
<summary><b>Релиз 1.2.3</b></summary>

Команда `& .\blender\release.ps1 -Tests` из корня проекта собирает Windows x64, Web и подписанный Android ARM64. Ключ подписи `tanchiki.p12` и `tanchiki.credential.xml` лежат в папке `.android` профиля пользователя. Пароль защищён средствами Windows и привязан к этой учётной записи. В сборки и Git ключ не попадает.

- `build/web/index.html`: WebAssembly без потоков и WebGL 2, нужен веб-сервер. Отдельная сборка Web: `& .\blender\release.ps1 -WebOnly`, затем `node blender/test_fullscreen.cjs`.
- `build/android/Tanchiki.apk`: ARM64, Android 7 и новее, пакет `com.maxsoft.tanchiki`.
- `build/play/Tanchiki.aab` для Google Play собирает пресет «Android Play» тем же ключом. Шаблон Gradle лежит в `android/` и в Git не входит. Политика конфиденциальности: https://maxims.top/tanks/privacy.html.
- Сенсорную раскладку проверяет `--rendering-method gl_compatibility --script blender/test_touch.gd -- --touch --phone`. Кадры сенсорного интерфейса лежат в `renders/touch/`.
- На сервер попадают только `build/web/index.*`, APK, EXE и `tanks.jpg`. Главная страница портала находится в соседнем каталоге `maxims`.

</details>

<details>
<summary><b>Пересборка с нуля в PowerShell</b></summary>

Нужны Blender 5.2 и Godot 4.8. Для правок кода хватит импорта и экспорта в Godot. Для полной генерации закройте редактор проекта и выполните по порядку:

```powershell
$bl = 'C:\Program Files\Blender Foundation\Blender 5.2\blender.exe'
$gd = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Godot_v4.8-stable_win64.exe'
& $bl -b -t 2 --factory-startup --python-exit-code 1 -P blender/scripts/build_landscape.py
& $bl -b -t 2 --factory-startup --python-exit-code 1 -P blender/scripts/build_village.py
& $bl -b -t 2 --factory-startup --python-exit-code 1 -P blender/scripts/build_vehicles.py
& $bl -b -t 2 --factory-startup --python-exit-code 1 -P blender/scripts/build_world.py -P blender/scripts/build_scene.py -- --assemble
& $bl -b --factory-startup --python-exit-code 1 -P blender/scripts/score.py
New-Item -ItemType Directory -Force -Path build/windows,renders/game
New-Item -ItemType File -Force -Path build/.gdignore
& $gd --headless --path . --import | Out-Host
& $gd --headless --path . --script scripts/probe.gd | Out-Host
& $gd --path . --quit-after 560 -- --autotest | Out-Host
& $gd --path . --quit-after 150 -- --tour | Out-Host
& $gd --path . --quit-after 3000 -- --boom | Out-Host
& $gd --headless --path . --export-release "Windows Desktop" build/windows/Tanchiki.exe | Out-Host
```

Проект также можно открыть в Godot (`project.godot`) и запустить клавишей F5. Проверка EXE: `build\windows\Tanchiki.exe -- --autotest`, `-- --tour` или `-- --boom` (обрушение дома и взрыв танка, `--mill` для мельницы). Снимки и журнал появятся в соседней папке `checks`, настройки игрока при этом не меняются.

</details>
