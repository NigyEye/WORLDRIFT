local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ItemData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemData"))
local HeroData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeroData"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local C = UiKit.Colors
local D = require(script.Parent:WaitForChild("ItemBuildData"))

local ItemShop = {}
local Ledger = require(script.Parent:WaitForChild("Ledger"))
local items = ItemData.Items
local statLabels = {
	AttackDamage = { "К силе атаки", "+%g" }, Arcanum = { "К аркануму", "+%g" },
	Armor = { "К броне", "+%g" }, Lifesteal = { "Вампиризм", "%.0f%%", 100 },
	HpRegen = { "Восстановление ХП", "+%g/с" }, AuraHpRegen = { "Восстановление ХП союзников", "+%g/с" },
	SpiritualResist = { "Сопротивление духовному урону", "+%.0f%%", 100 },
	AttackSpeed = { "Скорость атаки", "+%.0f%%", 100 },
	BlockWindow = { "Набор стойки за удар", "+%g%%", 100 * Config.Block.WindowWeight }, Reflect = { "Отражение урона", "%.0f%%", 100 },
	PercentHpMax = { "Урон от максимального ХП цели", "%.0f%%", 100 },
	PercentHpCurrent = { "Урон от текущего ХП цели", "%.0f%%", 100 },
}
local passiveText = {
	StripAdaptation = "Попадания снимают заряды адаптации.",
	BreakReflect = "Попадания игнорируют отражение.",
	CanCounterUncounterable = "Позволяет контратаковать неконтрируемый удар.",
	AstralOnHit = ("Уводит в астрал от входящего удара. Откат %d с."):format(Config.Astral.ItemCooldown),
}

local ItemIcons = require(script.Parent:WaitForChild("ItemIcons"))
local wallet = Color3.fromRGB(255,215,137)
local dim = Color3.fromRGB(190,182,207)
local ready = Color3.fromRGB(145,232,197)

-- Предварительная проверка для интерфейса. Решение и списание остаются на сервере.
local function fitsWithInventory(held, id, quotedComponents)
	if #held < ItemData.Slots then return true end
	if not quotedComponents then
		local _, used = ItemData.Quote(id,held)
		quotedComponents = used
	end
	if next(quotedComponents) then return true end
	-- Последний компонент сразу соберётся и освободит слот.
	if not items[id].recipe then
		local after = table.clone(held)
		table.insert(after,id)
		for product,def in items do
			if def.recipe then
				local _,parts = ItemData.Quote(product,after)
				local count = 0
				for _ in parts do count += 1 end
				if count == #def.recipe then return true end
			end
		end
	end
	return false
end

function ItemShop.canFit(unit, id)
	if not unit or not items[id] then return false end
	return fitsWithInventory(unit.inventory or {}, id)
end

-- Нажатие и отпускание должны относиться к одному предложению.
function ItemShop.bindPurchase(button, offer, submit)
	local pressedUnit, pressedItem, pressedVersion
	local function pointer(input)
		return input and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch)
	end
	button.InputBegan:Connect(function(input)
		if pointer(input) then pressedUnit, pressedItem, pressedVersion = offer() end
	end)
	button.Activated:Connect(function(input)
		local uid, id, version = offer()
		if not uid or not id or not button.Interactable then return end
		if pointer(input) and (uid ~= pressedUnit or id ~= pressedItem or version ~= pressedVersion) then return end
		pressedUnit, pressedItem, pressedVersion = nil, nil, nil
		submit(uid, id, version)
	end)
end

function ItemShop.shade(panel)
	local veil = UiKit.frame(panel.Parent,UDim2.fromScale(1,1),UDim2.new(),D.Veil,D.VeilTransparency)
	veil.Name = panel.Name.."Veil"
	veil.Active = true
	veil.ZIndex = panel.ZIndex - 2
	veil.Visible = panel.Visible
	panel:GetPropertyChangedSignal("Visible"):Connect(function() veil.Visible = panel.Visible end)
	panel.Destroying:Once(function() veil:Destroy() end)
end

local function tint(b,color)
	if b:GetAttribute("LiquidBaseColor") == color then return end
	b:SetAttribute("LiquidBaseColor",color)
	b.BackgroundColor3 = color
end

local function button(parent, name, text, size, pos, color)
	local b = UiKit.button(parent,"",size,pos,function() end,"quiet")
	b:SetAttribute("FixedHover",true)
	b.Name = name
	b.Text = text
	b.TextColor3 = C.Text
	b.TextSize = D.Label
	tint(b,color)
	return b
end

local function column(parent,name,gap)
	local list = Instance.new("ScrollingFrame")
	list.Name = name
	list.ScrollBarThickness = D.Scroll
	list.ScrollBarImageColor3 = C.Petal
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.CanvasSize = UDim2.new()
	list.ZIndex = parent.ZIndex + 1
	list.Parent = parent
	local stack = Instance.new("UIListLayout")
	stack.Padding = UDim.new(0,gap)
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	stack.Parent = list
	return list
end

local function caption(parent,text,size,pos,fontSize,color,align)
	local label = UiKit.label(parent,text,size,pos,fontSize,color,align)
	label.TextYAlignment = Enum.TextYAlignment.Center
	return label
end

function ItemShop.describe(id)
	local def = items[id]
	local lines = {}
	for key,number in def.stats or {} do
		local spec = statLabels[key]
		if spec then table.insert(lines,spec[2]:format(number*(spec[3] or 1)).."  "..spec[1]) end
	end
	table.sort(lines)
	for flag,active in def.flags or {} do
		if active and passiveText[flag] then table.insert(lines,passiveText[flag]) end
	end
	return lines
end

local function getProfile()
	local remote = ReplicatedStorage.Remotes:FindFirstChild("GetProfile")
	return remote and remote:InvokeServer()
end

function ItemShop.mount(gui,request,mobile,readProfile)
	readProfile = readProfile or getProfile
	local panel = UiKit.panel(gui,UDim2.fromOffset(692,464),UDim2.fromScale(.5,.5),false,1)
	panel.Name = "BattleShop"
	panel.AnchorPoint = Vector2.new(.5,.5)
	panel.ZIndex = D.ShopLayer
	panel.Visible = false
	panel.Active = true
	panel.SelectionGroup = true
	ItemShop.shade(panel)
	Ledger.attach(panel,true,false,D.Mist)
	local seal = Ledger.seal(panel,"Visor",D.Seal,UDim2.fromOffset(10,32))
	local target = mobile and mobile.ItemTargetHeight or 40
	local title = caption(panel,"Снаряжение",UDim2.new(1,-262,0,30),UDim2.fromOffset(58,8),20,D.Active)
	local recipient = caption(panel,"",UDim2.new(1,-180,0,21),UDim2.fromOffset(58,36),13,C.Text)
	recipient.Name = "PurchaseRecipient"
	local balance = caption(panel,"",UDim2.fromOffset(112,30),UDim2.new(1,-226,0,8),14,wallet,Enum.TextXAlignment.Right)
	local close = button(panel,"CloseBattleShop","Закрыть",UDim2.fromOffset(90,target),UDim2.new(1,-102,0,9),D.Quiet)
	close.Activated:Connect(function() panel.Visible = false end)
	local list = column(panel,"ItemList",5)
	local body = UiKit.frame(panel,UDim2.new(),UDim2.new(),C.InkLight,1)
	body.Name = "ItemDetails"
	body.ZIndex = panel.ZIndex + 1
	local heading = caption(body,"",UDim2.new(1,-66,0,44),UDim2.fromOffset(56,5),16,D.Active)
	local summary = column(body,"ItemSummary",10)
	summary.Position = UDim2.fromOffset(12,54)
	summary.Size = UDim2.new(1,-24,1,-target-102)
	local function line(index,color)
		local l = UiKit.label(summary,"",UDim2.new(1,-8,0,0),UDim2.new(),13,color)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.LayoutOrder = index
		l.LineHeight = 1.16
		return l
	end
	local stats = line(1,C.Text)
	local recipe = line(2,dim)
	local inventory = line(3,C.Moon)
	inventory.Name = "BattleInventory"
	local slots = UiKit.frame(summary,UDim2.new(1,-8,0,33),UDim2.new(),C.Ink,1)
	slots.LayoutOrder = 4
	slots.ZIndex = summary.ZIndex + 1
	local feedback = caption(body,"",UDim2.new(1,-24,0,34),UDim2.new(0,12,1,-target-44),12,C.Petal)
	feedback.Name = "PurchaseFeedback"
	local buy = button(body,"BuyBattleItem","",UDim2.new(1,-24,0,target),UDim2.new(0,12,1,-target-10),C.Petal)
	local function resize()
		local v = gui.AbsoluteSize
		if v.X <= 32 or v.Y <= 56 then return end
		local width = math.min(692,v.X-24)
		local narrow = width < 510 and v.Y >= 440
		local height = math.min(narrow and 640 or (mobile and 464 or 428),v.Y-32)

		panel.Size = UDim2.fromOffset(width,height)
		title.TextSize = width < 400 and 15 or 20
		local x = width < 440 and 16 or 58
		seal.Visible = width>=440
		title.Size = UDim2.new(1,-x-202,0,30)
		title.Position = UDim2.fromOffset(x,8)
		recipient.Position = UDim2.fromOffset(x,36)
		title.TextScaled = true
		local cap=title:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint",title)
		cap.MaxTextSize=title.TextSize
		balance.Size = UDim2.fromOffset(91,30)
		balance.Position = UDim2.new(1,-202,0,8)
		list.Position = UDim2.fromOffset(12,64)
		if narrow then
			local split = math.round((height-84)*(mobile and mobile.ShopListFraction or .38))
			list.Size = UDim2.new(1,-24,0,split)
			body.Position = UDim2.fromOffset(12,72+split)
			body.Size = UDim2.new(1,-24,1,-84-split)
		else
			list.Size = UDim2.new(.5,-14,1,-76)
			body.Position = UDim2.new(.5,4,0,64)
			body.Size = UDim2.new(.5,-16,1,-76)
		end
	end
	local connection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	panel.Destroying:Once(function() connection:Disconnect() end)
	resize()

	local unit, selected, detailIcon, lastInventory
	local rows = {}
	local profiles, lastPlanKey, nextItem, manual, lastView
	local pending, latest, expires = 0, 0, nil
	local generation, failures, retryAt = 0, 0, 0
	local player = game:GetService("Players").LocalPlayer
	local changed = player:GetAttributeChangedSignal("InMatch"):Connect(function()
		generation += 1
		failures, retryAt = 0, 0
		unit, manual = nil, false
		pending, latest, expires = 0, 0, nil
		profiles, lastPlanKey, nextItem, lastView = nil, nil, nil, nil
		panel.Visible = false
	end)
	panel.Destroying:Once(function()
		generation += 1
		changed:Disconnect()
	end)
	local function selectItem(id)
		selected = id
		local def = items[id]
		heading.Text = def.name
		if detailIcon then detailIcon:Destroy() end
		detailIcon = ItemIcons.mount(body,id,36,UDim2.fromOffset(12,9))
		local lines = ItemShop.describe(id)
		stats.Text = table.concat(lines,"\n")
		local components = {}
		for _,part in def.recipe or {} do table.insert(components,items[part].name) end
		recipe.Text = def.recipe and ("%s\nПолная цена %d зол. Скидка за компоненты уже учтена."):format(table.concat(components," + "),def.cost)
			or "Пассивный эффект. При сборке компонент заменится готовым предметом."
		summary.CanvasPosition = Vector2.zero
	end
	local ids = {}
	for id in items do table.insert(ids,id) end
	table.sort(ids,function(a,b)
		if (items[a].recipe ~= nil) ~= (items[b].recipe ~= nil) then return items[a].recipe == nil end
		if items[a].cost ~= items[b].cost then return items[a].cost < items[b].cost end
		return items[a].name < items[b].name
	end)
	local function arrange(held)
		local hero = unit and unit.heroId
		local plan = hero and profiles and profiles[hero] and profiles[hero].itemBuild or {}
		local key = (hero or "")..":"..table.concat(held,"/")..":"..table.concat(plan,"/")
		if key == lastPlanKey then return end
		lastPlanKey = key
		local missing = ItemData.PendingBuild(plan,held)
		nextItem = missing[1]
		if not manual then
			local first = nextItem or plan[#plan] or ids[1]
			if selected ~= first then selectItem(first) end
			list.CanvasPosition = Vector2.zero
		end
		for id,row in rows do
			local price, used = ItemData.Quote(id,held)
			row.price = price
			row.fits = unit and fitsWithInventory(held,id,used) or false
			local rank = table.find(missing,id)
			row.frame.LayoutOrder = rank or ItemData.Slots + row.order
			row.label.Text = rank and ("Сборка %d/%d\n%s"):format(#plan-#missing+rank,#plan,items[id].name) or items[id].name
			if rank then
				row.label.TextScaled = true
				local lock = row.label:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint",row.label)
				lock.MaxTextSize = 12
			end
			row.label.TextColor3 = rank and wallet or C.Text
		end
	end
	local function update()
		local held = unit and unit.inventory or {}
		arrange(held)
		local gold = unit and unit.gold or 0
		local view = lastPlanKey..":"..tostring(selected)..":"..math.floor(gold)..":"..tostring(unit and unit.alive)
		if lastView == view then return end
		lastView = view
		recipient.Text = unit and HeroData[unit.heroId].name or "Выберите героя"
		balance.Text = ("%d зол."):format(gold)
		for id,row in rows do
			local price = row.price
			local fits = row.fits
			local enabled = unit and unit.alive and gold >= price and fits or false
			row.fast.Interactable = enabled
			tint(row.fast,enabled and D.Available or D.Disabled)
			row.fast.TextColor3 = enabled and C.Text or dim
			row.fast.Text = enabled and ("Купить\n%d"):format(price) or (unit and not fits and "Занято" or ("%d зол."):format(price))
			tint(row.info,id == selected and D.Selected or D.Quiet)
			if id == selected then
				buy.Interactable = enabled
				tint(buy,enabled and D.Available or D.Disabled)
				buy.TextColor3 = enabled and C.Text or dim
				if not unit then buy.Text = "Выберите героя"
				elseif not unit.alive then buy.Text = "Герой выбыл"
				elseif not fits then buy.Text = "Нет места"
				elseif gold < price then buy.Text = ("Не хватает %d зол."):format(price-gold)
				else buy.Text = ("Купить за %d зол."):format(price) end
			end
		end
		local key = table.concat(held,"/")
		if lastInventory ~= key then
			lastInventory = key
			slots:ClearAllChildren()
			local names = {}
			for i = 1,ItemData.Slots do
				local id = held[i]
				local inset = (i-1)*D.CellStep
				if id then
					ItemIcons.mount(slots,id,D.Cell,UDim2.fromOffset(inset,0))
					table.insert(names,items[id].name)
				else
					local cell = caption(slots,tostring(i),UDim2.fromOffset(D.Cell,D.Cell),UDim2.fromOffset(inset,0),12,D.Empty,Enum.TextXAlignment.Center)
					Ledger.attach(cell,false)
				end
			end
			inventory.Text = ("Инвентарь  %d/%d"):format(#held,ItemData.Slots)..(#held > 0 and ("\n"..table.concat(names," · ")) or "")
		end
	end
	for i,id in ids do
		local def = items[id]
		local row = UiKit.frame(list,UDim2.new(1,-7,0,target+6),UDim2.new(),C.Ink,1)
		row.LayoutOrder = i
		row.Name = id
		row.ZIndex = list.ZIndex + 1
		local info = button(row,"Details","",UDim2.new(1,-74,1,0),UDim2.new(),C.InkLight)
		ItemIcons.mount(info,id,32,UDim2.new(0,6,.5,-16))
		local label = caption(info,def.name,UDim2.new(1,-49,1,0),UDim2.fromOffset(44,0),12,C.Text)
		local fast = button(row,"QuickBuy","",UDim2.new(0,69,1,0),UDim2.new(1,-69,0,0),ready)
		fast.TextSize = 12
		rows[id] = {info=info,fast=fast,frame=row,order=i,label=label}
		info.Activated:Connect(function()
			manual = id ~= nextItem
			feedback.Text = ""
			selectItem(id)
			update()
		end)
		ItemShop.bindPurchase(fast, function()
			if panel.Visible and unit then return unit.id, id, unit.inventoryVersion end
		end, function(uid, product, version)
			manual = product ~= nextItem
			selectItem(product)
			update()
			request(uid, product, version)
		end)
	end
	ItemShop.bindPurchase(buy, function()
		if panel.Visible and unit then return unit.id, selected, unit.inventoryVersion end
	end, request)
	-- Повтор на очередном снимке боя. Пока нет ответа, не подставляем чужой порядок.
	local function postpone()
		failures = math.min(failures + 1, #D.RetryDelays)
		retryAt = os.clock() + D.RetryDelays[failures]
	end
	local function loadPlans()
		if profiles or not player:GetAttribute("InMatch") then return end
		if expires then
			if os.clock() < expires then return end
			expires = nil
			postpone()
		end
		-- InvokeServer может ждать дольше матча. Ограничиваем число подвисших
		-- чтений и принимаем ответ только последней попытки в текущем матче.
		if pending >= D.MaxPendingProfiles or os.clock() < retryAt then return end
		pending += 1
		latest += 1
		local current, attempt = generation, latest
		expires = os.clock() + D.ProfileTimeout
		task.spawn(function()
			local ok, snapshot = pcall(readProfile)
			if current ~= generation then return end
			pending -= 1
			if attempt ~= latest then return end
			local expired = expires == nil
			expires = nil
			if not ok or type(snapshot) ~= "table" or type(snapshot.heroes) ~= "table" then
				if not expired then postpone() end
				return
			end
			profiles = snapshot.heroes
			lastPlanKey = nil
			if panel.Visible then update() elseif unit then arrange(unit.inventory or {}) end
		end)
	end
	return {
		panel = panel,
		setPlans = function(plans)
			if not player:GetAttribute("InMatch") then return end
			-- Даже очень поздний GetProfile уже не должен изменить сборку этого боя.
			latest += 1
			expires, failures, retryAt = nil, 0, 0
			profiles = plans
		end,
		nextPlanned = function()
			return nextItem, profiles == nil, profiles == nil and failures > 0
		end,
		setUnit = function(nextUnit)
			if (unit and unit.id) ~= (nextUnit and nextUnit.id) then
				panel.Visible = false
				feedback.Text = ""
				manual, lastPlanKey, lastView = false, nil, nil
			end
			unit = nextUnit
			if unit then loadPlans() end
			if panel.Visible then update() elseif unit then arrange(unit.inventory or {}) end
		end,
		toggle = function()
			if panel.Visible then panel.Visible = false return end
			if not unit then return end
			manual, lastPlanKey, lastView = false, nil, nil
			feedback.Text = ""
			panel.Visible = true
			loadPlans()
			update()
			require(script.Parent.SakuraMotion).window(panel)
		end,
		report = function(unitId,itemId,ok,result)
			if not unit or unit.id ~= unitId then return end
			local errors = { inventory_changed = "Инвентарь уже изменился", inventory_full = "В инвентаре нет места", not_enough_gold = "Не хватает золота" }
			feedback.Text = ok and ("Куплено: %s за %d"):format(items[itemId].name,result) or (errors[result] or "Покупка не прошла")
			feedback.TextColor3 = ok and ready or C.Bad
		end,
	}
end

return ItemShop
