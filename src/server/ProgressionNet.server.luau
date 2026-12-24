-- Сетевой слой профиля: дерево резонанса, портал, команда. Клиент присылает только выбор, сервер всё проверяет.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ResonanceData = require(ReplicatedStorage.Shared.ResonanceData)
local ProfileStore = require(script.Parent.ProfileStore)
local Progression = require(script.Parent.Progression)
local TeamPresets = require(script.Parent.TeamPresets)
local QuestService = require(script.Parent.QuestService)
local PromoService = require(script.Parent.PromoService)
local ShopData = require(script.Parent.ShopData)
local Armory = require(script.Parent.ArmoryService)
local mineRandom = Random.new()
local MineAccess = require(script.Parent.MineAccess)
local Founder = require(script.Parent.FounderPass).live

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local function newRemote(class, name)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = Remotes
	return r
end

local GetProfile = newRemote("RemoteFunction", "GetProfile")
local ChooseNode = newRemote("RemoteFunction", "ChooseNode")
local ResetTree = newRemote("RemoteFunction", "ResetTree")
local OpenCapsule = newRemote("RemoteFunction", "OpenCapsule")
local SetTeam = newRemote("RemoteFunction", "SetTeam")

-- Preserve all return values while scheduling durability after accepted mutations.
local function mutated(player,...)
	local result=table.pack(...)
	if result[1] then ProfileStore.SaveSoon(player) end
	return table.unpack(result,1,result.n)
end

local lastCall = {}
local function throttled(player, key)
	local calls = lastCall[player]
	if not calls then calls = {}; lastCall[player] = calls end
	local now = os.clock()
	if calls[key] and now - calls[key] < 0.25 then
		return true
	end
	calls[key] = now
	return false
end

Players.PlayerRemoving:Connect(function(player)
	lastCall[player] = nil
end)

-- Во время боя и показа результатов состав, аспект и дерево должны соответствовать
-- зафиксированному набору героев. Чтение профиля остаётся доступным боевому HUD.
local function loadoutBusy(player, key)
	return player:GetAttribute("InMatch") == true or throttled(player, key)
end

local function snapshotFor(profile, player, at, access)
	local armory, changed = Armory.Snapshot(profile, at or workspace:GetServerTimeNow(),
		mineRandom, access or MineAccess.forPlayer(player))
	if changed then ProfileStore.SaveSoon(player) end
	local view = {
		level = profile.level,
		xp = profile.xp,
		xpToNext = Progression.XpToNext(profile.level),
		coins = profile.coins,
		essence = profile.essence,
		crystals = profile.crystals,
		armory = armory,
		shop = {
			essence = ShopData.RosterSwapEssence,
			productId = game.GameId ~= 0 and not player:GetAttribute("TemporaryStudioProfile")
				and ShopData.RosterSwapProductId or nil,
			founderPassId = Founder.id,
			packs = game.GameId ~= 0 and not player:GetAttribute("TemporaryStudioProfile") and ShopData.Packs or {},
		},
		roster = profile.roster,
		heroTypes = profile.heroTypes or {},
		heroAspects = profile.heroAspects or {},
		team = profile.team,
		teamPresets = profile.teamPresets or {},
		slots = Progression.SlotCount(profile.level),
		skins = profile.skins,
		capsules = profile.portal.capsules,
		portalPity = {
			sinceEpic = profile.portal.sinceEpic,
			sinceLegendary = profile.portal.sinceLegendary,
		},
		heroes = {},
	}
	for _, heroId in profile.roster do
		local count, wins = Progression.StarState(profile, heroId)
		view.heroes[heroId] = {
			firstStar = count > 0,
			starCount = count,
			starWins = wins,
			unlockedTiers = Progression.UnlockedTiers(profile, heroId),
			chosen = profile.heroes[heroId] and profile.heroes[heroId].chosen or {},
			itemBuild = profile.heroes[heroId] and profile.heroes[heroId].itemBuild or {},
			stats = profile.heroes[heroId] and profile.heroes[heroId].stats or {},
		}
	end
	return view
end

GetProfile.OnServerInvoke = function(player)
	local profile = ProfileStore.Get(player)
	return profile and snapshotFor(profile, player) or nil
end

newRemote("RemoteFunction", "Armory").OnServerInvoke = function(player, action, revision, hero, slot, kind, choice)
	if loadoutBusy(player,"armory") then return false,"busy" end
	local profile=ProfileStore.Get(player)
	if not profile then return false,"busy" end
	local now=workspace:GetServerTimeNow()
	local access=MineAccess.forPlayer(player)
	-- Commit cycle rollover even if the triggering action has an old revision.
	local before=profile.armory.revision
	local ok,reason=Armory.Change(profile,now,mineRandom,action,revision,hero,slot,kind,choice,access.vip)
	if not ok and before~=profile.armory.revision then ProfileStore.SaveSoon(player) end
	return mutated(player,ok,reason,snapshotFor(profile,player,now,access))
end

newRemote("RemoteFunction", "RedeemPromo").OnServerInvoke = function(player, code)
	if throttled(player, "promo") or player:GetAttribute("InMatch") == true then return false, "busy" end
	local profile = ProfileStore.Get(player)
	if not profile then return false, "busy" end
	return mutated(player, PromoService.Redeem(profile, code, os.time()))
end

ChooseNode.OnServerInvoke = function(player, heroId, tier, option)
	if loadoutBusy(player, "node") then return false, "busy" end
	local profile = ProfileStore.Get(player)
	if not profile or typeof(heroId) ~= "string" or typeof(tier) ~= "number" or typeof(option) ~= "number" then
		return false, "invalid"
	end
	return mutated(player, Progression.ChooseNode(profile, heroId, tier, option))
end

ResetTree.OnServerInvoke = function(player, heroId)
	if loadoutBusy(player, "reset") then return false, "busy" end
	local profile = ProfileStore.Get(player)
	if not profile or typeof(heroId) ~= "string" then
		return false, "invalid"
	end
	return mutated(player, Progression.ResetResonance(profile, heroId))
end

OpenCapsule.OnServerInvoke = function(player)
	local profile = ProfileStore.Get(player)
	if not profile or throttled(player, "capsule") then
		return false, "invalid"
	end
	local ok, result = Progression.OpenCapsule(profile)
	if ok then
		QuestService.Record(profile, "capsules_opened", 1, os.time())
		ProfileStore.SaveSoon(player)
	end
	return ok, result
end

newRemote("RemoteFunction", "GetQuests").OnServerInvoke = function(player)
	local profile = ProfileStore.Get(player)
	if not profile then
		return nil
	end
	return QuestService.List(profile, os.time())
end

newRemote("RemoteFunction", "ClaimQuest").OnServerInvoke = function(player, questId)
	local profile = ProfileStore.Get(player)
	if not profile or throttled(player, "quest") or typeof(questId) ~= "string" then
		return false, "invalid"
	end
	return mutated(player, QuestService.Claim(profile, questId, os.time()))
end

SetTeam.OnServerInvoke = function(player, heroIds)
	if loadoutBusy(player, "team") then return false, "busy" end
	local profile = ProfileStore.Get(player)
	if not profile or typeof(heroIds) ~= "table" then
		return false, "invalid"
	end
	return mutated(player, Progression.SetTeam(profile, heroIds))
end

newRemote("RemoteFunction", "TeamPreset").OnServerInvoke = function(player, action, slot)
	if loadoutBusy(player, "team") then return false, "busy" end
	local profile = ProfileStore.Get(player)
	if not profile then return false, "invalid" end
	return mutated(player, TeamPresets.Change(profile, action, slot))
end

newRemote("RemoteFunction", "ChooseStarters").OnServerInvoke = function(player, heroIds)
	if loadoutBusy(player, "starters") then return false, "busy" end
	local profile = ProfileStore.Get(player)
	if not profile or typeof(heroIds) ~= "table" then
		return false, "invalid"
	end
	return mutated(player, Progression.ChooseStarters(profile, heroIds))
end

newRemote("RemoteFunction", "SwapHero").OnServerInvoke = function(player, oldId, newId)
	if loadoutBusy(player, "swap") then return false, "busy" end
	local profile = ProfileStore.Get(player)
	if not profile or typeof(oldId) ~= "string" or typeof(newId) ~= "string" then
		return false, "invalid"
	end
	return mutated(player, Progression.SwapRosterHero(profile, oldId, newId))
end

newRemote("RemoteFunction", "SetHeroType").OnServerInvoke = function(player, heroId, attackType)
	if loadoutBusy(player, "heroType") then return false, "busy" end
	local profile = ProfileStore.Get(player)
	if not profile or typeof(heroId) ~= "string" or typeof(attackType) ~= "string" then
		return false, "invalid"
	end
	return mutated(player, Progression.SetHeroType(profile, heroId, attackType))
end

newRemote("RemoteFunction", "AscendHero").OnServerInvoke = function(player, heroId, rank, expectsBenefit)
	if throttled(player, "ascension") then return false, "busy" end
	return mutated(player, Founder.forge(player, ProfileStore.Get, heroId, rank, expectsBenefit))
end

newRemote("RemoteFunction", "SetItemBuild").OnServerInvoke = function(player, heroId, ids)
	if loadoutBusy(player, "itemBuild") then return false, "busy" end
	local profile = ProfileStore.Get(player)
	if not profile then return false, "busy" end
	return mutated(player, Progression.SetItemBuild(profile, heroId, ids))
end

newRemote("RemoteFunction", "SetHeroAspect").OnServerInvoke = function(player, heroId, aspectId)
	if loadoutBusy(player, "heroAspect") then return false, "busy" end
	local profile = ProfileStore.Get(player)
	if not profile or typeof(heroId) ~= "string" or typeof(aspectId) ~= "string" then
		return false, "invalid"
	end
	return mutated(player, Progression.SetHeroAspect(profile, heroId, aspectId))
end

-- Для клиента: дерево героя (только описание, без чисел баланса сервера)
newRemote("RemoteFunction", "GetTree").OnServerInvoke = function(player, heroId)
	if typeof(heroId) ~= "string" then
		return nil
	end
	local profile = ProfileStore.Get(player)
	local aspectId = profile and Progression.GetHeroAspect(profile, heroId)
	local tree = ResonanceData.GetTree(heroId, aspectId)
	local goals = ResonanceData.GetGoals(heroId, aspectId)
	local out = {}
	for tier, options in tree do
		out[tier] = {
			options = { options[1].name, options[2].name },
			goal = goals[tier],
		}
	end
	return out
end

