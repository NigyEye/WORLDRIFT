-- Сетевой слой. Сервер ничему не верит: клиент присылает только id, всё остальное проверяется.
-- Клиент -> сервер: SetTarget(unitId, enemyId), CastUlt(unitId), BuyItem(unitId, itemId, inventoryVersion)
-- Сервер -> клиент: Snapshot, MatchEvent, MatchStarted
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ItemData = require(ReplicatedStorage.Shared.ItemData)
local MatchRunner = require(script.Parent.MatchRunner)

local Remotes = Instance.new("Folder")
Remotes.Name = "Remotes"

local function newRemote(name)
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = Remotes
	return r
end

local SetTarget = newRemote("SetTarget")
local CastUlt = newRemote("CastUlt")
local CastSkill = newRemote("CastSkill")
local SetAutoSkills = newRemote("SetAutoSkills")
local Config = require(ReplicatedStorage.Shared.Config)
local Gap = Config.CommandGap
local BuyItem = newRemote("BuyItem")
local ItemPurchaseResult = newRemote("ItemPurchaseResult")
newRemote("Snapshot")
newRemote("MatchEvent")
newRemote("MatchStarted")
newRemote("MatchReward")
Remotes.Parent = ReplicatedStorage

-- Ограничение частоты вызовов от одного игрока
local lastCall = {}
local function allowed(player, key, minGap)
	local calls = lastCall[player]
	if not calls then calls = {}; lastCall[player] = calls end
	local now = os.clock()
	if calls[key] and now - calls[key] < minGap then
		return false
	end
	calls[key] = now
	return true
end

-- Возвращает match, unit только если юнит принадлежит игроку, жив и матч идёт
local function validId(id)
	return typeof(id) == "number" and id > 0 and id % 1 == 0
end

local function getOwnedUnit(player, unitId)
	if not validId(unitId) then
		return nil
	end
	local match = MatchRunner.GetMatch(player)
	if not match or match.ended or not match.started then
		return nil
	end
	local unit = match.byId[unitId]
	if unit and unit.owner == player and unit.alive then
		return match, unit
	end
	return nil
end

SetTarget.OnServerEvent:Connect(function(player, unitId, enemyId)
	if not allowed(player, "target", Gap.Target) or not validId(enemyId) then
		return
	end
	local match, unit = getOwnedUnit(player, unitId)
	if match then
		-- Один клик задаёт общую цель. Частота проверена один раз до обхода.
		match:SetSquadTarget(unit, match.byId[enemyId])
	end
end)

CastUlt.OnServerEvent:Connect(function(player, unitId)
	if not allowed(player, "ult", Gap.Ult) then
		return
	end
	local match, unit = getOwnedUnit(player, unitId)
	if match then
		match:CastUlt(unit)
	end
end)

CastSkill.OnServerEvent:Connect(function(player, unitId, skillIndex)
	if typeof(skillIndex) ~= "number" or skillIndex % 1 ~= 0 or skillIndex < 1 or skillIndex > 2 then return end
	if not allowed(player, "skill", Gap.Skill) then return end
	local match, unit = getOwnedUnit(player, unitId)
	if match then match:CastSkill(unit, skillIndex) end
end)

SetAutoSkills.OnServerEvent:Connect(function(player, enabled)
	if typeof(enabled) ~= "boolean" or not allowed(player, "auto", Config.AutoSkills.ToggleGap) then return end
	local match = MatchRunner.GetMatch(player)
	if match then match:SetAutoSkills(player, enabled) end
end)

BuyItem.OnServerEvent:Connect(function(player, unitId, itemId, inventoryVersion)
	if not allowed(player, "buy", Gap.Buy) or typeof(itemId) ~= "string" or not ItemData.Items[itemId]
		or typeof(inventoryVersion) ~= "number" or inventoryVersion < 0 or inventoryVersion % 1 ~= 0 then
		return
	end
	local match, unit = getOwnedUnit(player, unitId)
	if match then
		-- Один и тот же снимок не может дважды изменить рюкзак, даже при задержке сети.
		if inventoryVersion ~= unit.inventoryVersion then
			ItemPurchaseResult:FireClient(player, unitId, itemId, false, "inventory_changed")
			return
		end
		local ok, result = match:Buy(unit, itemId)
		ItemPurchaseResult:FireClient(player, unitId, itemId, ok, result)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastCall[player] = nil
end)
