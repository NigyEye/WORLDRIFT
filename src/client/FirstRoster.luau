-- Первую тройку набираем в том же зале, где потом меняем команду.
local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local shared=game:GetService("ReplicatedStorage").Shared
local heroes=require(shared:WaitForChild("HeroData"))
local need=require(shared:WaitForChild("ProgressionConfig")).StartRosterSize
local water=require(script.Parent:WaitForChild("HallButtons")).water
local kit=require(script.Parent:WaitForChild("UiKit"))
local D=require(script.Parent:WaitForChild("HeartwoodData")).FirstRoster

local function control(parent,name,text,size,position,mood,action)
	local button=water(parent,text,size,position,action,"quiet")
	button.Name=name
	button.TextWrapped=true
	button.TextSize=D.Label
	button:SetAttribute("ImmediateActivation",true)
	kit.setButtonMood(button,mood)
	return button
end

local function mount(gui,stands,detail,top,selected,draft,change,confirm)
	local key=table.concat(draft,"/")
	local existing=stands and stands:FindFirstChild("FirstRoster")
	if existing then
		local prior=stands.HallBar:FindFirstChild("PickStarter",true) or stands.HallBar:FindFirstChild("ConfirmStarters",true)
		if prior and existing:GetAttribute("Draft")==key then
			prior.Text=if #draft==need then tr("ПОДТВЕРДИТЬ") else (table.find(draft,selected) and tr("УБРАТЬ") or tr("ВЫБРАТЬ")).."  "..#draft.."/"..need
			return top
		end
		if prior then prior.Parent:Destroy() end
		existing:Destroy()
	end
	local full=#draft==need
	local picked=table.find(draft,selected)
	local function act()
		if full then confirm() else change(stands and stands:GetAttribute("SelectedHero") or selected) end
	end
	local action=full and tr("ПОДТВЕРДИТЬ") or (picked and tr("УБРАТЬ") or tr("ВЫБРАТЬ")).."  "..#draft.."/"..need
	local tint=full and D.Confirm or D.Focus
	local slots=kit.frame(stands or detail,UDim2.new(1,0,0,D.Height),UDim2.fromOffset(0,top),nil,1)
	slots.Name="FirstRoster"
	slots:SetAttribute("Draft",key)
	local buttons={}
	for i=1,need do
		local id=draft[i]
		local role=i==1 and tr("В бой") or tr("Резерв")
		local caption=i.." · "..role..(id and "\n"..tr(heroes[id].name) or "")
		local mood=id and (i==1 and D.Lead or D.Focus) or D.Empty
		local b=control(slots,"RosterSlot"..i,caption,UDim2.new(1/need,-D.Gap,1,0),
			UDim2.new((i-1)/need,D.Gap/2,0,0),mood,function() if id then change(id) end end)
		b:SetAttribute("RosterIndex",i)
		b:SetAttribute("HoldsHero",id~=nil)
		b.Interactable=id~=nil
		b.Selectable=b.Interactable
		buttons[i]=b
	end
	local name=full and "ConfirmStarters" or "PickStarter"
	if not stands then
		local y=top+D.Height+D.Gap
		local primary=control(detail,name,action,UDim2.new(1,0,0,D.Height),UDim2.fromOffset(0,y),tint,act)
		primary:SetAttribute("DraftCount",#draft)
		return y+D.Height+D.Gap
	end
	local bar=stands.HallBar
	local inspect=bar:FindFirstChild("InspectHero",true)
	local leave=stands:FindFirstChild("LeaveHeroes",true)
	inspect.Text=tr("НАВЫКИ")
	inspect.TextSize=D.Label
	inspect:SetAttribute("ImmediateActivation",true)
	local primary=control(bar,name,action,UDim2.new(),UDim2.new(),tint,act)
	primary:SetAttribute("DraftCount",#draft)
	local previous=bar:FindFirstChild("PreviousHero",true)
	local nextHero=bar:FindFirstChild("NextHero",true)
	leave.NextSelectionRight=previous
	previous.NextSelectionLeft=leave
	previous.NextSelectionRight=inspect
	inspect.NextSelectionLeft=previous
	inspect.NextSelectionRight=primary
	primary.NextSelectionLeft=inspect
	primary.NextSelectionRight=nextHero
	nextHero.NextSelectionLeft=primary
	for i,button in buttons do
		if button.Selectable then
			button.NextSelectionDown=primary
			if i>1 then button.NextSelectionLeft=buttons[i-1] end
			if i<#draft then button.NextSelectionRight=buttons[i+1] end
		end
	end
	if #draft>0 then primary.NextSelectionUp=buttons[#draft] end
	bar.Nameplate.TextSize=D.TitleSize
	bar.Nameplate.Text=tr(heroes[selected].name).."  ·  "..tr(heroes[selected].role)
	local hint=kit.label(slots,full and tr("Нажмите на имя сверху, чтобы освободить место") or
		tr("Первый герой вступит в бой, остальные останутся в резерве"),
		UDim2.new(1,0,0,D.HintHeight),UDim2.new(0,0,1,D.Gap),D.HintText,D.HintColor,Enum.TextXAlignment.Center)
	local function fit()
		local w=gui.AbsoluteSize.X
		local narrow=w<D.Compact
		local portrait=w<gui.AbsoluteSize.Y or w<D.MinHeaderWidth
		local left=portrait and D.Inset or D.CoreSpace
		local width=math.min(w-left-D.Inset,D.Width)
		local tall=gui.AbsoluteSize.Y>=D.DesktopHeight
		local y=(portrait or tall) and D.DesktopTop or D.Top
		local h=portrait and D.PortraitHeight or D.Height
		hint.Visible=tall and not portrait
		slots.Position=UDim2.fromOffset(math.max(left,(w-width)/2),y)
		slots.Size=UDim2.fromOffset(width,h)
		for _,b in buttons do b.TextSize=width<D.Width and D.Small or D.Label end
		local inner=math.min(D.Width,w-D.SideMargin*2-(narrow and 0 or D.BackWidth*2))
		bar.Size=UDim2.fromOffset(inner,D.Height)
		local split=math.floor((inner-D.ArrowInset*2-D.Gap)*.4)
		inspect.Parent.Size=UDim2.new(0,split,1,0)
		primary.Parent.Position=UDim2.fromOffset(D.ArrowInset+split+D.Gap,0)
		primary.Parent.Size=UDim2.new(1,-2*D.ArrowInset-split-D.Gap,1,0)
		local textSize=narrow and D.Small or D.Label
		primary.TextSize=textSize
		inspect.TextSize=textSize
		leave.Parent.Size=UDim2.fromOffset(D.BackWidth,D.Height)
		leave.Parent.Position=if portrait then UDim2.fromOffset(D.SideMargin,y+h+D.Gap)
			elseif narrow then UDim2.fromOffset(D.SideMargin,D.Top+D.Height+D.Gap)
			else UDim2.new(0,D.SideMargin,1,bar.Position.Y.Offset-D.Height)
	end
	local function reveal()
		slots.Visible=bar.Visible
	end
	local shown=bar:GetPropertyChangedSignal("Visible"):Connect(reveal)
	local resized=gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	slots.Destroying:Once(function() shown:Disconnect() resized:Disconnect() end)
	reveal()
	fit()
	return top
end
return {mount=mount}
