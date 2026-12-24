-- Shared recipe descriptions. Only ArmoryService may spend or award materials.
local A={}
local M=require(script.Parent:WaitForChild("MetallurgyData"))
A.MinePeriod=M.StrikePeriod
A.Depths={0,12,36,90,180,360}
A.OreByDepth={1,1,2,2,3,4}
A.Picks={
	{name="Каменная",coins=0,crystals=0,ore=0},
	{name="Стальная",coins=120,crystals=20,ore=1},
	{name="Ледяная",coins=390,crystals=60,ore=2},
	{name="Звёздная",coins=980,crystals=125,ore=4},
}
-- One free grade draw when the rock breaks. Purchases never affect vein or find odds.
A.RollMax=M.RollMax
A.Grades={
	{id="ore",name="Обычный",stone="Руда",weight=82400,fuse=0,price=6,tint="b6c6d3"},
	{id="azure",name="Редкий",stone="Лазурит",weight=13000,fuse=9,price=3,tint="7fbfff"},
	{id="amethyst",name="Эпический",stone="Аметист",weight=3500,fuse=4,price=2,tint="c299ff"},
	{id="legend",name="Легендарный",stone="Янтарь",weight=760,fuse=3,price=2,tint="f5c074"},
	{id="myth",name="Мифический",stone="Шпинель",weight=240,fuse=3,price=1,tint="ff9270"},
	{id="cosmos",name="Космический",stone="Старлит",weight=70,fuse=3,price=1,tint="82e6ff"},
	{id="universal",name="Универсальный",stone="Опал",weight=22,fuse=2,price=1,tint="ffaddd"},
	{id="divine",name="Божественный",stone="Лунит",weight=7,fuse=2,price=1,tint="fff1b1"},
	{id="mystic",name="Мистический",stone="Эфир",weight=1,fuse=2,price=1,tint="bcfff1"},
}
A.Odds=M.odds(A.Grades)
A.LevelCap={3,5,7,9}
A.StarPower={1,1.08,1.17,1.30}
A.BaseStats={weapon={"AttackDamage",1.14},armor={"MaxHp",8}}
A.AffixCost={grade=2,amount=2}
A.EtchCost={grade=1,amount=6}
A.Affixes={
	prefix={
		{name="Пепел",stat="AttackDamage",amount=1.8}, {name="Иней",stat="Armor",amount=1.5},
		{name="Буря",stat="AttackSpeed",amount=.0175},
	},
	suffix={
		{name="прилива",stat="MaxHp",amount=14}, {name="луны",stat="MagicResist",amount=.011},
		{name="звёзд",stat="SpiritualResist",amount=.011},
	},
}
A.Labels={Lifesteal="вампиризма",MaxHp="здоровья",AttackDamage="к атаке",Armor="к броне",AttackSpeed="скорости атаки",
	MagicResist="маг. защиты",SpiritualResist="дух. защиты"}
A.Percent={Lifesteal=true,AttackSpeed=true,MagicResist=true,SpiritualResist=true}
A.Kinds={bow="Лук",brand="Клинок",seal="Печать",rod="Жезл",crescent="Серп",armor="Доспехи",orb="Сфера",wheel="Колесо"}
A.Kits={
	ash_hunter={"bow","brand"},storm_duelist={"brand","seal"},iron_warden={"brand","seal"},
	lotus_healer={"rod","seal"},undead_king={"brand","rod"},pale_wanderer={"brand","orb"},
	void_binder={"orb","seal"},soul_reaper={"crescent","seal"},mahoraga={"wheel","seal"},
}
A.Offers={
	{label="Кузня прилива",cost=120,grade=5,stones=2,seals=2,skin="skin_forge_tide",tone="69c9de"},
	{label="Кузня затмения",cost=260,grade=6,stones=2,seals=4,skin="skin_forge_eclipse",tone="c48afa"},
}
A.CrystalPacks={60,150,360}
A.StartOre=3
function A.new()
	local veins=table.create(M.LodeCount)
	for i=1,M.LodeCount do veins[i]={id=1,cuts=0} end
	return {revision=0,pick=1,hits=0,nextMine=0,bank={ore=A.StartOre},equipment={},seals=0,offers={},outfits={},
		metalVersion=M.Schema,veins=veins,wear=0,alloys={}}
end
function A.depth(hits)
	local depth=1
	for i,at in A.Depths do if hits>=at then depth=i end end
	return depth
end
function A.rate(state)
	return A.OreByDepth[A.depth(state.hits)]+A.Picks[state.pick].ore+(state.mine and state.mine.bonus or 0)
end
function A.eligible(heroId,slot,kind)
	if slot=="armor" then return kind=="armor" end
	return slot=="weapon" and A.Kits[heroId]~=nil and table.find(A.Kits[heroId],kind)~=nil
end
function A.forgeRecipe(grade,key)
	local g=A.Grades[grade]
	if not g then return nil end
	-- Only the common blank accepts a three-part ingot as structural metal.
	local credit=if grade==1 and M.decode(key) then M.Width else 0
	return {grade=grade,amount=math.max(0,g.price-credit)}
end
function A.materials(state,grade)
	local g=A.Grades[grade]
	return g and state.bank[g.id] or 0
end
local function caption(value,translate)
	return if translate then translate(value) else value
end
function A.describe(state,recipe,translate)
	local g=A.Grades[recipe.grade]
	return caption(g.stone,translate).."  "..A.materials(state,recipe.grade).." / "..recipe.amount
end
function A.stats(slot,item,stars)
	local output={}
	local stat=A.BaseStats[slot]
	local power=A.StarPower[math.clamp(stars or 0,0,#A.StarPower-1)+1]
	output[stat[1]]=math.round(stat[2]*M.gradePower(item.grade)*power*10)/10
	for tag,pool in A.Affixes do
		local affix=pool[item[tag]]
		if affix then output[affix.stat]=(output[affix.stat] or 0)+affix.amount*M.etchPower(item.grade) end
	end
	return M.apply(output,item.alloy,slot)
end
function A.describeStats(stats,translate)
	local chunks={}
	for stat,amount in stats do
		local pct=A.Percent[stat]
		local n=math.round((pct and 100 or 1)*amount*100)/100
		table.insert(chunks,"+"..n..(pct and "% " or " ")..caption(A.Labels[stat],translate))
	end
	table.sort(chunks)
	return table.concat(chunks,"  ·  ")
end
function A.statLine(slot,item,stars,translate)
	return A.describeStats(A.stats(slot,item,stars),translate)
end
function A.name(item,translate)
	local left=A.Affixes.prefix[item.prefix]
	local right=A.Affixes.suffix[item.suffix]
	return (left and caption(left.name,translate).." · " or "")..caption(A.Kinds[item.kind],translate)..(right and " "..caption(right.name,translate) or "")
end
return A

