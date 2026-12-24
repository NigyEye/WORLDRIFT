-- A small shared pool per hero, updated by the existing hero pose loop.
local StormArmorEffects = {}
local V = Vector3.new
local function part(folder)
	local p = Instance.new("Part")
	p.Name = "ArmorLightning"
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(125, 227, 255)
	p.Transparency = 1
	p.Parent = folder
	return p
end

function StormArmorEffects.create(rig)
	local folder = Instance.new("Folder")
	folder.Name = "StormArmorEffects"
	folder.Parent = rig
	local bolts = {}
	for _, name in {"LeftUpperArm", "RightUpperArm", "RightHand"} do
		local socket = rig:FindFirstChild(name)
		if socket then
			local segments = {}
			for i = 1, 4 do segments[i] = part(folder) end
			table.insert(bolts, {socket = socket, segments = segments})
		end
	end
	return {bolts = bolts, untilTime = 0}
end

function StormArmorEffects.trigger(state, action, duration)
	state.untilTime = os.clock() + (duration or (action == "Attack" and .55 or 1))
end

function StormArmorEffects.pose(state, scale, fade, charged)
	local now = os.clock()
	local energized = now < state.untilTime
	for index, bolt in state.bolts do
		local phase = now * (energized and 12 or 3) + index * 1.7
		local bladeCharged = charged and bolt.socket.Name == "RightHand"
		local visible = energized or bladeCharged or math.sin(phase) > .68
		local previous = V(-.32, .15, -.48)
		for n, segment in bolt.segments do
			local f = n / 4
			local endPoint = V(-.32 + f*.70, .15 + math.sin(f*math.pi*3 + phase)*.12, -.48)
			local a = bolt.socket.CFrame:PointToWorldSpace(previous*scale)
			local b = bolt.socket.CFrame:PointToWorldSpace(endPoint*scale)
			segment.CFrame = CFrame.lookAt((a+b)*.5,b)
			segment.Size = V(.025,.025,(b-a).Magnitude) * V(scale,scale,1)
			local alpha = bladeCharged and .12 or .22
			segment.Transparency = visible and (alpha + (1-alpha)*fade) or 1
			previous = endPoint
		end
	end
end
return StormArmorEffects
