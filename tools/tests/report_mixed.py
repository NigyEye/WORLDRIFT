from pathlib import Path
import json
folder = Path("qa/mixed_dec13")
heroes = dict(ash_hunter="Охотник пепла", iron_warden="Железный страж", lotus_healer="Лотосная целительница",mahoraga="Махорага",pale_wanderer="Бледный Странник",soul_reaper="Жнец душ",storm_duelist="Дуэлянт бури",undead_king="Король нежити",void_binder="Связующий пустоты")
def load(name):
    data = json.loads((folder/(name+".json")).read_text('utf8'))
    assert set(data)==({"88031","100313","139729"} if name=="TeamworkNew" else {"12013","40279","71593"})
    for rows in data.values():
        assert rows["team/side1"]["games"]==1680 and rows["duel/side1"]["games"]==432
        assert sum(k.startswith("team/") and k.count("/")==2 for k in rows)==19
        for mode,expected in [("team/",1120),("duel/",96)]:
            for hero in heroes:
                key=mode+hero
                assert rows[key]["games"]==expected==sum(r["games"] for k,r in rows.items() if k.startswith(key+"/"))
    return {k:{field:sum(r[k][field] for r in data.values()) for field in v} for k,v in next(iter(data.values())).items()}
holdout = load('TeamworkNew')
base, final, high = map(load, ["Base","Teamwork","TeamworkHigh"])
def rate(row):
    return f'{row["wins"]*100/row["games"]:.1f}'.replace(".",",")
def avg(row,key):
    return f'{row[key]/row["games"]:.2f}'.replace(".",",")
lines=["# Баланс смешанных составов · 13 декабря 2026","",
"Сервер Studio, локальный файл CombatCore. Каждый полный прогон содержит 5 040 боёв 3×3 и 1 296 дуэлей. Сравнение Base и Teamwork при мастерстве 0,62, TeamworkHigh при 0,75. По три посева 12013, 40279, 71593. В каждом 84 разные тройки играют с 20 непересекающимися составами в обоих направлениях. Дуэли по шесть раз на направленную пару. Порядок героев и один из 19 аспектов выбираются из посева. Боты покупают предметы, используют навыки и парируют. Шаг 1/30 с, звёзд и резонанса нет.","",
"Доля побед указана в процентах. Ничья никому не приносит победу. Составы и посевы одинаковы, последовательность случайных событий меняется при смене логики ботов. Повторные и встречные матчи зависимы. Это проверка серверной симуляции, результаты игроков требуют отдельного замера.","",
"## Герои","","| Герой | 3×3 до | 3×3 итог | 3×3 при 0,75 | Дуэль до | Дуэль итог | Дуэль при 0,75 |","|---|---:|---:|---:|---:|---:|---:|"]
for hero,name in {**heroes,"side1":"Первая сторона"}.items():
    lines.append("| "+name+" | "+" | ".join(rate(data[mode+hero]) for mode in ("team/","duel/") for data in (base,final,high))+" |")
lines+=["","## Аспекты в 3×3","","Среднее число начатых применений Q1, Q2 и ульты за бой в Teamwork. Прерывания, попадания и полезность отдельно здесь не подсчитаны.","","| Аспект | Участия | До | Итог | При 0,75 | Q1 | Q2 | Ульта |","|---|---:|---:|---:|---:|---:|---:|---:|"]
for k in sorted(final):
    if k.startswith("team/") and k.count("/")==2:
        row=final[k]
        assert min(row['q1'],row['q2'],row['ults'])>0
        lines.append("| "+" | ".join([k.split("/")[-1],str(row["games"]),rate(base[k]),rate(row),rate(high[k]),avg(row,"q1"),avg(row,"q2"),avg(row,"ults")])+" |")
lines+=["","## Все пары союзников","","| Пара | Участия | До | Итог | При 0,75 |","|---|---:|---:|---:|---:|"]
pairs=[k for k in final if k.startswith("pair/")]
assert len(pairs)==36
for k in sorted(pairs,key=lambda x:-final[x]["wins"]):
    row=final[k]
    lines.append("| "+" | ".join([" + ".join(heroes[h] for h in k[5:].split("+")),str(row["games"]),rate(base[k]),rate(row),rate(high[k])])+" |")
before = load("Final")
key = "pair/pale_wanderer+void_binder"
lines+=["","## Одновременное разоружение","",f"Странник и Связующий при мастерстве 0,62 выигрывали {rate(base[key])}% в исходной версии. После смены приоритета цели результат вырос до {rate(before[key])}%. После учёта уже начатой ульты союзника он составил {rate(final[key])}%. В отдельном тесте оба бота до исправления накладывали эффект на Дуэлянта. После исправления первый разоружил Дуэлянта, второй — Охотника. Если цель пропадает, повторный выбор также учитывает цель союзника."]
lines+=["","## Независимый прогон","","После фиксации параметров применены ещё три посева 88031, 100313, 139729 при мастерстве 0,62. Для повторения задать их в seeds и установить label равным TeamworkNew.","","| 3×3 | Итог | Новые посевы |","|---|---:|---:|"]
for k,label in [("team/"+h,title) for h,title in heroes.items()]+[("team/side1","Первая сторона"),("pair/pale_wanderer+void_binder","Странник и Связующий"),("pair/lotus_healer+mahoraga","Целительница и Махорага"),("pair/ash_hunter+mahoraga","Охотник и Махорага")]:
    lines.append(f"| {label} | {rate(final[k])} | {rate(holdout[k])} |")
lines+=["","## Повторение","","Запустить tools/tests/review_mixed.luau один раз на сервере локального Play после встроенных проверок, без активного боя. Первый запуск с label Teamwork и skill из Config. Для второго запуска задать label равным TeamworkHigh и skill равным 0.75. Дождаться атрибута Done у одноимённой папки в ServerStorage, проверить Count 6336 и отсутствие Error. В каждом StringValue лежит JSON по одному посеву. Внешний ключ файла результата совпадает с именем StringValue. Для пересчёта отчёта из сохранённых данных выполнить python tools/tests/report_mixed.py из корня CombatCore.","",
"Base хранит исходный замер. Tactic и TrialB — разовые пробы на первом посеве, соответственно смена цели контроля и предварительная настройка с перестановкой порядка команд. Balanced и Skilled — промежуточные полные прогоны до повторной настройки «Цепи могил», «Штормового клинка» и лечения. Final, FinalHigh и Holdout содержат контрольный замер перед исправлением одновременного разоружения. В итоговых таблицах использованы Base, Teamwork, TeamworkHigh и TeamworkNew."]
(folder/"README.md").write_text("\n".join(lines)+"\n","utf8")
