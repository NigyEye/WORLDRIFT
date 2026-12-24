-- Reconstruct the authored valley from the compact Blender export.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local RunService = game:GetService("RunService")

local mapSize = Vector2.new(512, 512)
local dataModules = script.Parent:WaitForChild("Data", 10)
assert(dataModules, "riparian data folder missing")
local layout = require(dataModules:WaitForChild("Layout", 10))
local payloadIndex = require(dataModules:WaitForChild("PayloadIndex", 10))
local Water = require(script.Parent:WaitForChild("Water"))
local Wind = require(script.Parent:WaitForChild("Wind"))
local Ground = require(script.Parent:WaitForChild("Ground"))
local Valley = {}
local ROOT_BURIAL = 0.12

local function displayChannel(linear)
	if linear <= 0.0031308 then return 12.92 * linear end
	return 1.055 * linear ^ (1 / 2.4) - 0.055
end

local function decode(name)
	local encoded = require(assert(dataModules:WaitForChild(name, 10), name))
	local compressed = EncodingService:Base64Decode(buffer.fromstring(encoded))
	return EncodingService:DecompressBuffer(compressed, Enum.CompressionAlgorithm.Zstd)
end

local Bank = {Size = 384, Span = 8.5, Mid = 183, Gain = 1.04, SourceMid = 148}

-- Единая проекция на обеих сторонах шва. Цвет берём из исходного атласа.
local function bankSurface(resources)
	if resources.bank then return resources.bank end
	local size = Bank.Size
	local bytes = EncodingService:Base64Decode(buffer.fromstring(require(script.Parent.BankGrain)))
	local grain = EncodingService:DecompressBuffer(bytes, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(grain) == size * size)
	local color = buffer.create(size * size * 4)
	for index = 0, size * size - 1 do
		local delta = buffer.readu8(grain, index) - Bank.SourceMid
		local tone = math.clamp(math.round(Bank.Mid + delta * Bank.Gain), 0, 255)
		buffer.writeu32(color, index * 4, 0xff000000 + tone * 0x10101)
	end
	local dimensions = Vector2.new(size,size)
	local image = assert(AssetService:CreateEditableImage({Size = dimensions}))
	table.insert(resources,image)
	image:WritePixelsBuffer(Vector2.zero, dimensions, color)
	resources.bank = Content.fromObject(image)
	return resources.bank
end

local function bankTint(pixels, u, v)
	local x = math.clamp(math.floor(u * mapSize.X), 0, mapSize.X - 1)
	local y = math.clamp(math.floor(v * mapSize.Y), 0, mapSize.Y - 1)
	local offset = (y * mapSize.X + x) * 4
	local function tint(k)
		return math.min(1, buffer.readu8(pixels,offset+k) / Bank.Mid)
	end
	return Color3.new(tint(0), tint(1), tint(2))
end

local glade = require(script.Parent.Parent:WaitForChild("ValleyGardenData")).Forest.Glade

local function forestTint(color, point)
	local p = (point - glade.Center) / glade.Radius
	local mask = math.clamp((1 - p.X*p.X - p.Z*p.Z) * glade.Falloff, 0, 1)
	if mask == 0 then return color end
	local moss = math.clamp(.5 + math.noise(point.X*glade.Scale,point.Z*glade.Scale),0,1)
	return color:Lerp(glade.Dry:Lerp(glade.Moss,moss), mask*glade.Blend)
end

local function createSection(group, origin, name, resources, grass, rootHeights, textureSize, registerGround, sampleGround)
	local data = decode(grass and name or name .. "Geometry")
	local vertices, triangles = buffer.readu16(data, 0), buffer.readu16(data, 2)
	local stride = grass and 40 or 32
	assert(buffer.len(data) == 16 + vertices * stride + triangles * 6, "invalid pilot geometry")
	local center = Vector3.new(buffer.readf32(data, 4), buffer.readf32(data, 8), buffer.readf32(data, 12))
	local mesh = assert(AssetService:CreateEditableMesh(), "riparian mesh budget exceeded: " .. name)
	resources.mesh = mesh
	local vertexIds, normals, attributes = table.create(vertices), table.create(vertices), table.create(vertices)
	local pinned, flexible = {}, {}
	local ground = registerGround and table.create(vertices)
	local bank = name == "EastShore" or name == "WestShore" or name == "EastSoil" or name == "WestSoil"
	local atlas = bank and decode(name .. "ColorMap")
	local colors = bank and table.create(vertices)
	local ribbon = name == "RiverWater" and {} or nil
	local offset = 16
	for i = 1, vertices do
		local position = Vector3.new(buffer.readf32(data, offset), buffer.readf32(data, offset + 4), buffer.readf32(data, offset + 8))
		vertexIds[i] = mesh:AddVertex(position)
		if ground then ground[i] = position + center end
		normals[i] = mesh:AddNormal(Vector3.new(buffer.readf32(data, offset + 12), buffer.readf32(data, offset + 16), buffer.readf32(data, offset + 20)))
		local a, b = buffer.readf32(data, offset + 24), buffer.readf32(data, offset + 28)
		if ribbon then
			if i%2 == 1 then table.insert(ribbon,{v=b,left=position+center+origin})
			else ribbon[#ribbon].right=position+center+origin end
		end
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
			if bank then
				local tint = bankTint(atlas,a,b)
				local pos=ground[i]
				local wet=math.clamp((-pos.Y-8.5)*.32+math.noise(pos.X*.25,pos.Z*.25,.45)*.42,0,1)
				local moss=math.clamp(.56+math.noise(pos.X*.15,pos.Z*.14,.12)*.66,0,1)
				local earth=Color3.fromRGB(102,88,69):Lerp(Color3.fromRGB(88,112,59),moss)
				colors[i] = mesh:AddColor(forestTint(tint:Lerp(earth,wet*.83),pos),1)
				local x, z = ground[i].X / Bank.Span, ground[i].Z / Bank.Span
				a, b = .8 * x - .6 * z, .6 * x + .8 * z
			end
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
			if bank then mesh:SetFaceColors(face, {colors[a], colors[b], colors[c]}) end
			mesh:SetFaceUVs(face, {attributes[a], attributes[b], attributes[c]})
		end
		offset += 6
		if i % 800 == 0 then task.wait() end
	end
	mesh:RemoveUnused()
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
		Water.attach(part, resources, ribbon, origin, sampleGround)
		return
	end
	if bank then
		part.Material = Enum.Material.Fabric
		part.Color = Color3.new(1, 1, 1)
		-- SurfaceAppearance скрывает вершинный цвет берегов.
		part.TextureContent = bankSurface(resources)
		return part
	end
	local maps = {}
	local dimensions = textureSize or mapSize
	for _, map in {"ColorMap", "NormalMap", "RoughnessMap"} do
		if not payloadIndex[name .. map] then continue end
		local pixels = decode(name .. map)
		assert(buffer.len(pixels) == dimensions.X * dimensions.Y * 4, "invalid pilot texture")
		local target = dimensions
		if map == "RoughnessMap" and dimensions == mapSize then
			-- Only the scalar gloss signal is filtered. Preserve all colour and normal texels.
			target = dimensions / 2
			local smooth = buffer.create(target.X * target.Y * 4)
			local stride = dimensions.X * 4
			for y = 0, target.Y - 1 do
				local input, output = y * stride * 2, y * target.X * 4
				for _ = 1, target.X do
					local tone = math.round((buffer.readu8(pixels,input)+buffer.readu8(pixels,input+4)
						+buffer.readu8(pixels,input+stride)+buffer.readu8(pixels,input+stride+4))*.25)
					buffer.writeu32(smooth, output, 0xff000000 + tone * 0x10101)
					input += 8
					output += 4
				end
				if y % 96 == 95 then task.wait() end
			end
			pixels = smooth
		end
		local image = assert(AssetService:CreateEditableImage({Size = target}), "pilot image budget exceeded: " .. name .. " " .. map)
		table.insert(resources, image)
		image:WritePixelsBuffer(Vector2.zero, target, pixels)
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

function Valley.build(parent, origin, progress)
	local group = Instance.new("Folder")
	group.Name = "AuthoredRiparian"
	-- Render each completed bank under the loading screen as soon as its mesh is baked.
	group.Parent = parent
	local resources = {}
	group.Destroying:Once(function()
		if resources.mesh then resources.mesh:Destroy() end
		for _, resource in ipairs(resources) do resource:Destroy() end
	end)
	local total = #layout.Surfaces + #layout.Grass + 1
	local rootHeights = {}
	local auditRoots = RunService:IsStudio() and rootHeights or nil
	local grassPatches = {}
	local registerGround, groundAt = Ground.new()
	local ok, failure = pcall(function()
		for index, name in layout.Surfaces do
			createSection(group, origin, name, resources, false, auditRoots, nil, name ~= "RiverWater" and registerGround or nil, groundAt)
			if progress then progress(index,total,name) end
		end
		for index, name in layout.Grass do
			table.insert(grassPatches, createSection(group, origin, name, resources, true))
			if progress then progress(#layout.Surfaces + index,total,"Grass") end
		end
		createRocks(group, origin, resources)
		assert(parent.Parent, "lobby removed during landscape construction")
	end)
	if not ok then
		group:Destroy()
		error(failure, 2)
	end
	if progress then progress(total,total,"Shore") end
	if #grassPatches > 0 then Wind.start(group, grassPatches) end
	local supported, maxError = 0, 0
	for index, height in rootHeights do
		supported += 1
		maxError = math.max(maxError, math.abs(height - layout.Roots[index][2] - ROOT_BURIAL))
	end
	if auditRoots then
		group:SetAttribute("SupportedClumps", supported)
		group:SetAttribute("MaxBurialError", maxError)
	end
	return group, groundAt
end

return Valley
