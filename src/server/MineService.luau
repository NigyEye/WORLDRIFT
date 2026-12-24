-- Non-yielding state machine. The active branch uses a.veins for compatibility
-- with the workbench. Its sibling has a separate, bounded checkpoint.
local Shared=game:GetService("ReplicatedStorage").Shared
local D=require(Shared.MineData)
local M=require(Shared.MetallurgyData)
local Mine={}

local function positive(n)
	return type(n)=="number" and n>=0 and n%1==0 and n<2^53
end

local function setFields(a)
	local m=a.mine
	m.endsAt=D.endsAt(m.cycle)
	m.deterministic=m.zone=="vip" or m.reset
	m.bonus=D.bonus(m.depth,m.zone)
	m.maxDepth=D.MaxDepth
	local cleared=0
	local touched=m.depth>1
	for _,s in ipairs(a.veins) do
		if s.spent then cleared+=1 end
		if s.cuts>0 or s.spent then touched=true end
	end
	m.cleared=cleared
	m.canReset=touched
end

local function branch(old,veins,zone)
	local depth=if M.index(old.depth,D.MaxDepth) then old.depth else 1
	local reset=old.reset==true
	local clean=table.create(M.LodeCount)
	for i=1,M.LodeCount do
		local prior=type(veins)=="table" and veins[i]
		local s=if type(prior)=="table" then prior else {}
		local id=if M.index(s.id,#M.Veins) then s.id else 1
		if reset or zone=="vip" then id=D.fixed(depth,i) end
		local hits=D.hits(M.Veins[id].hits,depth,i)
		local spent=s.spent==true
		local cuts=if spent then hits elseif positive(s.cuts) then math.min(s.cuts,hits-1) else 0
		clean[i]={id=id,cuts=cuts,spent=spent}
	end
	return {zone=zone,depth=depth,reset=reset,veins=clean}
end

function Mine.reconcile(a)
	local old=if type(a.mine)=="table" then a.mine else {}
	local cycle=if positive(old.cycle) then old.cycle else -1
	local zone=if cycle>=0 and old.zone=="vip" then "vip" else "normal"
	local b=branch(old,a.veins,zone)
	local m={zone=zone,depth=b.depth,reset=b.reset,cycle=cycle,
		tokens=if positive(old.tokens) then old.tokens else 0}
	if type(old.reserve)=="table" and cycle>=0 then
		local other=if zone=="normal" then "vip" else "normal"
		if old.reserve.zone==other then m.reserve=branch(old.reserve,old.reserve.veins,other) end
	end
	-- Entitlement is checked by the server, never restored from a profile.
	a.mine=m
	a.veins=b.veins
	setFields(a)
end

local function floorVeins(m,rng,spawn)
	local seams=table.create(M.LodeCount)
	for i=1,M.LodeCount do
		local id=if m.zone=="vip" or m.reset then D.fixed(m.depth,i) else spawn(rng:NextInteger(1,M.RollMax))
		seams[i]={id=id,cuts=0,spent=false}
	end
	return seams
end

local function switch(a,zone,rng,spawn)
	local m=a.mine
	local other=m.reserve
	m.reserve={zone=m.zone,depth=m.depth,reset=m.reset,veins=a.veins}
	m.zone=zone
	m.depth=if other then other.depth else 1
	m.reset=other~=nil and other.reset
	a.veins=if other then other.veins else floorVeins(m,rng,spawn)
end

-- Sync happens before the revision check, including at the exact reset second.
-- Do not replay old cycles if the server clock momentarily steps backwards.
function Mine.sync(a,now,rng,spawn,vip)
	if not a.mine or a.mine.cycle==nil then Mine.reconcile(a) end
	local m=a.mine
	local cycle=D.cycle(now)
	local changed=false
	if m.cycle<0 then
		m.cycle=cycle -- Preserve all legacy damage and vein identities.
	elseif cycle>m.cycle then
		m.cycle=cycle
		m.zone=if m.zone=="vip" and vip==true then "vip" else "normal"
		m.depth=1
		m.reserve=nil
		m.reset=false
		a.veins=floorVeins(m,rng,spawn)
		changed=true
	end
	if m.zone=="vip" and vip~=true then
		switch(a,"normal",rng,spawn)
		changed=true
	end
	if changed then a.revision+=1 end
	setFields(a)
	return changed
end

function Mine.change(a,action,kind,rng,spawn,vip)
	local m=a.mine
	if action=="zone" then
		if kind~="normal" and kind~="vip" then return false,"zone" end
		if kind=="vip" and vip~=true then return false,"vip" end
		if kind==m.zone then return false,"same" end
		switch(a,kind,rng,spawn)
	elseif action=="descend" then
		if m.cleared~=M.LodeCount then return false,"incomplete" end
		if m.depth>=D.MaxDepth then return false,"bottom" end
		m.depth+=1
		a.veins=floorVeins(m,rng,spawn)
	elseif action=="resetMine" then
		if m.tokens<1 then return false,"tokens" end
		if not m.canReset then return false,"fresh" end
		m.tokens-=1
		m.depth=1
		m.reset=true
		a.veins=floorVeins(m,rng,spawn)
	else
		return false,"action"
	end
	setFields(a)
	return true,action
end

function Mine.afterHit(a)
	setFields(a)
end

function Mine.grantToken(a)
	if not a.mine then Mine.reconcile(a) end
	a.mine.tokens+=1
	a.revision+=1
end

function Mine.snapshot(a,access)
	local copy=table.clone(a)
	local m=table.clone(a.mine)
	m.reserve=nil
	m.vip=access.vip==true
	m.passId=access.passId or 0
	m.productId=access.productId or 0
	copy.mine=m
	return copy
end
return Mine
