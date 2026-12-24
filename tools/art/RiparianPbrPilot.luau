-- Studio-only material comparison. The sibling data modules are generated from the GLBs.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local RunService = game:GetService("RunService")

local mapSize = Vector2.new(512, 512)
local layout = require(script.Parent.Layout)
local Water = require(script.Parent.RiparianWaterPreview)
local Wind = require(script.Parent.RiparianGrassWind)
local Ground = require(script.Parent.RiparianGroundSampler)
local Pilot = {}
local ROOT_BURIAL = 0.12

local function displayChannel(linear)
	if linear <= 0.0031308 then return 12.92 * linear end
	return 1.055 * linear ^ (1 / 2.4) - 0.055
end

local function decode(name)
	local encoded = require(assert(script.Parent:FindFirstChild(name), name))
	local compressed = EncodingService:Base64Decode(buffer.fromstring(encoded))
	return EncodingService:DecompressBuffer(compressed, Enum.CompressionAlgorithm.Zstd)
end

local function createSection(group, origin, name, resources, grass, rootHeights, textureSize, registerGround)
	local data = decode(grass and name or name .. "Geometry")
	local vertices, triangles = buffer.readu16(data, 0), buffer.readu16(data, 2)
	local stride = grass and 40 or 32
	assert(buffer.len(data) == 16 + vertices * stride + triangles * 6, "invalid pilot geometry")
	local center = Vector3.new(buffer.readf32(data, 4), buffer.readf32(data, 8), buffer.readf32(data, 12))
	local mesh = assert(AssetService:CreateEditableMesh(), "pilot mesh budget exceeded: " .. name)
	resources.mesh = mesh
	local vertexIds, normals, attributes = table.create(vertices), table.create(vertices), table.create(vertices)
	local pinned, flexible = {}, {}
	local ground = registerGround and table.create(vertices)
	local offset = 16
	for i = 1, vertices do
		local position = Vector3.new(buffer.readf32(data, offset), buffer.readf32(data, offset + 4), buffer.readf32(data, offset + 8))
		vertexIds[i] = mesh:AddVertex(position)
		if ground then ground[i] = position + center end
		normals[i] = mesh:AddNormal(Vector3.new(buffer.readf32(data, offset + 12), buffer.readf32(data, offset + 16), buffer.readf32(data, offset + 20)))
		local a, b = buffer.readf32(data, offset + 24), buffer.readf32(data, offset + 28)
		if grass then
			local c = buffer.readf32(data, offset + 32)
			attributes[i] = mesh:AddColor(Color3.new(displayChannel(a), displayChannel(b), displayChannel(c)), 1)
			local weight = buffer.readf32(data, offset + 36)
			local pos = mesh:GetPosition(vertexIds[i])
			if weight == 0 then
				table.insert(pinned, {id = vertexIds[i], rest = pos})
			else
				table.insert(flexible, {id = vertexIds[i], rest = pos, weight = weight, phase = pos.X * 1.6 + pos.Z * 1.1})
			end
		else
			attributes[i] = mesh:AddUV(Vector2.new(a, b))
		end
		offset += stride
		if i % 800 == 0 then task.wait() end
	end
	for i = 1, triangles do
		local a = buffer.readu16(data, offset) + 1
		local b = buffer.readu16(data, offset + 2) + 1
		local c = buffer.readu16(data, offset + 4) + 1
		local face = mesh:AddTriangle(vertexIds[a], vertexIds[b], vertexIds[c])
		if ground then registerGround(ground[a], ground[b], ground[c]) end
		mesh:SetFaceNormals(face, {normals[a], normals[b], normals[c]})
		if grass then
			mesh:SetFaceColors(face, {attributes[a], attributes[b], attributes[c]})
		else
			mesh:SetFaceUVs(face, {attributes[a], attributes[b], attributes[c]})
		end
		offset += 6
		if i % 800 == 0 then task.wait() end
	end
	local content = Content.fromObject(mesh)
	if not grass then
		local status
		status, content = AssetService:CreateDataModelContentAsync(content)
		assert(status == Enum.CreateContentResult.Success, tostring(status))
	end
	if rootHeights and name ~= "RiverWater" then
		for i, root in layout.Roots do
			local position = Vector3.new(table.unpack(root))
			local _, hit = mesh:RaycastLocal(position + Vector3.yAxis * 40 - center, Vector3.new(0, -80, 0))
			if hit then rootHeights[i] = math.max(rootHeights[i] or -math.huge, hit.Y + center.Y) end
		end
	end
	if grass then
		table.insert(resources, mesh)
	else
		mesh:Destroy()
	end
	resources.mesh = nil
	local part = AssetService:CreateMeshPartAsync(content)
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CFrame = CFrame.new(origin + center)
	part.Parent = group

	if grass then
		part.DoubleSided = true
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.new(1, 1, 1)
		part.CastShadow = false
		return {mesh = mesh, part = part, pinned = pinned, flexible = flexible, phase = center.X * 0.22 + center.Z * 0.16}
	end
	if name == "RiverWater" then
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.new(1, 1, 1)
		Water.attach(part, resources)
		return
	end
	local maps = {}
	local dimensions = textureSize or mapSize
	for _, map in {"ColorMap", "NormalMap", "RoughnessMap"} do
		if not script.Parent:FindFirstChild(name .. map) then continue end
		local pixels = decode(name .. map)
		assert(buffer.len(pixels) == dimensions.X * dimensions.Y * 4, "invalid pilot texture")
		local image = assert(AssetService:CreateEditableImage({Size = dimensions}), "pilot image budget exceeded: " .. name .. " " .. map)
		table.insert(resources, image)
		image:WritePixelsBuffer(Vector2.zero, dimensions, pixels)
		maps[map] = Content.fromObject(image)
		task.wait()
	end
	local surface = AssetService:CreateSurfaceAppearanceAsync(maps)
	surface.Parent = part
	return part
end

local function createRocks(group, origin, resources)
	local catalog = Instance.new("Folder")
	local rockGroup = Instance.new("Folder")
	rockGroup.Name = "RiparianRocks"
	rockGroup.Parent = group
	local ok, failure = pcall(function()
		for _, name in layout.RockTemplates do
			local size = layout.RockMapSizes[name]
			createSection(catalog, Vector3.zero, name, resources, false, nil, Vector2.new(size, size))
		end
		for _, placement in layout.Rocks do
			local template = assert(catalog:FindFirstChild(placement[2]), placement[2])
			local rock = template:Clone()
			rock.Name = placement[1]
			rock:SetAttribute("RockTemplate", placement[2])
			rock.Size = template.Size * Vector3.new(table.unpack(placement, 15, 17))
			rock.CFrame = CFrame.new(table.unpack(placement, 3, 14)) + origin
			rock.Parent = rockGroup
		end
	end)
	catalog:Destroy()
	assert(ok, failure)
end

function Pilot.build(parent, origin, pairOnly)
	assert(RunService:IsStudio(), "Studio preview only")
	local group = Instance.new("Folder")
	group.Name = "RiparianPbrPilot"
	local resources = {}
	group.Destroying:Once(function()
		if resources.mesh then resources.mesh:Destroy() end
		for _, resource in ipairs(resources) do resource:Destroy() end
	end)
	local rootHeights = {}
	local grassPatches = {}
	local registerGround, groundAt = Ground.new()
	local ok, failure = pcall(function()
		for _, name in pairOnly and {"WestShore", "WestSoil"} or layout.Surfaces do
			createSection(group, origin, name, resources, false, rootHeights, nil, name ~= "RiverWater" and registerGround or nil)
		end
		if not pairOnly then
			for _, name in layout.Grass do
				table.insert(grassPatches, createSection(group, origin, name, resources, true))
			end
			createRocks(group, origin, resources)
		end
	end)
	if not ok then
		group:Destroy()
		error(failure, 2)
	end
	group.Parent = parent
	if #grassPatches > 0 then Wind.start(group, grassPatches) end
	local supported, maxError = 0, 0
	for index, height in rootHeights do
		supported += 1
		maxError = math.max(maxError, math.abs(height - layout.Roots[index][2] - ROOT_BURIAL))
	end
	return group, {supported = supported, maxError = maxError}, function()
		return Wind.inspect(grassPatches)
	end, groundAt
end

return Pilot
