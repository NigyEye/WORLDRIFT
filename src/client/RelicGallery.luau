-- Shared originals stay outside the world. A reopened window reuses the
-- immutable mesh content even when the previous view closed during import.
local Gui=game:GetService("GuiService")
local Run=game:GetService("RunService")
local Import=require(script.Parent:WaitForChild("AtmosphereMesh"))
local D=require(script.Parent:WaitForChild("RelicLightData"))
local Gallery={}
local stock={}
local function mould(key,scratch)
	local entry=stock[key]
	if entry then
		if entry.loading then entry.ready.Event:Wait() end
		return entry.parts
	end
	local folder=Instance.new("Folder")
	folder.Name=key
	folder.Parent=script
	local ready=Instance.new("BindableEvent")
	entry={ready=ready,loading=true}
	stock[key]=entry
	local ok,parts=pcall(function()
		return Import.build(folder,Vector3.zero,require(script.Parent:WaitForChild(key.."Data",5)),nil,nil,scratch)
	end)
	if ok and #parts>0 then
		entry.parts=parts
	else
		warn("[RelicGallery]",key,parts)
		folder:Destroy()
		stock[key]=nil
	end
	entry.loading=false
	ready:Fire()
	task.defer(function() ready:Destroy() end)
	return entry.parts
end

function Gallery.prepare(scratch)
	-- The blood moon retains its dynamic surface. Reuse the reserved forge
	-- builder for static relief while the player can already move the cursor.
	local portal=mould("TideGate",scratch)
	local seals=mould("RiverSeals",scratch)
	return portal~=nil and seals~=nil
end

function Gallery.view(parent,key,size,position,layer)
	local view=Instance.new("ViewportFrame")
	view.Name=layer or key
	view.BackgroundTransparency=1
	view.Selectable,view.Active=false,false
	view.LightColor,view.LightDirection,view.Ambient=D.Light,D.Direction,D.Ambient
	view.Size,view.Position=size,position
	view.ZIndex=parent.ZIndex+1
	local eye=Instance.new("Camera")
	eye.Name="Lens"
	eye.Parent=view
	view.CurrentCamera=eye
	view.Parent=parent
	local items={}
	task.defer(function()
		if not view.Parent then return end
		-- Never race the loader for the last available editable mesh.
		if not stock[key] then
			local bank=game:GetService("ReplicatedStorage"):FindFirstChild("FoundryMeshes")
			local untilTime=os.clock()+D.SealWait
			while view.Parent and bank and not bank:GetAttribute("Ready") and not stock[key] and os.clock()<untilTime do
				task.wait(.1)
			end
			if not view.Parent then return end
		end
		local original=mould(key)
		if not view.Parent or not original then return end
		for _,src in original do
			if not layer or layer==src.Name then
				local part=src:Clone()
				part.Transparency=0
				part.Parent=view
				table.insert(items,{mesh=part,localFrame=src.CFrame})
			end
		end
		view:SetAttribute("Loaded",#items)
	end)
	return view,eye,items
end

-- A seal is a genuine relief in its own local frame. Only its lens moves
-- during inspection. Idle seals do not bind any frame callbacks.
function Gallery.seal(parent,id,size,pos)
	local view,eye=Gallery.view(parent,"RiverSeals",UDim2.fromOffset(size,size),pos,D.SealMap[id] or id)
	view.AnchorPoint=Vector2.new(0,.5)
	eye.FieldOfView=D.SealFov
	local rest=CFrame.lookAt(D.SealOffset,D.SealFocus)
	local close=CFrame.lookAt(D.SealOffset-Vector3.zAxis*D.SealLift+Vector3.xAxis*D.SealAngle,D.SealFocus)
	eye.CFrame=rest
	local tween
	local function move(cf)
		if Gui.ReducedMotionEnabled or not eye.Parent then return end
		if tween then tween:Cancel() end
		tween=game:GetService("TweenService"):Create(eye,TweenInfo.new(D.SealTime,Enum.EasingStyle.Sine),{CFrame=cf})
		tween:Play()
	end
	parent.MouseEnter:Connect(function() move(close) end)
	parent.MouseLeave:Connect(function() move(rest) end)
	return view
end

function Gallery.gate(parent,content,small,height)
	local size=small and UDim2.new(1,0,0,height) or UDim2.fromOffset(302,263)
	local view,eye,items=Gallery.view(parent,"TideGate",size,small and UDim2.new() or UDim2.fromOffset(-8,-5))
	local pointer=0
	local drift,time,age,accum=0,0,math.huge,0
	local tone=D.Flood
	local pending=false
	local revolution=0
	local function fit()
		local bounds=view.AbsoluteSize
		local ratio=math.max(1,bounds.Y/math.max(1,bounds.X))
		eye.FieldOfView=math.deg(2*math.atan(math.tan(math.rad(D.GateField*.5))*ratio))
	end
	fit()
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	view.MouseMoved:Connect(function(x)
		pointer=math.clamp(2*(x-view.AbsolutePosition.X)/math.max(1,view.AbsoluteSize.X)-1,-1,1)
	end)
	view.MouseLeave:Connect(function() pointer=0 end)
	local function paint(dt)
		if not content.Visible or not view.Parent then return end
		local still=Gui.ReducedMotionEnabled
		accum+=dt
		if accum<D.Step and age>0 then return end
		if still and pending and age>D.GatePeriod then return end
		local step=math.min(.1,accum)
		accum=0
		age+=step
		if not still then time+=step end
		drift+=(pointer-drift)*(1-math.exp(-7*step))
		local f=math.min(1,age/D.GatePeriod)
		local pulse=math.sin(math.pi*f)^2
		local light=(1-f)^2
		local fast=if still then 0 else pulse
		local lean=if still then 0 else .392*math.sin(time*.49)+drift*.77
		eye.CFrame=CFrame.lookAt(D.GateOffset+Vector3.new(lean,0,-fast*D.Lift),D.GateAim)
		view.LightColor=D.Light:Lerp(tone,light*D.Shine)
		for _,item in items do
			local p=item.mesh
			local rate=D.Rates[p.Name]
			if rate then
				local r=if still then 0 else time*rate+D.Pulse[p.Name]*(revolution+f*f*(3-2*f))
				p.CFrame=CFrame.Angles(0,0,r)*item.localFrame
			elseif p.Name=="Iris" then
				local beat=if still then 0 else math.sin(time*1.41)
				p.CFrame=CFrame.new(0,.063*beat,.166*beat+.56*fast)*item.localFrame
				p.Color=Color3.new(1,1,1):Lerp(tone,math.min(1,pulse+light))
			end
		end
		pending=still and #items>0
	end
	paint(0)
	local motion=Run.Heartbeat:Connect(paint)
	view.Destroying:Once(function() motion:Disconnect() end)
	return function(tier)
		if not view.Parent then return end
		local t=math.min(1,age/D.GatePeriod)
		revolution+=t*t*(3-2*t)
		age=0
		tone=D.Tiers[tier] or D.Flood
		paint(0)
	end
end

return Gallery
