from pathlib import Path
import json

root = Path(__file__).resolve().parents[2] / "qa"
folder = root / "mixed_dec14"
heroes = dict(ash_hunter="Охотник пепла", iron_warden="Железный страж", lotus_healer="Лотосная целительница",
              mahoraga="Махорага", pale_wanderer="Бледный Странник", soul_reaper="Жнец душ",
              storm_duelist="Дуэлянт бури", undead_king="Король нежити", void_binder="Связующий пустоты")


def load(name):
    src = root / "mixed_dec13" if name.startswith("Teamwork") else folder
    data = json.loads((src / (name + ".json")).read_text("utf8"))
    assert set(data) == ({"88031","100313","139729"} if name.endswith("New") else {"12013","40279","71593"})
    for rows in data.values():
        assert rows["team/side1"]["games"] == 1680 and rows["duel/side1"]["games"] == 432
        assert sum(k.startswith("team/") and k.count("/")==2 for k in rows) == 19
        for mode, expected in [("team/",1120), ("duel/",96)]:
            for hero in heroes:
                key = mode + hero
                assert rows[key]["games"] == expected == sum(r["games"] for k,r in rows.items() if k.startswith(key+"/"))
    return {k:{f:sum(v[k][f] for v in data.values()) for f in r} for k,r in next(iter(data.values())).items()}


def avg(row, field="wins"):
    return f'{row[field]*(100 if field=="wins" else 1)/row["games"]:.2f}'.replace(".",",")


cases = [("Базовая",""), ("Мастерство 0,75","High"), ("Другие посевы","New")]
key = "mahoraga/physical_wheel"
lines = ["# Парирование и защита союзника · 14 декабря 2026","",
"Сервер локального Play. По 5040 боёв 3×3 и 1296 дуэлей в серии. Девять героев, все 84 тройки и 19 аспектов. Встречные матчи и повторы зависимы. Проценты отражают симуляцию ботов без звёзд и резонанса. Данные игроков ещё нужны.","",
"Teamwork взят из qa/mixed_dec13. Reply меняет цель ответа на нападавшего. Ward дополнительно защищает союзника при попадании физическим ответом. Базовое мастерство 0,62. Для повторения запустить tools/tests/review_mixed.luau на сервере пустого локального Play с label Ward. Для WardHigh задать skill 0,75. Для WardNew оставить базовое мастерство и заменить посевы на 88031, 100313, 139729. Проверить Count 6336 и Done. Сохранить JSON каждого посева под его номером. Пересчёт через python tools/tests/report_reply.py.","",
"## Физическое колесо · доля побед в процентах","",
"| Серия | 3×3 до | 3×3 ответ | 3×3 со щитом | Дуэли до и после |",
"|---|---:|---:|---:|---:|"]
sets = []
for title, suffix in cases:
    before, reply, ward = (load(label+suffix) for label in ["Teamwork","Reply","Ward"])
    assert all(before[k]==reply[k]==ward[k] for k in ward if k.startswith("duel/"))
    sets.append(ward)
    lines.append("| " + title + " | " + " | ".join(avg(v["team/"+key]) for v in (before,reply,ward)) + " | "+avg(ward["duel/"+key])+" |")
lines += ["","## Итоговый вариант · доля побед в 3×3","", "| Герой | Базовая | Мастерство 0,75 | Другие посевы |","|---|---:|---:|---:|"]
for hero, name in {**heroes, "side1":"Первая сторона"}.items():
    lines.append("| "+name+" | "+" | ".join(avg(s["team/"+hero]) for s in sets)+" |")
lines += ["","## Пробы при базовом мастерстве","",
"Economy снижает стоимость физического ответа с 35 до 20 маны. Echo и Tenth имитируют щит союзника на 7% и 10% от его максимального здоровья при фактическом уроне. Tenth сверяется с итоговым кодом Ward. В игре осталась обычная стоимость 35 маны.","",
"| Вариант | 3×3 | Дуэли | Личных щитов за бой 3×3 | Ответов за бой 3×3 |","|---|---:|---:|---:|---:|"]
for case in ("Reply","Economy","Echo","Tenth","Ward"):
    d=load(case)
    r=d["team/"+key]
    lines.append(f'| {case} | {avg(r)} | {avg(d["duel/"+key])} | {avg(r,"q1")} | {avg(r,"q2")} |')
assert load("Tenth")==sets[0]
(folder/"README.md").write_text("\n".join(lines)+"\n","utf8")
