local AssetService = game:GetService("AssetService")

local RiverLandscape = require(script.Parent:WaitForChild("RiverLandscape"))
local colors = require(script.Parent:WaitForChild("RiverShoreColors"))

local RiverShore = {}
local CROSS_STEPS = 8

local function sampleTint(position, fraction, side)
	local cellX = math.floor(position.X * 1.3) % 16
	local cellZ = math.floor(position.Z * 1.3) % 16
	local key = cellZ * 16 + cellX + 1
	local gravel = math.noise(position.X * .16, position.Z * .19, side * 2.7)
		> .4 - (1 - fraction) * .38
	local rgb = (gravel and colors.Gravel or colors.Sand)[key]
	local r = math.floor(rgb / 65536)
	local g = math.floor(rgb / 256) % 256
	local b = rgb % 256
	local wetness = .72 + fraction * .22
	return Color3.fromRGB(r, g, b):Lerp(Color3.fromRGB(48, 54, 47), 1-wetness)
end

local function makePatch(mesh, samples, first, last, side, origin, groundAt)
	local rows = {}
	local centerWidth = 3.3 + 2.4 * (.5 + .5 * math.sin(first * .47 + side))
	for step = 0, (last-first)*3 do
		local sampleIndex = first + step/3
		local lower = math.floor(sampleIndex)
		local center = samples[lower]:Lerp(samples[math.min(#samples,lower+1)],sampleIndex-lower)
		local tangent = samples[math.min(#samples,lower+1)] - samples[math.max(1,lower-1)]
		if tangent.Magnitude < .01 then continue end
		local across = Vector3.new(-tangent.Z, 0, tangent.X).Unit * side
		local alongFraction = (sampleIndex-first)/(last-first)
		local growth = math.sin(math.pi * alongFraction)
		local width = .85 + (centerWidth-.85) * math.sqrt(math.max(0,growth))
		local row = {}
		local shoreline = center + across * (RiverLandscape.halfWidth(sampleIndex) - 1.2)
		if groundAt then
			for probe = .5, width, .5 do
				local point = shoreline + across*probe
				local height = groundAt(point.X-origin.X,point.Z-origin.Z)
				if height and height+origin.Y-center.Y > 1.8 then
					width = math.max(.35,probe-.35)
					break
				end
			end
		end
		local outerPoint = shoreline + across * width
		local terrainHeight = groundAt and groundAt(outerPoint.X-origin.X, outerPoint.Z-origin.Z)
		local outerHeight = terrainHeight and math.clamp(terrainHeight + origin.Y - center.Y + .04, .45, 1.8) or 1.2
		for cross = 0, CROSS_STEPS do
			local fraction = cross / CROSS_STEPS
			local drift = math.noise(center.X*.09, center.Z*.085, side*4) * .54
			local position = shoreline + across * (width * fraction + drift)
			local relief = math.noise(position.X*.35, position.Z*.35, side*8) * .18
			local smooth = fraction*fraction*(3-2*fraction)
			local rise = .12 + (outerHeight-.12) * smooth + relief * math.sin(math.pi * fraction)
			local ground = groundAt and groundAt(position.X-origin.X,position.Z-origin.Z)
			if ground and ground+origin.Y-center.Y < 1.8 then
				-- Follow shallow ledges while leaving steep rock faces exposed.
				rise = math.max(rise,ground+origin.Y-center.Y+.035)
			end
			local cap = math.min(1, alongFraction*7, (1-alongFraction)*7)
			if cap < 1 then
				local floor = math.min(-.25,ground and ground+origin.Y-center.Y or -.25)
				rise = floor+(rise-floor)*cap*cap*(3-2*cap)
			end
			position += Vector3.yAxis * rise
			row[cross+1] = {
				id = mesh:AddVertex(position-origin),
				position = position,
				color = mesh:AddColor(sampleTint(position-origin, fraction, side), 1),
			}
		end
		table.insert(rows, row)
	end
	if #rows < 2 then return end

	for r, row in rows do
		for c, vertex in row do
			local along = rows[math.min(#rows,r+1)][c].position - rows[math.max(1,r-1)][c].position
			local lateral = row[math.min(#row,c+1)].position - row[math.max(1,c-1)].position
			local normal = along:Cross(lateral) * -side
			vertex.normal = mesh:AddNormal(normal.Magnitude > .002 and normal.Unit or Vector3.yAxis)
		end
	end
	local function face(a,b,c)
		if (b.position-a.position):Cross(c.position-a.position).Y < 0 then b,c = c,b end
		local id = mesh:AddTriangle(a.id,b.id,c.id)
		mesh:SetFaceColors(id,{a.color,b.color,c.color})
		mesh:SetFaceNormals(id,{a.normal,b.normal,c.normal})
	end
	for r = 1, #rows - 1 do
		local current, nextRow = rows[r], rows[r+1]
		for c = 1, CROSS_STEPS do
			face(current[c],nextRow[c],current[c+1])
			face(nextRow[c],nextRow[c+1],current[c+1])
		end
	end
end

local function buildBank(holder, samples, side, origin, groundAt)
	local mesh = assert(AssetService:CreateEditableMesh(), "editable mesh budget exhausted")
	local ok, part, position = pcall(function()
		local first
		for i = 2, #samples - 1 do
			local sandy = RiverLandscape.isSandy(i, side)
			if sandy and not first then first = i end
			if first and (not sandy or i == #samples - 1) then
				local last = i
				if last > first then makePatch(mesh,samples,math.max(2,first-1),last,side,origin,groundAt) end
				first = nil
			end
		end
		local vertices = mesh:GetVertices()
		assert(#vertices > 0, "no shoreline strips")
		local low = Vector3.new(math.huge, math.huge, math.huge)
		local high = -low
		for _, id in vertices do
			local point = mesh:GetPosition(id)
			low, high = low:Min(point), high:Max(point)
		end
		local center = (low + high) * .5
		for _, id in vertices do mesh:SetPosition(id,mesh:GetPosition(id)-center) end
		local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(result == Enum.CreateContentResult.Success, tostring(result))
		return AssetService:CreateMeshPartAsync(content), origin + center
	end)
	mesh:Destroy()
	assert(ok, part)
	part.Name = side == 1 and "EastSandBank" or "WestSandBank"
	part.Material = Enum.Material.Sand
	part.Color = Color3.new(1,1,1)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = CFrame.new(position)
	part.Parent = holder
end

function RiverShore.build(scene, origin, samples, groundAt)
	if #samples < 10 then return false end
	local holder = Instance.new("Folder")
	holder.Name = "RiverShore"
	local ok, failure = pcall(function()
		buildBank(holder,samples,-1,origin,groundAt)
		if scene.Parent then buildBank(holder,samples,1,origin,groundAt) end
	end)
	if not ok or not scene.Parent then
		holder:Destroy()
		if not ok then warn("[RiverShore] shoreline unavailable:", failure) end
		return false
	end
	holder.Parent = scene
	return true
end

return RiverShore
