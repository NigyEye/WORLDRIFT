-- Общая статическая геометрия живёт ровно столько, сколько текущий сервер.
-- Физика, выбор темы и размещение бойцов от этой подготовки не зависят.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local shared = ReplicatedStorage:WaitForChild("Shared")
local bake = require(shared.StaticSceneMesh).bake
local settings = require(shared.Config).BattlePresentation.MeshPreparation
local sources = StarterPlayer:WaitForChild("StarterPlayerScripts")
local bank = Instance.new("Folder")
bank.Name = "ArenaMeshes"
bank.Parent = ReplicatedStorage

local failures = 0
for _, pack in settings.Packs do
	local data = sources:FindFirstChild(pack.Name)
	for index = 1, pack.Count do
		local source = data and data:FindFirstChild("Rock" .. index)
		local ok, template = pcall(bake,source,settings.Batch)
		if ok then
			template.Name = pack.Name .. "_" .. index
			template.Parent = bank
		else
			failures += 1
			if failures == 1 then warn("[ArenaAssets]", pack.Name, index, template) end
			-- Не повторять один и тот же отказ платформы на каждом наборе.
			if failures >= settings.MaxFailures then break end
		end
		task.wait()
	end
	if failures >= settings.MaxFailures then break end
end
bank:SetAttribute("Failures",failures)
bank:SetAttribute("Ready",true)
