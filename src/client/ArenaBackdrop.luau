local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local RiverRocks = require(script.Parent:WaitForChild("RiverRocks"))
local data = require(script.Parent:WaitForChild("ArenaBackdropData"))

local StaticSceneMesh = require(ReplicatedStorage.Shared:WaitForChild("StaticSceneMesh"))
local ArenaBackdrop = {}
local templates = {}
local mobileRocks = UserInputService.TouchEnabled and script.Parent:FindFirstChild("ArenaRockLodData")
local rockSource = mobileRocks and mobileRocks.Name or "RiverRockData"

-- Бюджет EditableMesh общий с лобби. После первого отказа до конца сборки
-- берём готовые модели береговых камней. Следующая арена сможет повторить попытку.
local function templateLoader(backdrop)
	local fallback = false
	local replacements = {}
	return function(templateId)
		local ready = templates[templateId] or replacements[templateId] or StaticSceneMesh.find(rockSource,templateId)
		if ready then return ready end
		if not fallback then
			local ok, baked = pcall(RiverRocks.bakeTemplate, templateId, rockSource)
			if ok then
				if templates[templateId] then
					baked:Destroy()
					return templates[templateId]
				end
				templates[templateId] = baked
				task.wait()
				return baked
			end
			fallback = true
			backdrop:SetAttribute("RockDetail","BankStones")
			warn("[ArenaBackdrop] Использованы береговые камни", baked)
		end
		local assets = ReplicatedStorage:FindFirstChild("CombatCoreSceneAssets")
		local valley = assets and assets:FindFirstChild("ValleyDetails")
		local bank = valley and valley:FindFirstChild("BankStones")
		local stone = bank and bank:FindFirstChild("Stone"..templateId)
		local copy
		if stone and stone:IsA("MeshPart") then
			copy = stone:Clone()
		else
			copy = Instance.new("Part")
			copy.Shape = Enum.PartType.Ball
			backdrop:SetAttribute("RockDetail","Emergency")
		end
		copy.Material = Enum.Material.Rock
		copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.CastShadow = true,false,false,false,false
		replacements[templateId] = copy
		return copy
	end
end

local function addRubble(backdrop, arena, origin, isCurrent, originals, getTemplate)
	local group = Instance.new("Folder")
	group.Name = "ScannedRubble"
	group.Parent = backdrop
	local ids = data.Rubble.TemplateIds
	for _, block in arena:GetChildren() do
		if not isCurrent() then return end
		local style = data.Rubble[block.Name]
		if not (block:IsA("WedgePart") and style) then continue end
		local index = #originals % #ids + 1
		local rock = getTemplate(ids[index]):Clone()
		rock.Name = block.Name .. "Mesh"
		rock.Color = style.Color
		rock.Size = block.Size * style.Scale
		local position = block.Position
		local ground = origin.Y + style.Ground
		rock.CFrame = CFrame.new(position.X, ground + rock.Size.Y * .36, position.Z)
			* CFrame.Angles(0, math.rad(block.Orientation.Y), 0)
		rock.Parent = group
		table.insert(originals, { part = block, transparency = block.LocalTransparencyModifier })
	end
end

local function addFerns(backdrop, arena, origin, originals)
	local assets = ReplicatedStorage:FindFirstChild("CombatCoreSceneAssets")
	local valley = assets and assets:FindFirstChild("ValleyDetails")
	local plants = valley and valley:FindFirstChild("Plants")
	local fern = plants and plants:FindFirstChild("Fern")
	if not fern or not fern:IsA("Model") then return end

	local group = Instance.new("Folder")
	group.Name = "BankFerns"
	group.Parent = backdrop
	for _, bed in data.FernBeds do
		local x, y, z, height, yaw = table.unpack(bed)
		local plant = fern:Clone()
		local _, size = plant:GetBoundingBox()
		plant:ScaleTo(plant:GetScale() * height / size.Y)
		plant:PivotTo(CFrame.new(origin + Vector3.new(x, y, z)) * CFrame.Angles(0, math.rad(yaw), 0))
		for _, part in plant:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanTouch = false
				part.CanQuery = false
				part.CastShadow = false
			end
		end
		plant.Parent = group
	end
	if #group:GetChildren() > 0 then
		for _, part in arena:GetChildren() do
			if part:IsA("BasePart") and part.Name == "FernFrond" then
				table.insert(originals, { part = part, transparency = part.LocalTransparencyModifier })
			end
		end
	end
end

local flowTexture
local function bakeFlow()
	local service = game:GetService("AssetService")
	local cfg = data.Cascades
	local size = cfg.Resolution
	local pixels = buffer.create(size*size*4)
	for y = 0,size-1 do
		local v = (y+.5)/size
		for x = 0,size-1 do
			-- A circular noise coordinate makes the downstream seam periodic.
			local angle = x/size*2*math.pi
			local a,b = math.cos(angle),math.sin(angle)
			local lane = v + cfg.Warp*math.noise(a,b,v*cfg.Swirl)
			local curl = math.noise(a,b,lane*cfg.Bands)
			local threads = math.noise(a*cfg.Swirl,b*cfg.Swirl,lane*cfg.Threads)
			local edge = math.clamp(math.min(lane,1-lane)*cfg.Edge,0,1)
			local alpha = edge * math.clamp(cfg.Base + curl + threads*cfg.Fine,0,1)
			buffer.writeu32(pixels,(y*size+x)*4,0xffffff+math.floor(alpha*255)*0x1000000)
		end
	end
	local dimensions = Vector2.new(size,size)
	local image = service:CreateEditableImage({Size=dimensions})
	if not image then return nil end
	local ok,status,content = pcall(function()
		image:WritePixelsBuffer(Vector2.zero,dimensions,pixels)
		return service:CreateDataModelContentAsync(Content.fromObject(image))
	end)
	image:Destroy()
	if ok and status == Enum.CreateContentResult.Success then return content end
end

local function addBridge(backdrop, arena, origin, originals)
	local style = data.Bridge
	local bridge = Instance.new("Folder")
	bridge.Name = "CedarBridge"
	bridge.Parent = backdrop
	local function piece(name,size,frame,color,material)
		local part = Instance.new("Part")
		part.Name,part.Size,part.CFrame = name,size,frame
		part.Color,part.Material = color,material
		part.Anchored,part.CanCollide,part.CanTouch,part.CanQuery = true,false,false,false
		part.Parent = bridge
	end
	local function deck(t)
		return origin + style.Start + Vector3.new(0,style.Rise*4*t*(1-t)+style.BankRise*t,-style.Length*t)
	end
	local rng = Random.new(style.Seed)
	for i=1,style.Count do
		local a,b = deck((i-1)/style.Count),deck(i/style.Count)
		local frame = CFrame.lookAt((a+b)/2,b)
		local width = style.Width + rng:NextNumber(-style.Wear,style.Wear)
		piece("Cedar",Vector3.new(width,style.Depth,(a-b).Magnitude-style.Gap),
			frame,style.Wood:Lerp(style.Aged,rng:NextNumber()),Enum.Material.Wood)
	end
	for _,side in {-1,1} do
		local last
		for i=0,style.Sections do
			local foot = deck(i/style.Sections)+Vector3.xAxis*side*style.Offset
			local tip = foot + Vector3.yAxis*style.Height
			local height = tip.Y - (origin.Y + style.Footing)
			local centerPier = tip - Vector3.yAxis*height/2
			piece("Pier",Vector3.new(style.PierWidth,height,style.PierWidth),CFrame.new(centerPier),style.Stone,Enum.Material.Slate)
			piece("Cap",style.Cap,CFrame.new(tip),style.Bronze,Enum.Material.Metal)
			if last then
				local center = (last+tip)/2 - Vector3.yAxis*style.Inset
				piece("Rail",Vector3.new(style.Beam,style.Beam,(last-tip).Magnitude),
					CFrame.lookAt(center,center+tip-last),style.Wood,Enum.Material.Wood)
			end
			last = tip
		end
	end
	for _,p in arena:GetChildren() do
		if style.Replace[p.Name] and p:IsA("BasePart") then
			table.insert(originals,{part=p,transparency=p.LocalTransparencyModifier})
		end
	end
end

local function addCascades(backdrop, origin, getTemplate)
	local cfg = data.Cascades
	local group = Instance.new("Folder")
	group.Name = "Cascades"
	if not flowTexture then
		local ok,content = pcall(bakeFlow)
		if ok then flowTexture = content end
	end
	group.Parent = backdrop
	for _, site in cfg.Sites do
		local x, height, span, sign = table.unpack(site)
		local base = origin + Vector3.new(x, cfg.WaterLevel, cfg.BankZ)
		local function shelf(id, offset, size, angle)
			local rock = getTemplate(id):Clone()
			rock.Name = "WetShelf"
			rock.Size = size
			rock.Color = cfg.Rock
			rock.CFrame = CFrame.new(base + offset) * CFrame.Angles(0, angle, 0)
			rock.Parent = group
		end
		for _, row in cfg.Shelves do
			local id, u,v,w, a,b,c, angle = table.unpack(row)
			shelf(id, Vector3.new(u*span*sign,v*height,w), Vector3.new(a*span,b*height,c), angle*sign)
		end
		local anchor = Instance.new("Part")
		anchor.Name = "Spray"
		anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = true,false,false,false
		anchor.Transparency = 1
		anchor.Size = Vector3.new(span,cfg.FoamHeight,cfg.FoamDepth)
		anchor.Position = base
		anchor.Parent = group
		for _, stream in cfg.Streams do
			local u, width, reach, opacity, speed = table.unpack(stream)
			local top = Instance.new("Attachment",anchor)
			local bottom = Instance.new("Attachment",anchor)
			top.Position = Vector3.new(u*span*sign,height,cfg.Lip)
			bottom.Position = Vector3.new(u*span*sign*cfg.Fan,-cfg.FoamHeight,reach)
			top.Axis, bottom.Axis = Vector3.zAxis,-Vector3.yAxis
			local ribbon = Instance.new("Beam")
			ribbon.Attachment0, ribbon.Attachment1 = top,bottom
			ribbon.CurveSize0, ribbon.CurveSize1 = cfg.Pour,height*cfg.Drop
			ribbon.FaceCamera = true
			ribbon.Width0, ribbon.Width1 = span*width, span*width*cfg.Fan
			ribbon.Color = cfg.Water
			ribbon.LightEmission = cfg.Emission
			ribbon.Transparency = NumberSequence.new(1-opacity)
			ribbon.Segments = cfg.Segments
			local textured = flowTexture and pcall(function() ribbon.TextureContent = flowTexture end)
			if not textured then ribbon.Texture = cfg.Texture end
			group:SetAttribute("FlowTexture",textured == true)
			ribbon.TextureMode = Enum.TextureMode.Wrap
			ribbon.TextureLength, ribbon.TextureSpeed = cfg.Length,speed*cfg.Flow
			ribbon.Parent = anchor
		end
		local foam = Instance.new("ParticleEmitter")
		foam.Texture = cfg.Texture
		foam.Rate = mobileRocks and cfg.MobileRate or cfg.Rate
		foam.Color = cfg.Water
		foam.Speed, foam.Lifetime = cfg.Speed, cfg.Lifetime
		foam.Transparency, foam.Size = cfg.Fade, cfg.Size
		foam.SpreadAngle, foam.Acceleration = cfg.Spread,cfg.Gravity
		foam.LightEmission = cfg.Emission
		foam.Parent = anchor
	end
end

local function addLights(backdrop, origin)
	local lights = Instance.new("Folder")
	lights.Name = "CliffLighting"
	lights.Parent = backdrop
	for _, spec in data.FillLights do
		local anchor = Instance.new("Part")
		anchor.Name = "FillLight"
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		anchor.Transparency = 1
		anchor.Position = origin + spec.Position
		local light = Instance.new("PointLight")
		light.Color = spec.Color
		light.Range = spec.Range
		light.Brightness = spec.Brightness
		light.Parent = anchor
		anchor.Parent = lights
	end
end

local function addSanctuary(backdrop, origin)
	local style = data.Forest
	local group = Instance.new("Folder")
	group.Name = "ForestSanctuary"
	group.Parent = backdrop
	local assets = ReplicatedStorage:FindFirstChild("CombatCoreSceneAssets")
	local template = assets and assets:FindFirstChild("SakuraTreePBR")
	if template and template:IsA("Model") then
		for _, spec in style.Trees do
			local x, y, z, height, yaw, shade = table.unpack(spec)
			local tree = template:Clone()
			tree.Name = "ForestTree"
			local _, size = tree:GetBoundingBox()
			tree:ScaleTo(tree:GetScale() * height / size.Y)
			tree:PivotTo(CFrame.new(origin) * CFrame.Angles(0, math.rad(yaw), 0))
			local bounds, extent = tree:GetBoundingBox()
			local offset = origin + Vector3.new(x, y + extent.Y / 2, z) - bounds.Position
			tree:PivotTo(tree:GetPivot() + offset)
			for _, part in tree:GetDescendants() do
				if not part:IsA("BasePart") then continue end
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
				part.CastShadow = shade ~= 3
				local surface = part:FindFirstChildOfClass("SurfaceAppearance")
				local tint = part.Name == "Trunk" and style.Trunk or style.Leaves[shade]
				if surface then surface.Color = tint else part.Color = tint end
			end
			tree.Parent = group
		end
	end

	local V, CF = Vector3.new, CFrame.new
	local function piece(name, size, frame, color, material, parent)
		local part = Instance.new("Part")
		part.Name, part.Size, part.CFrame = name, size, frame
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		part.Color, part.Material = color, material
		part.Parent = parent or group
		return part
	end
	-- Два ската с загнутыми краями над воротами и боковыми башнями.
	local function canopy(frame, width, depth)
		piece("Ridge", V(width + 1, .48, .7), frame, style.Trim, Enum.Material.Metal)
		for _, side in {-1, 1} do
			local slope = frame * CF(0, -depth * .095, side * depth * .25)
				* CFrame.Angles(side * .37, 0, 0)
			piece("TiledRoof", V(width, .51, depth * .55), slope, style.Roof, Enum.Material.Slate)
			local lip = slope * CF(0, 0, side * depth * .27)
			piece("Eave", V(width, .4, .45), lip, style.Trim, Enum.Material.Metal)
			for _, edge in {-1, 1} do
				piece("Finial", V(2.5, .42, .45), lip * CF(edge * (width / 2 + .75), .48, 0)
					* CFrame.Angles(0, 0, edge * .47), style.Trim, Enum.Material.Metal)
			end
		end
	end
	local base = CF(origin)
	canopy(base * CF(0, 16.65, -45), 24, 8)
	for _, side in {-1, 1} do
		local frame = base * CF(side * 26, 9, -46)
		piece("Watchtower", V(8, 10, 8), frame, style.Wood, Enum.Material.WoodPlanks)
		for _, x in {-3.7, 3.7} do
			piece("Pillar", V(.7, 10.4, .7), frame * CF(x, 0, 4), style.Trim, Enum.Material.Wood)
		end
		piece("UpperRoom", V(5, 5, 5), frame * CF(0, 7, 0), style.Wood, Enum.Material.Wood)
		for _, x in {-1.5, 0, 1.5} do
			piece("Window", V(.68, 1.9, .18), frame * CF(x, 8.15, 2.5), style.Ember, Enum.Material.Neon)
		end
		canopy(frame * CF(0, 6.7, 0), 12, 11)
		canopy(frame * CF(0, 11, 0), 8, 7)
	end
	local lamps = {}
	for _, spec in style.Lamps do
		local x, y, z, phase = table.unpack(spec)
		local hinge = base * CF(x, y, z + 2.5)
		piece("Bracket", V(.32, .35, 3.1), hinge * CF(0, 0, -1.35), style.Wood, Enum.Material.Wood)
		local lamp = Instance.new("Model")
		lamp.Name = "HangingLantern"
		lamp.Parent = group
		piece("Cord", V(.08, .95, .08), hinge * CF(0, -.49, 0), style.Roof, Enum.Material.Metal, lamp)
		local bulb = piece("Glass", V(1.13, 1.72, 1.13), hinge * CF(0, -1.82, 0), style.Ember, Enum.Material.Neon, lamp)
		bulb.CastShadow = false
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Parent = style.Ember, style.LampRange, bulb
		for _, dy in {-.95, -2.7} do
			piece("Cap", V(1.53, .24, 1.53), hinge * CF(0, dy, 0), style.Trim, Enum.Material.Metal, lamp)
		end
		for _, dx in {-.54, .54} do
			piece("Rib", V(.12, 1.7, .12), hinge * CF(dx, -1.82, .56), style.Wood, Enum.Material.Wood, lamp)
		end
		lamp.WorldPivot = hinge
		table.insert(lamps, {model = lamp, hinge = hinge, phase = phase, light = light})
	end
	return function()
		if not backdrop.Parent then return end
		local t = time() * style.Rate
		for _, lamp in lamps do
			local wave = math.sin(t + lamp.phase)
			lamp.model:PivotTo(lamp.hinge * CFrame.Angles(0, 0, wave * style.Swing))
			lamp.light.Brightness = 1.45 + .14 * math.sin(t * 3 + lamp.phase) + .09 * wave
		end
	end
end

local function addSanctuaryRuins(backdrop,origin)
	local layout = require(script.Parent:WaitForChild("SanctuaryData"):WaitForChild("Layout"))
	local arch=StaticSceneMesh.find("SanctuaryData",1)
	if arch then
		local ready=arch:Clone()
		ready.Size*=layout.Scale
		ready.CastShadow=true
		ready.Name="SunkenSanctuary"
		ready.CFrame=CFrame.new(origin+layout.Center)
		ready.Parent=backdrop
		return
	end
	-- Упрощённая кладка из того же файла Blender, без выделения EditableMesh.
	local folder = Instance.new("Folder")
	folder.Name = "SunkenSanctuary"
	for _, row in layout.Blocks do
		local key, x,y,z, w,h,d, angle = table.unpack(row)
		local part = Instance.new("Part")
		part.Name = key
		part.Size = Vector3.new(w,h,d)
		part.CFrame = CFrame.new(origin + Vector3.new(x,y,z)) * CFrame.Angles(0,0,math.rad(angle))
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true,false,false,false
		part.Material = key == "gold" and Enum.Material.Metal or Enum.Material.Slate
		part.Color = layout.Colors[key]
		part.Parent = folder
	end
	folder.Parent = backdrop
end

-- Резервный рисунок на том же уровне плит для устройств без Mesh API.
local function addCarvedSeal(backdrop,origin,theme)
	local seal=data.CarvedSeal
	local motif=seal[theme]
	local group=Instance.new("Folder")
	group.Name=theme .. "Inlay"
	local function piece(part,name,size,color,frame)
		part.Name,part.Size,part.Color,part.CFrame=name,size,color,frame
		part.Material=Enum.Material.Slate
		part.Anchored,part.CanCollide,part.CanTouch,part.CanQuery,part.CastShadow=true,false,false,false,false
		part.Parent=group
	end
	for _,circle in seal.Circles do
		local d,y,key=table.unpack(circle)
		local part=Instance.new("Part")
		part.Shape=Enum.PartType.Cylinder
		piece(part,key,Vector3.new(seal.Thickness,d,d),seal[key],
			CFrame.new(origin+Vector3.yAxis*y)*CFrame.Angles(0,0,math.pi/2))
	end
	local center=origin+Vector3.yAxis*seal.Height
	for i=1,motif.Count do
		local angle=i*2*math.pi/motif.Count
		local radial=Vector3.new(math.sin(angle),0,math.cos(angle))
		local length=(i%2==0 and motif.Radius or motif.Alternate)-seal.Inset
		for _,side in {-1,1} do
			local across=Vector3.new(radial.Z,0,-radial.X)*side
			local pos=center+radial*(seal.Inset+length/2)+across*motif.HalfWidth/2
			piece(Instance.new("WedgePart"),"Ray",Vector3.new(seal.Thickness,motif.HalfWidth,length),
				side==1 and motif.Light or motif.Shade,CFrame.fromMatrix(pos,across:Cross(-radial),across,-radial))
		end
	end
	group.Parent=backdrop
	backdrop:SetAttribute("CourtDetail","Carved")
end

-- Серверная мозаика доступна независимо от того, из чего собраны скалы.
local courts = {}
local function addCourt(backdrop, origin, theme, isCurrent)
	local index = data.Courts[theme]
	if not index then return end
	local layout = require(script.Parent.CourtData.Layout)[index]
	if not courts[theme] then
		local template = StaticSceneMesh.find("CourtData",index)
		local detail = backdrop:GetAttribute("RockDetail")
		if template then
			template = template:Clone()
		elseif detail == "Full" or detail == "Mobile" then
			local ok, baked = pcall(RiverRocks.bakeTemplate,index,"CourtData")
			if ok then template = baked end
		end
		if not template then
			if isCurrent() then addCarvedSeal(backdrop,origin,theme) end
			return
		end
		if courts[theme] then
			template:Destroy()
		else
			template.Name = theme .. "Inlay"
			template.Size *= layout.Scale
			template.Material = Enum.Material.Slate
			courts[theme] = template
		end
	end
	if not isCurrent() then return end
	local inlay = courts[theme]:Clone()
	inlay.CFrame = CFrame.new(origin + layout.Center)
	inlay.Parent = backdrop
	backdrop:SetAttribute("CourtDetail","Mosaic")
end

-- This optional extension shares the deferred scene builder. A player can
-- begin a match while the meshes are still baking. Attach at most once.
local function addCrest(backdrop,origin,forest)
	local function place(cache)
		if not backdrop.Parent then return end
		local prefix=forest and "Lot" or "Sol"
		local added=0
		for _,p in cache:GetChildren() do
			if p.Name=="Range" or string.sub(p.Name,1,#prefix)==prefix then
				local part=p:Clone()
				part.CFrame+=origin
				part.Parent=backdrop
				added+=1
			end
		end
		backdrop:SetAttribute("SkylineBatches",added)
	end
	local cache=ReplicatedStorage:FindFirstChild("CourtSkylineCache")
	if cache and cache:GetAttribute("Ready") then place(cache) return end
	task.spawn(function()
		local bank=ReplicatedStorage:WaitForChild("FoundryMeshes",data.SkylineWait)
		if not bank or not backdrop.Parent then return end
		if not bank:GetAttribute("Ready") then bank:GetAttributeChangedSignal("Ready"):Wait() end
		local ready=ReplicatedStorage:FindFirstChild("CourtSkylineCache")
		if ready and ready:GetAttribute("Ready") then place(ready) end
	end)
end

function ArenaBackdrop.build(arena, origin, isCurrent)
	local backdrop = Instance.new("Folder")
	backdrop.Name = "ArenaBackdrop"
	backdrop:SetAttribute("RockDetail", mobileRocks and "Mobile" or "Full")
	local originals = {}
	local getTemplate = templateLoader(backdrop)
	local theme = arena:GetAttribute("ArenaTheme")
	local forest = theme == "Lotus"
	local animate
	local ok, failure = pcall(function()
		for name, layer in data.RockLayers do
			local group = Instance.new("Folder")
			group.Name = name
			group.Parent = backdrop
			for _, row in layer.Rocks do
				if not isCurrent() then return end
				local templateId, x, y, z, width, height, depth, yaw = table.unpack(row)
				local template = getTemplate(templateId)
				local rock = template:Clone()
				rock.Name = name .. "Rock"
				rock.Color = forest and layer.Color:Lerp(data.Forest.Stone, .72) or layer.Color
				if backdrop:GetAttribute("RockDetail") == "BankStones" then
					rock.Color = rock.Color:Lerp(data.ReserveTint, data.ReserveBlend)
				end
				rock.Size = Vector3.new(width, height, depth)
				rock.CFrame = CFrame.new(origin + Vector3.new(x, y, z)) * CFrame.Angles(0, math.rad(yaw), 0)
				rock.Parent = group
			end
		end
		if isCurrent() then
			addRubble(backdrop, arena, origin, isCurrent, originals, getTemplate)
			addFerns(backdrop, arena, origin, originals)
			addLights(backdrop, origin)
			addCascades(backdrop, origin, getTemplate)
			addBridge(backdrop, arena, origin, originals)
			if forest then
				animate = addSanctuary(backdrop, origin)
			else
				addSanctuaryRuins(backdrop, origin)
			end
			if isCurrent() then addCourt(backdrop, origin, theme, isCurrent) end
		end
	end)
	if not ok or not isCurrent() then
		backdrop:Destroy()
		if not ok then warn("[ArenaBackdrop] failed to load battle scenery:", failure) end
		return nil
	end
	backdrop.Parent = arena
	addCrest(backdrop,origin,forest)
	if animate then
		local connection = RunService.Heartbeat:Connect(animate)
		backdrop.Destroying:Once(function() connection:Disconnect() end)
	end
	for _, entry in originals do
		entry.part.LocalTransparencyModifier = 1
	end
	return backdrop, function()
		for _, entry in originals do
			if entry.part.Parent == arena then entry.part.LocalTransparencyModifier = entry.transparency end
		end
	end
end

return ArenaBackdrop
