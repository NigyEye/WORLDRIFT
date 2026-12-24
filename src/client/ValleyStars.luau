local data=require(script.Parent:WaitForChild("LunarData"))
local cfg=data.Twinkle
local Stars={}
function Stars.new(model,origin)
	local rng=Random.new()
	local frame=CFrame.lookAt(origin+data.CameraOffset,origin+data.CameraFocus)
	local height=2*cfg.Depth*math.tan(math.rad(24))
	local anchor=Instance.new("Part")
	anchor.Name="ValleyStar"
	anchor.Anchored=true
	anchor.Transparency=1
	anchor.CanCollide,anchor.CanTouch,anchor.CanQuery,anchor.CastShadow=false,false,false,false
	anchor.Parent=model
	local gui=Instance.new("BillboardGui",anchor)
	gui.LightInfluence=0
	gui.Enabled=false
	local rays={}
	for i=1,2 do
		local ray=Instance.new("Frame",gui)
		ray.AnchorPoint=Vector2.one*.5
		ray.Position=UDim2.fromScale(.5,.5)
		ray.Size=i==1 and UDim2.new(1,0,0,1) or UDim2.new(0,1,1,0)
		ray.BorderSizePixel=0
		ray.BackgroundColor3=cfg.Color
		local fade=Instance.new("UIGradient",ray)
		fade.Rotation=i==1 and 0 or 90
		fade.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.5,0),NumberSequenceKeypoint.new(1,1)})
		rays[i]=ray
	end
	local nextAt=rng:NextNumber(cfg.Min,cfg.Max)
	local start=-math.huge
	local previous=0
	return function(t,stars)
		if t<previous then nextAt=t+rng:NextNumber(cfg.Min,cfg.Max) start=-math.huge end
		previous=t
		if t>=nextAt then
			nextAt=t+rng:NextNumber(cfg.Min,cfg.Max)
			start=t
			local x=rng:NextNumber(cfg.Left,cfg.Right)
			local y=rng:NextNumber(cfg.Top,cfg.Bottom)
			anchor.Position=frame:PointToWorldSpace(Vector3.new((x-.5)*height*1.83,(.5-y)*height,-cfg.Depth))
		end
		local phase=(t-start)/cfg.Duration
		gui.Enabled=stars>0 and phase<1
		if not gui.Enabled then return end
		local pulse=math.sin(math.pi*phase)^2
		gui.Size=UDim2.fromScale(cfg.Size*pulse,cfg.Size*pulse)
		for _,ray in rays do ray.BackgroundTransparency=1-pulse end
	end
end
return Stars
