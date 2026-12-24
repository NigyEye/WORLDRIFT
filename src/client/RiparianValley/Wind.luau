local RunService = game:GetService("RunService")

local Config = {
	Step = 1 / 18,
	PixelTolerance = .36,
	MaxInterval = 1 / 6,
	Distance = 146,
	Calm = 8,
	Squall = 36,
	ExtraBend = 1.65,
	ExtraFlutter = 1.2,
	Direction = Vector3.new(0.82, 0, 0.57).Unit,
	Bend = 0.19,
	Flutter = 0.045,
}

local Wind = {}

function Wind.start(group, patches)
	for _,patch in patches do
		patch.maxWeight = 0
		for _,blade in patch.flexible do
			patch.maxWeight = math.max(patch.maxWeight,math.abs(blade.weight))
		end
	end
	local start = os.clock()
	local lastFrame, lastWind
	local connection = RunService.Heartbeat:Connect(function()
		if not group:IsDescendantOf(workspace) or group:GetAttribute("SceneryPaused") then return end
		local preview = group:GetAttribute("GrassWindPreviewSeconds")
		local time = type(preview) == "number" and preview or os.clock() - start
		local frame = math.floor(time / Config.Step)
		local breeze = workspace.GlobalWind * Vector3.new(1,0,1)
		if frame == lastFrame and (not preview or breeze == lastWind) then return end
		lastWind = breeze
		lastFrame = frame
		time = frame * Config.Step

		local speed = breeze.Magnitude
		local force = math.clamp((speed-Config.Calm)/(Config.Squall-Config.Calm),0,1)
		local direction = speed > .001 and breeze.Unit or Config.Direction
		local flutterScale = Config.Flutter * (1+force*Config.ExtraFlutter)
		local camera = workspace.CurrentCamera
		local moved, maxTravel, writes = 0, 0, 0
		local focal = camera and camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) * .5)) or 0
		for _, patch in patches do
			local visible, depth = false, 0
			if camera then
				local point = patch.part.CFrame:PointToObjectSpace(camera.CFrame.Position)
				local half = patch.part.Size * 0.5
				local nearest = Vector3.new(math.clamp(point.X, -half.X, half.X),
					math.clamp(point.Y, -half.Y, half.Y), math.clamp(point.Z, -half.Z, half.Z))
				visible = (point - nearest).Magnitude <= Config.Distance
				local axis = patch.part.CFrame:VectorToObjectSpace(camera.CFrame.LookVector)
				depth = -point:Dot(axis) - half:Dot(axis:Abs())
			end
			if not visible and not patch.active then continue end
			local phase = patch.phase
			local gust = (0.5 + 0.5 * math.sin(time * 1.8 + phase)) ^ 2
			local drift = direction * Config.Bend * (1+force*Config.ExtraBend) * (0.34 + 0.66 * gust)
			-- Верхняя граница смещения между текущим и последним записанным порывом.
			if visible and patch.active and not preview and depth > 0 and focal > 0 then
				local delta = time - patch.lastTime
				local shift = (drift-patch.lastDrift).Magnitude + math.abs(flutterScale-patch.lastFlutter) + 2*flutterScale*math.abs(math.sin(delta*5.3*.5))
				if delta >= 0 and delta < Config.MaxInterval and shift*patch.maxWeight*focal < depth*Config.PixelTolerance then
					moved += #patch.flexible
					maxTravel = math.max(maxTravel,patch.travel)
					continue
				end
			end
			patch.lastFlutter = flutterScale
			patch.active,patch.lastTime,patch.lastDrift,patch.travel = visible,time,drift,0
			writes += #patch.flexible
			for _, blade in patch.flexible do
				local flutter = math.sin(time * 5.3 + blade.phase) * flutterScale
				local displacement = visible and (drift + Vector3.zAxis * flutter) * blade.weight or Vector3.zero
				patch.mesh:SetPosition(blade.id, blade.rest + displacement)
				if visible then
					moved += 1
					patch.travel = math.max(patch.travel, displacement.Magnitude)
				end
			end
			maxTravel = math.max(maxTravel,patch.travel)
		end
		if RunService:IsStudio() then
			if preview then
				local pinned,drift = Wind.inspect(patches)
				group:SetAttribute("GrassPinned",pinned)
				group:SetAttribute("GrassRootDrift",drift)
			end
			group:SetAttribute("GrassWindWrites", writes)
			group:SetAttribute("GrassWindFrame", frame)
			group:SetAttribute("GrassWindMovingVertices", moved)
			group:SetAttribute("GrassWindMaxTravel", maxTravel)
		end
	end)
	group.Destroying:Once(function() connection:Disconnect() end)
end

function Wind.inspect(patches)
	local roots, maxDrift = 0, 0
	for _, patch in patches do
		for _, anchor in patch.pinned do
			roots += 1
			maxDrift = math.max(maxDrift, (patch.mesh:GetPosition(anchor.id) - anchor.rest).Magnitude)
		end
	end
	return roots, maxDrift
end

return Wind
