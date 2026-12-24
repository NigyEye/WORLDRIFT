# Комплект для берегов реки

Все исходники Poly Haven в этом комплекте опубликованы под CC0. Использовано одно разрешение 1K.

- `rocks/rock_moss_set_01_1k.glb` содержит шесть отдельных текстурированных валунов, 63 127 треугольников суммарно. Текстуры уже в GLB. Для Blender можно открыть `rocks/rock_moss_set_01_1k.blend` вместе с каталогом `rocks/textures`. [Rock Moss Set 01, Kless Gyzen](https://polyhaven.com/a/rock_moss_set_01)
- `sand/` содержит цвет, нормали OpenGL и шероховатость влажного песка. [Damp Sand, eye-candy.xyz](https://polyhaven.com/a/damp_sand)
- `gravel/` содержит цвет, нормали OpenGL и шероховатость речной гальки. [River Small Rocks, Rob Tuytel и Rico Cilliers](https://polyhaven.com/a/river_small_rocks)

Для Roblox валуны нужно импортировать по отдельности и замерить число треугольников каждого объекта. Крупные камни удобно утопить в берег по уровню песка, а мелкими закрыть щели между ними. Для русла подойдёт вода Terrain с лёгкой рябью и видимым дном, покрытым галькой. [Свойства воды Terrain](https://create.roblox.com/docs/reference/engine/classes/Terrain)

`rocks/RiverRocks_LOD.blend` хранит шесть подготовленных к игре камней. У каждого от 1595 до 1596 треугольников, текстуры упакованы в файл, цвет с UV также запечён в атрибут вершин для Roblox. Экспорт повторяется в Blender скриптом `tools/art/export_river_rocks.py`.

Карты `Damp Sand` и `River Small Rocks` также служат источником цветовой сетки для `RiverShoreColors.luau`. Сетка воспроизводится через `tools/art/export_river_shore_colors.py`. Мелкий рельеф береговой полосы задаёт геометрия `RiverShore.luau`, свет и микродеталь даёт материал Sand.

## Кандидаты для настоящих скальных стен

- [Coastal Cliff 01](https://polyhaven.com/a/coastal_cliff_01): модель скального обрыва с травяным верхним краем, слоями и береговыми трещинами. Страница проверена через web; файл ещё не скачан.
- [Rock Face 02](https://polyhaven.com/a/rock_face_02): модель слоистой стены с трещинами и мхом/лишайниками. Страница проверена через web; файл ещё не скачан.

Попытка получить публичный API metadata /files/coastal_cliff_01 из локального Python вернула HTTP403; файл или лицензия через этот запрос не получены. Не объявлять ресурсы импортированными и не подменять этим проверку модели/лицензии/геометрии. Для текущих staged-рендеров по-прежнему используются только уже скачанные RiverRocks_LOD.
