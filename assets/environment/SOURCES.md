# Environment asset sources

## SakuraTreePBR.rbxmx

- Creator Store: https://create.roblox.com/store/asset/10964163041
- Title: PBR Sakura Tree with Falling Leaves
- Creator: EnvirobIox
- Imported as a free Creator Store model. Actual insertion contained no Lua code.
- Retained geometry: Trunk MeshPart (mesh 9121722419) and foliage MeshPart (743209371), each with its SurfaceAppearance.
- Removed emitter holder/ParticleEmitter from runtime template. Current scene uses its own wind/environment effects.
- Embedded source artifact has 2 MeshParts and 2 SurfaceAppearance objects. No scripts.
- Visual acceptance of the complete environment is pending.

## SakuraBranchCluster.rbxmx

Earlier generated branch prototype (asset 106731221944301). Preserved as an archive; no longer replicated or used by the scene after replacement with the PBR tree.
# Собственная ветка: промежуточный ассет

`AuthoredSakuraSpray.obj`, `.mtl`, `.glb` и облегчённые `_LOD1` / `_LOD2` воспроизводятся командой
`python tools/art/export_sakura_spray.py --all-lods`. Собственная геометрия: 21 пятилистный
цветок с выемками на концах лепестков, тычинки, 4 листа с центральной жилкой,
непрерывные веточки. Внешних изображений и заимствованных моделей нет.
11 259 вершин / 18 896 треугольников; LOD1 — 6 254, LOD2 — 1 928 треугольников.
GLB содержит встроенные PBR-цвета, двусторонние материалы и сглаженные нормали.
Материалы пока одноцветные, UV/текстур нет; отображение в импортёре ещё не проверено.
Не является готовой реалистичной кроной: нужны художественная правка перекрытий,
текстуры, снижение плотности сетки/LOD и проверка импорта/сохранения в Studio.
В runtime не подключена. Старый Luau-прототип не является источником этого OBJ.


## AuthoredSakuraTree.glb и AuthoredSakuraTreeInnerCrown.glb

Обе части собираются командой `python tools/art/export_sakura_spray.py --tree`. Ствол, ветви, цветы и листья авторские. Цветовая карта и карта нормалей коры Bark002 взяты из [ambientCG](https://ambientcg.com/view?id=Bark002), лицензия CC0. Карты встроены в каждый GLB, отдельные JPG при импорте не нужны.

Игровая версия использует ту же авторскую геометрию через `tools/art/export_runtime_sakura.py` (Pillow и zstandard). Экспорт сохраняет сжатые данные в `src/client/SakuraData`, а клиент создаёт три EditableMesh и EditableImage с цветовой картой коры 128 × 128. Карта нормалей входит в GLB для импорта. В игре встроенная `SakuraTreePBR` служит резервным вариантом, если создание локальной геометрии или текстуры недоступно.

Версия с плавными стыками воспроизводится командой `python tools/art/export_runtime_sakura.py --blender <blender.exe> --blend-output assets/environment/AncientSakura.blend` из папки `CombatCore`. Blender объединяет ствол, корни и крупные ветви, сглаживает и оптимизирует общий меш, переносит UV. В `.blend` также сохранены обе части кроны и упакована текстура Bark002. Ранние GLB остаются отдельными экспортами до объединения развилок.

## ValleyDetails.rbxmx

- Дальние пики — [Realistic Mountain](https://create.roblox.com/store/asset/10136010243) от GamingRARESroblox.
- Уступы, осыпь и берег — [Realistic Mossy Rocks](https://create.roblox.com/store/asset/11975750099) от krak3n_sea. На каждом шаблоне сохранена одна верхняя текстура мха из шести.
- Подлесок — [Realistic Fern Bush](https://create.roblox.com/store/asset/11695478209) от ghrobotic и два дерева из [Ponderosa Pine Tree Pack](https://create.roblox.com/store/asset/130515502281374) от Letaij. Встроены только меши и визуальные дочерние объекты, без скриптов.
- Референсы автора для дальнейшей правки — [High Quality Mountains](https://www.blendkit.com/asset-gallery-detail/38e0f691-c4db-4211-870b-e815bfd19d91/) и [Pine Tree (Monterey)](https://www.blendkit.com/asset-gallery-detail/f2fe9692-6902-46ce-91a2-ce88934aad42/) на Blendkit. Сами файлы Blendkit в проект не включены.

## LobbyValley.blend

Авторские модели скал, берегов, дна русла и дорожки. `python tools/art/export_lobby_valley.py <blender.exe>` запускает Blender, сохраняет `.blend` и экспортирует геометрию в `src/client/ValleyData`. Для генерации дополнительно нужен Python-пакет `zstandard`. На клиенте `ModeledValley` загружает этот экспорт. Резервная композиция использует меши Realistic Mossy Rocks из `ValleyDetails.rbxmx` по тому же Blender-раскладу. Из каталога Sketchfab с моделей для этой версии ничего не скачивалось.
