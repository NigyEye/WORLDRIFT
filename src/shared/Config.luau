-- Все числа баланса в одном месте. Менять здесь, а не в логике.
local Config = {}

Config.DamageType = {
	Physical = "Physical", -- режется бронёй (формула как в Dota)
	Magical = "Magical", -- режется магическим сопротивлением
	Spiritual = "Spiritual", -- режется только духовным сопротивлением
	Pure = "Pure", -- не режется ничем (только множители вроде аспекта Махораги)
}

-- Генератор случайных чисел. В тестах подменяется заглушкой.
Config.Rng = Random.new()

Config.ArmorFactor = 0.06 -- Dota: снижение = 0.06*a / (1 + 0.06*a)
Config.MaxResist = 0.75
Config.TeamSize = 3
Config.LobbyPreload = { Assets = 8, SceneIdle = 15, SceneLimit = 45, FirstFrameLimit = 2, FirstFrameSamples = 5 }
-- Координаты центра между ладонями относительно груди. Углы указаны в градусах.
local function frame(x,y,z,pitch,yaw,roll)
	return CFrame.new(x,y,z)*CFrame.Angles(math.rad(pitch),math.rad(yaw),math.rad(roll))
end
Config.CastHands = {
	lotus_healer = {Gather=36, Spread=12, Curl=44},
	void_binder = {Gather=58, Spread=6, Curl=61},
	pale_wanderer = {Gather=45, Spread=9, Curl=52},
	PalmOffset = Vector3.new(0,-.275,.13),
	ThumbOffset = Vector3.new(0,-.145,0),
	ThumbFlex = .45,
	ChargeFraction = .64,
	FingerDelay = .045,
}

Config.PairedPose = {
	Spacing=.44, ElbowY=-.72, ElbowZ=.38, Breath=.04, Rate=1.65,
	storm_duelist={
		Rest=frame(.06,-.4,-1.15,-10,0,-51),
		Attack={frame(.29,-.18,-.99,-22,5,-29),frame(-.16,-.52,-1.19,-41,18,-87)},
		Reverse={frame(-.19,-.58,-1.11,-25,14,-99),frame(.18,.05,-1.24,-39,3,-47)},
		Skill1={frame(.04,-.55,-1,-15,0,-65),frame(.32,.23,-1,-18,0,-31)},
		Skill2={frame(.34,.08,-1.02,-23,0,-34),frame(-.15,-.27,-1.26,-40,26,-100)},
		Fork={frame(.08,-.43,-1,-7,0,-95),frame(.17,.18,-1.28,-47,6,-45)},
		BlockPressed={frame(.11,-.15,-1.08,-7,0,-56),frame(0,.15,-1.27,-12,0,-81)},
		Cutscene={frame(-.12,-.64,-.97,-11,6,-109),frame(.35,.34,-.99,-36,0,-34),frame(-.24,-.31,-1.17,-38,26,-96)},
	},
	soul_reaper={
		Rest=frame(.06,-.43,-1.12,-7,0,-61),
		Attack={frame(-.15,-.31,-1.07,-17,-9,-91),frame(.21,-.16,-1.36,-29,16,-56)},
		Skill1={frame(.23,.17,-1.09,-18,0,-38),frame(.14,-.61,-1.05,-6,9,-45)},
		Chain={frame(.2,-.44,-1.07,-6,0,-43),frame(.06,.13,-1.33,-16,13,-84)},
		Skill2={frame(.26,-.44,-.93,-12,4,-42),frame(-.18,.18,-1.27,-23,19,-102)},
		BlockPressed={frame(.05,-.36,-1.05,-5,0,-50),frame(.28,.06,-1.22,-9,0,-26)},
		Cutscene={frame(.21,-.46,-1.11,-12,0,-38),frame(.1,.49,-1.13,-13,0,-84),frame(-.19,-.37,-1.27,-30,18,-109)},
	},
}
Config.BattlePresentation = {
	GuardianScale = 1.45, GuardianGrowth = .19, RootHeight = 3.1,
	PreviewYaw = {ash_hunter = .47},
	ArenaSpacing = 640,
	ArenaThemes = {"Lotus", "Solstice"},
	MeshPreparation = {
		Batch = 2048, MaxFailures = 2,
		Packs = {
			{Name = "ArenaRockLodData", Count = 4},
			{Name = "CourtData", Count = 2},
			{Name = "RiverRockData", Count = 4},
			{Name = "SanctuaryData", Count = 1},
		},
	},
	Court = {
		BedSize = Vector3.new(96, .5, 51.4), BedCenter = Vector3.new(0, 3.10, 4.2),
		LipCount = 12, LipStep = 7.95, LipSize = Vector3.new(7.84,.50,5.08),
		LipCenter = Vector3.new(0,3.14,27.47),
	},
	CameraOffset = Vector3.new(0, 30, 67),
	CameraLookAt = Vector3.new(0, 7, 0),
	CameraVerticalFov = 43,
	CameraReferenceAspect = 1.4,
	CameraMaxFov = 75,
	FighterTeamOffset = 14,
	FighterLaneStagger = {-5.6, 0, 3.6}, -- Leave space for the shop on narrow displays.
	ClassicStanceYaw = 33,
	ClassicStanceRate = 14,
	ReadyPose = {
		Weight = .56, BreathRate = 1.35, BreathDegrees = .8,
		WristPitch = -.08, CasterPitch = -.12, WristSway = .045,
		WristYaw = .12, CasterYaw = 1.38, WristRoll = .065,
		ReleaseYaw = .82, ReleasePitch = -.28,
	},
	FighterLaneSpacing = 13,
	TeamOutlineTransparency = .62,
	TeamFillTransparency = 1,
	HitReaction = {
		MinHealthFraction = .012,
		HeavyHealthFraction = .20,
		MinLeanDegrees = 5,
		MaxLeanDegrees = 17,
		Windup = .065,
		Duration = .29,
		Weight = { mahoraga = .68, iron_warden = .72, lotus_healer = 1.12, ash_hunter = 1.08 },
	},
}
-- Beat time, shoulders, torso yaw/pitch/drop, wing spread/depth/roll, wheel pitch.
-- The last windup beat aligns with impact. Recovery times are local to recovery.
Config.GuardianAttackMotion = {
	ReleaseBeat = .75,
	Magical = {
		{
			{.40, Vector3.new(12, 12, 3), Vector3.new(10, -5, -4), 9, 2, .03, Vector3.new(.23, .05, 9), 4},
			{.75, Vector3.new(41, -11, 6), Vector3.new(15, 8, -8), -7, -3, .04, Vector3.new(.65, -.63, 24), 15},
			{1, Vector3.new(34, -9, 5), Vector3.new(12, 6, -7), -5, -2, .04, Vector3.new(.52, -.47, 17), 10},
		},
		{{.45, Vector3.new(14, -4, 2), Vector3.new(6, 3, -3), -2, 0, .02, Vector3.new(.27, -.19, 9), 5}},
	},
	Physical = {
		{
			{.43, Vector3.new(17, 10, 8), Vector3.new(-19, -18, -19), -18, 8, .14, Vector3.new(-.18, .34, -12), -7},
			{.75, Vector3.new(20, 8, 8), Vector3.new(17, -5, -11), -7, 0, .15, Vector3.new(-.10, .22, -6), -3},
			{1, Vector3.new(15, -4, -6), Vector3.new(63, 23, 14), 24, -12, .18, Vector3.new(.36, .34, 15), 11},
		},
		{{.32, Vector3.new(13, -4, -4), Vector3.new(31, 12, 9), 15, -7, .12, Vector3.new(.19, .23, 8), 6}},
	},
	Spiritual = {
		{
			{.42, Vector3.new(20, 12, -8), Vector3.new(27, -16, 10), 6, -3, 0, Vector3.new(-.14, -.11, -6), 13},
			{.75, Vector3.new(35, -8, 13), Vector3.new(46, 13, -11), -2, 2, -.09, Vector3.new(.39, -.22, 18), -19},
			{1, Vector3.new(51, -14, 14), Vector3.new(40, 12, -11), -8, 4, -.12, Vector3.new(.63, -.16, 28), -23},
		},
		{{.46, Vector3.new(24, -7, 7), Vector3.new(25, 7, -7), -4, 2, -.04, Vector3.new(.31, -.07, 15), -11}},
	},
}
Config.LotusBud = {
	Ward = {Color3.fromRGB(143, 98, 214), Color3.fromRGB(207, 165, 255)},
	Heal = {Color3.fromRGB(220, 75, 135), Color3.fromRGB(255, 171, 190)},
}

Config.ReaperEcho = {
	Duration = .34, Segments = 13, Radius = 2.45, Thickness = .22,
	Tint = Color3.fromRGB(91,248,201), Arc = 2.62, Tilt = .69, Sweep = 1.65,
	Opacity = .87, Drift = .69,
}

-- Визуальный отклик щита и короткая демонстрация парирования в зале.
Config.GuardianWardVisual = {
	Lifetime = 1.28, Open = .24, Fade = .45, Radius = 2.85,
	Height = 3.65, Panels = 9, Arc = math.rad(154), Rim = .085,
	Midnight = Color3.fromRGB(29,38,64), Brass = Color3.fromRGB(243,193,111),
	ParryLifetime = .46, PreviewBlock = .74, PreviewReply = .42, PreviewCharges = 5,
	PreviewPush = .84, PreviewApproach = 6.6, PreviewRecovery = .54,
}

Config.GuardianAttackVisual = {
	GroundOffset = 3.1,
	TargetHeight = .55,
	BladeSize = Vector3.new(.23, .42, 2.45),
	EchoRadius = .66,
	EchoHeight = 1.48,
	EchoThickness = .075,
	EchoDelay = .21,
	ImpactDuration = .29,
	ImpactCount = 5,
	ImpactSpread = 1.72,
	ChipSize = Vector3.new(.19, .14, .29),
	ChipColor = Color3.fromRGB(178, 138, 98),
	SweepSize = Vector3.new(.16, .40, 2.55),
}
Config.PlayerActivity = {
	WarnAfter = 45,
	ForfeitAfter = 70,
}
Config.PercentHpDamageCap = 0.08 -- процентный урон за один удар не больше 8% макс. ХП цели

Config.Stats = {
	BaseHp = 1220,
	HpPerFortitude = 28,
	BaseMana = 100,
	ManaPerArcanum = 9,
	ManaRegenPerSecond = 2,

	BaseAttack = 20,
	PhysicalAttackBonus = 14, -- У физического пути нет второй прибавки за Арканум или Сущность.
	AttackPerMight = 1.6,
	AttackPerArcanumIfMagical = 1.0,
	AttackPerEssenceIfSpiritual = 1.0,

	ArmorPerMight = 0.15,
	ArmorPerFortitude = 0.2,
	MagicResistPerArcanum = 0.004,
	MagicResistPerFortitude = 0.002,
	SpiritResistPerEssence = 0.006,

	BaseAttackInterval = 1.4,
	IntervalPerAgility = 0.012,
	MinAttackInterval = 0.35,
}

function Config.AttackDamage(might, arcanum, essence, attackType, bonus)
	local stats = Config.Stats
	local damage = stats.BaseAttack + might * stats.AttackPerMight + (bonus or 0)
	if attackType == "Physical" then
		damage += stats.PhysicalAttackBonus
	elseif attackType == "Magical" then
		damage += arcanum * stats.AttackPerArcanumIfMagical
	elseif attackType == "Spiritual" then
		damage += essence * stats.AttackPerEssenceIfSpiritual
	end
	return damage
end

-- Keep normal bonuses linear. Beyond the knee, every additional point
-- is worth less, and the final bound is approached but never exceeded.
Config.BattleCurve = {
	SpeedKnee = .5, SpeedSpan = .75, SlowLimit = .7,
	ChargeKnee = 2, ChargeSpan = 1.5, ReflectionCap = .8,
	GuardLimit = .95, WeaknessLimit = 3,
}
function Config.SoftBonus(value, knee, span)
	if value <= knee then return value end
	local over = value - knee
	return knee + span * (over / (span + over))
end
-- Один и тот же бюджет осколков расходуется на реально доступные цели.
-- Экран навыка и сервер используют эту же функцию.
function Config.SkillMultiplier(skill, targets)
	local base = skill.multiplier or 1
	if not skill.shards then return base end
	return base * skill.shards / math.clamp(targets or skill.shards, 1, skill.shards)
end

-- Только фиксированная часть волны может перейти на уцелевших.
-- Процентный урон всегда считается один раз от здоровья самой жертвы.
function Config.VolleyAmount(ult, targets)
	local n = math.clamp(targets or Config.TeamSize, 1, Config.TeamSize)
	local share = math.clamp(ult.concentration or 0, 0, 1)
	return (ult.amount or 0) * (1 + share * (Config.TeamSize - n) / n)
end

-- Сила одиночных оков зависит от числа живых противников в момент контакта.
function Config.DisarmDuration(ult, opponents)
	local additional = math.clamp((opponents or 1) - 1, 0, Config.TeamSize - 1)
	return ult.duration + (ult.extraBind or 0) * additional
end

function Config.AttackPeriod(agility, bonus)
	local curve, s = Config.BattleCurve, Config.Stats
	local speed = Config.SoftBonus(math.max(-curve.SlowLimit, bonus or 0), curve.SpeedKnee, curve.SpeedSpan)
	local delay = math.max(s.MinAttackInterval, s.BaseAttackInterval - agility * s.IntervalPerAgility)
	return math.max(s.MinAttackInterval, delay / (1 + speed))
end
function Config.Mitigation(target, kind, extra)
	local factor = 1
	if kind == "Physical" then
		local x = Config.ArmorFactor * target.armor
		factor = 1 - x / (1 + math.abs(x))
	elseif kind == "Magical" then
		factor = 1 - math.clamp(target.magicResist, 0, Config.MaxResist)
	elseif kind == "Spiritual" then
		factor = 1 - math.clamp(target.spiritualResist, 0, Config.MaxResist)
	else
		return 1
	end
	return factor * (1 - math.clamp(extra or 0, 0, Config.BattleCurve.GuardLimit))
end

-- Presentation and server use the same basic-attack timeline.
-- Профили обычных атак. Цвет, форма, траектория и длительность искр.
Config.StrikeStyles = {
	iron_warden = {kind="Quake", socket="RightHand", color=Color3.fromRGB(255,154,44), arc=0, size=.52, segments=11, burst=8, twist=0, decay=.23},
	storm_duelist = {kind="Bolt", socket="RightHand", color=Color3.fromRGB(87,192,255), arc=.22, size=.6, segments=12, burst=6, twist=-.42, decay=.16},
	pale_wanderer = {kind="Dusk", socket="RightHand", color=Color3.fromRGB(238,42,98), arc=1.6, size=.56, segments=8, burst=5, twist=.6, decay=.22},
	void_binder = {kind="Eclipse", socket="RightHand", color=Color3.fromRGB(178,84,255), arc=.75, size=1.34, segments=11, burst=9, twist=1.42, decay=.26},
	soul_reaper = {kind="Harvest", socket="Focus", color=Color3.fromRGB(94,255,194), arc=.44, size=.34, segments=12, burst=4, twist=.96, decay=.18},
	undead_king = {kind="Winter", socket="RightHand", color=Color3.fromRGB(78,232,255), arc=1.18, size=.68, segments=5, burst=6, twist=0, decay=.24},
}

Config.AttackTiming = {
	DurationFraction = .9,
	MinDuration = .2,
	MaxDuration = .9,
	ReleaseFraction = .58,
	ImpactFraction = .82,
}

-- Active spell effects use their own contact delays; damage/heal values stay in HeroData.
Config.AshfallVisual = {
	ReleaseFraction = .58,
	FlightFraction = .22,
	ArcHeight = 12,
}

Config.SkillTiming = {
	InstantDuration = .6,
	DefaultImpact = .5,
	MinDuration = .2,
	ImpactByKind = {
		Astral = 0,
		ParryStrike = .14,
		ShieldSelf = .25, AdaptiveShield = .25, ShieldTeam = .32,
		HealTeam = .18, HealOverTime = .45,
		ChargeNextAttack = .35,
		Strike = .45, DrainStrike = .4, DisarmStrike = .5,
		ManaBurn = .55, MarkStrike = .68, DamageAll = .68,
	},
}

-- Стойка набирается от подходящих попаданий, разбивается от трёх парирований.
-- BlockWindow из старых сохранений по-прежнему измеряется в секундах.
Config.Block = {
	Charges = 3, BreakTime = 5, QuietTime = 4.5, RechargeStep = 2,
	InitialFocus = .10, BaseGain = .39, MinGain = .31, MaxGain = .64,
	BaselineInterval = 1.2, TempoWeight = .12, WindowWeight = 1.5,
	CounterGain = .17, ContactGap = .32,
	BlockedCooldownMult = 1.15, -- откат атаки врага после блока
	CounteredCooldownMult = 1.2, -- откат атаки врага после контратаки
	ClashStun = 2.0, -- оглушение ТОГО, чью контратаку отбили (сама контратака не оглушает, защита оглушает)
}

Config.Lifesteal = {
	PerArcanum = 0.012, -- ваши числа: Арканум 1.2%, Мощь 0.85% за единицу
	PerMight = 0.0085,
	Cap = 0.6,
}

-- Астрал: предмет «Астральный покров» (срабатывает на удар сам) или способность героя (нажать заранее).
-- Эффект один: следующий удар уходит в пустоту, владелец неуязвим и не бьёт, теряя ХП каждую секунду.
Config.Astral = {
	DrainPerSecond = 0.0225, -- 2.25% макс. ХП в секунду
	Duration = 2.5, -- сколько длится астрал
	ItemCooldown = 25, -- откат после срабатывания
	ArmWindow = 0.8, -- у героя: сколько секунд после нажатия астрал ждёт удар
	CanKill = false, -- может ли астрал убить владельца
}

Config.Adaptation = {
	DecayTime = 8, -- сек без урона этого типа и стаки сбрасываются
	MaxStacks = 12,
	ChancePerStack = 0.01, -- 1% за стак
	MaxChance = 0.12,
	FullDuration = 5, -- сек полного иммунитета к конкретному умению
	UltFullDuration = 4.5, -- полная адаптация на время ультимейта, кроме чистого урона
	Counter = { Magical = 1.70, Physical = 1.15, Spiritual = .88 },
	ShieldKnee = 5, ShieldSpan = 6,
	Aspects = {
		Defense = {
			ResistPerStack = 0.06,
			ResistCap = 0.52,
			ShieldOnFull = 0.12, -- щит 12% макс. ХП при полной адаптации
			CounterBonus = 1.0,
		},
		Damage = {
			ResistPerStack = 0.031,
			ResistCap = 0.17,
			DamagePerStack = 0.017,
			DamageCap = 0.20,
			CounterBonus = 1.0,
		},
		Spirit = {
			-- адаптации нет. Режет магический и духовный урон, а физический и чистый получает больше.
			SpiritFortitude = { Base = 0.47, Max = 0.75, PerEssence = 0.0025, PhysPureTaken = 1.15 },
			CounterBonus = 0.32,
		},
	},
}

Config.Gold = {
	Start = 330,
	PerSecond = 18,
	PerDamage = 0.025, -- золото боя за нанесённый урон
}

-- A common server start gives clients time to assemble the arena.
Config.MatchWarmup = 3
Config.CommandGap = { Target = .05, Ult = .2, Skill = .12, Buy = .2 }
Config.ResultsSeconds = 6

-- Тактика ботов для тренировочных матчей. Сила растёт вместе со скрытым MMR.
Config.BotAI = {
	BaseSkill = 0.62,
	SkillPerMmr = 0.00012,
	MinSkill = 0.5,
	MaxSkill = 0.9,
	ThinkInterval = 0.2,
	SkillOpening = 2.4,
	DuelReserveDelay = 9,
	DuelAoEAfter = 9,
	SkillSpacing = 2.8,
	PracticeSpacing = 5,
	SkillHealBelow = .87,
	EvadeBelow = .38,
	LowManaFraction = .12,
	SkillPriority = {Counter = 5, Rescue = 4, Control = 3, Setup = 2, Damage = 1},
	UltMinEnemies = 2,
	UltMinCombatTime = 6,
	UltDamageTargetHp = 0.45,
	UltHealAllyHp = 0.72,
	UltSingleTargetHp = 0.68,
	DisarmFullWeightHp = 0.5, -- ниже половины здоровья ценность долгого контроля падает
	SecondSideFirstChance = 0.5,
	BuyHealHp = 0.55,
	BuyThinkInterval = 1.0,
}

-- Против затягивания боя: после StartAt все получают растущий чистый урон.
Config.SuddenDeath = {
	StartAt = 240,
	PctPerSecond = 0.004, -- от макс. ХП в секунду
	RampSeconds = 30, -- каждые 30 сек урон удваивается
}

Config.CompactLobby = {
	WidthThreshold = 640,
	HeightThreshold = 580,
	Margin = 16,
	MaxMenuWidth = 344,
	TitleTop = 55,
	TitleHeight = 32,
	TitleTextSize = 25,
	MenuTop = 96,
	RowHeight = 46,
	Gap = 8,
	TeamHeight = 44,
	PlayTextSize = 17,
	ProfileWidth = 132,
	QueueWidth = 330,
	QueueHeight = 48,
	Account = {
		ActionHeight = 44,
		ColumnGap = 12,
		ProfileCanvasHeight = 246,
		ShopCanvasHeight = 234,
		PortalCanvasHeight = 266,
		PortalGate = 117,
	},
	Resonance = {
		TargetHeight = 44,
		SelectorGap = 8,
		Edge = 12,
		RowHeight = 80,
		FirstRow = 10,
		NodeFraction = 0.39,
		FooterSpace = 72,
	},
	Heroes = {
		MaxWidth = 900,
		VerticalReserve = 80,
		TargetHeight = 44,
		ColumnGap = 10,
		ListFraction = 0.28,
		PreviewFraction = 0.25,
	},
	Starter = {
		MaxWidth = 900,
		VerticalReserve = 72,
		Inset = 12,
		Gap = 8,
		HeaderHeight = 46,
		TargetHeight = 44,
		CardTextSize = 14,
		PreviewToggleWidth = 72,
		ConfirmWidth = 220,
		WideFooterWidth = 620,
		PortraitWidth = 500,
		PortraitCardHeight = 62,
	},
	Quests = {
		MaxWidth = 720,
		VerticalReserve = 86,
		TabHeight = 44,
		TabGap = 6,
		MinCardHeight = 74,
		CardPadding = 8,
		CardGap = 5,
		ActionWidth = 110,
		ActionHeight = 44,
		TitleSize = 17,
		DetailSize = 13,
	},
}

Config.AutoSkills = {
	ThinkInterval = 0.25,
	HealBelow = 0.85,
	ToggleGap = 0.15,
}

return Config
