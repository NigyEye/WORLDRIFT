local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Data=require(Shared:WaitForChild("ArmoryData"))
local Heroes=require(Shared:WaitForChild("HeroData"))
local M=require(Shared:WaitForChild("MetallurgyData"))
local Pages={}
local function cost(a,recipe)
	return Data.describe(a,recipe,tr)
end
local function color(g)
	return Color3.fromHex(Data.Grades[g].tint)
end
local function heroes(u,c)
	local roster=c.profile.roster
	local i=table.find(roster,c.hero)
	local function advance(by)
		c.hero=roster[(i-1+by)%#roster+1]
		u.refresh()
	end
	if #roster>1 and i then
		local label=tr(Heroes[c.hero].name)
		u.buttons({"PrevSmithHero","‹",function() advance(-1) end},{"SmithHero",label,nil,true},{"NextSmithHero","›",function() advance(1) end})
	elseif i then
		u.line(tr(Heroes[c.hero].name),u.white,18,36)
	else
		u.line(tr("Сначала выберите героя у Древа. Руду и камни можно собирать уже сейчас."),u.mist,14,55)
	end
	return i
end
local function variant(c)
	if c.slot=="armor" then return "armor" end
	local choices=Data.Kits[c.hero]
	return c.weapons[c.hero] or choices[1]
end
local function selection(c)
	local a=c.profile.armory
	local kit=a.equipment[c.hero]
	local h=c.profile.heroes[c.hero]
	local count=h and (h.starCount or h.firstStar and 1) or 0
	local kind=variant(c)
	local item=kit and kit.items[kind]
	return kind,item,count,kit and kit[c.slot]==kind
end
local function more(u,c,station)
	u.gap(5)
	if station~="Mining" then
		u.buttons({"ToMine",tr("В шахту"),function() c.returnTo=station u.switch("Mining","mine") end},
			{"ToStock",tr("Материалы"),function() u.switch(nil,"stock") end})
	end
	u.buttons({"ToOffers",tr("Наборы и облики"),function() u.switch(nil,"offers") end})
end
local function gotoSmelt(u,c,station)
	c.returnTo=station
	u.switch("Smelting","smelt")
end
local function forge(u,c,station)
	local p=c.profile
	local a=p.armory
	if station=="Master" then
		u.buttons({"MakeWeapon",tr("Оружие"),function() c.slot="weapon" u.refresh() end,c.slot=="weapon"},
			{"MakeArmor",tr("Доспехи"),function() c.slot="armor" u.refresh() end,c.slot=="armor"})
	end
	if heroes(u,c) then
		local kind,item,stars,worn=selection(c)
		local grade=item and item.grade or 0
		local cap=Data.LevelCap[stars+1]
		if c.slot=="weapon" then
			local options={}
			for _,k in ipairs(Data.Kits[c.hero]) do
				table.insert(options,{"Kind_"..k,tr(Data.Kinds[k]),function() c.weapons[c.hero]=k u.refresh() end,k==kind})
			end
			u.buttons(table.unpack(options))
		end
		u.line(tr("Звёзды  ")..stars.." / "..(#Data.LevelCap-1)..tr("    ·    Предел  ")..tr(Data.Grades[cap].name),u.pale,13,28)
		if item then
			u.line(Data.name(item,tr).."   ·   "..(worn and tr("Надето") or tr("На стойке")),color(grade),16,32)
			u.line(Data.statLine(c.slot,item,stars,tr),u.white,14,38)
		end
		local selected=c.ingot
		if not selected or (a.alloys[selected] or 0)<=0 or (item and item.alloy==selected) then selected=nil end
		if item and item.alloy then
			u.buttons({"UnTemper",M.describe(item.alloy,tr) .. tr("  ·  Извлечь"),function() u.action("untemper",kind) end})
		end
		local keys={}
		for key,n in a.alloys do if n>0 and (not item or item.alloy~=key) then table.insert(keys,key) end end
		table.sort(keys)
		if #keys>0 then
			u.buttons({"SelectAlloy",selected and M.describe(selected,tr) or tr("Выбрать сплав"),function()
				local i=table.find(keys,selected) or 0
				c.ingot=keys[i+1]
				u.refresh()
			end,true})
			if selected then
				local preview=item and table.clone(item) or {grade=1}
				preview.alloy=selected
				u.line(tr("Со сплавом  ")..Data.statLine(c.slot,preview,stars,tr),u.pale,13,38)
				if item then u.buttons({"Temper",tr("Вставить слиток"),function() u.action("temper",kind,selected) end,true}) end
			end
		end
		u.buttons({"ToSmelt",tr("Плавильня"),function() gotoSmelt(u,c,station) end})
		if grade<cap then
			local nextLevel=grade+1
			local recipe=Data.forgeRecipe(nextLevel,selected)
			local result=item and table.clone(item) or {kind=kind}
			result.grade=nextLevel
			if selected then result.alloy=selected end
			local price=cost(a,recipe)
			u.line((item and tr("После улучшения") or tr(Data.Kinds[kind])).."    ·    "..tr(Data.Grades[nextLevel].name),color(nextLevel),15,27)
			u.line(Data.statLine(c.slot,result,stars,tr),u.white,14,34)
			if Data.materials(a,nextLevel)>=recipe.amount then
				u.buttons({"StrikeForge",(item and tr("УЛУЧШИТЬ") or tr("ВЫКОВАТЬ")).."   ·   "..price,function() u.action("forge",kind,selected) end,true})
			else
				u.buttons({"NeedMaterial",price.."    ·    "..(nextLevel==1 and tr("Добыть") or tr("Объединить")),function()
					if nextLevel==1 then c.returnTo=station u.switch("Mining","mine") else u.switch(nil,"stock") end
				end,true})
			end
		else
			u.line(stars<#Data.LevelCap-1 and tr("Откройте следующую звезду для улучшения") or tr("Достигнута высшая редкость"),u.gold,14,40)
		end
		if item then
			u.buttons({"ToggleWorn",worn and tr("Снять") or tr("Надеть"),function() u.action(worn and "remove" or "equip",kind) end},
				{"OpenEtch",tr("Начертания"),function() u.switch(nil,"etch") end})
		end
		if station~="Master" then u.buttons({"ToMaster",tr("К кузнецу"),function() u.switch("Master","forge") end}) end
	end
	more(u,c,station)
	return ({Blades=tr("Оружие"),Plate=tr("Доспехи"),Master=tr("Кузнец")})[station]
end
local function etch(u,c,station)
	local a=c.profile.armory
	local kind,item,stars=selection(c)
	if not item then return forge(u,c,station) end
	u.line(Data.name(item,tr),color(item.grade),18,38)
	u.line(Data.statLine(c.slot,item,stars,tr),u.white,14,36)
	for _,tag in {"prefix","suffix"} do
		local price=item[tag] and Data.AffixCost or Data.EtchCost
		local seal=Data.materials(a,price.grade)<price.amount and a.seals>0
		u.line((tag=="prefix" and tr("Префикс") or tr("Суффикс")).."    ·    "..(seal and tr("Печать  1 из ")..a.seals or cost(a,price)),u.gold,15,34)
		for index,entry in ipairs(Data.Affixes[tag]) do
			local scaled=entry.amount*M.etchPower(item.grade)
			local amount=Data.Percent[entry.stat] and math.round(scaled*10000)/100 .."%" or tostring(math.round(scaled*100)/100)
			local chosen=item[tag]==index
			local name=tag..index
			local title=tr(entry.name).."    ·    +"..amount.." "..tr(Data.Labels[entry.stat])..(chosen and tr("   ·   нанесено") or "")
			u.buttons({name,title,not chosen and function()
				u.decide(name,seal and tr("Потратить печать на «")..tr(entry.name)..tr("»?") or tr("Нанести «")..tr(entry.name)..tr("» за ")..cost(a,price).."?",function() u.action(tag,kind,index) end)
			end or nil,chosen})
		end
	end
	u.buttons({"ReturnRecipe",tr("К рецепту"),function() u.switch(nil,"forge") end})
	return tr("Начертания")
end
local function mine(u,c)
	local a=c.profile.armory
	local m=a.mine
	local depth=m.depth
	local left=M.remaining(a)
	local i=c.vein or 2
	local vein,cuts,_,spent=M.rock(a,i)
	u.line(tr("Пласт ")..depth.." / "..m.maxDepth.."    ·    "..tr("Добыто жил  ")..m.cleared.." / "..M.LodeCount,u.white,15,31)
	u.line(tr(Data.Picks[a.pick].name)..tr(" кирка").."   "..left.." / "..M.Durability[a.pick],left>0 and u.white or u.gold,15,31)
	if not spent then u.line(tr(vein.name).."   ·   "..cuts.." / "..vein.hits,Color3.fromHex(vein.tone),15,29) end
	if m.cleared==M.LodeCount then
		if m.depth<m.maxDepth then
			u.buttons({"Descend",tr("Спуститься на пласт ")..(depth+1),function() u.action("descend") end,true})
		else
			u.line(tr("Все пласты выработаны"),u.gold,15,38)
		end
	elseif left==0 then
		u.buttons({"RepairPick",tr("Починить бесплатно"),function() u.action("repair") end,true})
	elseif not c.readyPick then
		u.buttons({"TakePick",tr("Взять кирку"),function() c.readyPick=true u.refresh() end,true})
	else
		u.line(tr("Нажмите на жилу, чтобы ударить"),u.white,14,32)
	end
	u.line(tr("Руда  ")..Data.materials(a,1).."   ·   +"..Data.rate(a)..tr(" за удар"),u.gold,14,29)
	u.buttons({"ToPicks",tr("Кирки"),function() u.switch(nil,"picks") end},
		{"ToOdds",tr("Находки"),function() u.switch(nil,"odds") end})
	u.buttons({"ToStock",tr("Материалы"),function() u.switch(nil,"stock") end},
		{"BackToFire",tr("К кузнецу"),function() u.switch(c.returnTo or "Master","forge") end})
	if m.vip or (m.passId or 0)>0 then
		u.buttons({"Zone",m.zone=="vip" and tr("Обычная шахта") or tr("Зона VIP"),function()
			if m.vip then u.action("zone",m.zone=="vip" and "normal" or "vip") else u.pass(m.passId) end
		end})
	end
	if m.canReset and m.tokens>0 then
		u.buttons({"ResetMine",tr("Обновить жилы  ·  1 жетон"),function()
			u.decide("ResetMine",tr("Потратить жетон и вернуться на первый пласт?"),function() u.action("resetMine") end)
		end})
	elseif (m.productId or 0)>0 then
		u.buttons({"BuyReset",tr("Купить жетон обновления"),function() u.token(m.productId) end})
	end
	if m.deterministic then u.line(tr("Награды на этом пути известны заранее"),u.pale,13,35) end
	return tr("Шахта")
end

local function smelt(u,c)
	local a=c.profile.armory
	c.batch=c.batch or {}
	local counts={}
	local names={}
	for _,i in ipairs(c.batch) do
		counts[i]=(counts[i] or 0)+1
		table.insert(names,tr(M.Ingredients[i].name))
	end
	local key=M.key(c.batch)
	u.line(tr("Тигель  ")..#c.batch.." / "..M.Width.."    "..table.concat(names," + "),u.white,15,37)
	if key then
		u.line(M.describe(key,tr,true),u.gold,14,34)
		for _,slot in {"weapon","armor"} do
			local stats=M.apply({},key,slot)
			u.line(tr(slot=="weapon" and "Оружие" or "Доспехи").."   "..Data.describeStats(stats,tr),u.pale,13,39)
		end
		u.buttons({"Melt",tr("Выплавить слиток"),M.affordable(a,key) and function() u.action("smelt",nil,key) end or nil,true})
	else
		u.line(tr("Добавьте три части. Доля каждого материала определяет его вклад."),u.pale,14,46)
	end
	if #c.batch>0 then u.buttons({"UndoMetal",tr("Убрать последнюю часть"),function() table.remove(c.batch) u.refresh() end}) end
	if c.ingot and a.alloys[c.ingot] then
		u.line(tr("Готовый слиток  ")..M.describe(c.ingot,tr),u.gold,14,34)
		u.buttons({"UseIngot",tr("К кузнецу"),function() u.switch(c.returnTo or "Master","forge") end,true})
	end
	if not key then
		local group={}
		for i,part in ipairs(M.Ingredients) do
			local n=(a.bank[part.id] or 0)-(counts[i] or 0)
			if n>0 then
				table.insert(group,{"AddMetal"..i,"+ "..tr(part.name).."  ·  "..n,function() table.insert(c.batch,i) u.refresh() end})
				if #group==2 then u.buttons(table.unpack(group)) group={} end
			end
		end
		if #group>0 then u.buttons(table.unpack(group)) end
	end
	u.buttons({"IntoMine",tr("В шахту"),function() u.switch("Mining","mine") end},{"ToFire",tr("К кузнецу"),function() u.switch(c.returnTo or "Master","forge") end})
	return tr("Плавка")
end
local function picks(u,c)
	local a=c.profile.armory
	local nextPick=Data.Picks[a.pick+1]
	u.line(tr(Data.Picks[a.pick].name)..tr(" кирка"),u.white,18,34)
	u.line(tr("Гарантированная добыча   +")..Data.rate(a)..tr(" руды"),u.pale,14,36)
	if nextPick then
		local increase=nextPick.ore-Data.Picks[a.pick].ore
		u.line(tr(nextPick.name)..tr("    ·    ещё +")..increase..tr(" руды за удар"),u.gold,16,38)
		for _,currency in {"coins","crystals"} do
			local key="Pick_"..currency
			local price=nextPick[currency]..(currency=="coins" and tr(" монет") or tr(" кристаллов"))
			u.buttons({key,tr("Купить за ")..price,function()
				u.decide(key,tr(nextPick.name)..tr(" кирка за ")..price.."?",function() u.action("pick",a.pick+1,currency) end)
			end})
		end
	else
		u.line(tr("Кирка полностью улучшена"),u.gold,16,34)
	end
	u.line(tr("Кирка увеличивает количество руды. Шанс каждой находки остаётся прежним."),u.pale,14,60)
	u.buttons({"ToOffers",tr("Наборы и кристаллы"),function() u.switch(nil,"offers") end})
	u.buttons({"ReturnMine",tr("К жиле"),function() u.switch(nil,"mine") end})
	return tr("Кирки")
end
local function odds(u,c)
	local selected,_,v=M.rock(c.profile.armory,c.vein or 2)
	if selected.fixedGrade then
		for i=1,M.LodeCount do
			local data,_,_,spent=M.rock(c.profile.armory,i)
			local grade=Data.Grades[data.fixedGrade]
			u.line(i.."  ·  "..tr(data.name).."   ·   "..(spent and tr("Исчерпана") or tr(grade.stone)),Color3.fromHex(grade.tint),14,44)
		end
		u.buttons({"ReturnMine",tr("К жиле"),function() u.switch(nil,"mine") end})
		return tr("Находки")
	end
	local id=c.oddsId or v
	local vein=M.Veins[id]
	u.buttons({"NextOdds",tr(vein.name).."  ·  "..(vein.weight*100/M.RollMax).."%  ›",function() c.oddsId=id%#M.Veins+1 u.refresh() end})
	u.line(tr("Шанс появления жилы указан выше. При расколе вы получите одну находку."),u.white,13,46)
	for i,g in ipairs(Data.Grades) do
		local chance=string.format("%.3f",100*Data.Odds[id][i]/Data.RollMax):gsub("0+$",""):gsub("%.$",""):gsub("%.",",")
		u.line(tr(g.stone).."  ·  "..tr(g.name).."  ·  "..chance.."%",Color3.fromHex(g.tint),14,34)
	end
	u.buttons({"ReturnMine",tr("К жиле"),function() u.switch(nil,"mine") end})
	return tr("Находки")
end
local function stock(u,c,station)
	local a=c.profile.armory
	u.line(tr("Запасы    ·    Печатей  ")..a.seals,u.white,16,34)
	for i,g in ipairs(Data.Grades) do
		local nextG=Data.Grades[i+1]
		local owned=Data.materials(a,i)
		if station=="Mining" then
			if owned>0 or i==1 then u.line(tr(g.stone).."   ·   "..owned,color(i),15,32) end
		elseif nextG then
			local ready=owned>=nextG.fuse
			local key="Fuse"..i
			local text=tr(g.stone).."  "..owned.." / "..nextG.fuse.."    ›    "..tr(nextG.stone)
			u.buttons({key,text,ready and function()
				u.decide(key,tr("Потратить ")..nextG.fuse..tr(" ед. и получить ")..tr(nextG.stone).."?",function() u.action("fuse",nil,i) end)
			end or nil,ready})
		else
			u.line(tr(g.stone).."   ·   "..owned,color(i),15,32)
		end
	end
	if station=="Mining" then
		for i=M.MetalStart,#M.Ingredients do
			local ing=M.Ingredients[i]
			u.line(tr(ing.name).."   ·   "..(a.bank[ing.id] or 0),Color3.fromHex(ing.tone),15,32)
		end
	end
	u.buttons({"ReturnInventory",station=="Mining" and tr("К жиле") or tr("К рецепту"),function() u.switch(nil,station=="Mining" and "mine" or "forge") end})
	return tr("Материалы")
end
local function offers(u,c,station)
	local p=c.profile
	local a=p.armory
	for i,offer in ipairs(Data.Offers) do
		local owned=a.offers[offer.skin]
		local key="Bundle"..i
		u.line(tr(offer.label),Color3.fromHex(offer.tone),18,33)
		u.line(tr("Облик   ·   ")..tr(Data.Grades[offer.grade].stone).." ×"..offer.stones..tr("   ·   Печати ×")..offer.seals,u.white,14,30)
		if not owned then
			u.buttons({key,offer.cost..tr(" кристаллов"),function()
				u.decide(key,tr("Купить «")..tr(offer.label)..tr("» за ")..offer.cost..tr(" крист.?"),function() u.action("bundle",nil,i) end)
			end})
		else
			local wearing=a.outfits[c.hero]==i
			local has=table.find(p.roster,c.hero)
			u.buttons({"Outfit"..i,has and ((wearing and tr("Снять") or tr("Надеть")).."  ·  "..tr(Heroes[c.hero].name)) or tr("Получено"),
				has and function() u.action("outfit",nil,wearing and 0 or i) end or nil})
		end
	end
	local packs=p.shop and p.shop.packs
	if packs and #packs>0 then
		u.line(tr("Пополнить кристаллы"),u.pale,14,31)
		local group={}
		for i,pack in ipairs(packs) do table.insert(group,{"Crystals"..i,"+"..pack.crystals,function() u.pack(pack) end}) end
		u.buttons(table.unpack(group))
	else
		u.line(tr("Пополнение кристаллов пока закрыто"),u.pale,13,39)
	end
	u.buttons({"ReturnOffers",tr("Вернуться"),function() u.switch(nil,station=="Mining" and "picks" or "forge") end})
	return tr("Наборы")
end
local routes={smelt=smelt,forge=forge,mine=mine,picks=picks,odds=odds,offers=offers,stock=stock,etch=etch}
function Pages.draw(u,c,station,key)
	return routes[key](u,c,station)
end
return Pages
