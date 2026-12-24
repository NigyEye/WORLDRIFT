-- Чистая логика профиля (без DataStore): уровни, XP, слоты, дерево резонанса, портал.
-- ProfileStore (отдельный модуль) только грузит и сохраняет таблицу профиля.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local HeroData = require(ReplicatedStorage.Shared.HeroData)
local AspectData = require(ReplicatedStorage.Shared.AspectData)
local ItemData = require(ReplicatedStorage.Shared.ItemData)
local ResonanceData = require(ReplicatedStorage.Shared.ResonanceData)
local P = require(ReplicatedStorage.Shared.ProgressionConfig)

local Armory = require(ReplicatedStorage.Shared.ArmoryData)
local Progression = {}
local heroState

function Progression.NewProfile(startRoster)
	return {
		level = 1,
		xp = 0,
		coins = 0,
		essence = 0,
		crystals = 0,
		armory = Armory.new(),
		roster = startRoster or {}, -- герои аккаунта; пусто = игрок ещё не выбрал стартовых героев
		heroTypes = {}, -- [heroId] = выбранный тип урона для героев с несколькими вариантами
		heroAspects = {}, -- [heroId] = выбранный открытый аспект
		mmr = 1000, -- скрытый рейтинг для подбора соперников (рейтинг покажем позже)
		team = {}, -- выбранные в бой, длина <= число слотов
		teamPresets = {}, -- строковые ключи для сохранения непоследовательных ячеек
		heroes = {}, -- [heroId] = { stats = {damage, counters, ults, wins}, chosen = { [tostring(tier)] = 1|2 } }
		skins = {},
		quests = {}, -- заполняется QuestService
		redeemedPromos = {},
		purchaseReceipts = {},
		portal = { capsules = 0, opened = 0, sinceEpic = 0, sinceLegendary = 0 },
	}
end

function Progression.GetHeroAspect(profile, heroId)
	local selected = profile.heroAspects and profile.heroAspects[heroId]
	local state = profile.heroes and profile.heroes[heroId]
	if selected and AspectData.IsUnlocked(heroId, selected, state and state.stats) then
		return selected
	end
	return AspectData.GetDefault(heroId)
end

function Progression.SetItemBuild(profile, heroId, ids)
	if type(heroId) ~= "string" or not HeroData[heroId] or not table.find(profile.roster, heroId) then
		return false, "hero_not_available"
	end
	if type(ids) ~= "table" then return false, "invalid_build" end
	local clean, count = {}, 0
	for slot, id in ids do
		if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > ItemData.Slots
			or type(id) ~= "string" or not ItemData.Items[id] or not ItemData.Items[id].recipe then
			return false, "invalid_build"
		end
		clean[slot] = id
		count += 1
	end
	for slot = 1, count do
		if not clean[slot] then return false, "invalid_build" end
	end
	heroState(profile, heroId).itemBuild = clean
	return true
end

-- Для личного сообщения при входе в матч берём только сборки своих бойцов.
function Progression.MatchBuilds(profile, units, player)
	local plans = {}
	for _, unit in units do
		if unit.owner == player then
			local state = profile.heroes[unit.heroId]
			local plan = state and state.itemBuild
			plans[unit.heroId] = {itemBuild = type(plan) == "table" and table.clone(plan) or {}}
		end
	end
	return plans
end

function Progression.SetHeroAspect(profile, heroId, aspectId)
	if not table.find(profile.roster, heroId) then
		return false, "hero_not_available"
	end
	local state = heroState(profile, heroId)
	if not AspectData.IsUnlocked(heroId, aspectId, state.stats) then
		return false, "aspect_locked"
	end
	profile.heroAspects = profile.heroAspects or {}
	profile.heroAspects[heroId] = aspectId
	return true
end

function Progression.SetHeroType(profile, heroId, attackType)
	if not table.find(profile.roster, heroId) then
		return false, "hero_not_available"
	end
	local def = HeroData[heroId]
	local choices = def and def.attackTypes or (def and { def.attackType })
	if not choices or not table.find(choices, attackType) then
		return false, "invalid_attack_type"
	end
	profile.heroTypes = profile.heroTypes or {}
	profile.heroTypes[heroId] = attackType
	return true
end

heroState = function(profile, heroId)
	local h = profile.heroes[heroId]
	if not h then
		h = { stats = { damage = 0, counters = 0, ults = 0, wins = 0 }, chosen = {} }
		profile.heroes[heroId] = h
	end
	if not h.starCount then
		h.starCount = h.firstStar and 1 or 0
		h.starWins = 0
	end
	return h
end

function Progression.StarState(profile, heroId)
	local h = heroState(profile, heroId)
	return h.starCount, h.starWins or 0
end

-- Уровень и XP ---------------------------------------------------------------

function Progression.XpToNext(level)
	return P.Xp.PerLevelBase + (level - 1) * P.Xp.PerLevelStep
end

-- Выходные считаются по UTC (суббота и воскресенье). nowTime: os.time()
function Progression.IsWeekend(nowTime)
	local wday = os.date("!*t", nowTime).wday -- 1 = воскресенье, 7 = суббота
	return wday == 1 or wday == 7
end

function Progression.AddXp(profile, amount)
	if profile.level >= P.Xp.MaxLevel then
		profile.xp = 0
		return 0
	end
	profile.xp += amount
	while profile.level < P.Xp.MaxLevel and profile.xp >= Progression.XpToNext(profile.level) do
		profile.xp -= Progression.XpToNext(profile.level)
		profile.level += 1
	end
	if profile.level >= P.Xp.MaxLevel then
		-- The remaining XP fills the bar; overflow past the final level is not credited.
		local credited = math.max(0, amount - profile.xp)
		profile.xp = 0
		return credited
	end
	return amount
end

function Progression.SlotCount(level)
	local n = 0
	for _, need in P.SlotLevels do
		if level >= need then
			n += 1
		end
	end
	return n
end

-- Команда ----------------------------------------------------------------------

function Progression.TrainingTeam(profile)
	local ids = {}
	for _, list in {profile.team, profile.roster} do
		for _, id in list do
			if #ids >= Config.TeamSize then return ids end
			if HeroData[id] and table.find(profile.roster, id) and not table.find(ids, id) then
				table.insert(ids, id)
			end
		end
	end
	return ids
end

function Progression.ValidateTeam(profile, heroIds)
	if typeof(heroIds) ~= "table" then return false, "invalid" end
	local length = #heroIds
	if length > Progression.SlotCount(profile.level) then
		return false, "too_many_heroes"
	end
	local seen, count = {}, 0
	for index, id in heroIds do
		if typeof(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > length then
			return false, "invalid"
		end
		if typeof(id) ~= "string" or not HeroData[id] or not table.find(profile.roster, id) or seen[id] then
			return false, "hero_not_available"
		end
		count += 1
		seen[id] = true
	end
	if count ~= length then return false, "invalid" end
	return true
end

function Progression.SetTeam(profile, heroIds)
	local ok, reason = Progression.ValidateTeam(profile, heroIds)
	if not ok then return false, reason end
	profile.team = table.clone(heroIds)
	return true
end

-- Замена героя в ростере аккаунта за эссенцию.
function Progression.SwapRosterHero(profile, oldId, newId)
	local idx = table.find(profile.roster, oldId)
	if not idx or not HeroData[newId] or table.find(profile.roster, newId) then
		return false, "invalid"
	end
	if profile.essence < P.RosterChangeEssence then
		return false, "not_enough_essence"
	end
	profile.essence -= P.RosterChangeEssence
	profile.roster[idx] = newId
	local teamIdx = table.find(profile.team, oldId)
	if teamIdx then
		table.remove(profile.team, teamIdx)
	end
	return true
end

-- Выбор стартовых героев при создании аккаунта (один раз).
function Progression.ChooseStarters(profile, heroIds)
	if #profile.roster > 0 then
		return false, "already_chosen"
	end
	if typeof(heroIds) ~= "table" or #heroIds ~= P.StartRosterSize then
		return false, "wrong_count"
	end
	local seen, roster = {}, {}
	for slot, id in heroIds do
		if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > P.StartRosterSize
			or typeof(id) ~= "string" or not HeroData[id] or seen[id] then
			return false, "invalid"
		end
		seen[id] = true
		roster[slot] = id
	end
	for slot = 1, P.StartRosterSize do
		if not roster[slot] then return false, "wrong_count" end
	end
	profile.roster = roster
	profile.team = { roster[1] }
	return true
end

-- Скрытый рейтинг (Elo). Меняется только в PvP.
function Progression.ApplyElo(pa, pb, aWon)
	local ra, rb = pa.mmr or 1000, pb.mmr or 1000
	local expectedA = 1 / (1 + 10 ^ ((rb - ra) / 400))
	local scoreA = aWon and 1 or 0
	local K = 24
	pa.mmr = math.max(0, math.floor(ra + K * (scoreA - expectedA) + 0.5))
	pb.mmr = math.max(0, math.floor(rb + K * ((1 - scoreA) - (1 - expectedA)) + 0.5))
end

-- Награды за матч -------------------------------------------------------------

-- stats героев в матче: { [heroId] = { damage = N, counters = N, ults = N } }
function Progression.GrantMatchRewards(profile, won, heroStats, nowTime, rng)
	rng = rng or Config.Rng
	local mult = won and 1 or P.Xp.LossMult
	if Progression.IsWeekend(nowTime) then
		mult *= P.Xp.WeekendMult
	end
	local xp = Progression.AddXp(profile, math.floor(P.Xp.WinBase * mult))
	local coins = won and P.Coins.WinBase or P.Coins.LossBase
	profile.coins += coins

	for heroId, s in heroStats or {} do
		local h = heroState(profile, heroId)
		for stat, value in s do
			if typeof(value) == "number" then
				h.stats[stat] = (h.stats[stat] or 0) + value
			end
		end
		if won then
			h.stats.wins += 1
		end
	end

	local capsule = rng:NextNumber() < P.Portal.DropChance
	if capsule then
		profile.portal.capsules += 1
	end
	return { xp = xp, coins = coins, capsule = capsule }
end

-- Дерево резонанса --------------------------------------------------------------

function Progression.UnlockedTiers(profile, heroId)
	local h = heroState(profile, heroId)
	local count = 0
	for tier in ResonanceData.GetGoals(heroId) do
		if ResonanceData.GoalMet(heroId, tier, h.stats) then
			count = tier
		else
			break
		end
	end
	return count
end

-- Сколько героев прокачано до максимума: выбраны узлы на всех ярусах дерева.
function Progression.MaxedHeroCount(profile)
	local count = 0
	for heroId, h in profile.heroes do
		local chosen = 0
		for _ in h.chosen do
			chosen += 1
		end
		if chosen >= #ResonanceData.GetTree(heroId) then
			count += 1
		end
	end
	return count
end

function Progression.ChooseNode(profile, heroId, tier, option)
	if typeof(heroId) ~= "string" or not table.find(profile.roster, heroId)
		or typeof(tier) ~= "number" or tier % 1 ~= 0 or tier < 1
		or typeof(option) ~= "number" or option % 1 ~= 0 or (option ~= 1 and option ~= 2)
	then
		return false, "invalid"
	end
	if tier > #ResonanceData.GetTree(heroId) then
		return false, "invalid_tier"
	end
	if tier > Progression.UnlockedTiers(profile, heroId) then
		return false, "tier_locked"
	end
	local h = heroState(profile, heroId)
	-- Открытые ярусы разрешено выбирать в любом порядке. В хранилище нужен словарь без дыр.
	local key = tostring(tier)
	if h.chosen[key] then
		return false, "already_chosen"
	end
	h.chosen[key] = option
	return true
end

-- Permanent mastery is recorded in the existing per-hero save, independent of respecs.
function Progression.Ascend(profile, heroId, requested, founder)
	if type(heroId) ~= "string" or not HeroData[heroId] or not table.find(profile.roster, heroId) then
		return false, "hero_not_available"
	end
	local state = heroState(profile, heroId)
	local goal = P.Stars[state.starCount + 1]
	if not goal then return false, "already_claimed" end
	if requested ~= state.starCount + 1 then return false,"stale_rank" end
	local cost = founder == true and 0 or goal.essence
	if profile.coins < goal.coins then return false,"not_enough_coins" end
	if profile.essence < cost then return false,"not_enough_essence" end
	profile.coins -= goal.coins
	profile.essence -= cost
	state.firstStar = true
	state.starCount += 1
	state.starWins = 0
	return true, state.starCount
end

function Progression.ResetResonance(profile, heroId)
	if typeof(heroId) ~= "string" or not table.find(profile.roster, heroId) then
		return false, "hero_not_available"
	end
	local h = heroState(profile, heroId)
	if next(h.chosen) == nil then
		return false, "tree_empty"
	end
	if profile.coins < ResonanceData.ResetCost then
		return false, "not_enough_coins"
	end
	profile.coins -= ResonanceData.ResetCost
	h.chosen = {}
	return true
end

-- Список выбранных узлов героя для Unit:SetResonance
function Progression.BuildNodes(profile, heroId)
	local tree = ResonanceData.GetTree(heroId, Progression.GetHeroAspect(profile, heroId))
	local h = heroState(profile, heroId)
	local nodes = {}
	-- Порядок применения модификаторов не должен зависеть от обхода словаря.
	for tier, choices in ipairs(tree) do
		local node = choices[h.chosen[tostring(tier)]]
		if node then
			table.insert(nodes, node)
		end
	end
	local a = profile.armory
	local kit = a and a.equipment[heroId]
	if kit then
		for _, slot in {"weapon", "armor"} do
			local kind = kit[slot]
			local item = kit.items[kind]
			if item and Armory.eligible(heroId,slot,kind) then
				table.insert(nodes, {name=Armory.name(item), stats=Armory.stats(slot,item,h.starCount), gear=slot, grade=item.grade})
			end
		end
	end
	if a and a.outfits[heroId] then
		table.insert(nodes,{name="Облик", outfit=a.outfits[heroId], stats={}})
	end
	local star = P.Stars[h.starCount]
	if star then
		table.insert(nodes, {name = "Вознесение", starCount = h.starCount, stats = {}})
	end
	return nodes
end

-- Портал -----------------------------------------------------------------------

local function pickRarity(rng, forced)
	if forced then
		return forced
	end
	local total = 0
	for _, r in P.Portal.Rarities do
		total += r.weight
	end
	local roll = rng:NextNumber() * total
	for _, r in P.Portal.Rarities do
		roll -= r.weight
		if roll < 0 then
			return r.id
		end
	end
	return "common"
end

-- Открыть капсулу. Гарантия: легендарный каждые PityLegendary, эпический или выше каждые PityEpic.
function Progression.OpenCapsule(profile, rng)
	rng = rng or Config.Rng
	local portal = profile.portal
	if portal.capsules <= 0 then
		return false, "no_capsules"
	end
	local forced = P.portalGuarantee(portal)
	portal.capsules -= 1
	portal.opened += 1
	portal.sinceEpic += 1
	portal.sinceLegendary += 1

	local rarity = pickRarity(rng, forced)
	if rarity == "legendary" then
		portal.sinceLegendary = 0
		portal.sinceEpic = 0
	elseif rarity == "epic" then
		portal.sinceEpic = 0
	end

	local pool = P.Portal.Skins[rarity]
	local skin = pool[math.floor(rng:NextNumber() * #pool) + 1]
	local duplicate = table.find(profile.skins, skin) ~= nil
	if not duplicate then
		table.insert(profile.skins, skin)
	else
		profile.essence += P.Portal.DuplicateEssence
	end
	return true, { skin = skin, rarity = rarity, duplicate = duplicate }
end

return Progression
