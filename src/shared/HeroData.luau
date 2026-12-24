-- 9 героев первого обновления. Имена и вселенные временные: замените на свои.
-- attributes: Might (Мощь), Arcanum (Арканум), Essence (Сущность), Fortitude (Стойкость), Agility (Проворство)
-- ult: способность-кастсцена. kind: DisarmSingle | DisarmAll | DamageAll | HealAll | Custom
local HeroData = {
	mahoraga = {
		name = "Махорага",
		role = "Адаптер",
		attackType = "Magical",
		attackTypes = { "Physical", "Magical", "Spiritual" },
		skills = {
			{ name = "Круг приспособления", description = "Создаёт щит. Каждый накопленный заряд адаптации увеличивает его прочность.", kind = "AdaptiveShield", cooldown = 18, manaCost = 45, maxHp = 0.12, perStack = 0.015 },
			{ name = "Ответная грань", description = "Доступна 1,25 с после успешного парирования; отвечает усиленным ударом.", kind = "ParryStrike", cooldown = 12, manaCost = 35, multiplier = 1.4, parryWindow = 1.25 },
		},
		attributes = { Might = 14, Arcanum = 21, Essence = 14, Fortitude = 19, Agility = 12 },
		reflect = 0.05, -- отражает 5% входящего урона
		aspects = { "Defense", "Damage", "Spirit" },
		defaultAspect = "Damage",
		ult = { id = "wheel_closes", name = "Замыкание колеса", sceneTime = 3.5, cooldown = 70, manaCost = 120, kind = "Custom" },
	},
	pale_wanderer = {
		name = "Бледный Странник",
		role = "Вампир",
		attackType = "Physical",
		skills = {
			{ name = "Алый след", description = "Удар по цели восстанавливает часть здоровья от нанесённого урона.", kind = "DrainStrike", cooldown = 10, manaCost = 30, multiplier = 1.7, heal = 0.65 },
			{ name = "Шаг сквозь сумрак", description = "На короткое время уходит из-под прицела и теряет возможность атаковать.", kind = "Astral", cooldown = 24, manaCost = 55 },
		},
		attributes = { Might = 17, Arcanum = 20, Essence = 18, Fortitude = 23, Agility = 22 },
		aspects = { "Default" },
		defaultAspect = "Default",
		ult = { id = "endless_night", name = "Бесконечная ночь", sceneTime = 3, cooldown = 90, manaCost = 150, kind = "DisarmSingle", duration = 11 },
	},
	undead_king = {
		name = "Король нежити", role = "Владыка", attackType = "Spiritual",
		skills = {
			{ name = "Ледяная дань", description = "Забирает жизненную силу цели и возвращает 40% урона в виде здоровья.", kind = "DrainStrike", cooldown = 15, manaCost = 31, multiplier = 1.18, heal = .4 },
			{ name = "Цепи зимы", description = "Печать льда лишает цель возможности атаковать на 2 секунды.", kind = "DisarmStrike", cooldown = 18, manaCost = 48, multiplier = 1.08, duration = 2 },
		},
		attributes = { Might = 14, Arcanum = 21, Essence = 28, Fortitude = 28, Agility = 10 },
		innate = { cycle = 3, frostShield = .035, shieldCap = .105 },
		aspects = { "Default" }, defaultAspect = "Default",
		ult = { id = "winter_court", name = "Двор вечной зимы", sceneTime = 3.2, cooldown = 82, manaCost = 115, kind = "DamageAll", damageType = "Spiritual", amount = 110, pctMax = .045 },
	},
	iron_warden = {
		name = "Железный страж",
		role = "Танк",
		attackType = "Physical",
		skills = {
			{ name = "Стойка бастиона", description = "Даёт каждому живому союзнику щит от его максимального здоровья.", kind = "ShieldTeam", cooldown = 20, manaCost = 55, maxHp = 0.09 },
			{ name = "Железный натиск", description = "Мощный удар, который сбивает темп противника.", kind = "DisarmStrike", cooldown = 16, manaCost = 47, multiplier = 1.38, duration = 2.5 },
		},
		attributes = { Might = 26, Arcanum = 8, Essence = 12, Fortitude = 33, Agility = 10 },
		aspects = { "Default" },
		defaultAspect = "Default",
		ult = { id = "iron_verdict", name = "Железный приговор", sceneTime = 3, cooldown = 80, manaCost = 100, kind = "DisarmAll", duration = 3.55 },
	},
	storm_duelist = {
		name = "Дуэлянт бури",
		role = "Керри",
		attackType = "Physical",
		innate = { attackCycle = 4 },
		skills = {
			{ name = "Разгон грозы", description = "Заряжает следующую обычную атаку. Если герой не успеет ударить до конца действия заряда, тот рассеется.", kind = "ChargeNextAttack", cooldown = 8, manaCost = 24, nextAttackMultiplier = 1.7, duration = 8 },
			{ name = "Рассекающий шквал", description = "Наносит усиленный удар по выбранной цели.", kind = "Strike", cooldown = 11, manaCost = 21, multiplier = 3.05 },
		},
		attributes = { Might = 31, Arcanum = 10, Essence = 8, Fortitude = 24, Agility = 38 },
		aspects = { "Default" },
		defaultAspect = "Default",
		ult = { id = "tempest_cut", name = "Разрез бури", sceneTime = 3, cooldown = 75, manaCost = 110, kind = "DamageAll", damageType = "Physical", amount = 116, concentration = .40, pctMax = 0.04 },
	},
	soul_reaper = {
		name = "Жнец душ",
		role = "Охотник за ХП",
		attackType = "Spiritual",
		skills = {
			{ name = "Клеймо души", description = "Бьёт духовным уроном и добавляет долю максимального здоровья цели.", kind = "Strike", cooldown = 12, manaCost = 34, multiplier = 1.20, pctMax = 0.012, damageType = "Spiritual" },
			{ name = "Сбор эха", description = "Сжигает часть текущей маны противника и добавляет её к урону.", kind = "ManaBurn", cooldown = 18, manaCost = 35, multiplier = 0.75, pctMana = 0.14, damageType = "Spiritual" },
		},
		attributes = { Might = 14, Arcanum = 12, Essence = 34, Fortitude = 18, Agility = 16 },
		innatePctMax = 0.025, -- каждый удар срезает 2.5% макс. ХП цели (процентный урон)
		aspects = { "Default" },
		defaultAspect = "Default",
		ult = { id = "harvest", name = "Жатва душ", sceneTime = 3.5, cooldown = 85, manaCost = 140, kind = "DamageAll", damageType = "Spiritual", amount = 54, concentration = 1, pctMax = .0375 },
	},
	lotus_healer = {
		name = "Лотосная целительница",
		role = "Саппорт",
		innate = { auraHpPerSecond = .003 },
		attackType = "Magical",
		skills = {
			{ name = "Лепестковый оберег", description = "Прикрывает живых союзников. Лепестки, оставшиеся без союзника, устремляются во врага.", kind = "ShieldTeam", cooldown = 17, manaCost = 42, maxHp = .062, sparePetal = 1.36 },
			{ name = "Тихое цветение", description = "За 4 секунды восстанавливает здоровье всей команде небольшими импульсами.", kind = "HealOverTime", cooldown = 22, manaCost = 60, maxHp = 0.12, duration = 4, tickInterval = 1 },
		},
		attributes = { Might = 8, Arcanum = 34, Essence = 20, Fortitude = 20, Agility = 16 },
		aspects = { "Support" },
		defaultAspect = "Support",
		ult = { id = "lotus_bloom", name = "Лотосовый расцвет", sceneTime = 3, cooldown = 80, manaCost = 130, kind = "HealAll", pctMaxHp = .25 },
	},
	void_binder = {
		name = "Связующий пустоты",
		role = "Инициатор",
		attackType = "Magical",
		skills = {
			{ name = "Узел бездны", description = "Связывает цель и мешает ей подготовить следующий удар.", kind = "DisarmStrike", cooldown = 17, manaCost = 50, multiplier = 0.9, duration = 2 },
			{ name = "Поглощение искры", description = "Сжигает часть текущей маны противника и добавляет её к урону.", kind = "ManaBurn", cooldown = 14, manaCost = 38, multiplier = 1.32, pctMana = 0.10, damageType = "Magical" },
		},
		attributes = { Might = 10, Arcanum = 36, Essence = 16, Fortitude = 18, Agility = 14 },
		innatePctMana = 0.04, -- удар сжигает 4% маны цели и добавляет это к урону
		aspects = { "Default" },
		defaultAspect = "Default",
		ult = { id = "binding_void", name = "Оковы пустоты", sceneTime = 3, cooldown = 90, manaCost = 140, kind = "DisarmSingle", duration = 4.5, extraBind = 3.5, multiplier = 1.65, damageType = "Magical" },
	},
	ash_hunter = {
		name = "Охотник пепла",
		role = "Керри",
		attackType = "Physical",
		attackDelivery = "Projectile",
		innate = { focusCycle = 4, focusBonus = 1.34 },
		skills = {
			{ name = "Пепельная метка", description = "Удар помечает врага: следующие 3 попадания по нему сильнее на 16%.", kind = "MarkStrike", delivery = "Projectile", cooldown = 10, manaCost = 26, multiplier = 1.43, markMultiplier = 1.16, markHits = 3, markDuration = 12, damageType = "Physical" },
			{ name = "Обвал углей", description = "Три огненных осколка делят силу между доступными врагами. Оставшийся в одиночку враг принимает весь залп.", kind = "DamageAll", delivery = "Projectile", cooldown = 18, manaCost = 46, multiplier = .70, shards = 3, damageType = "Physical" },
		},
		attributes = { Might = 36, Arcanum = 8, Essence = 8, Fortitude = 21, Agility = 24 },
		aspects = { "Default" },
		defaultAspect = "Default",
		ult = { id = "ashfall", name = "Пеплопад", sceneTime = 3, cooldown = 85, manaCost = 120, kind = "DisarmAll", duration = 3.7 },
	},
}

return HeroData
