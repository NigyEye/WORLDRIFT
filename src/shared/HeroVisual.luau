-- Shared rendering for the arena fighter and the hero card preview.
local HeroVisual = {}
local HeroMesh = require(script.Parent:WaitForChild("HeroMesh"))
HeroVisual.attachMesh = HeroMesh.attach
HeroVisual.playAction = HeroMesh.playAction
HeroVisual.cancelAction = HeroMesh.cancelAction
HeroVisual.releaseAction = HeroMesh.releaseAction
HeroVisual.reactToHit = HeroMesh.reactToHit
HeroVisual.poseMesh = HeroMesh.pose

local HERO_COLORS = {
	mahoraga = Color3.fromRGB(93, 122, 106),
	iron_warden = Color3.fromRGB(104, 113, 132),
	storm_duelist = Color3.fromRGB(124, 109, 176),
	pale_wanderer = Color3.fromRGB(149, 76, 104),
	soul_reaper = Color3.fromRGB(107, 87, 145),
	lotus_healer = Color3.fromRGB(181, 106, 148),
	undead_king = Color3.fromRGB(28, 62, 86),
	void_binder = Color3.fromRGB(71, 105, 152),
	ash_hunter = Color3.fromRGB(161, 92, 55),
}

local SCHOOL_COLORS = {
	Physical = Color3.fromRGB(255, 172, 112),
	Magical = Color3.fromRGB(141, 207, 255),
	Spiritual = Color3.fromRGB(194, 157, 255),
	Pure = Color3.fromRGB(242, 238, 255),
}

local function makePart(parent, name, shape, size, cframe, color, material, transparency)
	local part = Instance.new(shape == "Wedge" and "WedgePart" or "Part")
	part.Name = name
	if typeof(shape) == "EnumItem" then
		part.Shape = shape
	end
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = transparency or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function heroColor(heroId, attackType)
	if HERO_COLORS[heroId] then return HERO_COLORS[heroId] end
	local hash = 0
	for i = 1, #heroId do hash = (hash * 31 + string.byte(heroId, i)) % 360 end
	local hue = hash / 360
	local saturation = attackType == "Spiritual" and 0.42 or 0.62
	return Color3.fromHSV(hue, saturation, 0.82)
end

local function weldTo(root, part)
	part.Anchored = false
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = root
end

function HeroVisual.schoolColor(attackType, fallback)
	return SCHOOL_COLORS[attackType] or fallback
end

local adaptiveParts = setmetatable({}, { __mode = "k" })

function HeroVisual.poseAdaptive(model, time, charge)
	HeroMesh.pose(model,time,charge)
	local root = model.PrimaryPart
	local orbit = model:FindFirstChild("AdaptiveOrbit")
	if not root or not orbit then return end
	local parts = adaptiveParts[model]
	if not parts then
		parts = {}
		for _, part in orbit:GetChildren() do
			table.insert(parts, { part = part, rest = part:GetAttribute("OrbitRest"), size = part:GetAttribute("OrbitSize"), mode = part:GetAttribute("OrbitMode") })
		end
		adaptiveParts[model] = parts
	end
	local scale = model:GetAttribute("BattleScale") or model:GetScale()
	local energy = math.clamp(charge or 0, 0, 1)
	local radius = scale * (1 + energy * .26)
	local spin = CFrame.Angles(0,time*.55,0)
	for _, item in parts do
		local rest = item.rest
		if item.mode == "ring" then
			item.part.CFrame = CFrame.new(root.Position + Vector3.yAxis * (3.54 + energy * .28)*scale)
				* spin * (rest.Rotation + rest.Position * radius)
		else
			local side = rest.Position.X > 0 and 1 or -1
			local sweep = math.sin(time*1.6 + math.abs(rest.Position.X)*.72)
			local drift = Vector3.new(side*sweep*.14, sweep*.18, energy*.28)
			item.part.CFrame = root.CFrame * (rest.Rotation + (rest.Position + drift)*radius)
		end
		local size = item.size * radius
		if (item.part.Size - size).Magnitude > .002 then item.part.Size = size end
	end
end

local function addAdaptiveOrbit(model, schoolColor)
	local group = Instance.new("Folder")
	group.Name = "AdaptiveOrbit"
	group.Parent = model
	local function floating(name, mode, shape, size, rest, color, material)
		local part = makePart(group, name, shape, size, CFrame.identity, color, material)
		part:SetAttribute("OrbitMode", mode)
		part:SetAttribute("OrbitRest", rest)
		part:SetAttribute("OrbitSize", size)
	end
	local alloy = Color3.fromRGB(171, 143, 103)
	local dark = Color3.fromRGB(48, 51, 64)
	local segments = 32
	for index = 1, segments do
		local theta = math.pi*2*index/segments
		local a = Vector3.new(math.cos(theta)*1.11,0,math.sin(theta)*1.11)
		local tangent = Vector3.new(-math.sin(theta),0,math.cos(theta))
		floating("HaloArc", "ring", Enum.PartType.Block, Vector3.new(.14,.12,.24), CFrame.lookAt(a,a+tangent), alloy, Enum.Material.Metal)
		if index % 4 == 1 then
			floating("HaloRune", "ring", Enum.PartType.Ball, Vector3.new(.29,.29,.29), CFrame.new(a*1.21), schoolColor, Enum.Material.Neon)
			floating("HaloSpoke", "ring", Enum.PartType.Block, Vector3.new(.09,.09,1.35), CFrame.lookAt(a*.6,a), alloy, Enum.Material.Metal)
		end
	end
	for side = -1, 1, 2 do
		for i = 1, 3 do
			local at = Vector3.new(side*(1.58 + i*.68),1.48 - i*.29,1.02 + i*.3)
			local cf = CFrame.new(at) * CFrame.Angles(.39,side*-.31,side*(-.42-i*.1))
			floating("FloatingArmor", "wing", "Wedge", Vector3.new(.64,2.6-i*.24,.48), cf, dark, Enum.Material.Metal)
			floating("ArmorInlay", "wing", Enum.PartType.Block, Vector3.new(.075,1.28-i*.08,.09), cf*CFrame.new(0,.04,-.26), schoolColor, Enum.Material.Neon)
		end
	end
	HeroVisual.poseAdaptive(model, 0, 0)
end

function HeroVisual.create(heroId, attackType, rootCFrame, facing, welded)
	local model = Instance.new("Model")
	model.Name = heroId
	model:SetAttribute("HeroId", heroId)
	model:SetAttribute("AttackType", attackType)
	local color = heroColor(heroId, attackType)
	local schoolColor = HeroVisual.schoolColor(attackType, Color3.new(1, 1, 1))
	model:SetAttribute("SchoolColor",schoolColor)
	local torsoWidth = heroId == "iron_warden" and 2.65 or 2.1
	local torso = makePart(model, "Core", Enum.PartType.Block, Vector3.new(torsoWidth, 2.75, 1.15), rootCFrame, color, Enum.Material.SmoothPlastic)
	model.PrimaryPart = torso
	torso.CanCollide = false
	local base = rootCFrame

	local function accessory(name, shape, size, offset, tint, material)
		local p = makePart(model, name, shape, size, base * CFrame.new(offset), tint, material or Enum.Material.SmoothPlastic)
		if welded then weldTo(torso, p) end
		return p
	end

	accessory("Head", Enum.PartType.Ball, Vector3.new(1.45, 1.5, 1.35), Vector3.new(0, 2.03, 0), Color3.fromRGB(238, 214, 209))
	accessory("Hair", Enum.PartType.Ball, Vector3.new(1.56, 0.62, 1.42), Vector3.new(0, 2.7, -0.04), color)
	accessory("ChestSeal", Enum.PartType.Ball, Vector3.new(0.52, 0.52, 0.16), Vector3.new(0, 0.55, -0.62), schoolColor, Enum.Material.Neon)
	local shoulderSize = heroId == "iron_warden" and Vector3.new(1.22, 1.12, 1.18) or Vector3.new(0.86, 0.9, 0.9)
	accessory("LeftShoulder", Enum.PartType.Ball, shoulderSize, Vector3.new(-1.35, 0.82, 0), color)
	accessory("RightShoulder", Enum.PartType.Ball, shoulderSize, Vector3.new(1.35, 0.82, 0), color)
	accessory("LeftArm", Enum.PartType.Ball, Vector3.new(0.66, 1.72, 0.7), Vector3.new(-1.5, -0.2, 0), color)
	accessory("RightArm", Enum.PartType.Ball, Vector3.new(0.66, 1.72, 0.7), Vector3.new(1.5, -0.2, 0), color)
	accessory("LeftLeg", Enum.PartType.Block, Vector3.new(0.78, 1.65, 0.88), Vector3.new(-0.56, -2.35, 0), Color3.fromRGB(37, 34, 51))
	accessory("RightLeg", Enum.PartType.Block, Vector3.new(0.78, 1.65, 0.88), Vector3.new(0.56, -2.35, 0), Color3.fromRGB(37, 34, 51))

	-- Hero silhouettes get one or two large readable motifs. They are original
	-- archetype cues, while attack-school accents follow the player's chosen type.
	if heroId == "mahoraga" then
		local armor = Color3.fromRGB(61, 66, 79)
		torso.Material = Enum.Material.Metal
		torso.Color = armor
		model.Head.Color = Color3.fromRGB(195, 194, 177)
		model.Hair.Color = armor
		accessory("HelmVisor", Enum.PartType.Block, Vector3.new(1.22, .28, .23), Vector3.new(0, 2.09, -.66), armor, Enum.Material.Metal)
		accessory("VisorLight", Enum.PartType.Block, Vector3.new(.77, .055, .07), Vector3.new(0, 2.09, -.81), schoolColor, Enum.Material.Neon)
		accessory("AsymmetricBracer", Enum.PartType.Block, Vector3.new(.82, 1.35, .91), Vector3.new(-1.5, -.4, -.04), armor, Enum.Material.Metal)
		addAdaptiveOrbit(model, schoolColor)
	elseif heroId == "undead_king" then
		for i = -2, 2 do
			accessory("CrownShard", "Wedge", Vector3.new(.23, .95 - math.abs(i)*.12, .23), Vector3.new(i*.29, 2.8, -.49), schoolColor, Enum.Material.Neon)
		end
	elseif heroId == "iron_warden" then
		accessory("AegisShield", Enum.PartType.Block, Vector3.new(1.35, 1.9, 0.38), Vector3.new(-facing * 1.66, -0.04, -0.18), Color3.fromRGB(82, 91, 112), Enum.Material.Metal)
		accessory("ShieldSigil", Enum.PartType.Ball, Vector3.new(0.54, 0.54, 0.2), Vector3.new(-facing * 1.67, 0.04, -0.42), schoolColor, Enum.Material.Neon)
	elseif heroId == "storm_duelist" then
		for side = -1, 1, 2 do
			accessory("StormBlade", Enum.PartType.Block, Vector3.new(0.18, 2.2, 0.34), Vector3.new(side * 1.55, 0.45, -0.2), schoolColor, Enum.Material.Neon)
		end
	elseif heroId == "pale_wanderer" then
		accessory("WandererMantle", Enum.PartType.Block, Vector3.new(2.75, 3.2, 0.32), Vector3.new(0, -0.1, 0.73), Color3.fromRGB(66, 39, 61), Enum.Material.Fabric)
		accessory("DuskOrb", Enum.PartType.Ball, Vector3.new(0.7, 0.7, 0.7), Vector3.new(facing * 1.62, 0.42, -0.1), schoolColor, Enum.Material.Neon)
	elseif heroId == "soul_reaper" then
		accessory("SoulStaff", Enum.PartType.Block, Vector3.new(0.2, 3.05, 0.2), Vector3.new(facing * 1.7, 0.2, 0), Color3.fromRGB(63, 54, 88), Enum.Material.Metal)
		accessory("SoulCrescent", "Wedge", Vector3.new(0.5, 1.25, 0.48), Vector3.new(facing * 1.7, 1.75, 0), schoolColor, Enum.Material.Neon)
	elseif heroId == "lotus_healer" then
		accessory("LotusHalo", Enum.PartType.Cylinder, Vector3.new(0.18, 1.95, 1.95), Vector3.new(0, 3.1, 0.45), Color3.fromRGB(248, 191, 223), Enum.Material.Neon)
		for side = -1, 1, 2 do
			accessory("LotusPetal", Enum.PartType.Ball, Vector3.new(0.48, 0.95, 0.35), Vector3.new(side * 0.55, 0.45, -0.85), schoolColor, Enum.Material.Neon)
		end
	elseif heroId == "void_binder" then
		for side = -1, 1, 2 do
			accessory("VoidShard", "Wedge", Vector3.new(0.48, 1.45, 0.5), Vector3.new(side * 1.82, 0.8, 0.28), schoolColor, Enum.Material.Neon)
		end
	elseif heroId == "ash_hunter" then
		accessory("AshCloak", Enum.PartType.Block, Vector3.new(2.45, 2.7, 0.34), Vector3.new(0, -0.28, 0.68), Color3.fromRGB(75, 41, 37), Enum.Material.Fabric)
		for side = -1, 1, 2 do
			accessory("EmberSpur", "Wedge", Vector3.new(0.4, 1.05, 0.45), Vector3.new(side * 1.65, 0.7, -0.16), schoolColor, Enum.Material.Neon)
		end
	elseif attackType == "Magical" then
		accessory("ArcaneOrb", Enum.PartType.Ball, Vector3.new(0.74, 0.74, 0.74), Vector3.new(facing * 1.7, 0.58, -0.15), schoolColor, Enum.Material.Neon)
	elseif attackType == "Spiritual" then
		accessory("SpiritFocus", Enum.PartType.Ball, Vector3.new(0.55, 1.05, 0.55), Vector3.new(facing * 1.63, 0.45, 0), schoolColor, Enum.Material.Neon)
	else
		accessory("Blade", Enum.PartType.Block, Vector3.new(0.2, 1.9, 0.46), Vector3.new(facing * 1.66, 0.35, -0.12), schoolColor, Enum.Material.Metal)
	end

	HeroMesh.attach(model,heroId)
	return model
end

return HeroVisual
