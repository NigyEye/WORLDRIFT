-- Non-yielding server transaction. The caller supplies the server clock and RNG.
local A=require(game:GetService("ReplicatedStorage").Shared.ArmoryData)
local Mine=require(script.Parent.MineService)
local Service={}
local function index(n,limit)
	return type(n)=="number" and n>=1 and n<=limit and n%1==0
end
local function deposit(state,grade,amount)
	local key=A.Grades[grade].id
	state.bank[key]=(state.bank[key] or 0)+amount
end
local function pay(state,recipe)
	if A.materials(state,recipe.grade)<recipe.amount then return false end
	deposit(state,recipe.grade,-recipe.amount)
	return true
end
local Metal=require(script.Parent.MetallurgyService)
Service.roll=Metal.grade
Service.vein=Metal.spawn
local function request(p,a,now,rng,action,hero,slot,kind,choice,vip)
	if action=="descend" or action=="zone" or action=="resetMine" then
		return Mine.change(a,action,kind,rng,Metal.spawn,vip)
	end
	if action=="mine" then return Metal.mine(a,now,rng,kind) end
	if action=="repair" then return Metal.repair(a,now) end
	if action=="smelt" then return Metal.smelt(a,choice) end
	if action=="fuse" then
		if not index(choice,#A.Grades-1) then return false,"grade" end
		if not pay(a,{grade=choice,amount=A.Grades[choice+1].fuse}) then return false,"materials" end
		deposit(a,choice+1,1)
		return true,"fused"
	end
	if action=="pick" then
		if choice~="coins" and choice~="crystals" then return false,"currency" end
		if not index(kind,#A.Picks) or kind~=a.pick+1 then return false,"pick" end
		local cost=A.Picks[kind][choice]
		if p[choice]<cost then return false,choice end
		p[choice]-=cost
		a.pick=kind
		a.wear=0
		return true,"pick"
	end
	if action=="bundle" then
		if not index(choice,#A.Offers) then return false,"choice" end
		local offer=A.Offers[choice]
		if a.offers[offer.skin] then return false,"owned" end
		if p.crystals<offer.cost then return false,"crystals" end
		p.crystals-=offer.cost
		a.offers[offer.skin]=true
		a.seals+=offer.seals
		deposit(a,offer.grade,offer.stones)
		if not table.find(p.skins,offer.skin) then table.insert(p.skins,offer.skin) end
		return true,"bundle"
	end
	if type(hero)~="string" or not table.find(p.roster,hero) then return false,"hero" end
	if action=="outfit" then
		if choice==0 then
			if not a.outfits[hero] then return false,"same" end
			a.outfits[hero]=nil
		else
			if not index(choice,#A.Offers) or not a.offers[A.Offers[choice].skin] then return false,"choice" end
			if a.outfits[hero]==choice then return false,"same" end
			a.outfits[hero]=choice
		end
		return true,"outfit"
	end
	if type(kind)~="string" or not A.eligible(hero,slot,kind) then return false,"type" end
	local kit=a.equipment[hero]
	local item=kit and kit.items[kind]
	if action=="forge" then
		local grade=item and item.grade+1 or 1
		local h=p.heroes[hero]
		local stars=h and (h.starCount or h.firstStar and 1) or 0
		if grade>A.LevelCap[stars+1] then return false,"stars" end
		if choice~=nil then
			local allowed,reason=Metal.check(a,item,choice)
			if not allowed then return false,reason end
		end
		if not pay(a,A.forgeRecipe(grade,choice)) then return false,"materials" end
		kit=kit or {items={}}
		item=item or {kind=kind}
		item.grade=grade
		if choice~=nil then Metal.set(a,item,choice) end
		kit.items[kind]=item
		kit[slot]=kind
		a.equipment[hero]=kit
		return true,"forged"
	end
	if not item then return false,"missing" end
	if action=="temper" then
		local allowed,reason=Metal.check(a,item,choice)
		if not allowed then return false,reason end
		Metal.set(a,item,choice)
		return true,"tempered"
	end
	if action=="untemper" then
		if not item.alloy then return false,"missing" end
		Metal.set(a,item,nil)
		return true,"returned"
	end
	if action=="equip" or action=="remove" then
		if action=="equip" then
			if kit[slot]==kind then return false,"same" end
			kit[slot]=kind
		else
			if kit[slot]~=kind then return false,"same" end
			kit[slot]=nil
		end
		return true,action
	end
	if action=="prefix" or action=="suffix" then
		if not index(choice,#A.Affixes[action]) then return false,"choice" end
		if item[action]==choice then return false,"same" end
		local recipe=item[action] and A.AffixCost or A.EtchCost
		if not pay(a,recipe) then
			if a.seals<1 then return false,"materials" end
			a.seals-=1
		end
		item[action]=choice
		return true,"etched"
	end
	return false,"action"
end
function Service.Snapshot(profile,now,rng,access)
	local a=profile.armory
	local changed=Mine.sync(a,now,rng,Metal.spawn,access.vip)
	return Mine.snapshot(a,access),changed
end
function Service.Change(profile,now,rng,action,revision,hero,slot,kind,choice,vip)
	local a=profile.armory
	if Mine.sync(a,now,rng,Metal.spawn,vip) then return false,"stale" end
	if type(revision)~="number" or revision~=a.revision then return false,"stale" end
	local ok,detail=request(profile,a,now,rng,action,hero,slot,kind,choice,vip)
	if ok then a.revision+=1 end
	return ok,detail
end
return Service

