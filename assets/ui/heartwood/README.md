# Кнопки внутри дерева

Правь `vine.svg` (обычная кнопка) и `bud.svg` (стрелки) в Inkscape или другом редакторе SVG. Слои отвечают за сердцевину, ветки, рамку и листья. Сохрани прозрачные углы и размер холста. Надпись берётся из интерфейса Roblox. У длинной кнопки торцы шириной 70 единиц защищены от растяжения.

Из корня CombatCore выполни

```powershell
python -m pip install resvg-py pillow zstandard
python tools/build_wood_ui.py
python tools/build_rbxlx.py --from-sources --output qa/build/WoodPreview.rbxlx
```

Первая команда нужна только при отсутствии зависимостей. Вторая обновляет оба PNG для просмотра и модуль `src/client/WoodArtData.luau`. Третья создаёт отдельную сборку для проверки. Для основной сцены синхронизируй WoodArtData с одноимённым модулем в StarterPlayerScripts и сохрани CombatCore.rbxlx перед релизной сборкой. Отдельная загрузка картинок в Roblox не нужна.
