-- Server-owned presentation layer for the real-time 3v3 battle.
-- Combat math stays in Match/Unit; this module only renders the authoritative state.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HeroVisual = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeroVisual"))
local Config = require(ReplicatedStorage.Shared.Config)
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ArenaService = {}
local nextArenaId = 0
local themes = Config.BattlePresentation.ArenaThemes
-- В выделенном сервере первый матч часто единственный. Старт ротации
-- выбирается один раз на сервер, номер арены по-прежнему уникален.
local firstTheme = if game:GetService("RunService"):IsStudio() then 1 else Random.new():NextInteger(1, #themes)

local function arenaTheme(id, start)
	return themes[(start + id - 2) % #themes + 1]
end
ArenaService.ThemeForMatch = arenaTheme
local occupiedSlots = {}
local presentations = setmetatable({}, { __mode = "k" })

local TEAM_COLORS = {
	[1] = Color3.fromRGB(255, 132, 190),
	[2] = Color3.fromRGB(113, 204, 255),
}

local function addPoolWater(origin)
	local terrain = Workspace.Terrain
	local resolution = 4
	local region = Region3.new(origin + Vector3.new(-40, -4, -40), origin + Vector3.new(40, 4, -20))
	local previous = terrain:ReadVoxelChannels(region, resolution, { "LiquidOccupancy" }).LiquidOccupancy
	local water = {}
	for x, column in previous do
		water[x] = {}
		for y, row in column do
			water[x][y] = table.create(#row, y == 1 and 1 or .62)
		end
	end
	terrain:WriteVoxelChannels(region, resolution, { LiquidOccupancy = water })
	return function()
		terrain:WriteVoxelChannels(region, resolution, { LiquidOccupancy = previous })
	end
end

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

local function addArenaGeometry(arena, origin)
	local rng = Random.new(4829)
	local stone = Color3.fromRGB(92, 95, 86)
	local darkStone = Color3.fromRGB(57, 67, 66)
	local wood = Color3.fromRGB(84, 62, 44)
	local moss = Color3.fromRGB(78, 100, 57)

	local function block(name, size, offset, color, material, yaw)
		local cf = CFrame.new(origin + offset) * CFrame.Angles(0, yaw or 0, 0)
		return makePart(arena, name, Enum.PartType.Block, size, cf, color, material)
	end

	local function rock(name, p, size, color)
		local cf = CFrame.new(origin + p) * CFrame.Angles(rng:NextNumber(-.3, .3),
			rng:NextNumber(0, math.pi * 2), rng:NextNumber(-.28, .28))
		return makePart(arena, name, "Wedge", size, cf, color, Enum.Material.Slate)
	end

	local function lamp(x, y, z)
		block("LanternBase", Vector3.new(2.5, .35, 2.5), Vector3.new(x, y, z), darkStone, Enum.Material.Basalt)
		block("LanternStem", Vector3.new(.72, 2.2, .72), Vector3.new(x, y + 1.1, z), stone, Enum.Material.Slate)
		local glow = block("LanternFlame", Vector3.new(.72, .9, .72), Vector3.new(x, y + 2.55, z),
			Color3.fromRGB(255, 190, 103), Enum.Material.Neon)
		for _, dx in { -.49, .49 } do
			for _, dz in { -.49, .49 } do
				block("LanternFrame", Vector3.new(.12, 1.1, .12), Vector3.new(x + dx, y + 2.55, z + dz), wood, Enum.Material.Wood)
			end
		end
		block("LanternRoof", Vector3.new(1.7, .42, 1.7), Vector3.new(x, y + 3.21, z), darkStone, Enum.Material.Slate, math.pi / 4)
		local light = Instance.new("PointLight")
		light.Color = glow.Color
		light.Range = 27
		light.Brightness = 1.8
		light.Parent = glow
	end

	local function foliage(x, y, z, size)
		local base = origin + Vector3.new(x, y, z)
		for i = 1, 5 do
			local angle = i * math.pi * 2 / 5 + rng:NextNumber(-.28, .28)
			local tip = Vector3.new(math.cos(angle) * size, size * rng:NextNumber(.62, 1.55), math.sin(angle) * size)
			local cf = CFrame.lookAt(base + tip * .56, base + tip)
			makePart(arena, "FernFrond", Enum.PartType.Ball, Vector3.new(size * .44, size * .14, tip.Magnitude),
				cf, moss:Lerp(Color3.fromRGB(144, 153, 72), rng:NextNumber(0, .4)), Enum.Material.LeafyGrass)
		end
	end

	-- Keep the existing fighters' ground height and lanes. Stonework and
	-- decoration are visual only, so no scenery obstructs a combat unit.
	local foundation = block("CourtFoundation", Vector3.new(106, 4.3, 52),
		Vector3.new(0, .8, 4), darkStone, Enum.Material.Basalt)
	foundation.CanCollide = true
	-- Основание под всеми швами плит и обеими мозаиками.
	local court = Config.BattlePresentation.Court
	block("CourtBed", court.BedSize, court.BedCenter, darkStone, Enum.Material.Rock)
	for i = 1, court.LipCount do
		local x = (i - (court.LipCount + 1) / 2) * court.LipStep
		block("CourtLip", court.LipSize, court.LipCenter + Vector3.xAxis * x, darkStone, Enum.Material.Slate)
	end
	for row = 1, 7 do
		for col = 1, 12 do
			local x = (col - 6.5) * 7.85 + (row % 2 == 0 and .48 or -.48)
			local z = (row - 4) * 6.5 + 2
			local tint = stone:Lerp(darkStone, rng:NextNumber(0, .48))
			block("Flagstone", Vector3.new(rng:NextNumber(7.30, 7.67), .34, rng:NextNumber(5.93, 6.28)),
				Vector3.new(x, 3.22, z), tint, Enum.Material.Slate, rng:NextNumber(-.025, .025))
		end
	end

	-- A sunken pool sits behind the fighting court. The bridge and flooded
	-- retaining wall are contained in this arena instance for match cleanup.
	block("PoolBed", Vector3.new(81, .4, 19), Vector3.new(0, 1.45, -31), Color3.fromRGB(27, 55, 57), Enum.Material.Basalt)
	block("FarFoundation", Vector3.new(106, 3.6, 14), Vector3.new(0, .6, -46.8), darkStone, Enum.Material.Basalt)
	for i = 1, 17 do
		local x = (i - 9) * 5.3
		local depth = rng:NextNumber(2.1, 3.5)
		block("PoolCoping", Vector3.new(5.05, .65, depth), Vector3.new(x, 3.04, -21.7), stone, Enum.Material.Slate)
		block("FarBank", Vector3.new(5.22, 2.7, rng:NextNumber(4.5, 7)),
			Vector3.new(x, 3.2, -42), darkStone, Enum.Material.Rock, rng:NextNumber(-.1, .1))
	end

	for i = 1, 9 do
		block("BridgeBoard", Vector3.new(7.1, .38, 2.14), Vector3.new(0, 3.41, -22 - i * 2.04),
			wood:Lerp(stone, rng:NextNumber(0, .28)), Enum.Material.WoodPlanks, rng:NextNumber(-.035, .035))
	end
	for _, side in { -1, 1 } do
		block("PoolSideBank", Vector3.new(13, 4.3, 21), Vector3.new(side * 46.8, .78, -31), darkStone, Enum.Material.Rock)
		local x = side * 3.3
		block("BridgeRail", Vector3.new(.23, .25, 17.4), Vector3.new(x, 4.58, -31.2), wood, Enum.Material.Wood)
		for _, z in { -23, -31, -40 } do
			block("BridgePost", Vector3.new(.37, 1.65, .37), Vector3.new(x, 4.09, z), wood, Enum.Material.Wood)
		end
	end

	-- Broken masonry and a low gateway create a silhouette behind the water.
	for _, side in { -1, 1 } do
		local x = side * 8.2
		for row = 0, 4 do
			block("GatePillar", Vector3.new(3.45 - row * .13, 1.8, 3.4),
				Vector3.new(x, 5.1 + row * 1.69, -45), stone:Lerp(darkStone, row * .075),
				Enum.Material.Cobblestone, rng:NextNumber(-.07, .07))
		end
		for i = 1, 8 do
			local bankX = side * (13 + i * 4.4)
			local height = rng:NextNumber(3.3, 9)
			rock("BrokenWall", Vector3.new(bankX, 3.8 + height * .42, -45 + rng:NextNumber(-1.8, 2.4)),
				Vector3.new(rng:NextNumber(4, 7), height, rng:NextNumber(4, 8)), darkStone)
			foliage(bankX, 4.2, -41.7 + rng:NextNumber(-1.4, 1.2), rng:NextNumber(.95, 1.65))
		end
		for i = 1, 7 do
			local z = (i - 4) * 7.5
			local x = side * rng:NextNumber(46.5, 51)
			rock("CourtRubble", Vector3.new(x, 3.47, z), Vector3.new(4, rng:NextNumber(1, 2.8), 4), darkStone)
			foliage(x, 3.55, z, rng:NextNumber(.65, 1.3))
		end
		-- Two broken retaining walls frame the gate, with gaps for runoff and plants.
		-- The authored tiers stop below the gateway lintel.
		local wallStone = stone:Lerp(darkStone, .25)
		for _, pierX in {16.1, 25.9, 36.3} do
			local x = side * pierX
			block("RuinFooting", Vector3.new(4.4, .58, 4.65), Vector3.new(x, 4.65, -46.1),
				darkStone, Enum.Material.Basalt)
			block("RuinPier", Vector3.new(3.55, 3.9, 3.44), Vector3.new(x, 6.78, -46.1),
				wallStone, Enum.Material.Rock, side * .025)
			block("RuinPierCap", Vector3.new(3.92, .57, 3.76), Vector3.new(x, 8.98, -46.1),
				stone, Enum.Material.Slate, side * .045)
		end
		for row, spans in {
			{{19.6, 3.2}, {23.0, 3.2}, {29.4, 3.15}, {32.8, 3.25}, {40.1, 3.55}},
			{{20.75, 4.82}, {29.3, 3.1}, {39.4, 2.45}},
		} do
			for i, span in spans do
				local x = side * span[1]
				local shade = (i % 3) * .11
				block("RuinCourse", Vector3.new(span[2], 1.64, 2.52),
					Vector3.new(x, 4.75 + row * 1.67, -46.45), wallStone:Lerp(darkStone, shade),
					Enum.Material.Cobblestone, side * (i % 2 == 0 and .04 or -.026))
			end
		end
		lamp(side * 38, 3.4, 17)
		lamp(side * 34, 3.4, -17.5)
		lamp(side * 10.8, 4.3, -43)
	end
	block("GateLintel", Vector3.new(20.2, 1.8, 3.65), Vector3.new(0, 13.85, -45), darkStone, Enum.Material.Cobblestone)
	block("GateCap", Vector3.new(22, .75, 4.8), Vector3.new(0, 15.05, -45), stone, Enum.Material.Slate)
	for _, side in {-1, 1} do
		block("GateLintelBrace", Vector3.new(2.35, 1.12, 3.75), Vector3.new(side * 6.65, 12.52, -45),
			stone:Lerp(darkStone, .43), Enum.Material.Rock, side * .05)
	end
	block("GateRelief", Vector3.new(3.1, 1.46, .42), Vector3.new(0, 13.93, -42.96),
		stone:Lerp(darkStone, .28), Enum.Material.Slate)

	local keyHolder = block("CourtFill", Vector3.one, Vector3.new(0, 28, 6), stone, Enum.Material.SmoothPlastic)
	keyHolder.Transparency = 1
	local key = Instance.new("PointLight")
	key.Color = Color3.fromRGB(202, 221, 232)
	key.Range = 60
	key.Brightness = 1.15
	key.Parent = keyHolder
end

local HealthData = require(ReplicatedStorage.Shared.HeroHealthData)
local function makeNameplate(head, unit, teamColor)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "UnitNameplate"
	billboard.Adornee = head
	billboard.Size = UDim2.fromOffset(HealthData.Width, HealthData.Height)
	billboard.SizeOffset = Vector2.new(0,HealthData.Clearance/HealthData.Height)
	billboard.StudsOffset = Vector3.new(0, head.Size.Y * HealthData.LiftInHeadHeights, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 180
	billboard.Parent = head

	local title = Instance.new("TextLabel")
	title.Name = "Name"
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 20)
	title.Font = Enum.Font.GothamBold
	title.Text = unit.def.name
	title.TextSize = 12
	title.TextColor3 = Color3.fromRGB(247, 241, 255)
	title.TextStrokeTransparency = 0.45
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Parent = billboard

	local back = Instance.new("Frame")
	back.Name = "HealthBack"
	back.Position = UDim2.fromOffset(10, 23)
	back.Size = UDim2.new(1, -20, 0, 10)
	back.BackgroundColor3 = Color3.fromRGB(22, 19, 32)
	back.BackgroundTransparency = 0.12
	back.BorderSizePixel = 0
	back.Parent = billboard
	local backCorner = Instance.new("UICorner")
	backCorner.CornerRadius = UDim.new(1, 0)
	backCorner.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "HealthFill"
	fill.Size = UDim2.fromScale(1, 1)
	local skin = HealthData.Skins[unit.heroId]
	fill.BackgroundColor3 = skin and skin.body or teamColor
	fill.BorderSizePixel = 0
	fill.Parent = back
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill
	return fill
end

local function makeFighter(arena, unit, origin, lane)
	local sign = unit.team == 1 and -1 or 1
	local x = sign * (Config.BattlePresentation.FighterTeamOffset + (Config.BattlePresentation.FighterLaneStagger[lane] or 0))
	local z = (lane - 2) * Config.BattlePresentation.FighterLaneSpacing
	local ground = origin + Vector3.new(x, 3.38, z)
	local facing = unit.team == 1 and 1 or -1
	local style = Config.BattlePresentation
	local scale = unit.heroId == "mahoraga" and style.GuardianScale or 1
	local rootPosition = ground + Vector3.yAxis * (style.RootHeight * scale)
	local rootCFrame = CFrame.lookAt(rootPosition,rootPosition + Vector3.xAxis*facing)
	local accent = TEAM_COLORS[unit.team] or TEAM_COLORS[1]
	local schoolColor = HeroVisual.schoolColor(unit.def.attackType, accent)

	local model = HeroVisual.create(unit.heroId, unit.def.attackType, rootCFrame, facing, true)
	if scale ~= 1 then model:ScaleTo(scale) model:SetAttribute("BattleScale",scale) end
	model.Name = "Fighter_" .. tostring(unit.id)
	model:SetAttribute("UnitId", unit.id)
	for _, node in unit.resonance or {} do
		if node.starCount then model:SetAttribute("StarCount", node.starCount) end
	end
	model:SetAttribute("AspectId", unit.aspectId)
	model:SetAttribute("Skill1Kind", unit.def.skills[1].kind)
	model:SetAttribute("Skill2Kind", unit.def.skills[2].kind)
	model:SetAttribute("Team", unit.team)
	model.Parent = arena
	local torso, head = model.PrimaryPart, model.Head

	local highlight = Instance.new("Highlight")
	highlight.Name = "TeamAura"
	highlight.Adornee = model
	highlight.FillColor = accent
	highlight.FillTransparency = Config.BattlePresentation.TeamFillTransparency
	highlight.OutlineColor = accent
	highlight.OutlineTransparency = 1 -- Клиент показывает только свою пару.
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model

	local healthFill = makeNameplate(head, unit, accent)
	return {
		model = model,
		root = torso,
		head = head,
		baseCFrame = rootCFrame,
		facing = facing,
		teamColor = accent,
		healthFill = healthFill,
		source = unit,
		attackType = unit.def.attackType,
		attackColor = schoolColor,
		visible = true,
	}
end

local function pulse(arena, position, color, maxSize, duration)
	local orb = makePart(arena, "CombatPulse", Enum.PartType.Cylinder, Vector3.new(.05, .8, .8), CFrame.new(position)*CFrame.Angles(0,0,math.pi/2), color, Enum.Material.Neon, 0.28)
	TweenService:Create(orb, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(.025, maxSize, maxSize),
		Transparency = 1,
	}):Play()
	task.delay(duration + 0.05, function()
		if orb.Parent then orb:Destroy() end
	end)
	return orb
end

local function fireAshArrow(arena, archer, target)
	-- The imported recurve bow sits on the archer's local +X side.
	local origin = archer.root.CFrame:PointToWorldSpace(Vector3.new(1.86, -0.38, -0.56))
	local delta = target.root.Position - origin
	if delta.Magnitude < 0.1 then return end
	local aim = CFrame.lookAt(origin, origin + delta)
	local duration = math.clamp(delta.Magnitude / 110, 0.14, 0.42)
	local travel = TweenInfo.new(duration, Enum.EasingStyle.Linear)
	local arrow = Instance.new("Model")
	arrow.Name = "AshArrow"
	arrow.Parent = arena
	local function piece(name, shape, size, offset, color, material)
		local part = makePart(arrow, name, shape, size, aim * offset, color, material)
		TweenService:Create(part, travel, {CFrame = part.CFrame + delta}):Play()
	end
	piece("Shaft", Enum.PartType.Block, Vector3.new(.085,.085,2.05), CFrame.new(0,0,1.12), Color3.fromRGB(125,77,52), Enum.Material.Wood)
	local metal = Color3.fromRGB(202,217,218)
	for index = 0, 1 do
		local roll = CFrame.Angles(0,0,index*math.pi)
		piece("SteelPoint", "Wedge", Vector3.new(.09,.17,.46), roll*CFrame.new(0,.085,.23), metal, Enum.Material.Metal)
	end
	for index = 0, 2 do
		local roll = CFrame.Angles(0,0,index*math.pi*2/3)
		piece("EmberFletch", "Wedge", Vector3.new(.055,.22,.58), roll*CFrame.new(0,.11,1.89), Color3.fromRGB(239,145,69), Enum.Material.SmoothPlastic)
	end
	task.delay(duration, function()
		arrow:Destroy()
		if arena.Parent and target.root.Parent then
			pulse(arena, target.root.Position, Color3.fromRGB(255,171,77), 1.25, 0.12)
		end
	end)
end

function ArenaService.Build(match)
	if presentations[match] then return presentations[match].arena end
	nextArenaId += 1
	local arenaId = nextArenaId
	-- Keep IDs unique even when the arena returns to a vacant terrain region.
	local slot = 1
	while occupiedSlots[slot] do slot += 1 end
	local offset = Vector3.new((slot - 1) * Config.BattlePresentation.ArenaSpacing, 0, 0)
	local origin = Vector3.new(offset.X, 0, offset.Z)
	local arena = Instance.new("Model")
	arena.Name = "CombatArena_" .. tostring(arenaId)
	arena:SetAttribute("ArenaId", arenaId)
	arena:SetAttribute("ArenaTheme", arenaTheme(arenaId, firstTheme))
	arena:SetAttribute("OriginX", origin.X)

	addArenaGeometry(arena, origin)
	local visuals = {}
	local lanes = { [1] = 0, [2] = 0 }
	for _, unit in match.units do
		lanes[unit.team] = (lanes[unit.team] or 0) + 1
		visuals[unit.id] = makeFighter(arena, unit, origin, lanes[unit.team])
	end
	local restoreWater = addPoolWater(origin)
	occupiedSlots[slot] = true
	arena.Parent = Workspace
	presentations[match] = { arena = arena, origin = origin, units = visuals, restoreWater = restoreWater, slot = slot }
	return arena
end

function ArenaService.ApplySnapshot(match, snapshot)
	local presentation = presentations[match]
	if not presentation then return end
	for _, unit in snapshot.units do
		local visual = presentation.units[unit.id]
		if visual then
			local chargeAttribute = visual.source.heroId == "storm_duelist" and "StormBladeCharged"
				or visual.source.heroId == "ash_hunter" and "AshBowCharged"
			if chargeAttribute then
				local charged = visual.source.nextAttackMultiplier > 1 and snapshot.time <= visual.source.nextAttackExpiresAt
				if charged ~= visual.weaponCharged then
					visual.weaponCharged = charged
					visual.model:SetAttribute(chargeAttribute, charged)
				end
			end
			local ast = visual.source.astralUntil
			if visual.source.heroId == "pale_wanderer" and ast > snapshot.time and visual.astralUntil ~= ast then
				visual.astralUntil = ast
				local serverNow = workspace:GetServerTimeNow()
				local duration = Config.Astral.Duration + (visual.source.bonus.AstralDuration or 0)
				local endsAt = serverNow + ast - snapshot.time
				visual.model:SetAttribute("AstralStartedAt", endsAt - duration)
				visual.model:SetAttribute("AstralEndsAt", endsAt)
			end
			local adaptation = visual.source.adaptation
			if adaptation then
				local time = snapshot.time or 0
				local expiry = unit.alive and adaptation.allFullUntil > time and adaptation.allFullUntil or 0
				if expiry ~= visual.adaptationExpiry then
					visual.adaptationExpiry = expiry
					local endsAt = expiry > 0 and workspace:GetServerTimeNow() + expiry - time or nil
					visual.model:SetAttribute("AdaptationFullEndsAt", endsAt)
				end
			end
			if adaptation and unit.alive then
				local now = snapshot.time or 0
				local charge = adaptation.allFullUntil > now and 1
					or math.clamp(adaptation:CountActive(now) / Config.Adaptation.MaxStacks, 0, 1)
				if charge ~= visual.charge then
					visual.charge = charge
					visual.model:SetAttribute("AdaptationCharge", charge)
					local style = Config.BattlePresentation
					local scale = style.GuardianScale + charge * style.GuardianGrowth
					local lift = Vector3.yAxis * ((scale - visual.model:GetScale()) * style.RootHeight)
					visual.baseCFrame += lift
					visual.model:ScaleTo(scale)
					visual.head.UnitNameplate.StudsOffset = Vector3.yAxis * visual.head.Size.Y * HealthData.LiftInHeadHeights
					visual.model:PivotTo(visual.model:GetPivot() + lift)
					visual.model:SetAttribute("BattleScale",scale)
				end
			end
			visual.healthFill.Size = UDim2.fromScale(unit.alive and math.clamp(unit.hp / math.max(1, unit.maxHp), 0, 1) or 0, 1)
			if visual.visible ~= unit.alive then
				visual.visible = unit.alive
				for _, descendant in visual.model:GetDescendants() do
					if descendant:IsA("BasePart") then
						descendant.Transparency = unit.alive and (descendant.Name == "HealthBack" and 0.12 or 0) or 1
					elseif descendant:IsA("Highlight") then
						descendant.Enabled = unit.alive
					elseif descendant:IsA("BillboardGui") then
						descendant.Enabled = unit.alive
					end
				end
			end
		end
	end
end

function ArenaService.PlayEvent(match, event)
	local presentation = presentations[match]
	if not presentation then return end
	local visual = presentation.units[event.attacker or event.caster or event.unit]
	if event.type == "Attack" and visual and visual.model.Parent then
		local target = presentation.units[event.target]
		local guardian = visual.source.heroId == "mahoraga" and event.timeline
		local ranged = visual.source.heroId == "ash_hunter" or visual.source.heroId == "lotus_healer"
			or (guardian and visual.attackType ~= "Physical")
		if event.timeline and Config.StrikeStyles[visual.source.heroId] then
			if target and (event.blocked or event.countered) then
				pulse(presentation.arena,target.root.Position,Color3.fromRGB(225,239,255),3.6,.2)
			end
			return
		end
		local out = visual.baseCFrame * CFrame.new(visual.facing * (ranged and 0 or 1.25), 0, 0)
		local forward = TweenService:Create(visual.root, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = out })
		forward:Play()
		task.delay(0.12, function()
			if visual.root.Parent then
				TweenService:Create(visual.root, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = visual.baseCFrame }):Play()
			end
		end)
		if target and target.model.Parent then
			if event.blocked or event.countered then
				pulse(presentation.arena, target.root.Position, Color3.fromRGB(225, 239, 255), 3.6, 0.2)
			elseif visual.source.heroId == "ash_hunter" then
				if event.timeline then
					if not event.astral then
						pulse(presentation.arena,target.root.Position,Color3.fromRGB(255,171,77),
							event.charged and 2.45 or 1.25,event.charged and .20 or .12)
					end
				else
					fireAshArrow(presentation.arena, visual, target)
				end
			elseif guardian or (event.timeline and (visual.source.heroId == "lotus_healer" or visual.source.heroId == "soul_reaper")) then
				-- The client renders the timed attack and contact in place of the generic impact.
				return
			elseif visual.attackType == "Spiritual" then
				local delta = target.root.Position - visual.root.Position
				local trace = makePart(presentation.arena, "SpiritTrace", Enum.PartType.Block, Vector3.new(0.16, 0.16, math.max(1, delta.Magnitude)), CFrame.lookAt((target.root.Position + visual.root.Position) * 0.5, target.root.Position), visual.attackColor, Enum.Material.Neon, 0.24)
				TweenService:Create(trace, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
				task.delay(0.27, function() if trace.Parent then trace:Destroy() end end)
			elseif visual.attackType == "Magical" or visual.attackType == "Pure" then
				pulse(presentation.arena, target.root.Position, visual.attackColor, visual.attackType == "Pure" and 4.2 or 4.8, 0.27)
			else
				local delta = target.root.Position - visual.root.Position
				local slash = makePart(presentation.arena, "PhysicalSlash", Enum.PartType.Block, Vector3.new(0.22, 0.28, math.max(1, delta.Magnitude * 0.62)), CFrame.lookAt((target.root.Position + visual.root.Position) * 0.5, target.root.Position), visual.attackColor, Enum.Material.Neon, 0.18)
				TweenService:Create(slash, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1, Size = Vector3.new(0.05, 0.05, math.max(1, delta.Magnitude)) }):Play()
				task.delay(0.21, function() if slash.Parent then slash:Destroy() end end)
			end
		end
	elseif (event.type == "SkillImpact" or (event.type == "SkillCast" and not event.timeline)) and visual and visual.model.Parent then
		local target = presentation.units[event.target]
		if ((visual.source.heroId=="undead_king" or visual.source.heroId=="iron_warden" or visual.source.heroId=="storm_duelist") and event.timeline) or event.kind == "HealTeam" or event.kind == "HealOverTime"
			or (visual.source.heroId == "lotus_healer" and event.kind == "ShieldTeam")
			or (visual.source.heroId == "soul_reaper" and event.timeline)
			or (visual.source.heroId == "void_binder" and event.timeline)
			or (visual.source.adaptation and event.kind == "ParryStrike" and event.timeline)
			or (visual.source.heroId == "pale_wanderer" and event.timeline
				and (event.kind == "DrainStrike" or event.kind == "ManaBurn")) then
			return
		elseif visual.source.heroId == "ash_hunter" and event.kind=="DamageAll" then
			for _,victim in presentation.units do
				if victim.source.team~=visual.source.team and victim.source.alive and victim.model.Parent then
					pulse(presentation.arena,victim.root.Position,Color3.fromRGB(255,171,77),2.8,.2)
				end
			end
		elseif visual.source.heroId == "ash_hunter" and event.kind=="MarkStrike" and target then
			pulse(presentation.arena,target.root.Position,Color3.fromRGB(255,171,77),2,.18)
		elseif visual.source.adaptation and event.index == 2 and target then
			for _, side in { -1, 1 } do
				local start = (visual.root.CFrame * CFrame.new(side * 3.35, .62, 1.8)).Position
				local impact = target.root.Position + Vector3.new(0, .5, 0)
				local direction = CFrame.lookAt(start,impact)
				local shard = makePart(presentation.arena,"AdaptiveVolley","Wedge",Vector3.new(.72,.36,2.85),
					direction,visual.attackColor,Enum.Material.Neon,.14)
				TweenService:Create(shard,TweenInfo.new(.21,Enum.EasingStyle.Quad,Enum.EasingDirection.In),
					{ CFrame = direction.Rotation + impact, Transparency = 1 }):Play()
				task.delay(.24,function() if shard.Parent then shard:Destroy() end end)
			end
			pulse(presentation.arena,target.root.Position,visual.attackColor,4.8,.27)
		else
			pulse(presentation.arena, visual.root.Position + Vector3.new(0, 0.8, 0), visual.attackColor, 6.5, 0.34)
		end

	end
end

function ArenaService.Destroy(match)
	local presentation = presentations[match]
	if presentation then
		if presentation.arena.Parent then presentation.arena:Destroy() end
		presentation.restoreWater()
		occupiedSlots[presentation.slot] = nil
		presentations[match] = nil
	end
end

return ArenaService
