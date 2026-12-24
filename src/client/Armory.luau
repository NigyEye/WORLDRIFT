-- Hall sign to side aisle to keeper. The lobby camera remains the owner of the
-- original view, so leaving this controller cannot strand a camera override.
local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Gui=game:GetService("GuiService")
local Sign=require(script.Parent:WaitForChild("FoundrySign"))
local Scene=require(script.Parent:WaitForChild("FoundryScene"))
local D=require(script.Parent:WaitForChild("FoundrySceneData"))
local Kit=require(script.Parent:WaitForChild("UiKit"))
local Buttons=require(script.Parent:WaitForChild("FoundryButtons"))
local Bench=require(script.Parent:WaitForChild("ArmoryWorkbench"))
local A={}
local Veil=require(script.Parent:WaitForChild("PassageVeil"))
local function ease(x)
	x=math.clamp(x,0,1)
	return x*x*(3-2*x)
end
local v=Vector3.new
local function pane(parent,name)
	local x=Instance.new("Frame")
	x.Name=name
	x.Size=UDim2.fromScale(1,1)
	x.BackgroundTransparency=1
	x.BorderSizePixel=0
	x.Parent=parent
	return x
end
local Vault=require(script.Parent:WaitForChild("RootArcade"))
local Path=require(script.Parent:WaitForChild("PassageData"))
local controllers={}
function A.mount(gui,layer,drawer,heroId,profile,invoke,refresh)
	if controllers[layer] then
		controllers[layer](heroId,profile)
		return
	end
	controllers[layer]=function(id,data) heroId,profile=id,data end
	local owner=Players.LocalPlayer
	local slot="Main"
	local stage=nil
	local amount=0
	local direction=0
	local warm=0
	local open=false
	local opening=false
	local isAlive=true
	local bind="CombatCore_Armory"
	local overlay=pane(gui,"Armory")
	overlay.Visible=false
	overlay.ZIndex=22
	local main=pane(overlay,"Aisle")
	local detail=pane(overlay,"Bench")
	local cover=pane(overlay,"Passage")
	cover.BackgroundColor3=Color3.fromRGB(4,7,11)
	cover.ZIndex=90
	cover.Visible=false
	cover.Active=true
	local wake=Veil(cover)
	local nav=pane(overlay,"Travel")
	local back,work
	local ctx={}
	local function show(destination)
		if not stage or direction~=0 or slot==destination or ctx.busy then return end
		slot=destination
		main.Visible=slot=="Main"
		detail.Visible=not main.Visible
		stage.go(slot)
		overlay:SetAttribute("Station",slot)
		if work then work.close() work=nil end
		if slot~="Main" then
			work=Bench.mount(detail,slot,heroId,profile,invoke,stage,show,ctx)
		end
		if Gui.SelectedObject then Gui.SelectedObject=back end
	end
	local function finish()
		Run:UnbindFromRenderStep(bind)
		if work then work.close() work=nil end
		if stage then stage.close() stage=nil end
		overlay.Visible=false
		open=false
		direction=0
		amount=0
		slot="Main"
		workspace:SetAttribute("ArmoryOpen",false)
		workspace:SetAttribute("ArmoryTravel",false)
	end
	local function goBack()
		if not open or direction~=0 then return end
		if slot~="Main" then
			if work and work.back() then return end
			show("Main")
			return
		end
		direction=-1
		main.Visible=false
		nav.Visible=false
		cover.Visible=true
		workspace:SetAttribute("ArmoryTravel",true)
	end
	local buttons={}
	for _,row in {
		{"Blades",tr("ОРУЖИЕ"),v(-5.86,5.08,.27),Color3.fromRGB(197,218,237)},
		{"Master",tr("КУЗНЕЦ"),v(0,6.38,0),Color3.fromRGB(252,216,157)},
		{"Plate",tr("ДОСПЕХИ"),v(5.86,5.08,.27),Color3.fromRGB(197,218,237)},
	} do
		local hot=Instance.new("TextButton")
		hot.Name="Visit"..row[1]
		hot.AnchorPoint=Vector2.new(.5,0)
		hot.Text=""
		hot.BackgroundTransparency=1
		hot.AutoButtonColor=false
		hot.BorderSizePixel=0
		hot.ZIndex=24
		hot.Parent=main
		local label=Buttons.water(main,row[2],UDim2.fromOffset(192,46),UDim2.new(),function() show(row[1]) end,"primary")
		label.Name="Label"..row[1]
		label.Parent.AnchorPoint=Vector2.one*.5
		label.ZIndex=27
		local function hover(on)
			label:SetAttribute("LiquidHover",on)
			if stage and stage.highlight then stage.highlight(row[1],on) end
		end
		label.MouseEnter:Connect(function() hover(true) end)
		label.MouseLeave:Connect(function() hover(false) end)
		label.SelectionGained:Connect(function() hover(true) end)
		label.SelectionLost:Connect(function() hover(false) end)
		hot.MouseEnter:Connect(function() hover(true) end)
		hot.MouseLeave:Connect(function() hover(false) end)
		hot.SelectionGained:Connect(function() hover(true) end)
		hot.SelectionLost:Connect(function() hover(false) end)
		hot.Activated:Connect(function() hover(false) show(row[1]) end)
		buttons[row[1]]={b=hot,t=label,point=row[3]}
	end
	back=Buttons.water(nav,tr("НАЗАД"),UDim2.fromOffset(128,44),UDim2.new(0,14,1,-57),goBack,"quiet")
	back.Name="LeaveArmory"
	local mine=Buttons.water(main,tr("ШАХТА"),UDim2.fromOffset(144,44),UDim2.new(1,-158,1,-57),function() show("Mining") end)
	mine.Name="VisitMine"
	local smelt=Buttons.water(main,tr("ПЛАВКА"),UDim2.fromOffset(144,44),UDim2.new(.5,-72,1,-57),function() show("Smelting") end)
	smelt.Name="VisitSmelt"
	local function sizeNav()
		local w=math.min(144,math.floor((main.AbsoluteSize.X-32)/3))
		for i,b in {back,smelt,mine} do
			b.Parent.Size=UDim2.fromOffset(w,44)
			b.Parent.Position=UDim2.new((i-1)*.5,({9,-w/2,-w-9})[i],1,-57)
		end
	end
	main:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeNav)
	sizeNav()
	local function placeLabels(cam)
		local size=cam.ViewportSize
		local w=math.min(size.X,size.Y*1.83)
		local width=math.clamp(w*.173,98,244)
		local height=math.clamp(size.Y*.069,36,54)
		for name,ref in buttons do
			local p=cam:WorldToViewportPoint(D.Origin+ref.point)
			local bottom=cam:WorldToViewportPoint(D.Origin+v(ref.point.X,.31,.4))
			local x=math.clamp(p.X,width*.5+3,size.X-width*.5-3)
			local y=math.max(height*.5+6,p.Y)
			ref.b.Position=UDim2.fromOffset(x,y+height*.42)
			ref.b.Size=UDim2.fromOffset(math.max(width,w*.232),math.max(58,bottom.Y-y-height*.4))
			ref.t.Parent.Position=UDim2.fromOffset(x,y)
			ref.t.Parent.Size=UDim2.fromOffset(width,height)
			ref.t.TextSize=math.clamp(math.floor(width*.089),12,20)
		end
	end
	local function update(dt)
		if not isAlive or not gui.Enabled or owner:GetAttribute("InMatch") or not workspace:GetAttribute("InsideHall") then finish() return end
		local cam=workspace.CurrentCamera
		if not cam or not stage then return end
		local reduced=Gui.ReducedMotionEnabled or not Vault.ready()
		local hallFrame,hallFov=cam.CFrame,cam.FieldOfView
		local before=amount
		amount=math.clamp(amount+direction*math.min(Path.MaxFrame,dt)/(reduced and Path.Still or direction==1 and Path.Forge.In or Path.Forge.Out),0,1)
		if (amount-Path.Relay)*(before-Path.Relay)<0 then amount=Path.Relay end
		if direction==1 and amount>=Path.Relay and warm<D.LoadLimit then
			warm+=dt
			-- Hold the closed calyx until the actual aisle is ready.
			if not stage.ready() or warm<D.LoadFloor then amount=Path.Relay end
		end
		wake("Forge",amount,reduced)
		if amount>=Path.Relay then
			if not workspace:GetAttribute("ArmoryOpen") then workspace:SetAttribute("ArmoryOpen",true) end
			stage.update(dt,ease((amount-.5)*2))
			if main.Visible then placeLabels(cam) end
		elseif workspace:GetAttribute("ArmoryOpen") then
			workspace:SetAttribute("ArmoryOpen",false)
			if stage.quiet then stage.quiet() end
		end
		local focus=amount<Path.Relay and Path.HallFocus or slot=="Main" and 14 or 8
		if not reduced and amount>0 and amount<1 then
			local view,fov,depth=Vault.travel("Forge",amount,hallFrame,cam.CFrame,hallFov,cam.FieldOfView)
			cam.CFrame,cam.FieldOfView,focus=view,fov,depth
		else
			Vault.rest()
		end
		cam.Focus=cam.CFrame*CFrame.new(0,0,-focus)
		if direction==1 and amount>=1 then
			direction=0
			workspace:SetAttribute("ArmoryTravel",false)
			cover.Visible=false
			main.Visible=true
			nav.Visible=true
			placeLabels(cam)
			if Gui.SelectedObject then Gui.SelectedObject=buttons.Master.b end
		elseif direction==-1 and amount<=0 then
			finish()
			if isAlive then task.spawn(refresh) end
		end
	end
	local function enter()
		if not isAlive or not layer.Visible or drawer.Visible or open or opening then return end
		opening=true
		local fresh,reason=Scene.open()
		if not fresh then
			opening=false
			Kit.toast(gui,reason)
			return
		end
		if not isAlive then fresh.close() return end
		stage=fresh
		ctx={}
		warm=0
		open=true
		opening=false
		amount=0
		direction=1
		workspace:SetAttribute("ArmoryTravel",true)
		main.Visible=false
		nav.Visible=false
		detail.Visible=false
		overlay.Visible=true
		cover.Visible=true
		overlay:SetAttribute("Station",slot)
		Run:BindToRenderStep(bind,Enum.RenderPriority.Camera.Value+3,update)
	end
	Sign.mount(layer,drawer,enter)
	local key=Input.InputBegan:Connect(function(input,used)
		if open and not used and (input.KeyCode==Enum.KeyCode.ButtonB or input.KeyCode==Enum.KeyCode.Backspace) then goBack() end
	end)
	layer.Destroying:Once(function()
		controllers[layer]=nil
		isAlive=false
		key:Disconnect()
		if open then finish() end
		overlay:Destroy()
	end)
end
return A
