local Shared = game.ReplicatedStorage.Shared
local Items = require(Shared:WaitForChild("ItemData"))
local Heroes = require(Shared:WaitForChild("HeroData"))
local Icons = require(script.Parent:WaitForChild("ItemIcons"))
local Shop = require(script.Parent:WaitForChild("ItemShop"))
local C = Color3.fromRGB
local Dock = {}
local BuildData = require(script.Parent:WaitForChild("ItemBuildData"))
local Mobile = require(script.Parent:WaitForChild("MobileCombatData"))
local plans = {
	["Танк"]={"Plate","ThornedPlate","LifePearl","CounterSeal","SpiritBanner"},
	["Саппорт"]={"Bandage","LifePearl","SpiritBanner","AstralCloak","ThornedPlate"},
	["Адаптер"]={"Crystal","EtherBlade","ThornedPlate","VampireFang","SpiritBanner"},
	["Инициатор"]={"Blade","SealBreaker","CounterSeal","VampireFang","Splitter"},
}
local damage={"Blade","VampireFang","Splitter","SealBreaker","ThornedPlate"}
local function recommend(u,shop)
	local planned,loading,retrying = shop.nextPlanned()
	if loading then return nil,nil,retrying end
	if planned and Shop.canFit(u,planned) then
		return planned,Items.Quote(planned,u.inventory)
	end
	local plan = plans[Heroes[u.heroId].role] or damage
	for index,id in plan do
		if index==1 and (#u.inventory>0 or u.gold>=Items.Items[plan[2]].cost) then continue end
		if not table.find(u.inventory,id) and Shop.canFit(u,id) then
			return id,Items.Quote(id,u.inventory)
		end
	end
end

function Dock.decorate(button)
	local gloss=Instance.new("UIGradient")
	gloss.Rotation=80
	gloss.Color=ColorSequence.new(C(255,251,255),C(191,165,208))
	gloss.Parent=button
	local role=button.Name
	if role=="Ultimate" or role=="QuickBuy" or role=="AutoSkills" then
		local corner=button:FindFirstChildOfClass("UICorner")
		corner.CornerRadius=role=="QuickBuy" and UDim.new(0,5) or UDim.new(.5,0)
		if role=="Ultimate" then
			local function refresh()
				button.BackgroundColor3=C(116,73,38)
				button.TextColor3=C(255,230,159)
				button.BackgroundTransparency=button.Interactable and .04 or .68
			end
			button:GetPropertyChangedSignal("Interactable"):Connect(refresh)
			refresh()
		end
	end
	local D=require(script.Parent.ItemBuildData)
	local function sheen(offset)
		if game:GetService("GuiService").ReducedMotionEnabled then return end
		game:GetService("TweenService"):Create(gloss,TweenInfo.new(D.HoverTime),{Offset=offset}):Play()
	end
	button.MouseEnter:Connect(function() sheen(D.Highlight) end)
	button.MouseLeave:Connect(function() sheen(Vector2.zero) end)
end

function Dock.mount(gui,touch,shop,remotes)
	local panel=Instance.new("Frame")
	panel.Name="BattleDock"
	panel.Visible=false
	panel.AnchorPoint=Vector2.one
	panel.BackgroundTransparency=1
	panel.Parent=gui
	local auto,buy
	local function fit()
		if touch then
			local narrow=gui.AbsoluteSize.X < Mobile.NarrowControlsWidth
			local rows=narrow and Mobile.NarrowRows or 1
			local bottom=Mobile.ControlsBottom+rows*Mobile.ControlsHeight+(rows-1)*Mobile.ControlGap+Mobile.CardHeight+2*Mobile.CardGap
			local width=math.min(Mobile.DockWidth, math.max(Mobile.DockMinimum, math.floor(gui.AbsoluteSize.X*Mobile.DockFraction)))
			local h,g=Mobile.DockHeight,Mobile.DockGap
			local inline=narrow or gui.AbsoluteSize.Y-bottom-Mobile.Top-Mobile.CardHeight<2*h+g
			local total=inline and math.min(gui.AbsoluteSize.X-2*Mobile.DockInset,width*2+g) or width
			panel.Size=UDim2.fromOffset(total,inline and h or 2*h+g)
			panel.AnchorPoint=Vector2.new(inline and .5 or 1,1)
			panel.Position=UDim2.new(inline and .5 or 1,inline and 0 or -Mobile.DockInset,1,-bottom)
			auto.Size=UDim2.fromOffset(inline and total-width-g or width,h)
			buy.Position=UDim2.fromOffset(inline and total-width or 0,inline and 0 or h+g)
			buy.Size=UDim2.fromOffset(width,h)
			return
		end
		local wide=gui.AbsoluteSize.X>=1350
		panel.Size=UDim2.fromOffset(touch and 146 or 192,touch and 40 or 154)
		panel.Position=UDim2.new(1,-14,1,touch and -150 or wide and -17 or -188)
	end

	local function control(name,y,h,color)
		local b=Instance.new("TextButton")
		b.Name=name
		b.Size=UDim2.new(1,0,0,h)
		b.Position=UDim2.fromOffset(0,y)
		b.BackgroundColor3=color
		b.Text=""
		b.Font=Enum.Font.GothamBold
		b.TextSize=12
		b.TextColor3=C(255,237,245)
		b.Parent=panel
		Instance.new("UICorner",b).CornerRadius=UDim.new(0,10)
		Dock.decorate(b)
		return b
	end
	auto=control("AutoSkills",0,40,C(62,46,74))
	local flower=Instance.new("Frame",auto)
	flower.BackgroundTransparency=1
	flower.Position=UDim2.new(0,touch and 16 or 22,.5,0)
	flower.Size=UDim2.fromOffset(0,0)
	for i=1,5 do
		local a=i*math.pi*2/5
		local p=Instance.new("Frame",flower)
		p.AnchorPoint=Vector2.new(.5,.5)
		p.BorderSizePixel=0
		p.BackgroundColor3=C(255,172,205)
		p.Size=UDim2.fromOffset(6,10)
		p.Position=UDim2.fromOffset(math.sin(a)*6,-math.cos(a)*6)
		p.Rotation=math.deg(a)
		Instance.new("UICorner",p).CornerRadius=UDim.new(1,0)
	end
	buy=control("QuickBuy",48,60,C(52,42,66))
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local browse=control("Browse",116,38,C(120,63,97))
	browse.Text="СНАРЯЖЕНИЕ   ·   B"
	browse.Visible=not touch
	browse.Activated:Connect(shop.toggle)
	local function line(y,color)
		local l=Instance.new("TextLabel",buy)
		l.Position=UDim2.fromOffset(54,y)
		l.Size=UDim2.new(1,-58,0,17)
		l.TextColor3=color
		l.TextXAlignment=Enum.TextXAlignment.Left
		l.TextTruncate=Enum.TextTruncate.AtEnd
		l.Font=Enum.Font.GothamBold
		l.TextSize=12
		l.BackgroundTransparency=1
		return l
	end
	local who,title,cost=line(4,C(215,195,223)),line(21,C(255,245,251)),line(38,C(255,214,119))
	who.TextSize=10
	if touch then
		for i,l in {who,title,cost} do
			l.Size=UDim2.new(1,-45,0,15)
			l.Position=UDim2.fromOffset(41,2+(i-1)*15)
			l.TextSize=i==1 and 10 or 11
		end
		auto.TextSize=11
	end
	local unit,item,icon,locked,autoAt=nil,nil,nil,0,0
	auto.Activated:Connect(function()
		if unit and os.clock()>=autoAt then
			autoAt=os.clock()+require(Shared.Config).AutoSkills.ToggleGap
			remotes.SetAutoSkills:FireServer(not unit.autoSkills)
		end
	end)
	Shop.bindPurchase(buy,function()
		if unit and panel.Visible then return unit.id,item,unit.inventoryVersion end
	end,function(uid,product,version)
		if os.clock()>locked then
			locked=os.clock()+BuildData.QuickBuyGap
			remotes.BuyItem:FireServer(uid,product,version)
		end
	end)
	local notice=Instance.new("TextLabel",panel)
	notice.Size=UDim2.new(1,0,0,26)
	notice.Position=UDim2.fromOffset(0,-32)
	notice.BackgroundColor3=C(27,30,44)
	notice.TextColor3=C(155,242,216)
	notice.Font=Enum.Font.GothamBold
	notice.TextSize=touch and 10 or 12
	notice.TextTruncate=Enum.TextTruncate.AtEnd
	notice.Visible=false
	Instance.new("UICorner",notice).CornerRadius=UDim.new(0,8)
	local stamp=0
	remotes.ItemPurchaseResult.OnClientEvent:Connect(function(uid,id,ok,result)
		if not panel.Visible or not unit or unit.id~=uid then return end
		stamp+=1
		local key=stamp
		notice.Text=ok and ("Куплено · "..Items.Items[id].name) or result=="inventory_changed" and "Инвентарь уже изменился" or "Не удалось купить"
		notice.Visible=true
		task.delay(1.5,function() if key==stamp then notice.Visible=false end end)
	end)
	return function(u)
		unit=u
		panel.Visible=u~=nil and not shop.panel.Visible
		if not u then return end
		auto.Text=(touch and "      АВТО" or "     АВТОСКИЛЛЫ")..(u.autoSkills and "   ВКЛ" or "   ВЫКЛ")
		auto.BackgroundColor3=u.autoSkills and C(31,119,108) or C(62,46,74)
		
		local id,price,retrying=recommend(u,shop)
		buy.Visible=id~=nil or retrying==true
		if not id then
			item=nil
			buy.Interactable=false
			if icon then icon:Destroy() icon=nil end
			if retrying then
				who.Text=Heroes[u.heroId].name
				title.Text="Ждём сборку…"
				cost.Text="Доступен магазин"
				buy.BackgroundColor3=C(48,42,62)
			end
			return
		end
		if item~=id then
			if icon then icon:Destroy() end
			icon=Icons.mount(buy,id,touch and 30 or 38,touch and UDim2.fromOffset(6,10) or UDim2.fromOffset(9,11))
			item=id
		end
		who.Text=Heroes[u.heroId].name
		title.Text=Items.Items[id].name
		buy.Interactable=u.gold>=price
		cost.Text=buy.Interactable and ("Купить  ·  %d"):format(price) or ("Ещё %d золота"):format(price-u.gold)
		buy.BackgroundColor3=buy.Interactable and C(100,65,33) or C(48,42,62)
	end
end
return Dock
