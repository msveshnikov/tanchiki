# Танчики · Янтарная долина

[Играть в браузере](https://maxims.top/tanks/) · [Скачать Android ARM64](https://maxims.top/tanks/Tanchiki.apk) · [Скачать Windows x64](https://maxims.top/tanks/Tanchiki.exe)

Оригинальная офлайн-аркада на Godot 4.8. Дважды щёлкните по **build/windows/Tanchiki.exe**. Все игровые ресурсы встроены в EXE, папка checks содержит только проверочные снимки и журнал.

Выберите машину мышью или клавишами 1, 2, 3. Нажмите Enter. Ваша команда бирюзовая. Вы и четыре союзника играете против пятерых красных. «Стриж» манёвренный и быстро восстанавливает заряд, «Шмель» универсален, «Монолит» выдерживает больше попаданий. По умолчанию интерфейс на английском. Язык меняется в правом верхнем углу меню и паузы.

Заезжайте в круги A, B и C. Захват идёт, пока в круге нет соперника. Захваченная точка приносит 1 очко в секунду, отмеченная ×2 даёт два. Раз в 45 секунд бонус перемещается. За выбитую машину дают 7 очков. Побеждает команда, которая первой наберёт 420 очков или будет вести через 4 минуты. При равном счёте объявляется ничья. Игрок возвращается на своей машине через 5 секунд и получает защиту на 2,5 секунды.

| Клавиши | Действие |
| --- | --- |
| W/S, A/D или стрелки | Ход вперёд и назад, поворот корпуса |
| Мышь | Независимый обзор и поворот башни, вверх и вниз меняют высоту камеры |
| ЛКМ или пробел | Выстрел, удерживайте для серии |
| ПКМ | Приближение, пока кнопка нажата |
| E | Способность с перерывом 19 с. Swift ускоряется, Hornet быстрее перезаряжается, Monolith получает щит |
| C | Вернуть взгляд по курсу |
| Esc | Пауза, управление, настройки, выход в меню |
| M, F11 | Музыка, полный экран |
| R или Enter | Ещё бой после результата |

На телефоне поверните экран горизонтально. Веб-версия запросит полноэкранный режим. Если осталась строка браузера, коснитесь игры или нажмите Fullscreen. После выхода системной кнопкой «Назад» вернуться в полноэкранный режим можно кнопкой Fullscreen. Слева джойстик, справа кнопки огня, приближения и навыка. Свайп меняет направление обзора, в том числе при удержании огня. Пауза находится слева вверху.

Наведите прицел по направлению к противнику, красный цвет указывает на захват. Машины проходят сквозь лёгкие ограждения, ящики и растительность. Каменная кладка и дома требуют нескольких попаданий. Белая стрелка на миникарте показывает направление обзора. Настройки и статистика завершённых матчей сохраняются в user://preferences.cfg.

## Материалы

- concept/locations/valley.png, concept/empty/village.png и concept/characters/trio.png — первоначальные концепты. Новый облик машин без кристаллов см. в renders/vehicles_front.png и renders/vehicles_rear.png. Тексты запросов в «Танчики — concept art and tasks.md».
- blender/vehicles.blend, village.blend, landscape.blend, valley.blend — редактируемые исходники.
- assets/levels/valley_layout.json — экземпляры glTF, габариты, прочность, координаты, размеры карты, маркеры и свет.
- assets/levels/valley_population.json — команды, типы, имена, ссылки на стартовые точки, дым.
- scripts/match.gd отвечает за независимую симуляцию, world.gd собирает сцену и управляет состояниями, ui.gd рисует интерфейс, effects.gd и sound.gd отвечают за эффекты.
- renders/game/ — снимки Windows-сборки. В report_task*.md и issues.md описаны проверки и ограничения. Список материалов в assets/CREDITS.md.

Две инструментальные версии «Грома над долиной» из Suno включены в assets/audio/thunder1.mp3 и thunder2.mp3. В главном меню играет второй трек. В первом бою по умолчанию звучит первый трек, дальше они чередуются. Если браузер блокирует автовоспроизведение, щёлкните по карточке машины. Для добавления личных MP3 в Windows см. music/README.md.

## Релиз 1.1.2

Команда `& .\blender\release.ps1 -Tests` из корня проекта собирает Windows x64, Web и подписанный Android ARM64. Для повторной подписи на этом ПК используются локальные файлы tanchiki.p12 и tanchiki.credential.xml в папке .android профиля пользователя. Пароль защищён средствами Windows и привязан к этой учётной записи. Ключ в сборки и Git не входит.

- build/web/index.html использует WebAssembly без потоков и WebGL 2. Для запуска нужен веб-сервер.
- Для отдельной сборки Web с мобильной обложкой используйте `& .\blender\release.ps1 -WebOnly`. После экспорта `node blender/test_fullscreen.cjs` проверяет обработку событий в имитации браузера. Тест Godot `--rendering-method gl_compatibility --script blender/test_touch.gd -- --touch --phone` меняет размеры окна с портретных на альбомные и проверяет сенсорную раскладку.
- build/android/Tanchiki.apk предназначен для ARM64, Android 7 и новее. Идентификатор приложения com.maxsoft.tanchiki.
- renders/touch/ содержит кадры сенсорного интерфейса в режиме совместимости. Скрипт blender/test_touch.gd проверяет одновременные касания.
- Исходники и тестовые файлы не публикуются на сайте. На сервере используются build/web/index.*, APK, EXE и изображение tanks.jpg. Главная страница проекта находится в соседнем каталоге maxims.

## Пересборка в PowerShell

Рабочая папка C:\My-progs\Godot\tanks. Установлены C:\Program Files\Blender Foundation\Blender 5.2\blender.exe и C:\Users\msves\OneDrive\Рабочий стол\Godot_v4.8-stable_win64.exe. Для изменения кода игры достаточно импорта и экспорта Godot. Для полной генерации сначала закройте редактор этого проекта и запустите следующие команды по порядку.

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
& $gd --headless --path . --export-release "Windows Desktop" build/windows/Tanchiki.exe | Out-Host
```

Можно также открыть project.godot в Godot и нажать F5. Для теста EXE запустите `build\windows\Tanchiki.exe -- --autotest` или `build\windows\Tanchiki.exe -- --tour`. Снимки и журнал будут в соседней папке checks. Оба режима не изменяют настройки игрока.

