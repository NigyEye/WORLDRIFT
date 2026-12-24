# Новые пользовательские ресурсы Meshy

Проверено 29 ноября 2026. Исходные файлы не изменялись. Этот список подтверждает состав файлов, а не готовность импорта в Studio.

| Файл | Треугольники | Кости | Анимации |
|---|---:|---:|---|
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-атаки.glb` | 15619 | 24 | Counterstrike — 6.50 с; Dodge_and_Counter — 9.33 с; Flying_Fist_Kick — 4.67 с; Attack — 2.80 с; Heavy_Hammer_Swing — 1.83 с; Simple_Kick — 2.33 с |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-в-броне-untextured.glb` | 1306474 | 0 | — |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-в-броне-лоуполи.glb` | 15619 | 0 | — |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-в-броне.glb` | 1306474 | 0 | — |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-крылья-untextured.glb` | 2578694 | 0 | — |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-крылья.glb` | 2578694 | 0 | — |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-луч-крит-v2.glb` | 15619 | 24 | Animation — 4.50 с |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-луч-крит-v3.glb` | 15619 | 24 | Animation — 3.33 с |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-луч-крит.glb` | 15619 | 24 | Skill_02 — 1.30 с; mage_soell_cast_3 — 3.33 с; Charged_Spell_Cast — 2.67 с |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-луч-обычный-v2.glb` | 15619 | 24 | Animation — 3.07 с |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-луч-обычный-v3.glb` | 15619 | 24 | Animation — 2.67 с |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-луч-обычный.glb` | 15619 | 24 | Charged_Spell_Cast_1 — 4.30 с; mage_soell_cast_7 — 2.67 с |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\воин-тело.glb` | 12546 | 0 | — |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\кольцо-крылья-v2-untextured.glb` | 1092330 | 0 | — |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\кольцо-крылья-v2.glb` | 1092330 | 0 | — |
| `project_284dcbc5-7a76-4535-830d-5d1113de7dec\models\кольцо-крылья.glb` | 4696 | 0 | — |
| `project_4a267a2f-4175-4d8b-8f9c-18610544a2dc\models\Azure Seraphim flight.glb` | 3101716 | 11 | Flight — 1.54 с |
| `project_4a267a2f-4175-4d8b-8f9c-18610544a2dc\planets\planet_big.glb` | 50664 | 0 | — |
| `project_4a267a2f-4175-4d8b-8f9c-18610544a2dc\planets\planet_small.glb` | 72990 | 0 | — |
| `project_4a267a2f-4175-4d8b-8f9c-18610544a2dc\roblox\Azure_Seraphim_flight_roblox.glb` | 20160 | 14 | Flight — 1.54 с |
| `project_6939bdef-825a-4d0b-96ee-ef4fe96b663c\sakura\sakura_tree.glb` | 135782 | 0 | WindLoop — 11.75 с |

## Выводы

- Новые анимационные файлы Махораги содержат настоящий скелет из 24 костей и геометрию 15 619 треугольников. Для переноса надо сохранить деформацию скелетом; прежнее разделение на жёсткие части не воспроизводит эти анимации.
- Сакура обновлена: исходный GLB теперь около 10 МБ, 25 шаблонов мешей, WindLoop 11,75 с. stats.json сообщает 745 цветочных кистей. Предыдущая версия имела 391 кисть. Новая версия подключена: Studio MCP подтвердил 745 кистей, 13 ветвей, атлас и движение ветра; см. README и assets/environment/user_sakura_v2.
- Проект 4a267a2f содержит две планеты и версии OBJ/PBR, а также три Lua-генератора ландшафта/растительности/лобби. TerrainGenerator вызывает Terrain:Clear(), поэтому его нельзя запускать поверх рабочего мира без изолированной проверки и переноса нужных объектов.
- Azure Seraphim имеет тяжёлый исходник и отдельно подготовленную Roblox-версию: 20 160 треугольников, 14 костей, Flight 1,54 с. Назначение этой модели герою/декору ещё не определено.
- Изображения review*.png и landscape_preview.png являются референсами/рендерами; наличие готового меша всей карты не подтверждено.
- Состояние на 30 ноября: Studio подключена; обновлённая сакура внедрена. Новые клипы Махораги подготовлены в GuardianAnimatedUpload.glb, но импорт ещё ожидает разрешений asset:read/asset:write. Генераторы карты и новые планеты не внедрены.

Полные абсолютные пути и подписи ригов: MESHY_PROJECTS_INVENTORY.json.
