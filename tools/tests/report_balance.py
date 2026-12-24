"""Сверяет покрытие и считает доли побед героев по результатам Studio."""
import csv
import json
from collections import Counter
from itertools import combinations
from pathlib import Path
from statistics import median

ROOT = Path(__file__).resolve().parents[2] / "qa/balance_dec13"
IDS = "123456789"
HEROES = "ash_hunter iron_warden lotus_healer mahoraga pale_wanderer soul_reaper storm_duelist undead_king void_binder".split()
NAMES = ["Охотник пепла", "Железный страж", "Лотосная целительница", "Махорага",
         "Бледный странник", "Жнец душ", "Дуэлянт бури", "Король нежити", "Связующий пустоты"]
TEAMS = ["".join(t) for t in combinations(IDS, 3)]


def read(*names):
    rows = []
    for name in names:
        with (ROOT / (name + ".csv")).open(encoding="utf8") as source:
            rows.extend(csv.DictReader(source))
    for row in rows:
        assert row["winner"] in ("0", "1", "2") and 0 < float(row["seconds"]) <= 420
    for phase in ("1", "2", "3"):
        subset = [r for r in rows if r["aspect"] == phase]
        pairs = Counter((r["team1"], r["team2"]) for r in subset)
        expected = Counter({(a, b): 6 for a in IDS for b in IDS if a != b})
        expected.update((a, b) for a in TEAMS for b in TEAMS if phase != "3" or not set(a) & set(b))
        assert pairs == expected, (names, phase, pairs - expected, expected - pairs)
    return rows


def summary(rows, size, mixed):
    rows = [r for r in rows if len(r["team1"]) == size and (r["aspect"] == "3") == mixed]
    played, won = Counter(), Counter()
    for row in rows:
        for i in ("1", "2"):
            played.update(row["team" + i])
            if row["winner"] == i:
                won.update(row["team" + i])
    assert len(set(played.values())) == 1
    return [100 * won[h] / played[h] for h in IDS], median(float(r["seconds"]) for r in rows)


def main():
    before, after = read("before", "mixedBefore"), read("after")
    out = ["# Сравнение баланса в Studio", "",
           "В каждом прогоне 17 088 боёв с ботами на серверных Match и Bot. Шаг 1/30 с, базовое мастерство из Config.BotAI. Для каждой пары сохранён один и тот же посев генератора до и после настройки. Боты используют покупки, блок и способности. Старт без звёзд и резонанса. Доли побед относятся к симуляции ботов.", "",
           "Фазы 1 и 2 используют первый и второй аспект в порядке AspectData.List. По 84 × 84 пары троек, включая зеркальные матчи. В фазе 3 только непересекающиеся тройки и смешанный выбор из всех 19 аспектов, 1680 боёв. В каждой фазе ещё 72 направленные пары в дуэлях по 6 боёв. Порядок внутри троек фиксирован. Все возможные перестановки и сочетания аспектов не перебирались.", "",
           "В таблице для каждого героя указана доля побед в процентах до и после изменений. Ничья не даёт победы.", ""]
    for size, mixed, label in [(3, True, "Разные герои и смешанные аспекты"), (3, False, "Все пары троек"), (1, False, "Дуэли по первым двум аспектам"), (1, True, "Дуэли со смешанными аспектами")]:
        a, t = summary(before, size, mixed)
        b, u = summary(after, size, mixed)
        out.extend(["## " + label, "", f"Медиана длительности в секундах {t:.1f} → {u:.1f}", "",
                    "| Герой | До | После |", "|---|---:|---:|"])
        for name, old, new in zip(NAMES, a, b):
            out.append(f"| {name} | {old:.1f} | {new:.1f} |")
        out.append("")
    stats = json.loads((ROOT / "after.json").read_text("utf8"))
    aspects = [k for k in stats if k.endswith("/3")]
    assert len(aspects) == 19
    assert {k.split("/")[0] for k in aspects} == set(HEROES)
    out.extend(["## Применения в командных боях", "", "Указаны серверные события начала навыков и ультимейтов. Они сами по себе не подтверждают попадание или качество анимации.", "",
                "| Герой и аспект | Участий | Побед, % | Q1 | Q2 | Z |", "|---|---:|---:|---:|---:|---:|"])
    for k in sorted(aspects):
        s = stats[k]
        out.append(f"| {k[:-2]} | {s['games']} | {100*s['wins']/s['games']:.1f} | {s['q1']} | {s['q2']} | {s['ult']} |")
    (ROOT / "README.md").write_text("\n".join(out) + "\n", encoding="utf8")


if __name__ == "__main__":
    main()
