-- Клиент локального Play с выбранным Королём нежити и планом SpiritBanner, LifePearl.
-- Запуск из лобби. Затем дважды использовать кнопку быстрой покупки по мере накопления золота.
local p=game.Players.LocalPlayer
assert(game:GetService("RunService"):IsStudio() and game.GameId==0 and not p:GetAttribute("InMatch"))
local r=game.ReplicatedStorage.Remotes
local gui=p.PlayerGui
local report={plans=0,receipts={},errors={},frames=0}
local function save()
	gui:SetAttribute("BuildReview",game:GetService("HttpService"):JSONEncode(report))
end
local seen={}
local snap=r.Snapshot.OnClientEvent:Connect(function(s,plans)
	report.frames+=1
	local own={}
	for _,u in s.units do
		if u.ownerId==p.UserId then
			own[u.heroId]=true
			if u.heroId=="undead_king" then
				report.id=u.id
				report.alive=u.alive
				report.items=u.inventory
				report.gold=u.gold
				report.version=u.inventoryVersion
			end
		end
		if u.itemBuild then table.insert(report.errors,"public plan") end
	end
	if plans then
		report.plans+=1
		local phase=s.started and "battle" or "warmup"
		if seen[phase] then table.insert(report.errors,"repeat "..phase) end
		seen[phase]=true
		for id in plans do if not own[id] then table.insert(report.errors,"foreign "..id) end end
		for id in own do if not plans[id] then table.insert(report.errors,"missing "..id) end end
		report[phase]=plans.undead_king and plans.undead_king.itemBuild
	end
	save()
end)
local buy=r.ItemPurchaseResult.OnClientEvent:Connect(function(uid,id,ok,result)
	table.insert(report.receipts,{unit=uid,item=id,success=ok,price=result})
	save()
end)
local endConn
local function stop()
	snap:Disconnect()
	buy:Disconnect()
	endConn:Disconnect()
	save()
end
endConn=p:GetAttributeChangedSignal("InMatch"):Connect(function()
	if not p:GetAttribute("InMatch") then stop() end
end)
local ok,why=r.StartPractice:InvokeServer()
if not ok then stop() error(why) end
return ok
