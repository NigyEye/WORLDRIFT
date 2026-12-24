local RunService = game:GetService("RunService")

local Config = {
	Step = 1 / 18,
	Distance = 88,
	Direction = Vector3.new(0.82, 0, 0.57).Unit,
	Bend = 0.19,
	Flutter = 0.045,
}

local Wind = {}

function Wind.start(group, patches)
	local start = os.clock()
	local lastFrame
	local connection = RunService.Heartbeat:Connect(function()
		if not group:IsDescendantOf(workspace) or group:GetAttribute("SceneryPaused") then return end
		local preview = group:GetAttribute("GrassWindPreviewSeconds")
		local time = type(preview) == "number" and preview or os.clock() - start
		local frame = math.floor(time / Config.Step)
		if frame == lastFrame then return end
		lastFrame = frame
		time = frame * Config.Step

		local camera = workspace.CurrentCamera
		local moved, maxTravel = 0, 0
		for _, patch in patches do
			local visible = false
			if camera then
				local point = patch.part.CFrame:PointToObjectSpace(camera.CFrame.Position)
				local half = patch.part.Size * 0.5
				local nearest = Vector3.new(math.clamp(point.X, -half.X, half.X),
					math.clamp(point.Y, -half.Y, half.Y), math.clamp(point.Z, -half.Z, half.Z))
				visible = (point - nearest).Magnitude <= Config.Distance
			end
			if not visible and not patch.active then continue end
			patch.active = visible
			local phase = patch.phase
			local gust = (0.5 + 0.5 * math.sin(time * 1.8 + phase)) ^ 2
			local drift = Config.Direction * Config.Bend * (0.34 + 0.66 * gust)
			for _, blade in patch.flexible do
				local flutter = math.sin(time * 5.3 + blade.phase) * Config.Flutter
				local displacement = visible and (drift + Vector3.zAxis * flutter) * blade.weight or Vector3.zero
				patch.mesh:SetPosition(blade.id, blade.rest + displacement)
				if visible then
					moved += 1
					maxTravel = math.max(maxTravel, displacement.Magnitude)
				end
			end
		end
		group:SetAttribute("GrassWindFrame", frame)
		group:SetAttribute("GrassWindMovingVertices", moved)
		group:SetAttribute("GrassWindMaxTravel", maxTravel)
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
