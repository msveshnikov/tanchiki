# Tanchiki — Amber Valley 1.1.2

Выпуск для Windows x64, WebGL 2 и Android ARM64. Интерфейс по умолчанию английский, в меню и на паузе доступен русский. Матчи 5 на 5 с тремя зонами, очками, подкреплениями и активными навыками. Два трека Suno от пользователя импортированы без перекодирования. На титульном экране и при возвращении в меню звучит второй трек. Во время выстрела игрока музыка приглушается. Эффекты созданы программно.

- scripts/probe.gd провёл шесть боёв, 154–170 секунд, по три победы на команду, от 13 до 20 захватов.
- Godot 4.8 с графикой и без окна прошёл сценарий выбора, старта, прицеливания, паузы, финала и перезапуска. В контрольном матче итог 317 против 421 за 146 секунд.
- blender/test_touch.gd проверил смену языка, одновременные касания, паузу, навык и чередование композиций (209,23 и 193,08 с). Снимки в renders/game/ и renders/touch/.
- APK 1.1.2, код 10102, подписи v2 и v3. На эмуляторе Pixel 9 Pro установка 1.1.0 прошла, Godot запустился, но Android System UI завис. Снимки сенсорного режима сделаны в Godot под Windows с рендерером совместимости. На физическом телефоне игра не проверялась.
- На сайт выкладываются только файлы игры, установочные пакеты и превью. Исходники остаются на ПК.

Финальные файлы сверены по SHA-256 на сервере, проверены HTTP-ответы, карточка, запуск и звук на https://maxims.top/tanks/. В браузере проверены английский интерфейс, выбор машины, музыка в меню после клика, переход в бой и звук выстрелов. Для проверки меню в Godot сделана шестисекундная запись, корреляция звука с thunder2.mp3 после выравнивания составила 0,966.

## Запрос для иконки

Create an original iconic premium mobile game app icon for a fictional 3D tank arena, square 1:1, opaque full bleed. Use the middle olive tank in the supplied render as a visual reference only. Powerful close-up low front three-quarter view of ONE rugged stylized realistically painted camouflaged olive-green tank, dark round turret and warm glowing headlights and subtle twin turquoise paint stripes on the front, dynamic foreshortening toward the upper left, dramatic golden-orange dust and fiery backlight, sparks in deep blue smoky sky, bold graphic value separation, beautiful cinematic digital paint, crisp confident edges, strong silhouette legible at tiny size. Make the tank the unmistakable hero filling 82% of the square and center it for a circular crop. No crystals, no sci-fi, no typography, no text, no logo, no insignia, no frame, no rounded corners, no border, no UI, no people, no white background.

## Запрос для музыки

Instrumental cinematic hybrid orchestral game score for a frantic 5v5 armored vehicle arcade match in a beautiful autumn village. 132 BPM D minor, an instantly recognizable rising three note cello hook and a hammered dulcimer answer. Open with driving spiccato strings and a low mechanical groove, surging French horns, heavy live toms, distorted bass guitar, metallic industrial percussion. Shift halfway to spacious half-time with lonely Slavic folk fiddle then a triumphant full orchestral chase. Clear dynamic layers, no long silence, leave headroom for game sound effects, loop-friendly rhythmic ending.
