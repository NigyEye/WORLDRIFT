-- Список желаемых покупок. До матча нельзя получить ни предметы, ни скидку.
local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local items = require(game:GetService("ReplicatedStorage").Shared.ItemData)
local icons = require(script.Parent:WaitForChild("ItemIcons"))
local shop = require(script.Parent:WaitForChild("ItemShop"))
local kit = require(script.Parent:WaitForChild("UiKit"))
local skin = require(script.Parent:WaitForChild("HeroFrost"))
local D = require(script.Parent:WaitForChild("ItemBuildData"))
local C = kit.Colors

local function open(gui, source, heroId, heroName, initial, save)
	if gui:FindFirstChild("ItemBuildEditor") then return end
	local draft = items.PendingBuild(initial, {})
	local panel = kit.panel(gui, UDim2.new(), UDim2.fromScale(.5,.5))
	panel.Name = "ItemBuildEditor"
	panel.Active = true
	panel.SelectionGroup = true
	panel.AnchorPoint = Vector2.one * .5
	local function resize()
		local available = gui.AbsoluteSize - Vector2.one * D.Margin
		panel.Size = UDim2.fromOffset(math.min(available.X,D.Width), math.min(available.Y,D.Height))
	end
	resize()
	local resized = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	local leaving = source.Destroying:Once(function() panel:Destroy() end)
	panel.Destroying:Once(function()
		resized:Disconnect()
		leaving:Disconnect()
	end)
	local function center(parent,text,size,pos,font,color)
		local label = kit.label(parent,text,size,pos,font,color,Enum.TextXAlignment.Center)
		label.TextYAlignment = Enum.TextYAlignment.Center
		return label
	end
	local x = D.Inset
	center(panel,tr("Сборка · ")..heroName,UDim2.new(1,-2*x,0,D.Header),UDim2.fromOffset(x,0),D.Heading,C.Petal)
	local hint = center(panel,"",UDim2.new(1,-2*x,0,D.HintHeight),UDim2.fromOffset(x,D.HintY),D.Detail,C.Text)
	local slots, saving = {}, false
	local function redraw()
		local total = 0
		for i,slot in slots do
			local id = draft[i]
			if slot.icon then slot.icon:Destroy() end
			slot.button.Text = id and "" or tostring(i)
			slot.number.Visible=id~=nil
			if id then
				total += items.Items[id].cost
				slot.icon = icons.mount(slot.button,id,D.Icon,UDim2.new(.5,-D.Icon/2,.5,-D.Icon/2))
			end
		end
		hint.Text = #draft > 0 and (tr("Цена в бою · %d зол.   Нажмите на слот, чтобы убрать предмет.")):format(total)
			or tr("Добавьте предметы в порядке покупки. Золото тратится только в бою.")
	end
	local shelf = kit.frame(panel,UDim2.new(1,-2*x,0,D.Target),UDim2.fromOffset(x,D.SlotY),C.Ink,1)
	for i=1,items.Slots do
		local button = kit.button(shelf,tostring(i),UDim2.new(1/items.Slots,-D.Gap,1,0),
			UDim2.new((i-1)/items.Slots,D.Gap/2,0,0),function()
				if saving or not draft[i] then return end
				table.remove(draft,i)
				redraw()
			end)
		button.Name = "RemoveSlot"..i
		local order=kit.label(button,tostring(i),UDim2.fromOffset(D.OrderSize+3,D.OrderSize+3),UDim2.fromOffset(5,3),D.OrderSize,D.OrderColor)
		order.Name="PurchaseOrder"
		order.ZIndex=button.ZIndex+5
		slots[i] = {button=button,number=order}
	end
	local list = Instance.new("ScrollingFrame")
	list.Name = "BuildCatalog"
	list.Position = UDim2.fromOffset(x,D.ListY)
	list.Size = UDim2.new(1,-2*x,1,-D.ListY-D.Footer)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = D.Scroll
	list.Parent = panel
	local stack = Instance.new("UIListLayout",list)
	stack.Padding = UDim.new(0,D.RowGap)
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	local catalog = {}
	for id,item in items.Items do
		if item.recipe then table.insert(catalog,id) end
	end
	table.sort(catalog,function(a,b)
		local l,r=items.Items[a],items.Items[b]
		if l.cost==r.cost then return a<b end
		return l.cost<r.cost
	end)
	for i,id in catalog do
		local item = items.Items[id]
		local row = kit.frame(list,UDim2.new(1,-D.RowGap,0,D.Tile),nil,C.Ink,1)
		row.LayoutOrder = i
		row.Name = "BuildItem_"..id
		if i%2==1 then require(script.Parent.Ledger).attach(row,false) end
		icons.mount(row,id,D.Icon,UDim2.fromOffset(D.Gap,(D.Tile-D.Icon)/2))
		local start = D.Icon + D.Gap*2
		row.AutomaticSize = Enum.AutomaticSize.Y
		local text = kit.label(row,"",UDim2.new(1,-D.PriceWidth-start-D.Gap*2,0,0),UDim2.fromOffset(start,D.Recess),D.Detail,C.Text)
		text.AutomaticSize = Enum.AutomaticSize.Y
		text.RichText = true
		text.Text = ("<font size='%d'><b>%s</b></font>\n<font color='#B2C4E0'>%s</font>"):format(
			D.Label,tr(item.name),table.concat(shop.describe(id),"  ·  "))
		local pad = Instance.new("UIPadding",text)
		pad.PaddingBottom = UDim.new(0,D.Recess)
		local add = kit.button(row,"+ "..item.cost,UDim2.fromOffset(D.PriceWidth-D.Gap,D.Target),
			UDim2.new(1,-D.PriceWidth-D.Gap,0,(D.Tile-D.Target)/2),function()
				if saving then return end
				if #draft>=items.Slots then hint.Text=tr("Сборка заполнена. Освободите слот сверху.") return end
				table.insert(draft,id)
				redraw()
			end)
		add.TextSize = D.Label
		add.Name = "Add_"..id
	end
	local bottom = -(D.Footer+D.Target)/2
	local cancel = kit.button(panel,tr("Отмена"),UDim2.new(.4,-x-D.Gap,0,D.Target),UDim2.new(0,x,1,bottom),function()
		if not saving then panel:Destroy() end
	end)
	cancel.Name = "CancelBuild"
	local submit = kit.button(panel,tr("Сохранить"),UDim2.new(.6,-x-D.Gap,0,D.Target),UDim2.new(.4,D.Gap,1,bottom),function()
		if saving then return end
		saving = true
		hint.Text = tr("Сохраняем сборку…")
		local ok = save(heroId,table.clone(draft))
		if not panel.Parent then return end
		if ok then panel:Destroy() else
			saving = false
			hint.Text = tr("Не удалось сохранить. Повторите попытку.")
		end
	end)
	submit.Name = "SaveBuild"
	skin.apply(panel,heroId)
	panel.ZIndex = D.Layer
	shop.shade(panel)
	for _,child in panel:GetDescendants() do
		if child:IsA("GuiObject") then
			child.ZIndex += D.Layer
			if child:IsA("TextButton") then
				child:SetAttribute("FixedHover",true)
				child:SetAttribute("ImmediateActivation",true)
			end
		end
	end
	redraw()
end

return {open=open}
