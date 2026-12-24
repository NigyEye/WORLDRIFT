-- Тесты прогрессии: XP, слоты, дерево резонанса, портал. Результат в Output. Удалить перед релизом.
local RUN_TESTS = true
if not RUN_TESTS then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ResonanceData = require(ReplicatedStorage.Shared.ResonanceData)
local P = require(ReplicatedStorage.Shared.ProgressionConfig)
local Progression = require(script.Parent.Progression)
local Unit = require(script.Parent.Unit)
local ArenaService = require(script.Parent.ArenaService)

local passed, total = 0, 0
local function check(name, condition)
	total += 1
	if condition then
		passed += 1
	else
		warn("FAIL: " .. name)
	end
end

local function rng(value)
	return { NextNumber = function() return value end }
end

-- Выходной: 2026-11-14 суббота, 2026-11-15 воскресенье, 2026-11-13 пятница (UTC)
local SAT = os.time({ year = 2026, month = 11, day = 14, hour = 12 })
local SUN = os.time({ year = 2026, month = 11, day = 15, hour = 12 })
local FRI = os.time({ year = 2026, month = 11, day = 13, hour = 12 })

-- 1. XP: победа 1x, поражение 0.5x, выходные x1.5
do
	local p = Progression.NewProfile()
	local win = Progression.GrantMatchRewards(p, true, {}, FRI, rng(0.99))
	local loss = Progression.GrantMatchRewards(Progression.NewProfile(), false, {}, FRI, rng(0.99))
	local weekendWin = Progression.GrantMatchRewards(Progression.NewProfile(), true, {}, SAT, rng(0.99))
	local weekendLoss = Progression.GrantMatchRewards(Progression.NewProfile(), false, {}, SUN, rng(0.99))
	check("win xp 1x", win.xp == P.Xp.WinBase)
	check("loss xp half", loss.xp == P.Xp.WinBase * 0.5)
	check("weekend win 1.5x", weekendWin.xp == P.Xp.WinBase * 1.5)
	check("weekend loss 0.75x", weekendLoss.xp == P.Xp.WinBase * 0.75)
	check("weekday not weekend", not Progression.IsWeekend(FRI))
end

-- 2. Повышение уровней и слоты 15/20
do
	local p = Progression.NewProfile()
	check("slots at 1", Progression.SlotCount(1) == 1)
	check("slots at 14", Progression.SlotCount(14) == 1)
	check("slots at 15", Progression.SlotCount(15) == 2)
	check("slots at 19", Progression.SlotCount(19) == 2)
	check("slots at 20", Progression.SlotCount(20) == 3)
	Progression.AddXp(p, 1000000)
	check("level cap", p.level == P.Xp.MaxLevel)
end

-- 3. Команда: лимит слотов и доступность героев
do
	local p = Progression.NewProfile({ "mahoraga", "iron_warden", "lotus_healer" })
	check("1 hero ok", Progression.SetTeam(p, { "mahoraga" }))
	check("2 heroes blocked at lvl1", not Progression.SetTeam(p, { "mahoraga", "iron_warden" }))
	p.level = 15
	check("2 heroes ok at 15", Progression.SetTeam(p, { "mahoraga", "iron_warden" }))
	check("3 heroes blocked at 15", not Progression.SetTeam(p, { "mahoraga", "iron_warden", "lotus_healer" }))
	p.level = 20
	check("3 heroes ok at 20", Progression.SetTeam(p, { "mahoraga", "iron_warden", "lotus_healer" }))
	check("unowned hero blocked", not Progression.SetTeam(p, { "ash_hunter" }))
	check("duplicate blocked", not Progression.SetTeam(p, { "mahoraga", "mahoraga" }))
end

-- План покупок не выдаёт предметы и не меняет валюту.
do
	local ItemData = require(ReplicatedStorage.Shared.ItemData)
	local p = Progression.NewProfile({"iron_warden"})
	local plan = {"LifePearl", "ThornedPlate", "LifePearl"}
	check("save item build", Progression.SetItemBuild(p, "iron_warden", plan))
	plan[1] = "Blade"
	check("reject build for unowned hero", not Progression.SetItemBuild(p, "ash_hunter", {}))
	for _, bad in {plan, {"Unknown"}, {{cost = 0}}, {[2]="LifePearl"}, {price=0},
		{[1.5]="LifePearl"}, table.create(ItemData.Slots+1, "LifePearl"), false} do
		check("reject invalid item build", not Progression.SetItemBuild(p, "iron_warden", bad))
	end
	local saved = p.heroes.iron_warden.itemBuild
	check("build copied atomically", table.concat(saved,",") == "LifePearl,ThornedPlate,LifePearl" and p.coins == 0)
	local owner, other = {}, {}
	local units = {
		{owner = owner, heroId = "iron_warden"}, {owner = other, heroId = "ash_hunter"},
		{heroId = "soul_reaper"}, {owner = owner, heroId = "lotus_healer"},
	}
	local plans = Progression.MatchBuilds(p, units, owner)
	check("builds exclude opponent and bot", not plans.ash_hunter and not plans.soul_reaper)
	check("missing build is empty", #plans.lotus_healer.itemBuild == 0)
	check("build payload omits stats", plans.iron_warden.stats == nil)
	check("match plan preserves order", table.concat(plans.iron_warden.itemBuild,",") == table.concat(saved,","))
	plans.iron_warden.itemBuild[1] = "SpiritBanner"
	check("private plan is a copy", saved[1] == "LifePearl")
	local pending = ItemData.PendingBuild(saved, {"Bandage", "LifePearl"})
	check("one copy per slot", table.concat(pending,",") == "ThornedPlate,LifePearl")
	check("empty plan clears build", Progression.SetItemBuild(p, "iron_warden", {}) and #p.heroes.iron_warden.itemBuild == 0)
end

-- 4. Смена героя в ростере за эссенцию
do
	local p = Progression.NewProfile({ "mahoraga", "iron_warden", "lotus_healer", "ash_hunter" })
	p.team = {"lotus_healer"}
	local ids = Progression.TrainingTeam(p)
	check("training preserves selected order and fills three controlled slots",
		table.concat(ids, ",") == "lotus_healer,mahoraga,iron_warden")
	check("training does not alter account slots or team",
		Progression.SlotCount(p.level) == 1 and #p.team == 1 and p.team[1] == "lotus_healer")
	p.team = {"void_binder", "lotus_healer"}
	p.roster = {"lotus_healer", "lotus_healer", "unknown"}
	check("training includes only distinct owned heroes", table.concat(Progression.TrainingTeam(p), ",") == "lotus_healer")
end

-- Смена героя в ростере за эссенцию
do
	local p = Progression.NewProfile({ "mahoraga" })
	check("swap needs essence", not Progression.SwapRosterHero(p, "mahoraga", "ash_hunter"))
	p.essence = P.RosterChangeEssence
	check("swap ok", Progression.SwapRosterHero(p, "mahoraga", "ash_hunter"))
	check("roster changed", p.roster[1] == "ash_hunter" and p.essence == 0)
end

-- Расстановка хранит только порядок выбранных героев и не меняет ростер.
do
	local presets = require(script.Parent.TeamPresets)
	local p = Progression.NewProfile({"mahoraga", "iron_warden", "lotus_healer"})
	p.teamPresets = nil
	check("пустая команда не сохраняется", not presets.Change(p, "save", 1))
	check("пустая ячейка не применяется", not presets.Change(p, "apply", 1))
	check("словарь вместо массива отклонён", not Progression.SetTeam(p,{a="mahoraga"}))
	check("пропуск индекса отклонён", not Progression.SetTeam(p,{[2]="mahoraga"}))
	p.level = 15
	Progression.SetTeam(p, {"iron_warden", "mahoraga"})
	for _, invalid in {0, 1.5, P.TeamPresetCount + 1, "1", false, math.huge, 0/0} do
		check("неверная ячейка отклонена", not presets.Change(p, "save", invalid))
	end
	check("неверное действие отклонено", not presets.Change(p, "swap", 1))
	check("старый профиль сохраняет последнюю ячейку", presets.Change(p, "save", P.TeamPresetCount))
	p.team[1] = "lotus_healer"
	check("вторая ячейка независима", presets.Change(p, "save", 1))
	p.level = 1
	check("состав повторно проверяет уровень", not presets.Change(p, "apply", P.TeamPresetCount))
	p.level = 15
	check("порядок героев восстановлен", presets.Change(p, "apply", P.TeamPresetCount)
		and table.concat(p.team, ",") == "iron_warden,mahoraga")
	p.essence = P.RosterChangeEssence
	Progression.SwapRosterHero(p, "iron_warden", "ash_hunter")
	check("обмен не меняет сохранённый состав", #p.teamPresets[tostring(P.TeamPresetCount)] == 2)
	check("возврат обменянного героя запрещён", not presets.Change(p, "apply", P.TeamPresetCount)
		and #p.team == 1 and p.team[1] == "mahoraga" and p.roster[2] == "ash_hunter" and p.essence == 0)
	check("другой состав остаётся доступен", presets.Change(p, "apply", 1) and p.team[1] == "lotus_healer")
end

-- 5. Дерево: ярусы открываются целями, выбор 1 из 2, сброс за монеты
do
	local p = Progression.NewProfile({ "mahoraga" })
	check("tier locked at start", not Progression.ChooseNode(p, "mahoraga", 1, 1))
	local fractionalOk, fractionalReason = Progression.ChooseNode(p, "mahoraga", 1.5, 1)
	check("fractional tier rejected", not fractionalOk and fractionalReason == "invalid")
	local beyondOk, beyondReason = Progression.ChooseNode(p, "mahoraga", 7, 1)
	check("tier beyond tree rejected", not beyondOk and beyondReason == "invalid_tier")
	local unownedReset, resetReason = Progression.ResetResonance(p, "ash_hunter")
	check("unowned tree reset rejected", not unownedReset and resetReason == "hero_not_available")
	Progression.GrantMatchRewards(p, true, { mahoraga = { fullAdaptations = 10 } }, FRI, rng(0.99))
	check("tier 1 unlocked", Progression.UnlockedTiers(p, "mahoraga") == 1)
	check("choose tier1", Progression.ChooseNode(p, "mahoraga", 1, 2))
	check("cannot choose twice", not Progression.ChooseNode(p, "mahoraga", 1, 1))
	check("tier 2 still locked", not Progression.ChooseNode(p, "mahoraga", 2, 1))
	check("bad option rejected", not Progression.ChooseNode(p, "mahoraga", 1, 3))

	local nodes = Progression.BuildNodes(p, "mahoraga")
	check("one node built", #nodes == 1)

	p.coins = ResonanceData.ResetCost - 1
	check("reset needs coins", not Progression.ResetResonance(p, "mahoraga"))
	p.coins = ResonanceData.ResetCost
	check("reset ok", Progression.ResetResonance(p, "mahoraga") and p.coins == 0)
	check("tree empty after reset", #Progression.BuildNodes(p, "mahoraga") == 0)
	check("open tier remains after reset", Progression.UnlockedTiers(p, "mahoraga") == 1)
	p.coins = ResonanceData.ResetCost
	local emptyOk, emptyReason = Progression.ResetResonance(p, "mahoraga")
	check("empty reset leaves coins", not emptyOk and emptyReason == "tree_empty"
		and p.coins == ResonanceData.ResetCost)
end

-- 6. 64 билда на героя и узлы Махораги меняют врождёнку
do
	local tree = ResonanceData.GetTree("mahoraga")
	check("6 tiers", #tree == 6)
	check("2 options each", #tree[1] == 2 and #tree[6] == 2)
	check("64 builds", 2 ^ #tree == 64)
	check("node description follows multiplier value", ResonanceData.DescribeNode(tree[2][1])
		== "+0,5 п.п. к шансу за заряд")
	check("node description orders all bonuses", ResonanceData.DescribeNode(tree[1][2])
		== "+3 к броне · +60 ХП")

	local u = Unit.new("mahoraga", 1, { resonance = { tree[4][1] } })
	check("resonance mod applied", u.mods.CounterMult == 0.5)
	local u2 = Unit.new("iron_warden", 1, { resonance = { ResonanceData.GetTree("iron_warden")[1][1] } })
	local plain = Unit.new("iron_warden", 1)
	check("resonance stat applied", u2.attackDamage == plain.attackDamage + 8)
end

-- 7. Портал: капсулы, гарантии, повторы
do
	local p = Progression.NewProfile()
	check("no capsules", not Progression.OpenCapsule(p, rng(0.5)))
	p.capsules = 0
	p.portal.capsules = 1
	local ok, result = Progression.OpenCapsule(p, rng(0.0))
	check("open ok", ok and result.rarity == "common")
	check("skin added", #p.skins == 1)

	p.portal.capsules = 1
	local _, dup = Progression.OpenCapsule(p, rng(0.0))
	check("duplicate becomes essence", dup.duplicate and p.essence == 20)

	local q = Progression.NewProfile()
	q.portal.sinceEpic = P.Portal.PityEpic - 1
	q.portal.capsules = 1
	local _, epic = Progression.OpenCapsule(q, rng(0.0))
	check("epic pity", epic.rarity == "epic")

	local l = Progression.NewProfile()
	l.portal.sinceLegendary = P.Portal.PityLegendary - 1
	l.portal.capsules = 1
	local _, legend = Progression.OpenCapsule(l, rng(0.0))
	check("legendary pity", legend.rarity == "legendary")
	check("pity counters reset", l.portal.sinceLegendary == 0 and l.portal.sinceEpic == 0)
end

-- 8. Шанс капсулы за матч очень мал
do
	local p = Progression.NewProfile()
	local lucky = Progression.GrantMatchRewards(p, true, {}, FRI, rng(0.0))
	local normal = Progression.GrantMatchRewards(p, true, {}, FRI, rng(0.5))
	check("capsule on lucky roll", lucky.capsule)
	check("no capsule normally", not normal.capsule)
end

-- 9. Цели дерева под способность героя
do
	local goals = ResonanceData.GetGoals("mahoraga")
	check("mahoraga own goals", goals[1].stat == "fullAdaptations" and #goals == 6)
	check("counter hero retains counter goal", ResonanceData.GetGoals("iron_warden") == ResonanceData.Goals)
	local spirit = Progression.NewProfile({ "mahoraga" })
	local spiritGoals = ResonanceData.GetGoals("mahoraga", "spiritual_wheel")
	local progress = { damage = 140000, counters = 40, spiritGuards = spiritGoals[6].need - 1, wins = 20 }
	spirit.heroes.mahoraga = { stats = progress, chosen = {} }
	check("spirit track unlocks five tiers without full adaptations", Progression.UnlockedTiers(spirit,"mahoraga") == 5)
	progress.spiritGuards += 1
	check("spirit track unlocks sixth tier at threshold", Progression.UnlockedTiers(spirit,"mahoraga") == 6)
	check("set spirit aspect and take tier two", Progression.SetHeroAspect(spirit,"mahoraga","spiritual_wheel")
		and Progression.ChooseNode(spirit,"mahoraga",2,1))
	check("spirit node changes the combat modifier", Progression.BuildNodes(spirit,"mahoraga")[1].mods.SpiritFortitude > 0)
	check("switch retains tier access and choice", Progression.SetHeroAspect(spirit,"mahoraga","magical_wheel")
		and Progression.UnlockedTiers(spirit,"mahoraga") == 6
		and Progression.BuildNodes(spirit,"mahoraga")[1].mods.ChancePerStack > 0)
	for _, id in {"pale_wanderer","storm_duelist","soul_reaper","lotus_healer","void_binder","ash_hunter"} do
		local goals = ResonanceData.GetGoals(id)
		local milestone = goals[2]
		local profile = Progression.NewProfile({ id })
		Progression.GrantMatchRewards(profile, false, {
			[id] = { [goals[1].stat] = goals[1].need, [milestone.stat] = milestone.need - 1 },
		}, FRI, rng(.99))
		check("signature goal requires threshold: " .. id,
			milestone.stat ~= "counters" and Progression.UnlockedTiers(profile, id) == 1)
		Progression.GrantMatchRewards(profile, false, { [id] = { [milestone.stat] = 1 } }, FRI, rng(.99))
		check("signature goal opens tier two: " .. id, Progression.UnlockedTiers(profile, id) == 2)
		local legacy = Progression.NewProfile({ id })
		Progression.GrantMatchRewards(legacy, false, {
			[id] = { [goals[1].stat] = goals[1].need, counters = ResonanceData.Goals[2].need, ults = goals[3].need },
		}, FRI, rng(.99))
		check("previous counters preserve unlocked tiers: " .. id, Progression.UnlockedTiers(legacy, id) == 3)
	end
end

-- 10. Квесты
do
	local QuestService = require(script.Parent.QuestService)
	local QuestData = require(ReplicatedStorage.Shared.QuestData)
	local MON = os.time({ year = 2026, month = 11, day = 9, hour = 8 })
	local SUN_END = os.time({ year = 2026, month = 11, day = 15, hour = 23 })
	local NEXT_MON = os.time({ year = 2026, month = 11, day = 16, hour = 1 })
	local DEC = os.time({ year = 2026, month = 12, day = 1, hour = 1 })

	check("daily key differs by day", QuestService.PeriodKey("daily", FRI) ~= QuestService.PeriodKey("daily", SAT))
	check("daily key same in day", QuestService.PeriodKey("daily", FRI) == QuestService.PeriodKey("daily", FRI + 3600))
	check("weekly same Mon-Sun", QuestService.PeriodKey("weekly", MON) == QuestService.PeriodKey("weekly", SUN_END))
	check("weekly resets Monday", QuestService.PeriodKey("weekly", SUN_END) ~= QuestService.PeriodKey("weekly", NEXT_MON))
	check("monthly resets", QuestService.PeriodKey("monthly", SAT) ~= QuestService.PeriodKey("monthly", DEC))

	local p = Progression.NewProfile({ "mahoraga" })
	QuestService.RecordMatch(p, true, { mahoraga = { damage = 20000, counters = 10, ults = 3 } }, FRI)
	local byId = {}
	for _, q in QuestService.List(p, FRI) do
		byId[q.id] = q
	end
	check("play progress", byId.d_play.progress == 1)
	check("win progress", byId.d_win.progress == 1 and byId.w_win.progress == 1 and byId.m_win.progress == 1)
	check("damage complete", byId.d_damage.progress == 15000 and byId.d_damage.target == 15000)
	check("ults weekly", byId.w_ults.progress == 3)

	check("claim incomplete rejected", not QuestService.Claim(p, "d_play", FRI))
	local coinsBefore = p.coins
	local ok, reward = QuestService.Claim(p, "d_damage", FRI)
	check("claim ok", ok and p.coins == coinsBefore + reward.coins)
	check("double claim rejected", not QuestService.Claim(p, "d_damage", FRI))
	check("unknown quest rejected", not QuestService.Claim(p, "nope", FRI))

	-- Урон после митигации может быть дробным: две половины не должны пропасть между боями.
	local parts = Progression.NewProfile({ "iron_warden" })
	QuestService.RecordMatch(parts, false, { iron_warden = { damage = 7499.5 } }, FRI)
	QuestService.RecordMatch(parts, false, { iron_warden = { damage = 7500.375 } }, FRI)
	check("дробный урон ниже цели", not QuestService.Claim(parts, "d_damage", FRI))
	QuestService.RecordMatch(parts, false, { iron_warden = { damage = 0.125 } }, FRI)
	check("суммарный урон достиг цели", QuestService.Claim(parts, "d_damage", FRI))

	-- Следующий день: ежедневные сбросились, еженедельные остались
	local nextDay = os.time({ year = 2026, month = 11, day = 14, hour = 10 })
	local list2 = {}
	for _, q in QuestService.List(p, nextDay) do
		list2[q.id] = q
	end
	check("daily reset", list2.d_play.progress == 0 and not list2.d_damage.claimed)
	check("weekly kept", list2.w_win.progress == 1)

	-- Событийный квест: 3 героя до максимума
	local e = Progression.NewProfile({ "mahoraga", "iron_warden", "ash_hunter" })
	local function maxed()
		return { 1, 2, 1, 2, 1, 2 }
	end
	e.heroes.mahoraga = { stats = {}, chosen = maxed() }
	e.heroes.iron_warden = { stats = {}, chosen = maxed() }
	local function eventQuest()
		for _, q in QuestService.List(e, FRI) do
			if q.id == "e_max3" then
				return q
			end
		end
	end
	check("event 2 of 3", eventQuest().progress == 2)
	check("event not claimable", not QuestService.Claim(e, "e_max3", FRI))
	e.heroes.ash_hunter = { stats = {}, chosen = maxed() }
	check("event 3 of 3", eventQuest().progress == 3)
	local capsBefore = e.portal.capsules
	local okEvent, evReward = QuestService.Claim(e, "e_max3", FRI)
	check("event claim ok", okEvent and e.portal.capsules == capsBefore + 2 and e.essence == evReward.essence)

	-- Новое обновление: событийные сбрасываются
	local oldEvent = QuestData.ActiveEvent
	QuestData.ActiveEvent = "update_2"
	local found = false
	for _, q in QuestService.List(e, FRI) do
		if q.period == "event" then
			found = true
		end
	end
	QuestData.ActiveEvent = oldEvent
	check("old event quests hidden after new update", not found)

	-- Эссенции с квестов мало: сумма ежедневных меньше цены смены героя
	local dailyEssence = 0
	for _, q in QuestData.Quests do
		if q.period == "daily" then
			dailyEssence += q.reward.essence or 0
		end
	end
	check("daily essence is small", dailyEssence <= 5)
end

-- 11. Стартовые герои и скрытый рейтинг
do
	local p = Progression.NewProfile()
	check("new profile has empty roster", #p.roster == 0 and p.mmr == 1000)
	check("starters wrong count", not Progression.ChooseStarters(p, { "mahoraga" }))
	check("starters invalid hero", not Progression.ChooseStarters(p, { "mahoraga", "iron_warden", "nope" }))
	check("starters duplicate", not Progression.ChooseStarters(p, { "mahoraga", "mahoraga", "iron_warden" }))
	local extra = {"mahoraga", "iron_warden", "ash_hunter", bonus = "lotus_healer"}
	check("стартовый состав без дополнительных полей", not Progression.ChooseStarters(p, extra) and #p.roster == 0)
	extra.bonus = nil
	extra[0] = "lotus_healer"
	check("нулевой слот не выдаёт героя", not Progression.ChooseStarters(p, extra) and #p.team == 0)
	check("starters ok", Progression.ChooseStarters(p, { "mahoraga", "iron_warden", "ash_hunter" }))
	check("starters set roster and team", #p.roster == 3 and p.team[1] == "mahoraga")
	check("starters only once", not Progression.ChooseStarters(p, { "lotus_healer", "soul_reaper", "void_binder" }))

	local a, b = Progression.NewProfile(), Progression.NewProfile()
	Progression.ApplyElo(a, b, true)
	check("elo equal players", a.mmr == 1012 and b.mmr == 988)
	local strong, weak = Progression.NewProfile(), Progression.NewProfile()
	strong.mmr, weak.mmr = 1400, 1000
	Progression.ApplyElo(strong, weak, true)
	check("elo favorite gains little", strong.mmr > 1400 and strong.mmr - 1400 < 12)
end

-- 12. 3D-арена создаёт шесть бойцов, синхронизирует полосы ХП и очищает сцену
do
	local ids = { "mahoraga", "iron_warden", "storm_duelist", "pale_wanderer", "soul_reaper", "lotus_healer" }
	local units = {}
	for index, heroId in ids do
		table.insert(units, Unit.new(heroId, index <= 3 and 1 or 2))
	end
	local match = { units = units }
	local arena = ArenaService.Build(match)
	local fighterCount = 0
	for _, child in arena:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("UnitId") then fighterCount += 1 end
	end
	check("arena builds six 3D fighters", fighterCount == 6)
	local centered = 0
	for _, child in arena:GetChildren() do
		local head = child:FindFirstChild("Head")
		local plate = head and head:FindFirstChild("UnitNameplate")
		if plate and plate.Adornee == head and plate.SizeOffset.X == 0 and plate.StudsOffset.X == 0 then
			centered += 1
		end
	end
	check("all six nameplates centered over heads", centered == 6)
	check("arena has a collidable court foundation", arena:FindFirstChild("CourtFoundation") and arena.CourtFoundation.CanCollide)
	local snapshotUnits = {}
	for _, unit in units do
		table.insert(snapshotUnits, { id = unit.id, hp = unit.maxHp * 0.5, maxHp = unit.maxHp, alive = true })
	end
	ArenaService.ApplySnapshot(match, { time = 0, units = snapshotUnits })
	local fighter = arena:FindFirstChild("Fighter_" .. units[1].id)
	local healthFill = fighter and fighter.Head.UnitNameplate.HealthBack.HealthFill
	check("arena health bar follows server snapshot", healthFill and math.abs(healthFill.Size.X.Scale - 0.5) < 0.001)
	ArenaService.Destroy(match)
	check("arena is cleaned up after match", arena.Parent == nil)
end

do
	local PromoService = require(script.Parent.PromoService)
	local PromoData = require(script.Parent.PromoData)
	local profile = Progression.NewProfile()
	profile.redeemedPromos = nil -- existing saves
	local now = 100
	local accepted, reward = PromoService.Redeem(profile, "  riftstart  ", now)
	check("promo normalizes input and credits essence", accepted and reward.essence == 20 and profile.essence == 20)
	local duplicate, reason = PromoService.Redeem(profile, "RIFTSTART", now)
	check("promo duplicate does not credit essence again", not duplicate and reason == "redeemed" and profile.essence == 20)
	local other = Progression.NewProfile()
	check("another account can redeem the same code", PromoService.Redeem(other, "RIFTSTART", now) and other.essence == 20)
	local fresh = Progression.NewProfile()
	check("invalid promo input cannot change balance", not PromoService.Redeem(fresh, {}, now)
		and not PromoService.Redeem(fresh, string.rep("x", PromoData.MaxCodeLength + 1), now) and fresh.essence == 0)
	local unknown, missing = PromoService.Redeem(fresh, "MISSING", now)
	check("unknown promo stays unredeemed", not unknown and missing == "unknown" and next(fresh.redeemedPromos) == nil)
	PromoData.Codes.QAEXPIRY = {id = "test-expiry", essence = 10, expiresAt = now}
	local expired, expiry = PromoService.Redeem(fresh, "QAEXPIRY", now)
	PromoData.Codes.QAEXPIRY = nil
	check("promo expiration rejects at the cutoff", not expired and expiry == "expired" and fresh.essence == 0)
end

-- Покупка считается завершённой только после записи квитанции вместе с начислением.
do
	local service = require(script.Parent.ReceiptService)
	local pending = Enum.ProductPurchaseDecision.NotProcessedYet
	local granted = Enum.ProductPurchaseDecision.PurchaseGranted
	local products = {[42] = {essence = P.RosterChangeEssence}}
	local receipt = {PurchaseId = "qa-receipt", ProductId = 42}
	local data = Progression.NewProfile()
	data.purchaseReceipts = nil
	local profile = {
		Data = data,
		LastSavedData = Progression.NewProfile(),
		active = true,
		saveCalls = 0,
		IsActive = function(self) return self.active end,
		Save = function(self)
			self.saveCalls += 1
			self.active = false
		end,
	}
	check("receipt requires an active profile", service.Process(nil, receipt, products) == pending)
	check("receipt requires a product ID", service.Process(profile, {PurchaseId = receipt.PurchaseId}, products) == pending)
	check("unknown product leaves balance and history untouched",
		service.Process(profile, receipt, {}) == pending and data.essence == 0 and data.purchaseReceipts == nil)
	check("session end before save defers acknowledgement",
		service.Process(profile, receipt, products) == pending and data.essence == P.RosterChangeEssence
			and profile.LastSavedData.purchaseReceipts[receipt.PurchaseId] == nil)
	profile.active = true
	profile.Save = function(self)
		self.saveCalls += 1
		local concurrent = task.spawn(function()
			local duplicate = service.Process(self, receipt, products)
			check("concurrent receipt waits for durable data", duplicate == pending)
		end)
		assert(coroutine.status(concurrent) == "dead")
		task.defer(function()
			local saved = table.clone(self.Data)
			saved.purchaseReceipts = table.clone(self.Data.purchaseReceipts)
			self.LastSavedData = saved
		end)
	end
	check("retry saves grant and receipt together",
		service.Process(profile, receipt, products) == granted
			and profile.LastSavedData.essence == P.RosterChangeEssence
			and profile.LastSavedData.purchaseReceipts[receipt.PurchaseId] == receipt.ProductId
			and profile.saveCalls == 2)
	check("durable replay requires no product entry and performs no additional grant",
		service.Process(profile, receipt, {}) == granted and profile.saveCalls == 2
			and data.essence == P.RosterChangeEssence)
	check("a saved receipt cannot be applied to another product",
		service.Process(profile, {PurchaseId = receipt.PurchaseId, ProductId = 43}, {[43] = products[42]}) == pending
			and data.essence == P.RosterChangeEssence)
end

do
	local p=Progression.NewProfile({"iron_warden"})
	check("reject unknown ascension", not Progression.Ascend(p,{}))
	check("reject unowned ascension", not Progression.Ascend(p,"ash_hunter"))
	local id = "iron_warden"
	local cost = P.Stars[1]
	check("no free forge",not Progression.Ascend(p,id,1))
	p.coins=cost.coins
	check("atomic forge", not Progression.Ascend(p,id,1) and p.coins==cost.coins)
	p.essence=cost.essence
	check("forbid skipping",not Progression.Ascend(p,id,2))
	check("reject wrong type",not Progression.Ascend(p,id,{}))
	check("forge without tree", Progression.Ascend(p,id,1) and p.coins==0 and p.essence==0)
	local state=p.heroes[id]
	state.starCount=nil
	check("legacy star migrated",Progression.StarState(p,id)==1)
	for i=2,#P.Stars do
		p.coins=P.Stars[i].coins
		check("reject stale forge",not Progression.Ascend(p,id,i-1,true))
		local ok,rank=Progression.Ascend(p,id,i,true)
		check("founder forge",ok and rank==i and p.coins==0 and p.essence==0)
	end
	check("reject fourth star",not Progression.Ascend(p,id,#P.Stars+1,true))

end

-- Условия ковки перепроверяются на сервере после ответа магазина.
do
	local Founder = require(script.Parent.FounderPass)
	local players, marketplace, attrs = {}, {}, {}
	local player = {Parent = players, UserId = 1}
	function player:GetAttribute(key) return attrs[key] end
	function player:SetAttribute(key, value) attrs[key] = value end
	local id, cost = "iron_warden", P.Stars[1]
	local function fresh()
		local data = Progression.NewProfile({id})
		data.coins, data.essence = cost.coins, cost.essence
		return data
	end
	local data = fresh()
	local function get() return data end
	local pass = Founder.new(42, marketplace, players)
	local function forge(expected) return pass.forge(player, get, id, 1, expected) end
	function marketplace:UserOwnsGamePassAsync() error("нет связи") end
	local ok, reason = forge(false)
	check("нет списания при сбое проверки пропуска", not ok and reason=="pass_unavailable"
		and data.coins == cost.coins and data.essence == cost.essence)
	function marketplace:UserOwnsGamePassAsync() return false end
	ok, reason = forge(nil)
	check("не списывать эссенцию до показа цены", not ok and reason=="price_changed" and data.essence == cost.essence)
	ok, reason = forge(true)
	check("клиент не может назначить скидку", not ok and reason=="price_changed" and data.coins == cost.coins)
	attrs.FounderPassOwned = true
	check("после потери скидки нужна новая попытка", not forge(false) and attrs.FounderPassOwned == false)
	local paid, rank, coins, essence = forge(false)
	check("сервер возвращает баланс без скидки", paid and rank == 1 and coins == 0 and essence == 0)
	data = fresh()
	local old = data
	function marketplace:UserOwnsGamePassAsync() data = fresh() return true end
	check("смена сессии во время проверки", not forge(false) and data.coins == cost.coins and old.coins == cost.coins)
	function marketplace:UserOwnsGamePassAsync() attrs.InMatch = true return true end
	check("матч начался во время проверки", not forge(false) and data.coins == cost.coins)
	attrs.InMatch = false
	local concurrent
	function marketplace:UserOwnsGamePassAsync()
		concurrent = forge(false)
		return true
	end
	paid, rank, coins, essence = forge(false)
	check("двойное нажатие и подтверждённая скидка", concurrent == false and paid and rank == 1
		and coins == 0 and essence == cost.essence and data.essence == cost.essence)
	function marketplace:UserOwnsGamePassAsync()
		function marketplace:UserOwnsGamePassAsync() return true end
		pass.check(player)
		return false
	end
	check("запоздавшая проверка не стирает покупку", pass.check(player) == nil and attrs.FounderPassOwned == true)
end

-- Контроль сериализации при выборе сверху вниз, переход со старых ключей и повторный вход.
do
	local Migration = require(script.Parent.ProfileMigration)
	local http = game:GetService("HttpService")
	local id = "iron_warden"
	local p = Progression.NewProfile({id})
	local defaults = Progression.NewProfile()
	local function reload()
		p = http:JSONDecode(http:JSONEncode(p))
		Migration.reconcile(p, defaults)
	end
	p.heroes[id] = {stats = {wins = 1}, chosen = {[1] = 2, ["1"] = 1, [4] = 2, [7] = 2, ["3"] = 3}}
	p.heroes.ash_hunter = {firstStar = true}
	Migration.reconcile(p, defaults)
	local old = p.heroes[id].chosen
	check("один выбор на ярус при миграции", old["1"] == 1 and old["4"] == 2 and old[1] == nil
		and old["7"] == nil and old["3"] == nil and #Progression.BuildNodes(p, id) == 2)
	check("неполное состояние героя", Progression.StarState(p, "ash_hunter") == 1
		and p.heroes.ash_hunter.stats.wins == 0 and Progression.MaxedHeroCount(p) == 0)
	p.coins = ResonanceData.ResetCost
	assert(Progression.ResetResonance(p, id))
	local tree = ResonanceData.GetTree(id)
	for _, goal in ResonanceData.GetGoals(id) do p.heroes[id].stats[goal.stat] = goal.need end
	for tier = #tree, 1, -1 do
		assert(Progression.ChooseNode(p, id, tier, 2))
		reload()
		local nodes = Progression.BuildNodes(p, id)
		check("повторный вход с ярусом " .. tier, #nodes == #tree - tier + 1 and nodes[1] == tree[tier][2]
			and not Progression.ChooseNode(p, id, tier, 1))
	end
	check("шесть разных ярусов после загрузки", Progression.MaxedHeroCount(p) == 1)
end


-- Forge and mine are covered here so the release packer removes every QA action.
do
	local A=require(ReplicatedStorage.Shared.ArmoryData)
	local service=require(script.Parent.ArmoryService)
	local p=Progression.NewProfile()
	local id="ash_hunter"
	local a=p.armory
	local stamp=100
	local rngMine={NextInteger=function(_,lo,hi) assert(lo==1 and hi==A.RollMax) return hi end}
	local function change(tag,kind,choice,slot,hero)
		return service.Change(p,stamp,rngMine,tag,a.revision,hero or id,slot or "weapon",kind,choice)
	end
	local edge=0
	for i,grade in ipairs(A.Grades) do
		check("границы выпадения "..grade.id,service.roll(edge+1)==i and service.roll(edge+grade.weight)==i)
		edge+=grade.weight
	end
	check("полная шкала добычи",edge==A.RollMax)
	check("без героя нельзя ковать",not change("forge","bow"))
	local ore=a.bank.ore
	check("шахта открыта до выбора",change("mine",1) and a.bank.ore==ore+A.OreByDepth[1] and a.veins[1].cuts==1)
	check("повторная добыча отклонена",not change("mine",1) and a.hits==1 and a.revision==1)
	stamp+=A.MinePeriod
	check("устаревшая ревизия",not service.Change(p,stamp,rngMine,"mine",0,id,"weapon",1) and a.hits==1)
	check("время восстановления",change("mine",1) and a.veins[1].cuts==2)
	check("порядок кирок",not change("pick",3,"coins") and not change("pick",2,"coins") and a.pick==1)
	p.coins=A.Picks[2].coins
	check("стальная за монеты",change("pick",2,"coins") and p.coins==0 and a.pick==2)
	p.crystals=A.Picks[3].crystals
	check("ледяная за кристаллы",change("pick",3,"crystals") and p.crystals==0 and a.pick==3)
	stamp+=A.MinePeriod
	ore=a.bank.ore
	check("кирка меняет только руду",change("mine",1) and a.bank.mystic==1 and a.bank.ore==ore+A.rate(a))
	check("неверное объединение",not change("fuse",nil,1.5) and not change("fuse",nil,#A.Grades))
	a.bank.ore=A.Grades[2].fuse
	check("объединение",change("fuse",nil,1) and a.bank.ore==0 and a.bank.azure==1 and not change("fuse",nil,1))
	Progression.ChooseStarters(p,{id,"lotus_healer","iron_warden"})
	check("без материалов нет частичной вещи",not change("forge","bow") and a.equipment[id]==nil)
	a.bank.ore=100
	a.bank.azure=100
	a.bank.amethyst=100
	a.bank.legend=100
	check("чужой вид отклонён",not change("forge","bow",nil,"weapon","lotus_healer") and not change("forge","armor"))
	check("выбранный вид",change("forge","bow") and a.equipment[id].weapon=="bow" and a.bank.ore==100-A.Grades[1].price)
	local item=a.equipment[id].items.bow
	check("два начертания",change("prefix","bow",1) and change("suffix","bow",1) and item.prefix==1 and item.suffix==1)
	check("нельзя повторить",not change("prefix","bow",1) and not change("prefix","bow",0/0))
	check("смена сохраняет предмет",change("forge","brand") and a.equipment[id].items.bow==item and change("equip","bow"))
	check("снятие и повтор",change("remove","bow") and not change("remove","bow") and change("equip","bow"))
	check("нагрудник в отдельном слоте",change("forge","armor",nil,"armor") and a.equipment[id].weapon=="bow")
	local unit=Unit.new(id,1,{resonance=Progression.BuildNodes(p,id)})
	local plain=Unit.new(id,1)
	check("вещи учитываются в бою",unit.attackDamage>plain.attackDamage and unit.maxHp>plain.maxHp)
	check("предел до звезды",change("forge","bow") and change("forge","bow") and not change("forge","bow") and item.grade==A.LevelCap[1])
	p.heroes[id].starCount=1
	check("звезда открывает следующую редкость",change("forge","bow") and item.grade==A.LevelCap[1]+1)
	local offer=A.Offers[1]
	check("облик закрыт",not change("outfit",nil,1) and not change("bundle",nil,1))
	p.crystals=offer.cost*2
	check("набор один раз",change("bundle",nil,1) and not change("bundle",nil,1) and p.crystals==offer.cost and a.seals==offer.seals)
	a.bank.azure=0
	check("печать заменяет нехватку материала",change("prefix","bow",2) and item.prefix==2 and a.seals==offer.seals-1)
	check("облик героя",change("outfit",nil,1) and a.outfits[id]==1 and change("outfit",nil,0) and not a.outfits[id])
	local paid=require(script.Parent.ReceiptService)
	local profile={Data=p,LastSavedData={},IsActive=function() return true end,Save=function(self) self.LastSavedData=table.clone(self.Data) end}
	local before=p.crystals
	local function credit()
		return paid.Process(profile,{ProductId=999,PurchaseId="test-only-crystals"},{[999]={crystals=A.CrystalPacks[1]}})==Enum.ProductPurchaseDecision.PurchaseGranted
	end
	check("пакет без дубля",credit() and credit() and p.crystals==before+A.CrystalPacks[1])
end

-- Ore probabilities, damaged picks and alloy conservation across all recipes.
do
	local M=require(ReplicatedStorage.Shared.MetallurgyData)
	local A=require(ReplicatedStorage.Shared.ArmoryData)
	local service=require(script.Parent.ArmoryService)
	local migration=require(script.Parent.ProfileMigration)
	local id="ash_hunter"
	local p=Progression.NewProfile({id})
	local a=p.armory
	local function change(action,kind,choice,time,slot)
		return service.Change(p,time or 0,{NextInteger=function() return 1 end},action,a.revision,id,slot or "weapon",kind,choice)
	end
	local edge=0
	for variant,vein in ipairs(M.Veins) do
		check("границы жилы "..variant,service.vein(edge+1)==variant and service.vein(edge+vein.weight)==variant)
		edge+=vein.weight
		local floor=0
		for grade,weight in ipairs(A.Odds[variant]) do
			if grade<vein.minimum then check("гарантия жилы",weight==0)
			else check("края шкалы "..variant.."/"..grade,service.roll(floor+1,variant)==grade and service.roll(floor+weight,variant)==grade) end
			floor+=weight
		end
		check("полная шкала жилы "..variant,floor==M.RollMax)
	end
	check("потолок и минимум мифрила",edge==M.RollMax and A.Odds[4][1]==0 and A.Odds[4][5]==A.Grades[5].weight*10)
	check("неизвестную жилу бить нельзя",not change("mine",0) and not change("mine",4) and not change("mine",0/0) and a.revision==0)
	a.veins[2]={id=4,cuts=M.Veins[4].hits-1}
	a.wear=M.Durability[1]-1
	local ok,r=change("mine",2)
	check("последний удар не теряется",ok and r.broke and r.broken and r.grade==2 and a.bank.mithril==1 and a.bank.azure==1 and a.veins[2].id==4 and a.veins[2].spent)
	check("сломанная кирка блокирует добычу",not change("mine",2,nil,9) and a.hits==1 and a.revision==1)
	check("ремонт доступен без монет",change("repair",nil,nil,10) and not change("repair",nil,nil,11) and not change("mine",2,nil,11) and M.remaining(a)==M.Durability[1])
	check("после ремонта",change("mine",3,nil,13) and M.remaining(a)==M.Durability[1]-1)
	local total,seen=0,{}
	local valid=true
	for i=1,#M.Ingredients do
		for j=i,#M.Ingredients do
			for k=j,#M.Ingredients do
				local key=M.key({k,i,j})
				local shares=M.decode(key)
				valid=valid and M.key({j,k,i})==key and not seen[key] and shares and shares[i] and shares[k] and shares[j]
				seen[key]=true
				total+=1
			end
		end
	end
	check("состав задаёт ключ сплава",valid and total==364)
	local ether=M.key({9,1,1})
	local unknown={"","XXQ","IAB","AI","AABX",true,123,{},0/0}
	local rev=a.revision
	for _,key in unknown do check("неверный состав",not change("smelt",nil,key) and a.revision==rev) end
	a.bank.ore=1 a.bank.mystic=1
	check("повторный компонент нужен дважды",not change("smelt",nil,ether) and a.bank.mystic==1 and a.bank.ore==1)
	a.bank.ore=2
	check("заготовка из трёх частей",change("smelt",nil,ether) and a.bank.mystic==0 and a.bank.ore==0 and a.alloys[ether]==1)
	check("повтор старого запроса",not service.Change(p,0,nil,"smelt",rev,id,nil,nil,ether) and a.alloys[ether]==1)
	check("неполная ковка не тратит слиток",not change("forge","bow",ether) and a.alloys[ether]==1)
	a.bank.ore=12
	check("незнакомый сплав не тратит рецепт",not change("forge","bow","AAA") and a.bank.ore==12)
	check("ковка из выбранной заготовки",change("forge","bow",ether) and not a.alloys[ether])
	local item=a.equipment[id].items.bow
	local enhanced=A.stats("weapon",item,0)
	local basic=A.stats("weapon",{grade=1},0)
	check("две части руды и треть эфира",item.alloy==ether and math.abs(enhanced.AttackDamage-basic.AttackDamage-4)<1e-6 and math.abs(enhanced.AttackSpeed-.015)<1e-6)
	check("сплав не дублируется",not change("temper","bow",ether) and change("smelt",nil,"AAA") and change("temper","bow","AAA") and a.alloys[ether]==1 and not a.alloys.AAA)
	check("старый слиток вернулся",change("untemper","bow") and a.alloys.AAA==1 and not item.alloy and not change("untemper","bow"))
	a.bank.ore=8
	check("сплав в броне",change("forge","armor",ether,nil,"armor") and math.abs(A.stats("armor",a.equipment[id].items.armor,0).MagicResist-.01)<1e-8)
	local pick=a.pick
	a.wear=nil a.veins=nil a.alloys=nil a.metalVersion=nil
	migration.reconcile(p,Progression.NewProfile())
	check("совместимость со старой кузницей",a.pick==pick and a.wear==0 and a.equipment[id].items.armor.alloy==ether and #a.veins==M.LodeCount and type(a.alloys)=="table")
	a.veins[1]={id=2,cuts=1} a.wear=4
	a.alloys[ether]=2
	migration.reconcile(p,Progression.NewProfile())
	check("прогресс шахты сохранён",a.veins[1].cuts==1 and a.veins[1].id==2 and a.wear==4 and a.alloys[ether]==2)
end

print(("[CombatCore] progression tests: %d/%d passed"):format(passed, total))

