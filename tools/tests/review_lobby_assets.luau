-- Запустить на клиенте в Studio после появления лобби. Сравниваем адреса,
-- а не количество экземпляров, которое зависит от погоды и устройства.
local player = game.Players.LocalPlayer
assert(game:GetService("RunService"):IsStudio() and player)
local provider = game:GetService("ContentProvider")
local preloader = require(player.PlayerScripts.AssetPreloader)
local scene, gui = workspace.LobbyScene, player.PlayerGui.Lobby
local requests = preloader.sceneInstances(scene, gui)

local function measure(list)
	local seen, callbacks, count = {}, 0, 0
	provider:PreloadAsync(list, function(id, status)
		callbacks += 1
		if not seen[id] then count += 1 end
		seen[id] = status.Name
	end)
	return seen, callbacks, count
end

local full, before, total = measure({scene, gui})
local subset, after, actual = measure(requests)
assert(total > 0 and total == actual, "Изменился набор ресурсов")
for id in full do
	assert(subset[id] == "Success", id .. " " .. tostring(subset[id]))
end
assert(after < before, "Повторы остались")
return {unique = actual, before = before, after = after}
