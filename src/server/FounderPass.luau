-- Атрибут нужен только для отображения цены. Перед списанием заново спрашиваем Roblox.
local Players = game:GetService("Players")
local Marketplace = game:GetService("MarketplaceService")
local ShopData = require(script.Parent.ShopData)
local Progression = require(script.Parent.Progression)
local FounderPass = {}

function FounderPass.new(passId, marketplace, players)
	local current = setmetatable({}, {__mode = "k"})
	local forging = setmetatable({}, {__mode = "k"})
	local service = {id = passId}

	function service.check(player)
		if not passId then return false end
		local request = {}
		current[player] = request
		local ok, owns = pcall(marketplace.UserOwnsGamePassAsync, marketplace, player.UserId, passId)
		-- Более свежая проверка после покупки имеет приоритет над ответом при входе.
		if current[player] ~= request or player.Parent ~= players then return nil end
		current[player] = nil
		if not ok or type(owns) ~= "boolean" then return nil end
		player:SetAttribute("FounderPassOwned", owns)
		return owns
	end

	function service.forge(player, getProfile, heroId, rank, expectsBenefit)
		if forging[player] or player:GetAttribute("InMatch") then return false, "busy" end
		local profile = getProfile(player)
		if not profile then return false, "unavailable" end
		if type(heroId) ~= "string" or type(rank) ~= "number" or not table.find(profile.roster, heroId) then
			return false, "invalid"
		end
		-- Пока вкладка ждёт цену, списывать можно только уже показанные монеты.
		local allowEssence = expectsBenefit ~= true and player:GetAttribute("FounderPassOwned") ~= true
			and (not passId or expectsBenefit == false)
		forging[player] = true
		local owns = service.check(player)
		forging[player] = nil
		if owns == nil then return false, "pass_unavailable" end
		if player.Parent ~= players or player:GetAttribute("InMatch") or getProfile(player) ~= profile then
			return false, "busy"
		end
		if not allowEssence and not owns then return false, "price_changed" end
		local ok, result = Progression.Ascend(profile, heroId, rank, owns)
		if not ok then return false, result end
		return true, result, profile.coins, profile.essence
	end
	return service
end

local enabled = game.GameId ~= 0 and not game:GetService("RunService"):IsStudio()
FounderPass.live = FounderPass.new(enabled and ShopData.FounderPassId or nil, Marketplace, Players)
return FounderPass
