-- Аспекты героя: отдельные боевые пути. Они меняют тип урона и/или две
-- способности, а условия открытия сервер проверяет по статистике героя.
local AspectData = {}

local function req(stat, need, text)
	return { stat = stat, need = need, text = text }
end

AspectData.Heroes = {
	mahoraga = {
		default = "magical_wheel",
		aspects = {
			magical_wheel = {
				name = "Магическое колесо", attackType = "Magical", combatAspect = "Damage",
				description = "Быстрый путь адаптации: накапливает силу ответных граней.",
				skillChanges = {
					[1] = { name = "Круг приспособления", description = "Создаёт щит, прочность которого растёт с зарядами адаптации.", maxHp = .07, perStack = .006 },
					[2] = { name = "Ответная грань", description = "После парирования выпускает магическую грань с усилением от зарядов адаптации.", multiplier = 1.38 },
				},
			},
			physical_wheel = {
				name = "Физическое колесо", attackType = "Physical", combatAspect = "Defense",
				description = "Более стойкий путь: щит и контратака рассчитаны на бой в первой линии.",
				requirements = { req("wins", 5, "Выиграть 5 боёв"), req("damage", 40000, "Нанести 40 000 урона") },
				skillChanges = {
					[1] = { name = "Круг тяжести", description = "Создаёт усиленный щит. Накопленные заряды добавляют прочность.", maxHp = 0.20, perStack = 0.01 },
					[2] = { name = "Ответный разлом", description = "После парирования наносит физический урон. Если удар ранит врага, союзник с наименьшей суммой здоровья и щита в процентах от максимума получает щит на 14% своего максимального здоровья.", multiplier = 2.15, allyWard = 0.14 },
				},
			},
			spiritual_wheel = {
				name = "Духовное колесо", attackType = "Spiritual", combatAspect = "Spirit",
				description = "Путь духовной стойкости: меньше магического и духовного урона, сильнее риск против физики.",
				requirements = { req("wins", 15, "Выиграть 15 боёв"), req("damage", 140000, "Нанести 140 000 урона") },
				skillChanges = {
					[1] = { name = "Круг духа", description = "Создаёт щит. Духовная стойкость этого аспекта действует отдельно.", maxHp = 0.055, perStack = 0 },
					[2] = { name = "Ответ души", description = "После парирования отвечает уроном духовного типа по парированной цели.", multiplier = 1.35 },
				},
			},
		},
	},
	pale_wanderer = { default = "blood_path", aspects = {
		blood_path = { name = "Кровавый путь", attackType = "Physical", description = "Лечится от нанесённого урона. Вампиризм растёт от Арканума и Мощи." },
		dusk_path = {
			name = "Путь сумрака", attackType = "Magical",
			description = "Усиленный вампиризм работает только на навыках. Q1 сжигает ману цели.",
			innate = { skillLifestealOnly = true, lifestealMultiplier = 1.65 },
			requirements = { req("wins", 5, "Выиграть 5 боёв"), req("skills", 65, "Применить 65 навыков") },
			skillReplacements = {
				[1] = { name = "Сумеречный укус", description = "Сжигает часть текущей маны врага и добавляет её к магическому урону.", kind = "ManaBurn", multiplier = 1.05, pctMana = .09, cooldown = 12, manaCost = 37 },
			},
		},
	} },
	undead_king = { default = "frost_throne", aspects = {
		frost_throne = { name = "Ледяной трон", attackType = "Spiritual", description = "Каждая третья обычная атака с уроном даёт щит на 3,5% макс. ХП, до 10,5%." },
		frozen_host = {
			name = "Застывший легион", attackType = "Magical",
			description = "Каждый третий удар даёт щит на 3,2% макс. ХП. Вместо похищения жизни король укрывает отряд льдом.",
			requirements = { req("wins", 6, "Выиграть 6 боёв"), req("winterCycles", 30, "Завершить 30 циклов зимы") },
			innate = { frostShield = .032 },
			skillReplacements = {
				[1] = { name = "Присяга мёртвых", description = "Ледяной панцирь защищает каждого союзника на 8% его максимального здоровья.", kind = "ShieldTeam", maxHp = .08, cooldown = 22, manaCost = 58 },
			},
		},
	} },
	iron_warden = { default = "bastion", aspects = {
		bastion = { name = "Бастион", attackType = "Physical", description = "Защищает команду щитами и контратаками." },
		war_march = {
			name = "Военный марш", attackType = "Magical",
			description = "Отказывается от щита всей команды ради сильного следующего удара. Контратака и разоружение сохраняются.",
			requirements = { req("wins", 5, "Выиграть 5 боёв"), req("counters", 35, "Провести 35 контратак") },
			skillReplacements = {
				[1] = { name = "Маршевый резонанс", description = "Усиливает следующую обычную атаку. Заряд пропадёт, если герой не успеет ударить.", kind = "ChargeNextAttack", nextAttackMultiplier = 1.88, duration = 7, cooldown = 15, manaCost = 32 },
			},
		},
	} },
	storm_duelist = { default = "storm_blade", aspects = {
		storm_blade = { name = "Штормовой клинок", attackType = "Physical", description = "Каждый четвёртый обычный удар можно парировать, но нельзя контратаковать." },
		lightning_core = {
			name = "Ядро молнии", attackType = "Magical",
			description = "Каждый четвёртый удар на 30% сильнее и допускает контратаку. Q2 делит разряд между врагами.",
			innate = { attackCycleBonus = 1.3 },
			ultChanges = { amount = 77, concentration = 1 },
			requirements = { req("wins", 5, "Выиграть 5 боёв"), req("damage", 32000, "Нанести 32 000 урона") },
			skillReplacements = {
				[2] = { name = "Расходящийся разряд", description = "Чем меньше доступных врагов, тем больше урона получает каждый.", kind = "DamageAll", multiplier = .67, cooldown = 19, manaCost = 50, shards = 3 },
			},
		},
	} },
	soul_reaper = { default = "harvest", aspects = {
		harvest = { name = "Жатва душ", attackType = "Spiritual", description = "Обычные удары добавляют 2,5% максимального здоровья цели к урону." },
		grave_chain = {
			name = "Цепь могил", attackType = "Magical",
			description = "Обычные удары добавляют 1,25% макс. ХП цели и возвращают 3 маны при уроне по ХП. Q1 разоружает.",
			innatePctMax = 0.0125,
			ultChanges = { concentration = 0 },
			innate = { manaOnAttack = 3 },
			requirements = { req("wins", 5, "Выиграть 5 боёв"), req("ults", 18, "Применить 18 ультимейтов") },
			skillReplacements = {
				[1] = { name = "Могильная цепь", description = "Наносит магический урон и ненадолго лишает врага обычных атак.", kind = "DisarmStrike", multiplier = 2.25, duration = 3.35, cooldown = 12, manaCost = 35 },
			},
		},
	} },
	lotus_healer = { default = "petal_bloom", aspects = {
		petal_bloom = { name = "Лепестковое цветение", attackType = "Magical", description = "Аура восстанавливает 0,3% макс. ХП в секунду. Оберег и цветение защищают отряд." },
		moon_priest = {
			name = "Лунный обет", attackType = "Spiritual",
			description = "Аура восстанавливает 0,3% макс. ХП в секунду. Лечение слабее, зато срабатывает сразу.",
			requirements = { req("wins", 5, "Выиграть 5 боёв"), req("skills", 70, "Применить 70 навыков") },
			skillChanges = { [1] = { sparePetal = 1.68, maxHp = .067 } },
			skillReplacements = {
				[2] = { name = "Проблеск луны", description = "Сразу восстанавливает здоровье каждому живому союзнику.", kind = "HealTeam", maxHp = .11, cooldown = 21, manaCost = 58 },
			},
		},
	} },
	void_binder = { default = "void_knot", aspects = {
		void_knot = { name = "Узел пустоты", attackType = "Magical", description = "Обычные удары сжигают 4% текущей маны цели и добавляют её к урону." },
		echo_binder = {
			name = "Связь эха", attackType = "Spiritual",
			description = "Обычные удары превращают 22,5% урона по ХП в личный щит до 8% макс. ХП. Q2 защищает команду.",
			innatePctMana = 0,
			ultChanges = { duration = 7.25, extraBind = 2.25, multiplier = 1.95 },
			innate = { shieldOnAttack = 0.225, shieldCap = 0.08 },
			requirements = { req("wins", 5, "Выиграть 5 боёв"), req("skills", 60, "Применить 60 навыков") },
			skillReplacements = {
				[2] = { name = "Эхо заслона", description = "Даёт каждому живому союзнику щит от его максимального здоровья.", kind = "ShieldTeam", maxHp = .089, cooldown = 19, manaCost = 55 },
			},
		},
	} },
	ash_hunter = { default = "ash_mark", aspects = {
		ash_mark = { name = "Пепельная метка", attackType = "Physical", description = "Каждая четвёртая стрела подряд по одной цели пробивает блок и наносит на 34% больше урона. Смена цели прерывает серию." },
		cinder_rite = {
			name = "Обряд углей", attackType = "Magical",
			description = "Заряд усиливает следующую стрелу, залп наносит магический урон. Каждая четвёртая стрела по одной цели пробивает блок и бьёт на 34% сильнее.",
			requirements = { req("wins", 5, "Выиграть 5 боёв"), req("damage", 36000, "Нанести 36 000 урона") },
			skillReplacements = {
				[1] = { name = "Запал углей", description = "Усиливает следующую обычную атаку в коротком окне.", kind = "ChargeNextAttack", nextAttackMultiplier = 1.68, duration = 6, cooldown = 11, manaCost = 32 },
			},
			skillChanges = {
				[2] = { damageType = "Magical", multiplier = .86, cooldown = 20, manaCost = 48 },
			},
		},
	} },
}

function AspectData.GetHero(heroId)
	return AspectData.Heroes[heroId]
end

function AspectData.GetDefault(heroId)
	local hero = AspectData.GetHero(heroId)
	return hero and hero.default or nil
end

function AspectData.Get(heroId, aspectId)
	local hero = AspectData.GetHero(heroId)
	return hero and hero.aspects[aspectId] or nil
end

function AspectData.List(heroId)
	local hero = AspectData.GetHero(heroId)
	if not hero then return {} end
	local out = {}
	for id, data in hero.aspects do
		table.insert(out, { id = id, data = data })
	end
	table.sort(out, function(a, b)
		if a.id == b.id then return false end
		if a.id == hero.default then return true end
		if b.id == hero.default then return false end
		return a.data.name < b.data.name
	end)
	return out
end

function AspectData.IsUnlocked(heroId, aspectId, stats)
	local hero = AspectData.GetHero(heroId)
	local aspect = hero and hero.aspects[aspectId]
	if not aspect then return false end
	if aspectId == hero.default then return true end
	stats = stats or {}
	for _, requirement in aspect.requirements or {} do
		if (tonumber(stats[requirement.stat]) or 0) < requirement.need then
			return false
		end
	end
	return true
end

-- Copy a combat definition before applying an aspect so HeroData never mutates.
function AspectData.Apply(def, aspect)
	if not aspect then return def end
	local out = table.clone(def)
	out.skills = {}
	for index, source in def.skills or {} do
		local replacement = aspect.skillReplacements and aspect.skillReplacements[index]
		out.skills[index] = table.clone(replacement or source)
		for field, value in (aspect.skillChanges and aspect.skillChanges[index]) or {} do
			out.skills[index][field] = value
		end
	end
	out.ult = def.ult and table.clone(def.ult) or nil
	for field, value in aspect.ultChanges or {} do
		out.ult[field] = value
	end
	out.attackType = aspect.attackType or def.attackType
	out.innatePctMax = aspect.innatePctMax or def.innatePctMax
	out.innatePctMana = aspect.innatePctMana or def.innatePctMana
	if aspect.innate then
		out.innate = table.clone(def.innate or {})
		for field, value in aspect.innate do out.innate[field] = value end
	end
	out.aspectName = aspect.name
	out.aspectDescription = aspect.description
	out.combatAspect = aspect.combatAspect
	return out
end

return AspectData
