-- Authoritative extraction and melting. These functions never yield.
-- Vein identity and cracks live on the profile so closing the room cannot
-- reroll a deposit. Invalid requests leave both inventory and wear untouched.
local Shared=game:GetService("ReplicatedStorage").Shared
local A=require(Shared.ArmoryData)
local M=require(Shared.MetallurgyData)
local Mine=require(script.Parent.MineService)
local S={}

function S.grade(roll,vein)
	local odds=A.Odds[vein or 1]
	assert(odds and M.index(roll,M.RollMax),"invalid find")
	for i,weight in ipairs(odds) do
		roll-=weight
		if roll<=0 then return i end
	end
	error("invalid armory weights")
end
function S.spawn(roll)
	assert(M.index(roll,M.RollMax),"invalid seam")
	for id,vein in ipairs(M.Veins) do
		roll-=vein.weight
		if roll<=0 then return id end
	end
	error("invalid seam weights")
end
local function grant(a,key,amount)
	a.bank[key]=(a.bank[key] or 0)+amount
end
function S.mine(a,now,rng,index)
	local vein,cuts,id,spent=M.rock(a,index)
	if not vein then return false,"vein" end
	if spent then return false,"spent" end
	if M.remaining(a)<=0 then return false,"broken" end
	if now<a.nextMine then return false,"cooldown" end
	local ore=A.rate(a)
	local breaks=cuts+1>=vein.hits
	-- Paid zones and personal resets never draw random rewards. Fail closed if
	-- the fixed schedule is missing. Free draws do not use pick level or currency.
	local grade
	if breaks then
		if a.mine.zone=="vip" or a.mine.reset then
			if not vein.fixedGrade then return false,"schedule" end
			grade=vein.fixedGrade
		else
			grade=S.grade(rng:NextInteger(1,M.RollMax),id)
		end
	end
	local metal=breaks and vein.metal or nil
	-- No client authority over yield, durability or timing.
	grant(a,"ore",ore)
	if grade then grant(a,A.Grades[grade].id,1) end
	if metal then grant(a,M.Ingredients[metal].id,1) end
	a.nextMine=now+M.StrikePeriod
	a.hits+=1
	a.wear+=1
	a.veins[index]={id=id,cuts=cuts+1,spent=breaks}
	Mine.afterHit(a)
	return true,{grade=grade,ore=ore,broke=breaks,vein=id,metal=metal,index=index,broken=M.remaining(a)==0}
end
function S.repair(a,now)
	if M.remaining(a)>0 then return false,"intact" end
	-- A free bench reset keeps the player from being stranded at zero ore.
	a.wear=0
	a.nextMine=math.max(now,a.nextMine)+M.RepairPeriod
	return true,"repaired"
end
function S.smelt(a,key)
	local shares=M.decode(key)
	if not shares then return false,"recipe" end
	if not M.affordable(a,key) then return false,"materials" end
	for i,n in shares do grant(a,M.Ingredients[i].id,-n) end
	a.alloys[key]=(a.alloys[key] or 0)+1
	return true,"smelted"
end
function S.check(a,item,key)
	if not M.decode(key) then return false,"recipe" end
	if item and item.alloy==key then return false,"same" end
	if (a.alloys[key] or 0)<1 then return false,"ingot" end
	return true
end
-- Move one real ingot. Taking an inlay out returns its original alloy, never
-- the raw materials. An upgrade without an explicit new inlay keeps the old.
function S.set(a,item,key)
	local previous=item.alloy
	if key then
		local left=a.alloys[key]-1
		a.alloys[key]=if left>0 then left else nil
	end
	if previous then a.alloys[previous]=(a.alloys[previous] or 0)+1 end
	item.alloy=key
end
local function whole(value,maximum)
	if type(value)~="number" or value~=value then return 0 end
	return math.clamp(math.floor(value),0,maximum or M.MaxStock)
end
function S.reconcile(a)
	a.metalVersion=M.Schema
	if not M.index(a.pick,#A.Picks) then a.pick=1 end
	a.wear=whole(a.wear,M.Durability[a.pick])
	a.hits=whole(a.hits)
	a.revision=whole(a.revision)
	if type(a.nextMine)~="number" or a.nextMine~=a.nextMine or a.nextMine<0 or a.nextMine==math.huge then a.nextMine=0 end
	Mine.reconcile(a)
	for _,v in M.Ingredients do
		if a.bank[v.id]~=nil then a.bank[v.id]=whole(a.bank[v.id]) end
	end
	local stash={}
	for key,n in a.alloys do
		if M.decode(key) and whole(n)>0 then stash[key]=whole(n) end
	end
	a.alloys=stash
	for hero,kit in a.equipment do
		if type(kit)~="table" or type(kit.items)~="table" then a.equipment[hero]=nil continue end
		for kind,item in kit.items do
			if type(item)~="table" or not A.Kinds[kind] or not M.index(item.grade,#A.Grades) then
				kit.items[kind]=nil
			else
				item.kind=kind
				if not M.decode(item.alloy) then item.alloy=nil end
			end
		end
	end
end
return S

