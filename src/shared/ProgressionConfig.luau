local ProgressionConfig = {}

-- Ковка даёт только украшения. Пропуск основателя заменяет эссенцию.
ProgressionConfig.Stars = {
	{ coins = 150, essence = 5, color = Color3.fromRGB(57,158,255) },
	{ coins = 350, essence = 12, color = Color3.fromRGB(184,106,255) },
	{ coins = 700, essence = 25, color = Color3.fromRGB(255,190,53) },
}

-- Каждая звезда сохраняет цвет предыдущих украшений. Ключи совпадают с деталями ClassicHeroRig.
local function accent(name, hex, ...)
	return {name=name, color=Color3.fromHex(hex), pieces={...}}
end
ProgressionConfig.StarAccents = {
	ash_hunter = {
		accent("Тлеющие угли","ff7444","Ember"),
		accent("Огненная кайма","ffac55","Piping"),
		accent("Крылья феникса","ffdc86","Streak","Tassel"),
	},
	iron_warden = {
		accent("Сердце бастиона","5cdad7","Heart"),
		accent("Крылья стража","86bcec","Wing"),
		accent("Солнечный гребень","ffe29c","Crest","Sun"),
	},
	lotus_healer = {
		accent("Нефритовый кулон","62f2c2","Pendant"),
		accent("Лунная вышивка","a4e7ef","Embroidery"),
		accent("Цветение лотоса","ffaacb","Petal","Pollen"),
	},
	storm_duelist = {
		accent("Руны разряда","41dce5","Rune"),
		accent("Грозовые искры","87acff","Spark","Flash"),
		accent("Печать бури","c5efff","StormSeal","Sigil","FinTip"),
	},
	soul_reaper = {
		accent("Камень душ","61e4cf","SoulStone"),
		accent("Призрачный взгляд","bb8cff","SoulEye"),
		accent("Лунный серп","a4f6e8","Crescent","EchoRod"),
	},
	pale_wanderer = {
		accent("Живой гранат","ff586f","Garnet"),
		accent("Алые манжеты","ff8a86","CuffTrim"),
		accent("Шаг сквозь сумрак","e7bbff","BootRim","Braid"),
	},
	void_binder = {
		accent("Печать бездны","8090ff","SealLight"),
		accent("Орбиты пустоты","c68bff","Orbit"),
		accent("Венец затмения","a7ebff","CrownTip","Diadem"),
	},
	mahoraga = {
		accent("Пульс перемен","ff9661","Pulse"),
		accent("Звенья адаптации","ffe085","SpinalLock","Clasp"),
		accent("Сияние колеса","fff0ba","Halo","WingL","WingR","Crest"),
	},
	undead_king = {
		accent("Печать инея","64bdff","FrostSeal"),
		accent("Ледяная поступь","94e5ff","RoyalGreave","CapeTrim"),
		accent("Корона вечной зимы","cbf9ff","CrownShard","Circlet"),
	},
}
ProgressionConfig.StarFinish = {
	TrimWidth = .18, TrimTint = .86, MetalTint = .48,
	LightRange = 4, LightBase = .28, LightStep = .13, Pulse = .08, Speed = 2,
}

-- Опыт аккаунта: победа 1x, поражение 0.5x, выходные (сб/вс) x1.5
ProgressionConfig.Xp = {
	WinBase = 100,
	LossMult = 0.5,
	WeekendMult = 1.5,
	PerLevelBase = 200, -- опыта до следующего уровня: PerLevelBase + (level - 1) * PerLevelStep
	PerLevelStep = 60,
	MaxLevel = 60,
}

-- Слоты команды: 1 герой, 2 с 15 уровня, 3 с 20 уровня
ProgressionConfig.SlotLevels = { 1, 15, 20 }
ProgressionConfig.TeamPresetCount = 3

-- Монеты (открытие и сброс дерева) и эссенция (смена героев, с промо и редко с квестов)
ProgressionConfig.Coins = { WinBase = 60, LossBase = 30 }
ProgressionConfig.RosterChangeEssence = 100
ProgressionConfig.StartRosterSize = 3 -- сколько героев игрок выбирает при создании аккаунта

-- Портал: шанс получить капсулу за матч очень мал
ProgressionConfig.Portal = {
	DropChance = 0.03,
	Rarities = {
		{ id = "common", name = "Обычный", weight = 70 },
		{ id = "rare", name = "Редкий", weight = 22 },
		{ id = "epic", name = "Эпический", weight = 7 },
		{ id = "legendary", name = "Легендарный", weight = 1 },
	},
	PityLegendary = 60, -- гарантия легендарного на 60-м открытии
	PityEpic = 15, -- гарантия эпического не ниже на 15-м открытии
	DuplicateEssence = 20,
	Skins = {
		common = { "skin_ash_cloak", "skin_pale_veil", "skin_iron_dust" },
		rare = { "skin_lotus_moon", "skin_storm_blue", "skin_void_ring" },
		epic = { "skin_mahoraga_eclipse", "skin_reaper_crimson" },
		legendary = { "skin_wanderer_astral_king" },
	},
	SkinNames = {
		skin_ash_cloak = "Пепельный плащ",
		skin_pale_veil = "Бледная вуаль",
		skin_iron_dust = "Железная пыль",
		skin_lotus_moon = "Лунный лотос",
		skin_storm_blue = "Синяя буря",
		skin_void_ring = "Кольцо пустоты",
		skin_mahoraga_eclipse = "Затмение Махораги",
		skin_reaper_crimson = "Багровый жнец",
		skin_wanderer_astral_king = "Астральный король",
	},
}

-- ЗАМЕТКА: шансы обязательно показывайте игроку в интерфейсе портала (требование Roblox для платных случайных предметов).

-- Evaluate the next capsule before any counters move. The UI and server
-- must agree on both the boundary and the priority of simultaneous guarantees.
function ProgressionConfig.portalGuarantee(progress)
	local P=ProgressionConfig.Portal
	if (progress.sinceLegendary or 0)+1>=P.PityLegendary then return "legendary" end
	if (progress.sinceEpic or 0)+1>=P.PityEpic then return "epic" end
	return nil
end

return ProgressionConfig
