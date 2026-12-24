-- Shared arithmetic. The only persisted recipe is the three-character key,
-- sorted so all permutations occupy one inventory stack. No calculated stat
-- or client-supplied price is saved. The server and previews resolve it here.
local D=require(script.Parent:WaitForChild("MineData"))
local M={}
M.Schema=3
M.StrikePeriod=.78
M.RepairPeriod=2.2
M.Durability={21,36,54,84}
M.Width=3
M.LodeCount=3
M.RollMax=100000
M.MaxStock=100000000
M.MetalStart=10
M.Base=string.byte("A")-1
M.Temper={Scale=.085,Turn=5,EtchScale=.16,EtchTurn=6}
-- The primary stone contributes its own profile in exact thirds. Each row
-- is the full-strength value for a pure ingot. Converting never rounds a
-- partial share, even when two components modify the same property.
M.Ingredients={
	{id="ore",name="Руда",tone="9eacb8",weapon={AttackDamage=2.4},armor={MaxHp=21}},
	{id="azure",name="Лазурит",tone="7fbfff",weapon={AttackSpeed=.027},armor={MagicResist=.018}},
	{id="amethyst",name="Аметист",tone="c299ff",weapon={AttackDamage=1.8,AttackSpeed=.018},armor={MaxHp=15,SpiritualResist=.0135}},
	{id="legend",name="Янтарь",tone="f5c074",weapon={AttackDamage=4.5},armor={Armor=1.65}},
	{id="myth",name="Шпинель",tone="ff9270",weapon={AttackDamage=3,Lifesteal=.021},armor={MaxHp=27,MagicResist=.015}},
	{id="cosmos",name="Старлит",tone="82e6ff",weapon={AttackSpeed=.045,AttackDamage=1.8},armor={MaxHp=33,SpiritualResist=.0195}},
	{id="universal",name="Опал",tone="ffaddd",weapon={AttackDamage=5.1,AttackSpeed=.024},armor={Armor=1.5,MagicResist=.0195}},
	{id="divine",name="Лунит",tone="fff1b1",weapon={AttackDamage=6.6,Lifesteal=.024},armor={MaxHp=39,Armor=1.5}},
	{id="mystic",name="Эфир",tone="bcfff1",weapon={AttackDamage=7.2,AttackSpeed=.045},armor={MaxHp=54,MagicResist=.03,SpiritualResist=.03}},
	{id="iron",name="Железо",tone="acc9d8",weapon={AttackDamage=3.3},armor={Armor=1.2}},
	{id="gold",name="Золото",tone="ffc35a",weapon={AttackSpeed=.021,Lifesteal=.018},armor={MaxHp=24,MagicResist=.012}},
	{id="mithril",name="Мифрил",tone="9bf3ee",weapon={AttackDamage=4.8,AttackSpeed=.027},armor={MaxHp=33,Armor=.9,SpiritualResist=.012}},
}
-- Spawn draws, bonus-find draws and guaranteed yield have separate budgets.
-- Boost the upper tail instead of renormalizing it. The floor keeps exactly
-- the remaining probability. A mythril seam cannot drop common grade.
M.Veins={
	{name="Каменная жила",tone="a6bbce",weight=80000,hits=3,minimum=1,mult=1},
	{name="Железная жила",tone="c4d8e6",weight=16000,hits=3,minimum=1,mult=1.5,metal=10},
	{name="Золотая жила",tone="ffbf56",weight=3600,hits=4,minimum=1,mult=3,metal=11},
	{name="Мифриловая жила",tone="76f5ec",weight=400,hits=5,minimum=2,mult=10,metal=12},
}
function M.index(n,last)
	return type(n)=="number" and n>=1 and n<=last and n%1==0
end
function M.remaining(a)
	return math.max(0,M.Durability[a.pick]-(a.wear or 0))
end
function M.rock(a,i)
	if not M.index(i,M.LodeCount) then return nil end
	local seam=a.veins and a.veins[i]
	local id=if seam then seam.id else 1
	local data=M.Veins[id]
	if a.mine then
		local m=a.mine
		data=table.clone(data)
		data.hits=D.hits(data.hits,m.depth,i)
		if m.deterministic then
			local _,grade=D.fixed(m.depth,i)
			data.fixedGrade=grade
		end
	end
	return data, if seam then seam.cuts else 0, id, seam~=nil and seam.spent==true
end
function M.odds(grades)
	local outcomes,spawn={},0
	for id,vein in ipairs(M.Veins) do
		local odds=table.create(#grades,0)
		local left=M.RollMax
		for grade=vein.minimum+1,#grades do
			local weight=math.round(grades[grade].weight*vein.mult)
			assert(weight>=0,"invalid ore weight")
			left-=weight
			odds[grade]=weight
		end
		assert(left>=0,"negative grade floor")
		odds[vein.minimum]=left
		outcomes[id]=table.freeze(odds)
		spawn+=vein.weight
	end
	assert(spawn==M.RollMax,"vein spawn table must cover the entire roll")
	return table.freeze(outcomes)
end
function M.key(slots)
	if type(slots)~="table" then return nil end
	local codes={}
	for i=1,M.Width do
		if not M.index(slots[i],#M.Ingredients) then return nil end
		codes[i]=M.Base+slots[i]
	end
	table.sort(codes)
	return string.char(table.unpack(codes))
end
function M.decode(key)
	if type(key)~="string" or #key~=M.Width then return nil end
	local shares,prev={},0
	for i=1,M.Width do
		local k=string.byte(key,i)-M.Base
		if k<prev or not M.Ingredients[k] then return nil end
		shares[k]=(shares[k] or 0)+1
		prev=k
	end
	return shares
end
function M.affordable(a,key)
	local shares=M.decode(key)
	if not shares then return false end
	for id,amount in shares do
		if (a.bank[M.Ingredients[id].id] or 0)<amount then return false end
	end
	return true
end
function M.apply(out,key,slot)
	local shares=M.decode(key)
	if not shares then return out end
	for i,ingredient in ipairs(M.Ingredients) do
		if shares[i] then
			local fraction=shares[i]/M.Width
			for stat,value in ingredient[slot] do
				out[stat]=(out[stat] or 0)+fraction*value
			end
		end
	end
	return out
end
function M.describe(key,translate,ratios)
	local shares=M.decode(key)
	if not shares then return "" end
	local names={}
	for i,ingredient in ipairs(M.Ingredients) do
		local n=shares[i]
		if n then
			local name=if translate then translate(ingredient.name) else ingredient.name
			table.insert(names,name..(if ratios then string.format(" %.1f%%",100*n/M.Width) elseif n>1 then " ×"..n else ""))
		end
	end
	return table.concat(names,"  ·  ")
end
function M.gradePower(grade)
	local curve=M.Temper
	return grade*(1+curve.Scale*(grade-1)/(curve.Turn+grade-1))
end
function M.etchPower(grade)
	local curve=M.Temper
	return 1+curve.EtchScale*(grade-1)/(curve.EtchTurn+grade-1)
end
return table.freeze(M)

