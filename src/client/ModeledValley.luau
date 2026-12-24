local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModeledValley = {}

local function importSection(origin, group, name, encoded, colors, resources)
	local compressed = EncodingService:Base64Decode(buffer.fromstring(encoded))
	local bytes = EncodingService:DecompressBuffer(compressed, Enum.CompressionAlgorithm.Zstd)
	local vertexCount, triangleCount = buffer.readu16(bytes, 0), buffer.readu16(bytes, 2)
	assert(buffer.len(bytes) == 16 + vertexCount * 6 + triangleCount * 7, "invalid valley geometry")
	local center = Vector3.new(buffer.readf32(bytes, 4), buffer.readf32(bytes, 8), buffer.readf32(bytes, 12))
	local mesh = assert(AssetService:CreateEditableMesh(), "valley mesh budget exhausted")
	table.insert(resources, {mesh = mesh, center = center})
	local vertices, palette = table.create(vertexCount), {}
	for i, color in colors do palette[i] = mesh:AddColor(Color3.fromRGB(table.unpack(color)), 1) end
	local offset = 16
	for i = 1, vertexCount do
		vertices[i] = mesh:AddVertex(Vector3.new(buffer.readi16(bytes, offset), buffer.readi16(bytes, offset + 2), buffer.readi16(bytes, offset + 4)) / 64)
		offset += 6
		if i % 3500 == 0 then task.wait() end
	end
	for i = 1, triangleCount do
		local a, b, c = buffer.readu16(bytes, offset) + 1, buffer.readu16(bytes, offset + 2) + 1, buffer.readu16(bytes, offset + 4) + 1
		local face = mesh:AddTriangle(vertices[a], vertices[b], vertices[c])
		local tint = palette[buffer.readu8(bytes, offset + 6) + 1]
		mesh:SetFaceColors(face, {tint, tint, tint})
		offset += 7
		if i % 3500 == 0 then task.wait() end
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh))
	part.Name = name
	part.Material = Enum.Material.Rock
	part.Color = Color3.new(1, 1, 1)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = CFrame.new(origin + center)
	part.Parent = group
end

local function placeFallback(scene, origin)
	local library = ReplicatedStorage:FindFirstChild("CombatCoreSceneAssets")
	local detail = library and library:FindFirstChild("ValleyDetails")
	local stones = detail and detail:FindFirstChild("BankStones")
	if not stones then return nil end
	local templates = stones:GetChildren()
	table.sort(templates, function(a, b) return a.Name < b.Name end)
	local group = Instance.new("Model")
	group.Name = "ValleyStoneModels"
	for i, position in require(script.Parent.ValleyData.Placements) do
		local x, z, height, width, thickness, depth, yaw, color = table.unpack(position)
		local stone = templates[(i - 1) % #templates + 1]:Clone()
		stone.Name = color == 7 and "PathStone" or "RockSection"
		stone.Size = Vector3.new(width, thickness, depth)
		stone.CFrame = CFrame.new(origin + Vector3.new(x, height, z)) * CFrame.Angles(0, -math.rad(yaw), 0)
		stone.Material = Enum.Material.Rock
		stone.Color = color == 7 and Color3.fromRGB(155, 152, 141) or Color3.fromRGB(105, 120, 103)
		stone.Anchored = true
		stone.CanCollide = false
		stone.CanTouch = false
		stone.CanQuery = true
		stone.CastShadow = false
		stone.Parent = group
	end
	group.Parent = scene
	local filter = RaycastParams.new()
	filter.FilterType = Enum.RaycastFilterType.Include
	filter.FilterDescendantsInstances = {group}
	return function(x, z)
		local from = origin + Vector3.new(x, 112, z)
		local hit = workspace:Raycast(from, Vector3.new(0, -230, 0), filter)
		if hit then return hit.Position.Y - origin.Y, hit.Normal end
		return nil
	end
end

function ModeledValley.build(scene, origin)
	local group = Instance.new("Model")
	group.Name = "BlenderValley"
	local resources = {}
	group.Destroying:Once(function()
		for _, section in resources do section.mesh:Destroy() end
	end)
	local ok, failure = pcall(function()
		local data = require(script.Parent.ValleyData.Geometry)
		for _, name in {"WestTerraces", "EastTerraces", "RiverBed", "SakuraPath"} do
			importSection(origin, group, name, data[name], data.Palette, resources)
		end
	end)
	if not ok then
		group:Destroy()
		warn("[LobbyScene] Blender valley unavailable:", failure)
		return placeFallback(scene, origin)
	end
	group.Parent = scene
	return function(x, z)
		local height, normal
		for _, section in resources do
			local mesh = section.mesh
			local _, point, _, a, b, c = mesh:RaycastLocal(Vector3.new(x, 112, z) - section.center, Vector3.new(0, -230, 0))
			if point and (not height or point.Y + section.center.Y > height) then
				height = point.Y + section.center.Y
				local from = mesh:GetPosition(a)
				normal = (mesh:GetPosition(b) - from):Cross(mesh:GetPosition(c) - from).Unit
			end
		end
		return height, normal
	end
end

return ModeledValley
