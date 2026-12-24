-- Each grain lives in depth in a single mesh per band, so the climb
-- reveals a moving path between stars, not a screen-filling layer of dots.
local Gui=game:GetService("GuiService")
local D=require(script.Parent:WaitForChild("CrownSkyData"))
local Import=require(script.Parent:WaitForChild("AtmosphereMesh"))
local Batches=require(script.Parent:WaitForChild("DuskOrchardData"))
local Sky=require(script.Parent:WaitForChild("NightPlanisphere"))
local function ease(t)
	t=math.clamp(t,0,1)
	return t*t*(3-2*t)
end
-- Streaks are parallel to the camera axis. The near end therefore
-- sweeps farther across the lens than the far end. Retrace on descent.
local function starFlight(volume)
	local rays={}
	local f=D.Flight
	local rng=Random.new(f.Seed)
	for i=1,f.Rays do
		local ray=Instance.new("Part")
		ray.Name="Starlane"
		ray.Anchored=true
		ray.CanCollide,ray.CanTouch,ray.CanQuery,ray.CastShadow=false,false,false,false
		ray.Material=Enum.Material.Neon
		ray.Color=f.Cold:Lerp(f.Warm,rng:NextNumber())
		ray.Transparency=1
		ray.Parent=volume
		local a=i*2.39996
		local r=rng:NextNumber(2.8,11)
		rays[i]={ray,math.cos(a)*r,math.sin(a)*r,rng:NextNumber(),rng:NextNumber(.44,1)}
	end
	local active=false
	return function(progress)
		local speed=ease((progress-f.Begin)/(f.Full-f.Begin))*ease((f.EndAt-progress)/(f.EndAt-f.Full))
		local camera=workspace.CurrentCamera
		if speed<=0 or not camera then
			if active then for _,r in rays do r[1].Transparency=1 end end
			active=false
			return
		end
		active=true
		local frame=camera.CFrame
		for _,r in rays do
			local part,x,y,offset,k=table.unpack(r)
			local z=(offset+progress*(2+k))%1
			local w=f.Width*k
			local length=.06+speed*k*f.Length
			part.Transparency=1-speed*f.Power*k*math.sin(math.pi*z)
			part.Size=Vector3.new(w,w,length)
			part.CFrame=frame*CFrame.new(x,y,-4-(1-z)*25-length*.5)
		end
	end
end

local function new(room,origin)
	local volume=Instance.new("Folder")
	volume.Name="DuskOrchard"
	volume.Parent=room
	local night=Instance.new("Part")
	night.Name="OuterDark"
	night.Anchored,night.CastShadow,night.CanCollide,night.CanTouch,night.CanQuery=true,false,false,false,false
	night.Material=Enum.Material.Neon
	night.Size=D.Drape
	night.CFrame=CFrame.new(origin+D.Far)*CFrame.Angles(D.Pitch,0,0)
	night.Color=D.Void
	night.Parent=volume
	local plates,bands={},{}
	local focus=CFrame.new(origin+D.Eye)*CFrame.Angles(D.Pitch,0,0)
	local ref,specs=Sky.source()
	if ref and room.Parent then
		for i,s in D.Nebulae do
			local data=specs[s[1]]
			local pose=focus*CFrame.new(s[2]*s[3],s[2]*s[4],-s[2])*CFrame.Angles(0,0,s[6])
			local part,view,label=Sky.window(volume,ref,data[1],pose,s[2]*s[5],data,D.Starlight)
			label.ImageColor3=s[8]
			plates[i]={part=part,pose=pose,view=view,label=label,s=s}
		end
	end
	Import.build(volume,origin,Batches,function(part)
		part.Transparency=1
		bands[part.Name]={part=part,pose=part.CFrame,s=D.Bands[part.Name]}
	end)
	require(script.Parent:WaitForChild("AstralRelics")).prepare(volume,origin)
	local flight=starFlight(volume)
	local previous,last
	return function(progress,t)
		if not volume.Parent then return end
		local still=Gui.ReducedMotionEnabled
		local frame=if still then 0 else math.floor(t/D.Stir)
		if previous==progress and (progress==0 or frame==last) then return end
		local fade=ease((progress-.1)/.76)
		if previous~=progress then
			night.Color=D.Void:Lerp(D.Zenith,fade)
			flight(still and 0 or progress)
		end
		previous,last=progress,frame
		local now=frame*D.Stir
		for name,node in bands do
			local a,b,gain,radius,speed=table.unpack(node.s)
			local power=ease((progress-a)/(b-a))
			node.part.Transparency=1-power*gain
			if power>0 and radius>0 then
				local wave=now*speed
				node.part.CFrame=node.pose*CFrame.new(math.sin(wave)*radius,math.sin(wave*.84)*radius*.84,0)
			end
		end
		for i,node in plates do
			local s=node.s
			node.view.Enabled=fade>0
			if fade>0 then
				node.label.ImageTransparency=1-fade*s[7]
				node.part.CFrame=node.pose*CFrame.new(s[2]*.019*math.sin(now*s[9]),s[2]*.009*math.sin(now*s[9]*.71),0)
			end
		end
	end
end

return new
