# Танчики · Янтарная долина

Оригинальная офлайн-аркада для Windows x64, Godot 4.8. Дважды щёлкните по **build/windows/Tanchiki.exe**. Все игровые ресурсы встроены в EXE, папка checks содержит только проверочные снимки и журнал.

Выберите машину мышью или клавишами 1, 2, 3. Нажмите Enter. Ваша команда бирюзовая. Вы и четыре союзника играете против пятерых красных. «Стриж» манёвренный и быстро восстанавливает заряд, «Шмель» универсален, «Монолит» выдерживает больше попаданий. Достаточно разрушить все машины соперника. По истечении трёх минут сравниваются число уцелевших машин и суммарная прочность. Если ваша машина разбита, вы автоматически переходите в уцелевшую союзную.

| Клавиши | Действие |
| --- | --- |
| W/S, A/D или стрелки | Ход вперёд и назад, поворот корпуса |
| Мышь | Независимый обзор и поворот башни, вверх и вниз меняют высоту камеры |
| ЛКМ или пробел | Световой импульс, удерживайте для серии |
| ПКМ | Приближение, пока кнопка нажата |
| C | Вернуть взгляд по курсу |
| Esc | Пауза, управление, настройки, выход в меню |
| M, F11 | Музыка, полный экран |
| R или Enter | Ещё бой после результата |

Световые импульсы летят горизонтально. Наведите прицел по направлению к противнику, красный цвет указывает на захват. Машины проходят сквозь лёгкие ограждения, ящики и растительность. Каменная кладка и дома требуют нескольких попаданий. Белая стрелка на миникарте показывает направление обзора. Настройки и статистика завершённых матчей сохраняются в user://preferences.cfg.

## Материалы

- concept/locations/valley.png, concept/empty/village.png и concept/characters/trio.png — исходные концепты. Тексты запросов в «Танчики — concept art and tasks.md».
- blender/vehicles.blend, village.blend, landscape.blend, valley.blend — редактируемые исходники.
- assets/levels/valley_layout.json — экземпляры glTF, габариты, прочность, координаты, размеры карты, маркеры и свет.
- assets/levels/valley_population.json — команды, типы, имена, ссылки на стартовые точки, дым.
- scripts/match.gd отвечает за независимую симуляцию, world.gd собирает сцену и управляет состояниями, ui.gd рисует интерфейс, effects.gd и sound.gd отвечают за эффекты.
- renders/game/ — снимки Windows-сборки. В report_task*.md и issues.md описаны проверки и ограничения. Список материалов в assets/CREDITS.md.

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

