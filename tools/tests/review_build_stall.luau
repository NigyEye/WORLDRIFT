-- Локальная тренировка. Задерживаем только чтение в тестовой копии магазина.
local player = game.Players.LocalPlayer
assert(game:GetService("RunService"):IsStudio() and game.GameId == 0 and player:GetAttribute("InMatch"))
local root = Instance.new("ScreenGui")
root.Name = "StalledPlanReview"
root.DisplayOrder = 10000
root.Parent = player.PlayerGui
local data = require(player.PlayerScripts.ItemBuildData)
local first, second = Instance.new("BindableEvent"), Instance.new("BindableEvent")
local function run(useSnapshot)
	local calls = 0
	local function read()
		calls += 1
		local order = calls
		if order == 1 then first.Event:Wait() elseif order == 2 then second.Event:Wait() end
		return {heroes={undead_king={itemBuild={order == 1 and "LifePearl" or "SpiritBanner"}}}}
	end
	local shop = require(player.PlayerScripts.ItemShop).mount(root,error,nil,read)
	local update = require(player.PlayerScripts.BattleDock).mount(root,false,shop,game.ReplicatedStorage.Remotes)
	local quick = root.BattleDock.QuickBuy
	local u = {id=1,heroId="undead_king",inventory={},gold=900,alive=true}
	local function tick()
		shop.setUnit(u)
		update(u)
		return shop.nextPlanned()
	end
	tick()
	for i=1,2 do
		assert(calls==i)
		task.wait(data.ProfileTimeout+.1)
		local id, loading, retrying = tick()
		assert(not id and loading and retrying and quick.Visible and not quick.Interactable)
		task.wait(data.RetryDelays[i]+.1)
		for _=1,50 do tick() end
	end
	assert(calls==2,"слишком много зависших запросов")
	if useSnapshot then
		shop.setPlans({undead_king={itemBuild={"CounterSeal"}}})
		assert(tick()=="CounterSeal" and quick.Interactable,"снимок не восстановил сборку")
	end
	local expected = useSnapshot and "CounterSeal" or "SpiritBanner"
	second:Fire()
	task.wait()
	assert(tick()==expected and quick.Interactable,"новый ответ потерялся")
	first:Fire()
	task.wait()
	assert(tick()==expected and calls==2,"устаревший ответ перезаписал план")
	return useSnapshot and "OK: snapshot beats both stalled reads" or "OK: newest response kept"
end
local ok,result=pcall(run,player.PlayerGui:GetAttribute("TestBuildSnapshot")==true)
first:Destroy()
second:Destroy()
root:Destroy()
assert(ok,result)
return result
