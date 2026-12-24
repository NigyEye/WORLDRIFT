-- Клиент локального тестового матча. Отдельная копия магазина, без покупок и изменения профиля.
local p = game.Players.LocalPlayer
assert(game:GetService("RunService"):IsStudio() and game.GameId == 0 and p:GetAttribute("InMatch"))
local root = Instance.new("ScreenGui")
root.Name = "BuildRetryReview"
root.DisplayOrder = 10000
root.Parent = p.PlayerGui
local function run()
	local calls = 0
	local function read()
		calls += 1
		if calls == 1 then error("test failure") end
		if calls == 2 then return nil end
		task.wait(.2)
		return {heroes = {
			undead_king = {itemBuild = {"SpiritBanner","LifePearl"}},
			void_binder = {itemBuild = {"CounterSeal"}},
		}}
	end
	local shop = require(p.PlayerScripts.ItemShop).mount(root, error, nil, read)
	local update = require(p.PlayerScripts.BattleDock).mount(root,false,shop,game.ReplicatedStorage.Remotes)
	local quick = root.BattleDock.QuickBuy
	local a = {id=1,heroId="undead_king",inventory={},gold=900,alive=true}
	local b = {id=3,heroId="void_binder",inventory={},gold=900,alive=true}
	local function tick(u)
		shop.setUnit(u)
		update(u)
		return shop.nextPlanned()
	end
	local id,loading,retrying = tick(a)
	assert(not id and loading and retrying and quick.Visible and not quick.Interactable)
	for _=1,30 do tick(a) end
	assert(calls==1,"requests flooded")
	task.wait(.6)
	tick(a)
	assert(calls==2 and not quick.Interactable)
	task.wait(1.1)
	tick(a)
	tick(b)
	assert(calls==3 and not quick.Interactable)
	task.wait(.35)
	assert(tick(b)=="CounterSeal" and quick.Interactable,"stale selection")
	assert(tick(a)=="SpiritBanner" and quick.Interactable,"order")
	a.inventory={"SpiritBanner"}
	assert(tick(a)=="LifePearl","next item")
	a.inventory={"SpiritBanner","LifePearl"}
	assert(not tick(a) and calls==3,"plan cache")
	return "OK: two failures, backoff, delayed response, switch hero, ordered purchases, cache"
end
local ok,result=pcall(run)
root:Destroy()
assert(ok,result)
return result