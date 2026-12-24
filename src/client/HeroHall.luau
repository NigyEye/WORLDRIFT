local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local RS=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local HallButtons=require(script.Parent:WaitForChild("HallButtons"))
local Visual=require(RS:WaitForChild("Shared"):WaitForChild("HeroVisual"))
local Data=require(RS:WaitForChild("Shared"):WaitForChild("HeroData"))
local Aspects=require(RS:WaitForChild("Shared"):WaitForChild("AspectData"))
local Hall={}
local Travel=require(script.Parent:WaitForChild("ChamberTravel"))
local GuiService=game:GetService("GuiService")

-- До конца пролёта камеры кнопки скрыты. Возвращаем фокус на прежнее действие.
function Hall.restoreFocus(layer,name)
	local function selectVisible()
		if not layer.Visible or not layer.Parent then return end
		layer:SetAttribute("PendingFocus",nil)
		local function find(key) return layer:FindFirstChild(key,true) end
		local control=find(name)
		if layer.HallJournal.Visible then
			if not control or not control:IsDescendantOf(layer.HallJournal) then control=find("CloseJournal") end
		elseif not control or not control:IsA("GuiButton") or not control.Interactable or control:IsDescendantOf(layer.HallJournal) then
			control=find("PickStarter") or find("ConfirmStarters") or find("InspectHero")
		end
		if control and control.Selectable then GuiService.SelectedObject=control end
	end
	if layer.Visible then selectVisible() else
		layer:SetAttribute("PendingFocus",name)
		layer:GetPropertyChangedSignal("Visible"):Once(selectVisible)
	end
end
local startCount=require(RS:WaitForChild("Shared"):WaitForChild("ProgressionConfig")).StartRosterSize
local D=require(script.Parent:WaitForChild("HeartwoodData"))

local current
function Hall.mount(gui,room,ids,selected,profile,selectHero,leave,draft)
	if current and current.layer.Parent==gui then
		if current.room==room and current.drafting==(draft~=nil) then
			current.refresh(selected,profile,draft)
			return current.layer,current.drawer
		end
		current.layer:Destroy()
	end
	local layer=Instance.new("Frame")
	layer.Name="HallControls"
	layer.Size=UDim2.fromScale(1,1)
	layer.BackgroundTransparency=1
	layer.Parent=gui
	local departed=room:FindFirstChild("DepartingPortraits")
	if departed then departed:Destroy() end
	local group=Instance.new("Folder")
	group.Name="Exhibit"
	group.Parent=room
	local index=table.find(ids,selected)
	local function at(delta)
		if draft and #draft==startCount then
			return draft[((table.find(draft,selected) or 1)-1+delta)%#draft+1]
		end
		return ids[(index-1+delta)%#ids+1]
	end
	local display,figures={},{}
	-- The deferred importer requires model.Parent. Keep staged models together
	-- outside Workspace until all three have their complete rig and bounds.
	local backstage=Instance.new("Folder")
	backstage.Name="StandReserve"
	local pool,retired={},{}
	local waiting=false
	local function figure(id)
		local school=Aspects.Apply(Data[id],Aspects.Get(id,(profile.heroAspects or {})[id] or Aspects.GetDefault(id))).attackType
		local item=pool[id]
		if item and item:GetAttribute("AttackType")~=school then
			table.insert(retired,item)
			item=nil
		end
		if not item then
			item=Visual.create(id,school,CFrame.identity,1,false)
			item:SetAttribute("ShowcaseMotion",true)
			item.Parent=backstage
			pool[id]=item
		end
		return item
	end
	local function arrange()
		local upcoming={at(-1),selected,at(1)}
		if draft then
			local pinned={}
			for _,id in draft do
				if id~=selected then table.insert(pinned,id) end
			end
			upcoming[1]=pinned[1] or upcoming[1]
			upcoming[3]=pinned[2] or upcoming[3]
			if upcoming[1]==upcoming[3] then upcoming[3]=at(-1) end
		end
		waiting=false
		for _,id in upcoming do
			local m=figure(id)
			if not m:FindFirstChild("ImportedHeroRig") or not m:GetAttribute("MeshSize") then waiting=true end
		end
		if waiting then return end
		display=upcoming
		for _,item in retired do item:Destroy() end
		table.clear(retired)
		for id,item in pool do
			if item.Parent==group and not table.find(display,id) then item.Parent=backstage end
		end
		for i,id in display do
			local stats=profile.heroes and profile.heroes[id]
			local stand=room["Stand"..i]
			local scale=id=="mahoraga" and (i==2 and 1.5 or 1.05) or (i==2 and 1 or .82)
			local root=stand.Position+Vector3.yAxis*(stand.Size.X*.5+3.1*scale)
			local m=pool[id]
			local stars=stats and (stats.starCount or (stats.firstStar and 1 or 0)) or 0
			if m:GetAttribute("StarCount")~=stars then m:SetAttribute("StarCount",stars) end
			if not figures[i] or figures[i].model~=m then
				if math.abs(m:GetScale()-scale)>.001 then m:ScaleTo(scale) end
				m:PivotTo(CFrame.new(root)*CFrame.Angles(0,math.pi+(2-i)*.37,0))
				Visual.poseAdaptive(m,os.clock()+i,0)
				m.Parent=group
				figures[i]={model=m,root=root}
			end
		end
		workspace:SetAttribute("LargeExhibit",selected=="mahoraga")
		layer:SetAttribute("SelectedHero",selected)
	end
	local width=math.min(gui.AbsoluteSize.X-18,456)
	local bar=Instance.new("Frame")
	bar.Name="HallBar"
	bar.Size=UDim2.fromOffset(width,48)
	bar.AnchorPoint=Vector2.new(.5,1)
	bar.Position=UDim2.new(.5,0,1,-17)
	bar.BackgroundTransparency=1
	bar.Parent=layer
	local function button(parent,name,label,size,pos,fn,style)
		local b=HallButtons.water(parent,label,size,pos,fn,style)
		b.Name=name
		return b
	end
	local drawer=Instance.new("Frame")
	drawer.Name="HallJournal"
	drawer.Size=UDim2.new(D.PanelWidth,0,D.PanelHeight,0)
	drawer.AnchorPoint=Vector2.new(1,.5)
	drawer.Position=UDim2.fromScale(.985,.49)
	drawer.BackgroundColor3=Color3.fromRGB(36,21,24)
	drawer.BackgroundTransparency=.08
	drawer.Visible=false
	drawer.Active=true
	drawer.Parent=layer
	local size=Instance.new("UISizeConstraint",drawer)
	size.MinSize=Vector2.new(math.min(326,gui.AbsoluteSize.X-20),0)
	size.MaxSize=D.Journal
	local function toggle()
		local focus=GuiService.SelectedObject
		local focused=focus and focus:IsDescendantOf(layer)
		drawer.Visible=not drawer.Visible
		bar.Visible=not drawer.Visible
		workspace:SetAttribute("HallInspect",drawer.Visible)
		if drawer.Visible then selectHero(selected) end
		if focused then
			GuiService.SelectedObject=layer:FindFirstChild(drawer.Visible and "CloseJournal" or "InspectHero",true)
		end
	end
	local function prepareJournal()
		for _,object in drawer:GetChildren() do
			if object~=size then object:Destroy() end
		end
		button(drawer,"CloseJournal",tr("К СТЕНДАМ"),UDim2.new(1,-32,0,38),UDim2.new(0,16,1,-51),toggle,"quiet")
	end
	local leaveButton=button(layer,"LeaveHeroes",tr("НАЗАД"),UDim2.fromOffset(112,42),UDim2.new(0,18,1,-59),leave,"quiet")
	if width+280>gui.AbsoluteSize.X then leaveButton.Parent.Position=UDim2.fromOffset(14,58) end
	button(bar,"PreviousHero","‹",UDim2.fromOffset(48,48),UDim2.new(),function() selectHero(at(-1)) end,"arrow")
	button(bar,"NextHero","›",UDim2.fromOffset(48,48),UDim2.new(1,-48,0,0),function() selectHero(at(1)) end,"arrow")
	local open=button(bar,"InspectHero",tr("СПОСОБНОСТИ И КОМАНДА"),UDim2.new(1,-116,1,0),UDim2.fromOffset(58,0),toggle,"main")
	local title=Instance.new("TextLabel")
	title.Name="Nameplate"
	title.Size=UDim2.new(1,0,0,32)
	title.Position=UDim2.fromOffset(0,-38)
	title.BackgroundTransparency=1
	title.TextColor3=Color3.fromRGB(255,230,184)
	title.Font=Enum.Font.GothamBold
	title.TextStrokeTransparency=.12
	title.TextSize=22
	title.Parent=bar
	local function blocked()
		return workspace:GetAttribute("ArmoryOpen") or workspace:GetAttribute("ArmoryTravel") or not layer.Visible or not gui.Enabled or gui:FindFirstChild("AspectPicker") or gui:FindFirstChild("AbilityDetails") or gui:FindFirstChild("ItemBuildEditor")
	end
	local drag,x,yaw=nil,0,math.pi
	local connections={}
	local function refresh(id,newProfile,picks)
		if selected~=id then drag=nil yaw=math.pi end
		selected,profile,draft=id,newProfile,picks
		index=table.find(ids,selected)
		title.Text=if draft then tr(Data[id].name).."  ·  "..tr(Data[id].role) else tr(Data[id].name).."   ·   "..index.." / "..#ids
		arrange()
		if drawer.Visible then prepareJournal() end
	end
	current={room=room,layer=layer,drawer=drawer,drafting=draft~=nil,refresh=refresh}
	drawer.Visible=workspace:GetAttribute("HallInspect")==true
	bar.Visible=not drawer.Visible
	refresh(selected,profile,draft)
	-- Warm one neighbour at a time during the approach. There is only one copy
	-- per hero, local to this open hall. Offstage figures are outside Workspace.
	task.defer(function()
		for step=2,math.ceil(#ids/2) do
			for _,sign in {1,-1} do
				Run.Heartbeat:Wait()
				if not layer.Parent or not room.Parent then return end
				local id=at(step*sign)
				if not pool[id] then figure(id) end
			end
		end
	end)
	connections[1]=Input.InputBegan:Connect(function(input,used)
		if drag or used or waiting or blocked() then return end
		if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
		local camera=workspace.CurrentCamera
		local mouse=Vector2.new(input.Position.X,input.Position.Y)
		for i,figure in figures do
			local pt,visible=camera:WorldToViewportPoint(figure.root)
			if visible and math.abs(pt.X-mouse.X)<camera.ViewportSize.Y*.18 and math.abs(pt.Y-mouse.Y)<camera.ViewportSize.Y*.29 then
				if i==2 then drag,x=input,input.Position.X
				elseif not drawer.Visible then selectHero(display[i]) end
				return
			end
		end
	end)
	connections[2]=Input.InputChanged:Connect(function(input)
		if not drag then return end
		if waiting or blocked() then drag=nil return end
		if input~=drag and (drag.UserInputType~=Enum.UserInputType.MouseButton1 or input.UserInputType~=Enum.UserInputType.MouseMovement) then return end
		yaw+=(input.Position.X-x)*.012
		x=input.Position.X
		figures[2].model:PivotTo(CFrame.new(figures[2].root)*CFrame.Angles(0,yaw,0))
	end)
	connections[3]=Input.InputEnded:Connect(function(input)
		if input==drag or (drag and drag.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseButton1) then drag=nil end
	end)
	connections[4]=Run.RenderStepped:Connect(function()
		if waiting then arrange() end
		layer.Visible=workspace:GetAttribute("ChamberSettled")=="Hall" and not workspace:GetAttribute("ArmoryOpen") and not workspace:GetAttribute("ArmoryTravel")
		if drag and (waiting or blocked()) then drag=nil end
		if not workspace:GetAttribute("InsideHall") or workspace:GetAttribute("ArmoryOpen") then return end
		for i,figure in figures do Visual.poseAdaptive(figure.model,os.clock()+i,0) end
	end)
	-- The release can be lost when the window loses focus.
	local function release() drag=nil end
	connections[5]=Input.WindowFocusReleased:Connect(release)
	connections[6]=layer:GetPropertyChangedSignal("Visible"):Connect(release)
	connections[7]=gui:GetPropertyChangedSignal("Enabled"):Connect(release)
	-- UiKit can parent a dialog before naming it. Catch transient removal too.
	local function modalChanged(child)
		if child.Name=="AspectPicker" or child.Name=="AbilityDetails" or child.Name=="ItemBuildEditor" then release() end
	end
	connections[8]=gui.ChildAdded:Connect(modalChanged)
	connections[9]=gui.ChildRemoved:Connect(modalChanged)
	layer.Visible=workspace:GetAttribute("ChamberSettled")=="Hall"
	layer.Destroying:Once(function()
		for _,c in connections do c:Disconnect() end
		if current and current.layer==layer then current=nil end
		for _,item in pool do if item.Parent~=group then item:Destroy() end end
		table.clear(pool)
		backstage:Destroy()
		Travel.retire(group,false)
	end)
	return layer,drawer
end
return Hall
