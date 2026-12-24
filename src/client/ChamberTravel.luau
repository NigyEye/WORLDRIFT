-- Camera paths have one hub (the hero hall) and three branches. A change of
-- mind traverses the same spline back to the fork before choosing a new one.
-- No tween competes for the camera. Each physical set changes only in cover.
local Gui=game:GetService("GuiService")
local H=require(script.Parent:WaitForChild("HeartwoodData"))
local D=require(script.Parent:WaitForChild("PassageData"))
local Veil=require(script.Parent:WaitForChild("PassageVeil"))
local Vault=require(script.Parent:WaitForChild("RootArcade"))
local shelf=require(script.Parent:WaitForChild("RuneData"))
local Study={}
local function ease(t)
	t=math.clamp(t,0,1)
	return t*t*(3-2*t)
end
local function cubic(a,b,c,d,t)
	return b+((c-a)+((a*2-b*5+c*4-d)+(b*3-a-c*3+d)*t)*t)*(t*.5)
end
local function along(start,origin,u,keys)
	if u<=0 then return start end
	local cursor=ease(u)*#keys
	local i=math.min(math.floor(cursor),#keys-1)
	local t=cursor-i
	local function key(index)
		if index<1 then return start end
		local data=keys[math.min(index,#keys)]
		return CFrame.new(origin+H.Origin+data[1])*CFrame.Angles(math.rad(data[2]),math.rad(data[3] or 0),0)
	end
	local a,b,c,d=key(i-1),key(i),key(i+1),key(i+2)
	local pos=cubic(a.Position,b.Position,c.Position,d.Position,t)
	local look=cubic(a.LookVector,b.LookVector,c.LookVector,d.LookVector,t)
	return CFrame.lookAt(pos,pos+look)
end

local function set(key,value)
	if workspace:GetAttribute(key)~=value then workspace:SetAttribute(key,value) end
end

function Study.new(origin,mask)
	local wake=Veil(mask)
	local shadow=Instance.new("Frame")
	shadow.Name="HallPenumbra"
	shadow.Size=UDim2.fromScale(1,1)
	shadow.BorderSizePixel=0
	shadow.BackgroundColor3=D.Crown.Shade
	shadow.BackgroundTransparency=1
	local grad=Instance.new("UIGradient")
	grad.Transparency=NumberSequence.new({
		NumberSequenceKeypoint.new(0,.61),NumberSequenceKeypoint.new(.22,1),
		NumberSequenceKeypoint.new(.69,1),NumberSequenceKeypoint.new(.86,.81),
		NumberSequenceKeypoint.new(1,0)})
	grad.Parent=shadow
	shadow.Parent=mask.Parent
	local edge=0
	local branch="World"
	local progress,velocity=1,0
	local inspect,giant=0,0
	local reduced=false
	local function advance(goal,dt,reduced)
		-- The world is at one on its branch. The hall is at zero on all three.
		if progress==0 and goal~="Hall" then branch=goal end
		local outward=goal==branch
		local stop=outward and 1 or 0
		if stop==progress then velocity=0 return end
		local route=D[branch]
		local direction=if outward then 1 else -1
		local duration=if reduced then D.Still elseif outward==(branch=="World") then route.Out else route.In
		if velocity==0 then velocity=direction
		else velocity+=math.clamp(direction-velocity,-dt/D.StopTime,dt/D.StopTime) end
		local nextT=math.clamp(progress+dt/duration*velocity,0,1)
		local gate=D.Relay
		-- Guarantee a fully occluded frame even on a delayed mobile heartbeat.
		if (reduced or branch~="Crown") and (progress-gate)*(nextT-gate)<0 then
			nextT=gate
		end
		progress=nextT
		if progress==0 or progress==1 then velocity=0 end
	end
	return function(camera,delta,now,world,hollow,hall,cave)
		local wantsFallback=Gui.ReducedMotionEnabled or not Vault.ready()
		-- Keep the covered relay until the current hop settles; a late mesh
		-- must not replace the camera path while the fade is on screen.
		-- Opting into reduced motion, or losing the vault, still takes effect now.
		if wantsFallback or progress==0 or progress==1 then reduced=wantsFallback end
		local goal=if not hall or not hollow then "World"
			elseif cave and workspace:GetAttribute("StarChamberOpen") then "Star"
			elseif workspace:GetAttribute("CrownOpen") then "Crown"
			elseif workspace:GetAttribute("HeroHollowOpen") then "Hall" else "World"
		local dt=math.min(delta or 0,D.MaxFrame)
		advance(goal,dt,reduced)
		local settled=if progress==1 and branch==goal then goal elseif progress==0 and goal=="Hall" then "Hall" else ""
		local gate=D.Relay
		local outer=if branch=="World" then progress>gate else progress>=gate
		local valley=branch=="World" and outer
		local star=branch=="Star" and outer
		local canopy=branch=="Crown" and (if reduced then (outer and 1 or 0) else ease(progress)) or 0
		wake(branch,progress,reduced)
		if (progress==0 or progress==1 or reduced) and not workspace:GetAttribute("ArmoryTravel") then Vault.rest() end
		set("InsideStar",star)
		set("InsideHall",not (valley or star))
		set("InsideCrown",settled=="Crown")
		set("StandsOutOfSight",valley or star or canopy>D.StepAway)
		set("ChamberSettled",settled)
		local softness=if valley or star or workspace:GetAttribute("ArmoryOpen") then 0 else D.Crown.Edge*(1-canopy)
		edge+=(softness-edge)*(1-math.exp(-dt*D.InspectTime))
		if math.abs(edge-softness)<.001 then edge=softness end
		shadow.BackgroundTransparency=1-edge
		local aspect=camera.ViewportSize.X/math.max(1,camera.ViewportSize.Y)
		local wantsJournal=workspace:GetAttribute("HallInspect")==true
		local large=workspace:GetAttribute("LargeExhibit")==true
		inspect+=((wantsJournal and 1 or 0)-inspect)*(reduced and 1 or 1-math.exp(-dt*D.InspectTime))
		giant+=((large and 1 or 0)-giant)*(reduced and 1 or 1-math.exp(-dt*D.ScaleTime))
		local frame,fov,distance=world,D.RootFov,D.HallFocus
		if hall and hollow then
			local idle=if reduced then 0 else math.sin(now*.61)*.034
			local start=hall*CFrame.new(inspect*1.95,idle,-inspect*.45)
				*CFrame.new(giant*inspect*.9,giant*1.97,giant*5.8)
			local hallFov=math.clamp(D.RootFov*1.45/aspect,D.RootFov,D.WideFov)
			local moving=not reduced and progress>0 and progress<1
			if branch=="Crown" then
				local path=D.Crown
				local turn=if reduced then 0 else math.sin(math.pi*progress)*math.sin(progress*math.pi*2)
				local rush=if reduced then 0 else ease((progress-path.Start)/(path.Peak-path.Start))
					*ease((path.Finish-progress)/(path.Finish-path.Peak))
				frame=along(start,origin,if reduced then canopy else progress,H.Route)
					*CFrame.Angles(0,0,turn*path.Bank)
				distance+=canopy*28
				fov=hallFov+path.Surge*rush
			elseif branch=="Star" and cave then
				local upright=aspect<shelf.Breakpoint
				local snug=math.clamp((1.46-aspect)/.53,0,1)
				local ashore=cave*CFrame.new(giant*1.15,giant*1.78,giant*5.9)
				local starFov=D.StarFov+snug*6
				if upright then
					ashore=ashore*CFrame.new(-2.41-giant*.84,0,2.14)*CFrame.Angles(-.209,0,0)
					starFov=D.StarFov+12
				else
					ashore=ashore*CFrame.new(-snug*.59,snug*.26,snug*.99)
				end
				if moving then
					frame,fov,distance=Vault.travel("Star",progress,start,ashore,hallFov,starFov)
				elseif star then
					frame,fov,distance=ashore,starFov,D.StarFocus+giant*5.9
				else
					frame,fov=start,hallFov
				end
			elseif branch=="World" and moving then
				frame,fov,distance=Vault.travel("World",1-progress,world,start,D.RootFov,hallFov)
			elseif valley then
				distance=96
			else
				frame,fov=start,hallFov
			end
		end
		camera.CFrame=frame
		camera.Focus=frame*CFrame.new(0,0,-distance)
		camera.FieldOfView=fov
		return canopy
	end
end

-- Keep the departing figures on their stands while the camera is still
-- looking at them. Their input connections are closed immediately by the UI.
function Study.retire(group,star)
	local function hidden()
		if star then return not workspace:GetAttribute("InsideStar") end
		return workspace:GetAttribute("StandsOutOfSight") or not workspace:GetAttribute("InsideHall")
	end
	if not group.Parent or hidden() then group:Destroy() return end
	group.Name="DepartingPortraits"
	local signal=workspace:GetAttributeChangedSignal(star and "InsideStar" or "StandsOutOfSight")
	local connection=signal:Connect(function()
		if hidden() then group:Destroy() end
	end)
	group.Destroying:Once(function() connection:Disconnect() end)
	task.delay(D.ReapAfter,function()
		if group.Parent then group:Destroy() end
	end)
end
return Study
