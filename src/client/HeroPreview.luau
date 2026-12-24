local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HeroVisual = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeroVisual"))

local HeroPreview = {}

-- Project an oriented box onto a frustum plane without allocating its eight corners.
local function projectedRadius(right, up, look, half, normal)
	return math.abs(right:Dot(normal)) * half.X
		+ math.abs(up:Dot(normal)) * half.Y
		+ math.abs(look:Dot(normal)) * half.Z
end

local mastery = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ProgressionConfig"))
local ranks = mastery.Stars

-- ViewportFrames cannot render particle emitters. Animate small stars in the
-- preview world outside the hero model so that the camera never fits the burst.
local function starEffect(world, model, heroId, center, height, burst, rank)
	local stars = {}
	local function mote(size, color)
		local part = Instance.new("Part")
		part.Name = "Starlight"
		part.Anchored, part.CanCollide, part.CanQuery = true,false,false
		part.Material = Enum.Material.Neon
		part.Shape = Enum.PartType.Ball
		part.Color = color
		part.Size = Vector3.one * size
		part.Parent = world
		return part
	end
	local blue = mastery.StarAccents[heroId][rank].color
	local ice = blue:Lerp(Color3.new(1,1,1),.68)
	for i=1,28 do
		stars[i] = mote(height*(.007+.003*(i%4)), i%3==0 and ice or blue)
	end
	local core = mote(.1,blue)
	local rays={}
	for i=1,16 do
		local ray=mote(.03,i%3==0 and ice or blue)
		ray.Shape=Enum.PartType.Block
		rays[i]=ray
	end
	return function(t)
		local age = burst and t or t+2
		local charge=math.clamp(age/.58,0,1)
		local wave=math.clamp((age-.58)/.63,0,1)
		local size=math.max(.02,.48*charge+wave*.91)
		core.Size=Vector3.one*height*size
		core.Position=center
		core.Transparency=math.clamp(1-charge*.24+wave*.24,0,1)
		local flash=math.sin(math.pi*wave)
		for i,ray in rays do
			ray.Transparency=1-.86*flash
			if wave>0 and wave<1 then
				local axis=Vector3.new(math.cos(i*2.4),math.sin(i*2.4),.15*math.sin(i)).Unit
				ray.Size=Vector3.new(.022,.022,height*flash*(.1+.035*(i%4)))
				ray.CFrame=CFrame.lookAlong(center+axis*height*(.13+.48*wave),axis)
			end
		end
		for i,part in stars do
			local angle=i*2.4+t*(.55+i%5*.08)
			local radius=.39+math.sin(t*1.6+i)*.047
			local offset=Vector3.new(math.cos(angle)*radius,((i/28+t*.18)%1-.5)*.95,math.sin(angle)*radius)
			local expansion=age<.58 and (1-charge) or 1-(1-wave)^3 + math.sin(wave*math.pi)*.56
			part.Position=center+offset*height*expansion
			part.Transparency=.13+.33*(1+math.sin(i+t*2.9))
		end
	end
end

function HeroPreview.mount(parent, heroId, attackType, size, position, firstStar, burst)
	local view = Instance.new("ViewportFrame")
	view.Name = "HeroModelPreview"
	view.Size = size
	view.Position = position
	view.BackgroundColor3 = Color3.fromRGB(47, 31, 54)
	view.BackgroundTransparency = 0.25
	view.BorderSizePixel = 0
	view.ZIndex = parent.ZIndex + 1
	view.Active = true
	view.Ambient = Color3.fromRGB(143, 143, 158)
	view.LightColor = Color3.fromRGB(255, 238, 216)
	view.LightDirection = Vector3.new(.55, -.65, 1)
	view.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = view

	local world = Instance.new("WorldModel")
	world.Parent = view
	local model = HeroVisual.create(heroId, attackType, CFrame.identity, 1, false)
	model:SetAttribute("ShowcaseMotion", true)
	model:SetAttribute("StarCount",firstStar or 0)
	model.Parent = world
	local bounds, extents = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 35
	camera.Parent = view
	view.CurrentCamera = camera

	local presentation = require(ReplicatedStorage.Shared.Config).BattlePresentation
	local yaw, zoom = presentation.PreviewYaw[heroId] or -.32, 1
	local drag, lastX
	local elapsed = 0
	local connections = {}
	local points, framedSize = {}, nil
	local visibleParts = {}
	local signs = {-1,1}
	local focus = bounds.Position
	local function frameVisibleParts()
		table.clear(points)
		table.clear(visibleParts)
		local low = Vector3.one * math.huge
		local high = -low
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < .98 and part.LocalTransparencyModifier < .98 then
				table.insert(visibleParts, part)
				local frame, size = part.CFrame, part.Size
				for _, x in signs do for _, y in signs do for _, z in signs do
					local p = frame:PointToWorldSpace(size * Vector3.new(x,y,z) * .5)
					table.insert(points,p)
					low, high = low:Min(p), high:Max(p)
				end end end
			end
		end
		if #points > 0 then focus = (low+high)*.5 end
	end
	local aura
	local previousDistance
	local function updateCamera(dt)
		HeroVisual.poseAdaptive(model,elapsed,0)
		local fittedSize = model:GetAttribute("MeshSize")
		if #points == 0 or fittedSize ~= framedSize then
			frameVisibleParts()
			framedSize = fittedSize
			previousDistance = nil
		end
		if (firstStar or 0)>0 then
			if not aura then
				local h=0
				for _,point in points do h=math.max(h,math.abs(point.Y-focus.Y)*2) end
				aura=starEffect(world,model,heroId,focus,math.max(h,.1),burst,firstStar)
			end
			aura(elapsed)
		end
		local aspect = math.max(0.4, view.AbsoluteSize.X / math.max(1, view.AbsoluteSize.Y))
		local angle = yaw + (drag and 0 or math.sin(elapsed * .55) * .09)
		local direction = Vector3.new(math.sin(angle), .11, -math.cos(angle)).Unit
		local axes = CFrame.lookAt(focus + direction, focus)
		local tanV = math.tan(math.rad(camera.FieldOfView / 2)) * .94
		local tanH = tanV * aspect
		local distance = .5
		for _, p in points do
			local q = axes:VectorToObjectSpace(p-focus)
			distance = math.max(distance, q.Z + math.abs(q.X)/tanH, q.Z + math.abs(q.Y)/tanV)
		end
		if #points == 0 then distance = extents.Magnitude/math.max(.01,tanV) end
		local towardCamera = -axes.LookVector
		local side, up = axes.RightVector / tanH, axes.UpVector / tanV
		local leftPlane, rightPlane = towardCamera - side, towardCamera + side
		local lowerPlane, upperPlane = towardCamera - up, towardCamera + up
		for _, part in visibleParts do
			if part.Parent and part.Transparency < .98 and part.LocalTransparencyModifier < .98 then
				local frame, half = part.CFrame, part.Size * .5
				local relative = frame.Position - focus
				local right, partUp, look = frame.RightVector, frame.UpVector, frame.LookVector
				distance = math.max(distance,
					relative:Dot(leftPlane) + projectedRadius(right, partUp, look, half, leftPlane),
					relative:Dot(rightPlane) + projectedRadius(right, partUp, look, half, rightPlane),
					relative:Dot(lowerPlane) + projectedRadius(right, partUp, look, half, lowerPlane),
					relative:Dot(upperPlane) + projectedRadius(right, partUp, look, half, upperPlane))
			end
		end
		-- Back away immediately for a raised weapon; settle inward without camera pumps.
		if previousDistance and not drag then
			distance = math.max(distance, distance + (previousDistance - distance) * math.exp(-7 * dt))
		end
		previousDistance = distance
		camera.CFrame = CFrame.lookAt(focus + direction * distance/zoom, focus)
	end
	connections[1] = view.InputBegan:Connect(function(input)
		-- One pointer owns the drag until it ends; a second finger must not steal it.
		if not drag and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			drag, lastX = input, input.Position.X
		end
	end)
	connections[2] = view.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom = math.clamp(zoom + input.Position.Z * .12, .72, 1.65)
		end
	end)
	connections[3] = UserInputService.InputChanged:Connect(function(input)
		if drag and (input == drag or (drag.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			yaw -= (input.Position.X - lastX) * .012
			lastX = input.Position.X
		end
	end)
	connections[4] = UserInputService.InputEnded:Connect(function(input)
		if input == drag then drag = nil end
	end)
	connections[5] = RunService.RenderStepped:Connect(function(dt)
		if not parent.Parent or not parent.Visible then
			drag = nil
			return
		end
		elapsed += dt
		updateCamera(dt)
	end)
	-- InputEnded is not guaranteed after focus leaves the client (for example Alt-Tab).
	connections[6] = UserInputService.WindowFocusReleased:Connect(function()
		drag = nil
	end)
	view.Destroying:Once(function()
		for _, connection in connections do connection:Disconnect() end
	end)
	updateCamera(0)
	return view
end

function HeroPreview.stand(owner, anchor, heroId, attackType, earned, burst)
	local Travel=require(script.Parent:WaitForChild("ChamberTravel"))
	local previous=anchor.Parent:FindFirstChild("DepartingPortraits")
	if previous then previous:Destroy() end
	local group=Instance.new("Folder")
	group.Name="AscensionPortrait"
	group.Parent=anchor.Parent
	local scale=heroId=="mahoraga" and 1.5 or 1
	workspace:SetAttribute("LargeExhibit",scale>1)
	local root=anchor.Position+Vector3.yAxis*(3.1*scale)
	local hero=HeroVisual.create(heroId,attackType,CFrame.new(root)*CFrame.Angles(0,math.pi+.23,0),1,false)
	hero:SetAttribute("ShowcaseMotion",true)
	hero:SetAttribute("StarCount",earned)
	hero:ScaleTo(scale)
	hero.Parent=group
	local drag,last,yaw=nil,0,math.pi+.23
	local function blocked()
		return not owner.Parent or not owner.Visible or not owner.Parent.Enabled or not hero.Parent
	end
	local down=UserInputService.InputBegan:Connect(function(input,used)
		if drag or used or blocked() then return end
		if owner:GetAttribute("LowShelf") then
			if input.Position.Y>=owner.AbsolutePosition.Y then return end
		elseif input.Position.X>=owner.AbsolutePosition.X then return end
		if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then
			drag,last=input,input.Position.X
		end
	end)
	local move=UserInputService.InputChanged:Connect(function(input)
		if not drag then return end
		if blocked() then drag=nil return end
		if input~=drag and (drag.UserInputType~=Enum.UserInputType.MouseButton1 or input.UserInputType~=Enum.UserInputType.MouseMovement) then return end
		yaw+=(input.Position.X-last)*.012
		last=input.Position.X
		hero:PivotTo(CFrame.new(root)*CFrame.Angles(0,yaw,0))
	end)
	local up=UserInputService.InputEnded:Connect(function(input)
		if input==drag or (drag and drag.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseButton1) then drag=nil end
	end)
	local function release() drag=nil end
	local focusLost=UserInputService.WindowFocusReleased:Connect(release)
	local shown=owner:GetPropertyChangedSignal("Visible"):Connect(release)
	local enabled=owner.Parent:GetPropertyChangedSignal("Enabled"):Connect(release)
	local row=Instance.new("Frame")
	row.Name="RankStars"
	row.BackgroundTransparency=1
	row.AnchorPoint=Vector2.new(.5,0)
	row.Size=UDim2.fromOffset(168,55)
	row.Parent=owner.Parent
	local scaleUI=Instance.new("UIScale",row)
	local function sizeStars()
		scaleUI.Scale=math.clamp(math.min(owner.Parent.AbsoluteSize.X/558,owner.Parent.AbsoluteSize.Y/625),.62,1)
	end
	sizeStars()
	local resizeStars=owner.Parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeStars)
	for i,level in ranks do
		local star=Instance.new("TextLabel")
		star.Name="Rank"..i
		star.Text="★"
		star.Size=UDim2.fromScale(1/#ranks,1)
		star.Position=UDim2.fromScale((i-1)/#ranks,0)
		star.TextSize=i==2 and 46 or 39
		star.TextColor3=i<=earned and mastery.StarAccents[heroId][i].color or Color3.fromRGB(150,162,183)
		star.Font=Enum.Font.GothamBold
		star.BackgroundTransparency=1
		star.TextStrokeTransparency=.22
		star.Parent=row
	end
	local elapsed, effect=0,nil
	local connection=RunService.RenderStepped:Connect(function(dt)
		if drag and blocked() then drag=nil end
		if not hero.Parent then return end
		elapsed+=dt
		local camera=workspace.CurrentCamera
		local pt=camera:WorldToViewportPoint(root)
		row.Visible=workspace:GetAttribute("ChamberSettled")=="Star"
		local small=camera.ViewportSize.Y<495
		row.Position=UDim2.fromOffset(pt.X-row.Parent.AbsolutePosition.X,small and -6 or camera.ViewportSize.Y*.039)
		HeroVisual.poseAdaptive(hero,elapsed,0)
		if earned>0 and not effect and hero:FindFirstChild("ImportedHeroRig") then
			effect=starEffect(group,hero,heroId,root,6,burst,earned)
		end
		if effect then effect(math.max(0,elapsed-.37)) end
	end)
	owner.Destroying:Once(function()
		connection:Disconnect()
		down:Disconnect()
		move:Disconnect()
		up:Disconnect()
		focusLost:Disconnect()
		shown:Disconnect()
		enabled:Disconnect()
		resizeStars:Disconnect()
		row:Destroy()
		Travel.retire(group,true)
	end)
end

return HeroPreview
