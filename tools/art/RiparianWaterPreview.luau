local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")

local Config = {
	Size = Vector2.new(64, 256),
	UpdateInterval = 1 / 12,
	Layers = {
		{across = 0.78, along = 43, speed = 0.53, slope = 0.18},
		{across = -1.27, along = 67, speed = 0.82, slope = 0.10},
	},
	Deep = Color3.fromRGB(28, 63, 74),
	Shallow = Color3.fromRGB(61, 110, 108),
	Glint = Color3.fromRGB(157, 208, 212),
	Alpha = 224,
	Roughness = 38,
}

local Water = {}

local function makeImage(dimensions)
	return assert(AssetService:CreateEditableImage({Size = dimensions}), "water image budget exceeded")
end

local function byte(value)
	return math.clamp(math.floor(value * 255 + 0.5), 0, 255)
end

function Water.attach(part, resources)
	local size = Config.Size
	local colorImage = makeImage(size)
	table.insert(resources, colorImage)
	local normalImage = makeImage(size)
	table.insert(resources, normalImage)
	local roughness = makeImage(Vector2.one)
	table.insert(resources, roughness)
	local rough = buffer.create(4)
	buffer.writeu32(rough, 0, 0xff000000 + Config.Roughness * 0x10101)
	roughness:WritePixelsBuffer(Vector2.zero, Vector2.one, rough)
	local colors = buffer.create(size.X * size.Y * 4)
	local normals = buffer.create(buffer.len(colors))
	local base = table.create(size.X)
	local edge = table.create(size.X)
	for x = 1, size.X do
		local shore = math.abs((x - 1) / (size.X - 1) * 2 - 1) ^ 4
		base[x] = Config.Deep:Lerp(Config.Shallow, shore)
		edge[x] = shore
	end

	local a, b = table.unpack(Config.Layers)
	local tau = 2 * math.pi
	local function render(t)
		for y = 0, size.Y - 1 do
			local v = y / (size.Y - 1)
			local mix = 0.62 + 0.38 * math.sin(v * 41 - t * 1.2)
			for x = 0, size.X - 1 do
				local u = x / (size.X - 1)
				local offset = (y * size.X + x) * 4
				local warp = math.sin(u * 6 + v * 49 - t * 1.4) * 0.24
					+ math.sin(u * 10 - v * 83) * 0.13
				local pa = (u * a.across + v * a.along - t * a.speed + warp) * tau
				local pb = (u * b.across + v * b.along - t * b.speed - warp * 1.3) * tau
				local sa, sb = math.cos(pa), math.cos(pb)
				local nx = a.slope * sa - b.slope * sb
				local ny = (a.slope * sa + b.slope * sb) * 0.7
				local inv = 1 / math.sqrt(1 + nx * nx + ny * ny)
				buffer.writeu8(normals, offset, byte(nx * inv * 0.5 + 0.5))
				buffer.writeu8(normals, offset + 1, byte(-ny * inv * 0.5 + 0.5))
				buffer.writeu8(normals, offset + 2, byte(inv * 0.5 + 0.5))
				buffer.writeu8(normals, offset + 3, 255)
				local crest = math.max(0, sa - 0.20) ^ 2
				local light = crest * (0.75 + sb * 0.25) * (1 - edge[x + 1] * 0.68) * mix * 0.46
				local tint = base[x + 1]:Lerp(Config.Glint, light)
				buffer.writeu8(colors, offset, byte(tint.R))
				buffer.writeu8(colors, offset + 1, byte(tint.G))
				buffer.writeu8(colors, offset + 2, byte(tint.B))
				buffer.writeu8(colors, offset + 3, Config.Alpha)
			end
		end
		normalImage:WritePixelsBuffer(Vector2.zero, size, normals)
		colorImage:WritePixelsBuffer(Vector2.zero, size, colors)
	end
	render(0)
	local surface = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = Content.fromObject(colorImage),
		NormalMap = Content.fromObject(normalImage),
		RoughnessMap = Content.fromObject(roughness),
	})
	surface.AlphaMode = Enum.AlphaMode.Transparency
	surface.Parent = part
	local start = os.clock()
	local last
	local connection = RunService.Heartbeat:Connect(function()
		if not part:IsDescendantOf(workspace) or part.Parent:GetAttribute("SceneryPaused") then return end
		local preview = part:GetAttribute("FlowPreviewSeconds")
		local time = type(preview) == "number" and preview or os.clock() - start
		local frame = math.floor(time / Config.UpdateInterval)
		if frame == last then return end
		last = frame
		render(frame * Config.UpdateInterval)
		part:SetAttribute("FlowFrame", frame)
	end)
	part.Destroying:Once(function() connection:Disconnect() end)
end

return Water
