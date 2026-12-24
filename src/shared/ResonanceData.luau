-- Дерево резонанса: вместо уровня героя. 6 ярусов, на каждом выбор 1 из 2 узлов (64 билда на героя).
-- Ярус открывается за достижение цели с ЭТИМ героем (урон, победы, контратаки, ульты).
-- Узел: { name, stats = {...}, flags = {...}, mods = {...} } (mods меняют числа врождёнок, см. Passives)
local ResonanceData = {}
local Block = require(script.Parent.Config).Block

-- Цели ярусов (одинаковы для всех героев; можно сделать свои в Goals героя)
ResonanceData.Goals = {
	{ stat = "damage", need = 20000, text = "Нанести 20 000 урона" },
	{ stat = "counters", need = 40, text = "Сделать 40 контратак" },
	{ stat = "ults", need = 25, text = "Применить ульт 25 раз" },
	{ stat = "wins", need = 20, text = "Выиграть 20 боёв" },
	{ stat = "damage", need = 140000, text = "Нанести 140 000 урона" },
	{ stat = "wins", need = 75, text = "Выиграть 75 боёв" },
}

-- Цели ярусов под способность КОНКРЕТНОГО героя. Герой без своей записи берёт общие Goals выше.
-- stat: любое число, которое бой кладёт в unit.stats (damage, counters, ults, fullAdaptations...) или wins.
-- Когда будем делать героев, для каждого добавляем сюда цели и счётчик в его врождёнке (см. Passives).
ResonanceData.HeroGoals = {
	mahoraga = {
		{ stat = "fullAdaptations", need = 10, text = "Полностью адаптироваться 10 раз" },
		{ stat = "counters", need = 40, text = "Сделать 40 контратак" },
		{ stat = "fullAdaptations", need = 40, text = "Полностью адаптироваться 40 раз" },
		{ stat = "wins", need = 20, text = "Выиграть 20 боёв" },
		{ stat = "damage", need = 140000, text = "Нанести 140 000 урона" },
		{ stat = "fullAdaptations", need = 150, text = "Полностью адаптироваться 150 раз" },
	},
}

local signatureGoals = {
	pale_wanderer = { stat = "lifeRestored", need = 6000, text = "Вампиризмом восстановить 6 000 ХП" },
	storm_duelist = { stat = "stormHits", need = 45, text = "Попасть 45 раз особой атакой" },
	soul_reaper = { stat = "manaReaped", need = 900, text = "Сжечь 900 маны навыком" },
	lotus_healer = { stat = "healing", need = 12000, text = "Вылечить команду на 12 000 ХП" },
	undead_king = { stat = "winterCycles", need = 40, text = "Завершить 40 циклов зимы" },
	void_binder = { stat = "voidHits", need = 60, text = "60 ударов: щит или сжигание маны" },
	ash_hunter = { stat = "ashTechniques", need = 35, text = "35 меток или попаданий с зарядом" },
}

for heroId, goal in signatureGoals do
	local goals = table.clone(ResonanceData.Goals)
	goals[2] = goal
	ResonanceData.HeroGoals[heroId] = goals
end

local spiritGoals = table.clone(ResonanceData.HeroGoals.mahoraga)
spiritGoals[1] = {stat = "spiritGuards", need = 35, text = "Смягчить 35 маг. или дух. ударов"}
spiritGoals[3] = {stat = "spiritGuards", need = 120, text = "Смягчить 120 маг. или дух. ударов"}
spiritGoals[6] = {stat = "spiritGuards", need = 450, text = "Смягчить 450 маг. или дух. ударов"}

local function usesSpiritTree(heroId, aspectId)
	return heroId == "mahoraga" and aspectId == "spiritual_wheel"
end

function ResonanceData.GetGoals(heroId, aspectId)
	if usesSpiritTree(heroId, aspectId) then return spiritGoals end
	return ResonanceData.HeroGoals[heroId] or ResonanceData.Goals
end

-- Keep tiers earned via the former counterattack goal when loading an existing profile.
function ResonanceData.GoalMet(heroId, tier, stats)
	local goal = ResonanceData.GetGoals(heroId)[tier]
	if not goal then return false end
	if (stats[goal.stat] or 0) >= goal.need then return true end
	if heroId == "mahoraga" then
		local spirit = spiritGoals[tier]
		return (stats[spirit.stat] or 0) >= spirit.need
	end
	local previous = ResonanceData.Goals[tier]
	return tier == 2 and signatureGoals[heroId] ~= nil
		and (stats[previous.stat] or 0) >= previous.need
end

ResonanceData.ResetCost = 150 -- монет за сброс дерева одного героя

-- Общие узлы по ярусам (каждому герою даётся этот базовый набор).
local generic = {
	{
		{ name = "Стрела: острие", stats = { AttackDamage = 8 } },
		{ name = "Щит: закалка", stats = { Armor = 3, MaxHp = 60 } },
	},
	{
		{ name = "Стрела: ритм", stats = { AttackSpeed = 0.10 } },
		{ name = "Ритуал: запас сил", stats = { MaxHp = 40 }, mods = {} },
	},
	{
		{ name = "Стрела: жажда", stats = { Lifesteal = 0.04 } },
		{ name = "Щит: духовная печать", stats = { SpiritualResist = 0.08 } },
	},
	{
		{ name = "Ритуал: чистый ритм", stats = { BlockWindow = 0.03 } },
		{ name = "Стрела: разрез", stats = { PercentHpMax = 0.01 } },
	},
	{
		{ name = "Щит: отражение", stats = { Reflect = 0.03 } },
		{ name = "Стрела: ярость", stats = { AttackDamage = 12, AttackSpeed = 0.05 } },
	},
	{
		{ name = "Аспект: вершина силы", stats = { AttackDamage = 15, MaxHp = 80 } },
		{ name = "Аспект: вершина защиты", stats = { Armor = 6, MagicResist = 0.08, MaxHp = 120 } },
	},
}

-- Особые узлы героев заменяют общие на указанных ярусах.
local special = {
	mahoraga = {
		[2] = {
			{ name = "Ритуал: быстрый круг", stats = {}, mods = { ChancePerStack = 0.005 } },
			{ name = "Ритуал: долгая память", stats = {}, mods = { DecayTime = 4 } },
		},
		[4] = {
			{ name = "Ритуал: колесо жестокости", stats = {}, mods = { CounterMult = 0.5 } },
			{ name = "Ритуал: предел адаптации", stats = {}, mods = { MaxChance = 0.06 } },
		},
	},
	pale_wanderer = {
		[2] = {
			{ name = "Ритуал: тихий астрал", stats = {}, mods = { AstralDrain = -0.0075 } },
			{ name = "Стрела: кровь ночи", stats = { Lifesteal = 0.06 } },
		},
	},
}

local spiritNodes = {
	[2] = {
		{ name = "Печать стойкости", mods = { SpiritFortitude = 0.04 } },
		{ name = "Круг защиты", mods = { SpiritShield = 0.03 } },
	},
	[4] = {
		special.mahoraga[4][1],
		{ name = "Закалка плоти", mods = { SpiritPhysTaken = -0.08 } },
	},
}

function ResonanceData.GetTree(heroId, aspectId)
	local tree = {}
	local byAspect = usesSpiritTree(heroId, aspectId) and spiritNodes
	for tier = 1, #generic do
		local override = (byAspect and byAspect[tier]) or (special[heroId] and special[heroId][tier])
		tree[tier] = override or generic[tier]
	end
	return tree
end

local nodeEffects = {
	{"AttackDamage", "к урону"},
	{"Armor", "к броне"},
	{"MaxHp", "ХП"},
	{"AttackSpeed", "к скорости атаки", "%", 100},
	{"Lifesteal", "вампиризма", "%", 100},
	{"SpiritualResist", "дух. защиты", "%", 100},
	{"BlockWindow", "к набору стойки", "%", 100 * Block.WindowWeight},
	{"PercentHpMax", "ХП цели к урону", "%", 100},
	{"Reflect", "отражения", "%", 100},
	{"MagicResist", "маг. защиты", "%", 100},
}

local innateEffects = {
	{"ChancePerStack", "к шансу за заряд", " п.п.", 100},
	{"DecayTime", "к памяти адаптации", " с"},
	{"CounterMult", "к множителю контры", "×"},
	{"MaxChance", "к пределу шанса", " п.п.", 100},
	{"AstralDrain", "ХП/с в астрале", " п.п.", 100},
	{"SpiritFortitude", "к дух. стойкости", " п.п.", 100},
	{"SpiritShield", "макс. ХП к щиту Q", "%", 100},
	{"SpiritPhysTaken", "к физ. и чистому урону по герою", " п.п.", 100},
}

function ResonanceData.DescribeNode(node, translate)
	local parts = {}
	for _, group in {{node.stats, nodeEffects}, {node.mods, innateEffects}} do
		local values, formats = group[1], group[2]
		for _, info in formats do
			local key, label, unit, multiplier = table.unpack(info)
			local value = values and values[key]
			if value then
				local amount = ("%+g"):format(value * (multiplier or 1))
				if translate then
					label = translate(label)
					unit = unit and translate(unit)
				else
					amount = amount:gsub("%.", ",")
				end
				table.insert(parts, amount .. (unit or "") .. " " .. label)
			end
		end
	end
	return table.concat(parts, " · ")
end

return ResonanceData
