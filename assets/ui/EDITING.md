# Рисунки кнопок

Откройте SVG в Inkscape. Сохраните исходные размеры холста и прозрачные края. У лозы отдельно редактируются сердцевина, плетение, внутренние ветви, рамка и листья. Для изменения кривых плетения откройте root0…root3 в XML-редакторе. Надписи, движение лозы и волны накладываются в игре.

Из корня CombatCore запустите команду для изменённого набора. Для сборки нужны пакеты Python resvg-py, Pillow, numpy, scipy и zstandard.

| Рисунок | Команда | Модуль в src/client |
| --- | --- | --- |
| heartwood/vine.svg и bud.svg | python tools/build_wood_ui.py | WoodArtData |
| surfaces/Wide.svg, Slot, Square, Card | python tools/build_surfaces.py | WaterSurfaceData |
| surfaces/Stone.svg и Tablet.svg | python tools/build_surfaces.py | RuneSurfaceData |
| menu-icons/*.svg | python tools/build_menu_icons.py | MenuLetterData |

Для воды размеры холста должны делиться на четыре. Цвет кнопки дополнительно задаётся в игре. После сборки синхронизируйте изменённые модули со StarterPlayerScripts в Studio и сохраните проект. PNG служат для просмотра.
