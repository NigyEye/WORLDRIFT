-- Client. Чистая тренировка в Studio, без покупок за Robux или изменения профиля.
assert(game:GetService("RunService"):IsStudio() and game.GameId==0)
local r=game.ReplicatedStorage.Remotes
local player=game.Players.LocalPlayer
local items=require(game.ReplicatedStorage.Shared.ItemData)
local receipts={}
assert(player:GetAttribute("InMatch"),"Запустите чистую тренировку")
local last
local frames=r.Snapshot.OnClientEvent:Connect(function(s) last=s end)
local function snapshot()
	local start=os.clock()
	repeat task.wait() until (last and last.started) or os.clock()-start>6
	local s=assert(last,"Нет снимка боя")
	local own,other
	for _,u in s.units do
		if u.ownerId==player.UserId then if not own or u.heroId=='iron_warden' then own=u end else other=other or u end
	end
	assert(s.started and own and own.alive and other)
	return own,other
end
local conn=r.ItemPurchaseResult.OnClientEvent:Connect(function(uid,id,ok,result)
	table.insert(receipts,{uid,id,ok,result})
end)
local function run()
	local a,b=snapshot()
	assert(a.inventoryVersion==0 and #a.inventory==0 and a.gold>=items.Items.LifePearl.cost)
	local price=items.Quote("Bandage",a.inventory)
	local gap=require(game.ReplicatedStorage.Shared.Config).CommandGap.Buy
	local function buy(uid,item,version)
		r.BuyItem:FireServer(uid,item,version)
		task.wait(gap*2)
	end
	buy(b.id,"Bandage",b.inventoryVersion)
	buy(a.id,"unknown",0)
	buy(a.id,"Bandage",nil)
	buy(a.id,"Bandage",.5)
	buy(a.id,"Bandage",0/0)
	buy(a.id,"Bandage",math.huge)
	buy(a.id,workspace,0)
	buy(a.id,"Bandage",1)
	buy(a.id,"Bandage",0)
	buy(a.id,"Bandage",0)
	task.wait(1)
	local fresh=snapshot()
	assert(#receipts==3 and receipts[1][3]==false and receipts[1][4]=="inventory_changed","future version")
	assert(receipts[2][1]==a.id and receipts[2][3] and receipts[2][4]==price,"first receipt")
	assert(receipts[3][3]==false and receipts[3][4]=="inventory_changed","stale inventory")
	assert(fresh.id==a.id and fresh.inventoryVersion==1 and #fresh.inventory==1 and fresh.inventory[1]=="Bandage")
	local due=items.Quote("LifePearl",fresh.inventory)
	buy(a.id,"LifePearl",fresh.inventoryVersion)
	task.wait(1)
	local done=snapshot()
	assert(#receipts==4 and receipts[4][3] and receipts[4][4]==due and due+price==items.Items.LifePearl.cost)
	assert(done.inventoryVersion==2 and #done.inventory==1 and done.inventory[1]=="LifePearl")
	return receipts
end
local ok,res=pcall(run)
conn:Disconnect()
frames:Disconnect()
assert(ok,res)
return res
