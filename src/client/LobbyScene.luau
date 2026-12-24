-- Сцена лобби: ночь, огромная луна, лунное дерево с цветами, лепестки, тихая вода.
-- Строится целиком кодом из Part, высоко над полом, чтобы не пересекаться с геймплеем.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Passage = require(script.Parent:WaitForChild("HeartwoodData"))
local FoundryLight = require(script.Parent:WaitForChild("FoundrySceneData"))
local LobbyRain = require(script.Parent:WaitForChild("LobbyRain"))
local LunarData = require(script.Parent:WaitForChild("LunarData"))
local LunarDisc = require(script.Parent:WaitForChild("LunarDisc"))
local WeatherData = require(script.Parent:WaitForChild("LobbyWeatherData"))

local LobbyScene = {}
local dynamicsConnection
local dynamicsCallback
local arenaWeather
local switchLighting
local stopCurrentCamera
local crownFade=0
local eclipse=0
local compact=require(ReplicatedStorage:WaitForChild('Shared'):WaitForChild('Config')).CompactLobby
local orbCenter=WeatherData.Keep:PointToWorldSpace(WeatherData.Orb.Offset*WeatherData.KeepScale)
local hollowCamera, chasmCamera, hallCamera, revealCrown

local ORIGIN = Vector3.new(0, 400, 0)

local SKYBOX = {
	Bk = "rbxassetid://134076997963945",
	Dn = "rbxassetid://139016716083294",
	Ft = "rbxassetid://135655282106930",
	Lf = "rbxassetid://83693416031348",
	Rt = "rbxassetid://133739366510553",
	Up = "rbxassetid://127351436598664",
}
LobbyScene.SkyboxAssets = SKYBOX
local LocalLobbySky = require(script.Parent:WaitForChild("LocalLobbySky"))
LobbyScene.prepareLocalSky = LocalLobbySky.prepare
local DAY_CYCLE_SECONDS = WeatherData.CycleSeconds
local lightProfile = WeatherData.Light


local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function makeSunbreaks(model, groundAt)
	-- Sample one moving cloud field across the valley, so neighbouring
	-- openings brighten in sequence without per-frame random flicker.
	local pools = {}
	for i, site in {Vector3.new(-19,15,14), Vector3.new(-51,12,-7),
		Vector3.new(-80,19,-39), Vector3.new(-37,14,-65),
		Vector3.new(-13,18,-101), Vector3.new(-93,22,-112)} do
		local source = part(model, {Name="Sunbreak", Size=Vector3.one, Transparency=1, CanTouch=false})
		local spot = Instance.new("SpotLight")
		spot.Range = 54
		spot.Angle = math.deg(2*math.atan(site.Y/28))
		spot.Color = lightProfile.BeamTint
		spot.Shadows = true
		spot.Enabled = false
		spot.Parent = source
		local top = Instance.new("Attachment",source)
		local foot = Instance.new("Attachment",source)
		foot.Position = Vector3.new(0,0,-31)
		local shaft = Instance.new("Beam")
		shaft.Attachment0, shaft.Attachment1 = top, foot
		shaft.Texture = "rbxasset://textures/particles/smoke_main.dds"
		shaft.TextureSpeed = 0
		shaft.TextureMode = Enum.TextureMode.Stretch
		shaft.Width0, shaft.Width1 = site.Y*.43, site.Y*.97
		shaft.FaceCamera = true
		shaft.LightEmission = 1
		shaft.Color = ColorSequence.new(spot.Color)
		shaft.Enabled = false
		shaft.Parent = source
		pools[i] = {site=site, source=source, spot=spot, shaft=shaft}
	end
	return function(t, strength)
		local sun = Lighting:GetSunDirection()
		local power = strength
		for i, pool in pools do
			local site = pool.site
			local cloud = math.noise(site.X*.024-t*.072,site.Z*.021+t*.025,.41)
			local intensity = power * math.clamp(.43+1.6*cloud,0,1)
			local on = intensity > .01
			pool.spot.Enabled, pool.shaft.Enabled = on, on
			if on then
				local x = site.X + 9*math.noise(t*.052,i,.8)
				local z = site.Z + 8*math.noise(i,t*.048,.3)
				local target = ORIGIN + Vector3.new(x,groundAt and groundAt(x,z) or 0,z)
				pool.source.CFrame = CFrame.lookAt(target+sun*28,target)
				pool.spot.Brightness = lightProfile.SpotPower*intensity
				local key = NumberSequenceKeypoint.new
				pool.shaft.Transparency = NumberSequence.new({
					key(0,1), key(.34,1-.21*intensity), key(.75,1-.30*intensity), key(1,1),
				})
			end
		end
	end
end

local function setupLighting(useCustomSky)
	Lighting.ClockTime = 21.4
	Lighting.Brightness = lightProfile.NightPower
	Lighting.ExposureCompensation = lightProfile.NightExposure
	Lighting.Ambient = lightProfile.NightAmbient
	Lighting.OutdoorAmbient = lightProfile.NightOutdoor
	Lighting.EnvironmentDiffuseScale = 0.68
	Lighting.EnvironmentSpecularScale = 0.75

	local sky = Lighting:FindFirstChild("CombatCoreNightSky") or Instance.new("Sky")
	sky.Name = "CombatCoreNightSky"
	sky.SkyboxOrientation = Vector3.new(0,0,0)
	-- Generate the local cubemap once when no uploaded sky is selected.
	local localSky = not useCustomSky and LocalLobbySky.apply(sky)
	if not localSky then
		for face, asset in SKYBOX do
			sky["Skybox" .. face] = useCustomSky and asset or ("rbxasset://textures/sky/sky512_%s.tex"):format(face:lower())
		end
	end
	sky:SetAttribute("UsingCustomSky", useCustomSky == true)
	sky:SetAttribute("LobbySkySource", useCustomSky and "Uploaded" or localSky and "Aurora" or "Roblox")
	sky.CelestialBodiesShown = true
	sky.StarCount = 1500 -- Adds readable Roblox stars behind the small custom sparkles.
	sky.SunAngularSize = 0
	sky.MoonAngularSize = 0
	sky.Parent = Lighting

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.13
	atmosphere.Offset = 0.18
	atmosphere.Color = Color3.fromRGB(174, 166, 204)
	atmosphere.Decay = Color3.fromRGB(65, 55, 99)
	atmosphere.Glare = 0.55
	atmosphere.Haze = 2.0
	atmosphere.Parent = Lighting

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.82
	bloom.Size = 30
	bloom.Threshold = 0.95
	bloom.Parent = Lighting

	local color = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	color.Contrast = 0.08
	color.Saturation = 0.28
	color.TintColor = Color3.fromRGB(255, 226, 242)
	color.Parent = Lighting
	return sky, atmosphere, bloom, color
end

function LobbyScene.build(useCustomSky, boot)
	local function complete(section,ok)
		if boot then boot.done(section,ok) end
	end
	local function meter(section)
		if not boot then return end
		return function(completed,total)
			boot.update(section,completed,total)
		end
	end
	-- Register before deferring so nested work cannot leave a gap at zero.
	local pending, failed = 0, false
	local function schedule(build)
		pending += 1
		task.defer(function()
			local ok, err = pcall(build)
			pending -= 1
			if not ok then failed=true warn("[LobbyScene] scenery:",err) end
		end)
	end
	local function waitForScenery()
		while pending>0 do task.wait() end
		-- A failed optional visual must retire its own marker as degraded.
		-- A late nested job cannot move the counter backwards or skip the last stage.
		complete("Heart",false)
		complete("Grove",false)
		complete("Chasm",false)
		complete("Passage",false)
		complete("Weather",not failed)
		require(script.Parent:WaitForChild("FoundryLoader")).start()
	end
	if arenaWeather then arenaWeather:Disconnect() arenaWeather=nil end
	if dynamicsConnection then dynamicsConnection:Disconnect(); dynamicsConnection = nil end
	dynamicsCallback = nil
	switchLighting = nil
	local existing = Workspace:FindFirstChild("LobbyScene")
	if existing then
		existing:Destroy()
	end
	local sky, atmosphere, bloom, colorCorrection = setupLighting(useCustomSky ~= false)

	local model = Instance.new("Model")
	model.Name = "LobbyScene"
	model.Parent = Workspace
	local orbSlot=require(script.Parent:WaitForChild("BloodFluid")).reserve(model)
	model:SetAttribute("OrbReserved",orbSlot~=nil)
	local nightLayers = if sky:GetAttribute("LobbySkySource") == "Aurora"
		then LocalLobbySky.nightLayer(model, ORIGIN + LunarData.CameraOffset, LunarData.CameraFocus - LunarData.CameraOffset) else {}
	for _,layer in nightLayers do layer.ImageTransparency = 0 end
	local rng = Random.new(31)
	-- The authored valley sits far above the server spawn and play surface.
	local terrain = Workspace.Terrain

	-- Fog is handled by Atmosphere and the weather system.  Do not add flat
	-- transparent Parts here: from the lobby camera they read as blue rectangles.

	-- Moonlit S-curve through the valley. Catmull-Rom samples keep the river
	-- from reading as a chain of long rectangular blocks at the lobby camera.
	local riverPoints = {
        Vector3.new(-104, -12, 47), Vector3.new(-81, -12, 15),
        Vector3.new(-63, -12, -21),
        Vector3.new(-48, -12, -52), Vector3.new(-39, -12, -70),
        Vector3.new(-27, -12, -92), Vector3.new(-32, -12, -116),
        Vector3.new(-56, -12, -140), Vector3.new(-60, -12, -168),
        Vector3.new(-39, -12, -200), Vector3.new(-21, -12, -232),
    }

	local function catmull(p0, p1, p2, p3, t)
		local t2, t3 = t * t, t * t * t
		return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2*p0 - 5*p1 + 4*p2 - p3) * t2 + (-p0 + 3*p1 - 3*p2 + p3) * t3)
	end
	local smoothRiver = {}
	for index = 1, #riverPoints - 1 do
		local p0 = riverPoints[math.max(1, index - 1)]
		local p1, p2 = riverPoints[index], riverPoints[index + 1]
		local p3 = riverPoints[math.min(#riverPoints, index + 2)]
		for sample = 0, 3 do
			table.insert(smoothRiver, catmull(p0, p1, p2, p3, sample / 4))
		end
	end
	table.insert(smoothRiver, riverPoints[#riverPoints])
	local groundAt
	local riparian
	local ok, group, sampleHeight = pcall(function()
		if RunService:IsStudio() and Workspace:GetAttribute("UseLegacyLobbyLandscape") then return nil end
		local modules = assert(script.Parent:WaitForChild("RiparianValley", 10), "riparian valley modules missing")
		local builder = require(modules:WaitForChild("Build", 10))
		return builder.build(model, ORIGIN, meter("Valley"))
	end)
	if not model.Parent then return model end
	if ok then
		riparian, groundAt = group, sampleHeight
	else
		warn("[LobbyScene] using the original landscape:", group)
	end
	if not riparian then
		groundAt = require(script.Parent:WaitForChild("ModeledValley")).build(model, ORIGIN)
		local riverSamples = require(script.Parent:WaitForChild("RiverLandscape")).build(terrain, ORIGIN, smoothRiver)
		schedule(function()
			local rocksReady = require(script.Parent:WaitForChild("RiverRocks")).build(model, ORIGIN, riverSamples, groundAt)
			if rocksReady then
				local old = model:FindFirstChild("ValleyDetails")
				if old then
					for _, object in old:GetChildren() do
						if object.Name == "BankStone" then object:Destroy() end
					end
				end
			end
			require(script.Parent:WaitForChild("RiverShore")).build(model, ORIGIN, riverSamples, groundAt)
		end)
	end
	local groveLight=function() end
	local nightMap=function() end
	schedule(function() nightMap=require(script.Parent:WaitForChild("NightPlanisphere")).valley(model,ORIGIN) end)
	local moon=LunarDisc.new(model,ORIGIN,schedule)
	complete("Valley",riparian~=nil)

	-- Both blossom groups sway independently of the trunk.
	local treeAnchor = Vector3.new(19, 0, -12)
	local baseY = groundAt and groundAt(19, -17) or 0
	local ground = ORIGIN + treeAnchor + Vector3.new(0, baseY - .2, -5)
	local crownCenter = ground + Vector3.new(0, 44, 0)
	local crowns = {}
	local tree, userCenter = require(script.Parent:WaitForChild("UserSakura")).create(ground, 102, meter("Blossom"))
	local result
	if not tree then
		tree, result = require(script.Parent:WaitForChild("AuthoredSakura")).create(ground, 5.5)
	end
	if tree and userCenter and typeof(userCenter) == "Vector3" then
		crownCenter = userCenter
	elseif tree then
		for _, leaves in result do
			table.insert(crowns, { part = leaves, base = leaves.CFrame })
		end
		crownCenter = result[1].Position
	else
		warn("[LobbyScene] authored sakura unavailable:", result)
		local assets = ReplicatedStorage:FindFirstChild("CombatCoreSceneAssets")
		local template = assets and assets:FindFirstChild("SakuraTreePBR")
		if template then
			tree = template:Clone()
			tree.Name = "SakuraTree"
			tree:ScaleTo(3.92)
			local bounds, size = tree:GetBoundingBox()
			tree:PivotTo(tree:GetPivot() + (ground + Vector3.new(0, size.Y/2, 0) - bounds.Position))
			for _, object in tree:GetDescendants() do
				if object:IsA("BasePart") then
					object.Anchored = true
					object.CanCollide = false
					object.CanTouch = false
					object.CanQuery = false
					if object.Name ~= "Trunk" then
						table.insert(crowns, { part = object, base = object.CFrame })
						crownCenter = object.Position
						local surface = object:FindFirstChildOfClass("SurfaceAppearance")
						if surface then surface.Color = Color3.fromRGB(211,206,209) end
					end
				end
			end
		end
	end
	if tree then tree.Parent = model end
	complete("Blossom",userCenter~=nil and tree~=nil)
	-- Finish the temporary tree meshes before the secondary terrain begins.
	local keep = function() end
	local twinkle = require(script.Parent:WaitForChild("ValleyStars")).new(model,ORIGIN)
	local ferns = require(script.Parent:WaitForChild("ValleyDetails")).build(
		model,terrain,ORIGIN,riparian and {} or smoothRiver,groundAt,riparian,schedule) or {}
	local buildSky
	hollowCamera, chasmCamera, hallCamera, revealCrown = nil, nil, nil, nil
	local function stage(name, position, onBatch, entry)
		local ok, frame = pcall(function()
			local module = assert(script.Parent:WaitForChild(name, 5), name)
			return require(module).build(model, position, onBatch, entry)
		end)
		if ok then return frame end
		warn("[LobbyScene] stage unavailable",name,frame)
	end
	schedule(function()
		local frame = stage("Heartwood",ground)
		if model.Parent then
			hollowCamera = frame
			hallCamera,revealCrown,buildSky = require(script.Parent:WaitForChild("Heartwood")).room(model,ORIGIN+Passage.Origin,schedule)
		end
	end)
	schedule(function()
		-- Кончаем временные сетки растительности до выделения постоянной
		-- поверхности орба. Эта задача остаётся в счётчике загрузки.
		while pending>1 and model.Parent do task.wait() end
		if not model.Parent then return end
		-- Limit staging to one full shard in total. Never overlap high-detail batches
		-- with the trunk and the hero-hall material bake.
		if riparian then
			local got,update=pcall(function() return require(script.Parent:WaitForChild("GroveFloor"))(model,ORIGIN,meter("Grove")) end)
			if got then groveLight=update else warn("[GroveFloor]",update) end
			complete("Grove",got)
		else
			complete("Grove",false)
		end
		local sphereReady=false
		if buildSky then
			local ok,carved=pcall(buildSky)
			if not ok then warn("[CrownSky]",carved) end
			sphereReady=ok and carved==true
		end
		complete("Heart",sphereReady and hollowCamera~=nil and hallCamera~=nil)
		local frame = stage("StarChasm",ORIGIN+Vector3.new(0,0,800),meter("Chasm"))
		complete("Chasm",frame~=nil)
		if model.Parent then
			chasmCamera = frame
			local passage = hollowCamera and hallCamera and stage("RootArcade", ORIGIN, meter("Passage"), hollowCamera)
			complete("Passage",passage==true)
			require(script.Parent:WaitForChild("FoundryLoader")).prepare()
			keep = require(script.Parent:WaitForChild("EclipseWatch")).new(model,ORIGIN,schedule,orbSlot)
		end
	end)

	-- Падающие лепестки
	local emitterHolder = part(model, {
		Name = "Petals",
		Size = Vector3.new(68, 1, 68),
		Position = crownCenter + Vector3.new(0, 6, 0),
		Transparency = 1,
	})
	local petals = Instance.new("ParticleEmitter")
	petals.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	petals.Color = ColorSequence.new(Color3.fromRGB(255, 190, 220), Color3.fromRGB(220, 220, 255))
	petals.LightEmission = 0.7
	petals.Size = NumberSequence.new(0.5)
	petals.Lifetime = NumberRange.new(9, 14)
	petals.Rate = 24
	petals.Speed = NumberRange.new(1.1, 3.2)
	petals.SpreadAngle = Vector2.new(180, 180)
	petals.Acceleration = Vector3.new(0.8, -3, 0.4)
	petals.Rotation = NumberRange.new(0, 360)
	petals.RotSpeed = NumberRange.new(-40, 40)
	petals.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.2),
		NumberSequenceKeypoint.new(0.85, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	petals.Parent = emitterHolder
	local userPetals = tree and tree:GetAttribute("UserSakura") == true
	petals.Enabled = not userPetals

	-- Cover the area between the camera and the tree for readable parallax.
	local rainHolder = part(model, {
		Name = "RainEmitterVolume",
		Size = WeatherData.RainVolumeSize,
		Position = ORIGIN + WeatherData.RainVolumeOffset,
		Transparency = 1,
	})
	local rain = Instance.new("ParticleEmitter")
	rain.Name = "Rain"
	LobbyRain.configure(rain)
	rain.Enabled = false
	rain.Rate = 0
	rain.Lifetime = WeatherData.RainLifetime
	rain.Speed = WeatherData.RainSpeed
	rain.Acceleration = Vector3.new(0, -24, 0)
	rain.SpreadAngle = Vector2.new(2, 2)
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Shape = Enum.ParticleEmitterShape.Box
	rain.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.Rotation = WeatherData.RainRotation
	rain.LightEmission = 0.05
	rain.LightInfluence = 0.18
	rain.Size = WeatherData.RainParticleSize
	rain.Color = ColorSequence.new(WeatherData.RainColor)
	rain.Transparency = WeatherData.RainTransparency
	rain.Parent = rainHolder

	-- Fireflies drift slowly around the hillside. Keep the lights small and warm
	-- so they read as distant living points, not UI outlines or bright neon beads.
	local fireflies = {}
	for i = 1, 48 do
		local x,z = rng:NextNumber(-38,24),rng:NextNumber(-58,-10)
		if i % 3 == 0 then x,z = rng:NextNumber(-46,-33),rng:NextNumber(-89,-64) end
		local y = math.max(-12, (groundAt and groundAt(x,z)) or -12)
		local home = ORIGIN + Vector3.new(x,y+rng:NextNumber(1.3,4),z)
		local holder = part(model, {
			Name="Firefly", Shape=Enum.PartType.Ball, Size=Vector3.one*rng:NextNumber(.16,.33),
			Position=home, Color=Color3.fromRGB(255,239,144), Material=Enum.Material.Neon, Transparency=1,
		})
		table.insert(fireflies,{part=holder,home=home,phase=rng:NextNumber(0,6.28)})
	end

	local lastEnvironmentUpdate = 0
	local lastMotionUpdate = 0
	local cycleStart = os.clock()
	local weatherKeys = WeatherData.Keys
	local timeProfiles = {
		{ hour = 21.5, brightness = 1.78, ambient = Color3.fromRGB(141, 140, 167), outdoor = Color3.fromRGB(135, 146, 174), haze = 1.5, density = 0.11, tint = Color3.fromRGB(227, 222, 245) },
		{ hour = 5.7, brightness = 1.65, ambient = Color3.fromRGB(128, 105, 132), outdoor = Color3.fromRGB(100, 95, 130), haze = 1.6, density = 0.115, tint = Color3.fromRGB(255, 222, 225) },
		{ hour = 12.4, brightness = 2.1, ambient = Color3.fromRGB(146, 153, 176), outdoor = Color3.fromRGB(130, 145, 177), haze = 0.8, density = 0.075, tint = Color3.fromRGB(236, 240, 255) },
		{ hour = 18.5, brightness = 1.7, ambient = Color3.fromRGB(135, 104, 127), outdoor = Color3.fromRGB(101, 91, 130), haze = 1.2, density = 0.095, tint = Color3.fromRGB(255, 221, 222) },
	}
	local function smoothStep(alpha)
		alpha = math.clamp(alpha, 0, 1)
		return alpha * alpha * (3 - 2 * alpha)
	end
	-- Keep the speed of the sun continuous across keyframes and midnight.
	-- Shape exposure independently, so the sun never pauses on the horizon.
	local function clock(index,u)
		local n=#timeProfiles
		local function hour(i) return timeProfiles[(i-1)%n+1].hour end
		local prev,h,after,last=hour(index-1),hour(index),hour(index+1),hour(index+2)
		local a,b,c=(h-prev)%24,(after-h)%24,(last-after)%24
		local m0,m1=2*a*b/(a+b),2*b*c/(b+c)
		return (h+u*(m0+u*(3*b-2*m0-m1+u*(m0+m1-2*b))))%24
	end
	local disc=0
	local function sampleWeather(position)
		for index = 1, #weatherKeys - 1 do
			local a, b = weatherKeys[index], weatherKeys[index + 1]
			if position <= b[1] then
				local alpha = smoothStep((position-a[1])/(b[1]-a[1]))
				local function mix(k) return a[k]+(b[k]-a[k])*alpha end
				return mix(2),mix(3),mix(4),mix(5),mix(6),mix(7)
			end
		end
		return 0,0,0,0,0,0
	end
	local originalWind = Workspace.GlobalWind
	local sunbreaks = makeSunbreaks(model, groundAt)
	local crickets=Instance.new("Sound")
	crickets.Name="ValleyCrickets"
	crickets.SoundId=WeatherData.Crickets
	crickets.Looped=true
	crickets.Volume=0
	crickets.Parent=model
	local ambience=require(script.Parent.ValleySound)(model)
	local lamp=model:FindFirstChild("CrossingLantern",true)
	local light=lamp and lamp:FindFirstChildOfClass("PointLight")
	local halo
	if light then
		local gui=Instance.new("BillboardGui")
		gui.Name="LampMist"
		gui.Size=UDim2.fromScale(WeatherData.HaloSize,WeatherData.HaloSize)
		gui.LightInfluence=0
		gui.Parent=lamp
		halo=Instance.new("ImageLabel")
		halo.BackgroundTransparency=1
		halo.Image="rbxasset://textures/ui/InGameMenu/BackgroundGlow.png"
		halo.ImageColor3=light.Color
		halo.ImageTransparency=1
		halo.Size=UDim2.fromScale(1,1)
		halo.Parent=gui
	end
	local previousPreview,previousRoom
	dynamicsCallback = function(dt)
		local elapsed = os.clock() - cycleStart
		-- Studio-only art preview: 0=night, 165=dawn, 330=day, 495=dusk.
		-- Removing the attribute resumes the normal continuously interpolated cycle.
		local preview = RunService:IsStudio() and Workspace:GetAttribute("CombatCoreEnvironmentPreviewSeconds")
		-- Weather may be held at one instant during a lighting study. Hall and
		-- workshop lighting still need to replace the sky on the cut frame.
		local room=Workspace:GetAttribute("ArmoryOpen") and "forge"
			or Workspace:GetAttribute("InsideStar") and "chasm"
			or Workspace:GetAttribute("InsideCrown") and "crown"
			or Workspace:GetAttribute("InsideHall") and "hall" or "outside"
		if room~=previousRoom then
			previousRoom=room
			if riparian then riparian:SetAttribute("SceneryPaused",room~="outside") end
			lastEnvironmentUpdate=-math.huge
		end
		if preview ~= previousPreview then
			lastEnvironmentUpdate = -math.huge
			lastMotionUpdate = -math.huge
			previousPreview = preview
		end
		if typeof(preview) == "number" and preview == preview and math.abs(preview) < math.huge then
			elapsed = math.max(0, preview)
		end
		local fog, rainAmount, storm, cover, sunny, blood = sampleWeather(elapsed % WeatherData.CycleSeconds)
		eclipse=blood
		local glassMist=math.round(math.clamp(fog,0,1)*35)/35
		if Workspace:GetAttribute("ValleyVeil")~=glassMist then Workspace:SetAttribute("ValleyVeil",glassMist) end
		local tint=math.round(math.clamp(blood,0,1)*50)/50
		if Workspace:GetAttribute("EclipseTint")~=tint then Workspace:SetAttribute("EclipseTint",tint) end
		local drain=blood>0 and elapsed%WeatherData.CycleSeconds>=WeatherData.Undertow.DrainStart
		if Workspace:GetAttribute("EclipseDrain")~=drain then Workspace:SetAttribute("EclipseDrain",drain) end
		keep(blood,elapsed%WeatherData.CycleSeconds)
		twinkle(elapsed,sky.StarCount)
		local gust = math.max(0, math.sin(elapsed * 0.31 + math.sin(elapsed * 0.047) * 1.2)) ^ 4
		local windAngle = elapsed * 0.025 + math.sin(elapsed * 0.012) * 0.65
		local squall = math.clamp(.52 + math.noise(elapsed*.39,1.7,.3) + .18*math.sin(elapsed*2.7),0,1)
		windAngle += storm*(.29*math.sin(elapsed*.72)+1.16*math.sin(elapsed*.195))
		local windSpeed = .85 + gust*1.2 + storm*(4.4+5.6*squall)
		local wind = Vector3.new(math.cos(windAngle) * windSpeed, 0, math.sin(windAngle) * windSpeed)
		moon(elapsed,blood,disc)
		if elapsed - lastMotionUpdate >= 1 / 30 then
			lastMotionUpdate = elapsed
			local t = elapsed
			if tree then
				tree:SetAttribute("Breeze",wind)
				local amount=math.round(rainAmount*48)/48
				if tree:GetAttribute("Rain")~=amount then tree:SetAttribute("Rain",amount) end
			end
			local sway = windSpeed * 0.009
			for i, leaves in crowns do
				local phase = t + (i-1)*.6
				local flutterX = math.sin(phase * .48) * sway * .3
				local flutterZ = math.cos(phase * .39 + .8) * sway * .4
				leaves.part.CFrame = leaves.base * CFrame.Angles(flutterX, 0, flutterZ)
			end
			for _, fern in ferns do
				local tilt = math.sin(t * (fern.maple and .64 or 1.35) + fern.phase) * windSpeed * (fern.maple and .005 or .024)
				fern.model:PivotTo(fern.base * CFrame.Angles(tilt, 0, tilt * .64))
			end

			petals.Acceleration = Vector3.new(wind.X * 1.25, -3, wind.Z * 1.25)
			for _, fly in fireflies do
				if fly.part.Transparency < 1 then
					local a = t*.48 + fly.phase
					fly.part.Position = fly.home + Vector3.new(math.sin(a)*1.6,math.sin(a*1.65)*.8,math.cos(a*.88)*1.25)
				end
			end
		end
		if elapsed - lastEnvironmentUpdate < 0.1 then return end
		lastEnvironmentUpdate = elapsed

		Workspace.GlobalWind = wind*4
		local dayPosition = (elapsed % DAY_CYCLE_SECONDS) / DAY_CYCLE_SECONDS * #timeProfiles
		local profileIndex = math.floor(dayPosition) + 1
		local nextIndex = profileIndex % #timeProfiles + 1
		local alpha = smoothStep(dayPosition - math.floor(dayPosition))
		local current, nextProfile = timeProfiles[profileIndex], timeProfiles[nextIndex]
		local hour=clock(profileIndex,dayPosition-math.floor(dayPosition))
		Lighting.ClockTime = hour
		local elevation = Lighting:GetSunDirection().Y
		local daylight = smoothStep((elevation-lightProfile.FirstLight)/(lightProfile.FullDay-lightProfile.FirstLight))
		local night = 1 - daylight
		local starlight=1-smoothStep((elevation-lightProfile.NightArc)/(lightProfile.SunArc-lightProfile.NightArc))
		disc=starlight*(1-lightProfile.MoonOcclusion*math.max(fog,rainAmount,.83*cover))
		local twilight=math.exp(-((elevation-.032)/lightProfile.WarmSpread)^2)*(1-rainAmount)*(1-cover*.87)
		local amber=twilight*lightProfile.AmberWash
		if riparian then
			local steps = WeatherData.RiverRainSteps
			local riverRain = math.round(rainAmount * steps) / steps
			if riparian:GetAttribute("RainIntensity") ~= riverRain then riparian:SetAttribute("RainIntensity", riverRain) end
		end
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = .24
		Lighting.EnvironmentDiffuseScale = .29
		Lighting.ExposureCompensation = lightProfile.DayExposure*daylight + lightProfile.NightExposure*night
		Lighting.Brightness = current.brightness + (nextProfile.brightness - current.brightness) * alpha - rainAmount * 0.18
		Lighting.Ambient = current.ambient:Lerp(nextProfile.ambient, alpha):Lerp(Color3.fromRGB(25,18,40),.63-night*.30)
		Lighting.OutdoorAmbient = current.outdoor:Lerp(nextProfile.outdoor, alpha):Lerp(Color3.fromRGB(54,63,90),.48-night*.21)
		atmosphere.Color = (current.tint:Lerp(nextProfile.tint, alpha))
		atmosphere.Density = current.density + (nextProfile.density - current.density) * alpha + fog * 0.085 + rainAmount * 0.035
		atmosphere.Haze = current.haze + (nextProfile.haze - current.haze) * alpha + fog * 1.8 + rainAmount * 0.7
		local golden=twilight*lightProfile.WarmFacing
		Lighting.ColorShift_Top = Color3.fromRGB(60,35,12):Lerp(Color3.new(),1-golden)
		local clear = (1-rainAmount)^2 * (1-.7*fog)
		local direct = smoothStep((elevation-lightProfile.BeamStart)/lightProfile.BeamSpan)
		Lighting.Brightness += .18*golden - direct*.42
		sunbreaks(elapsed,direct*clear*(1-cover)*(1+lightProfile.SunBoost*sunny))
		Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(Color3.fromRGB(125,132,153),golden)
		atmosphere.Color = atmosphere.Color:Lerp(lightProfile.Rose,golden)
		atmosphere.Density += lightProfile.GoldenMist*golden
		atmosphere.Haze += .4*golden
		colorCorrection.TintColor = current.tint:Lerp(nextProfile.tint, alpha)
		colorCorrection.Saturation = 0.12 + daylight * 0.04 - rainAmount * 0.12
		bloom.Intensity = .19 + night * .16 - rainAmount * .07
		-- Свет, звёзды и облака используют одну фазу сумерек.
		colorCorrection.Brightness = lightProfile.ShadowLift*night
		colorCorrection.Contrast = .115 - night * .06
		local moon = night
		Lighting.Ambient = Lighting.Ambient:Lerp(lightProfile.NightAmbient,moon)
		Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(lightProfile.NightOutdoor,moon)
		Lighting.ColorShift_Top = Lighting.ColorShift_Top:Lerp(lightProfile.MoonTop,moon)
		local skydome=smoothStep((elevation+.065)/.31)
		Lighting.Brightness = Lighting.Brightness*skydome + lightProfile.NightPower*(1-skydome)
		Lighting.ShadowSoftness=.24+.39*twilight+.11*cover
		Lighting.OutdoorAmbient=Lighting.OutdoorAmbient:Lerp(lightProfile.Horizon,amber)
		Lighting.Ambient=Lighting.Ambient:Lerp(lightProfile.Observer,twilight*.146)
		atmosphere.Color = atmosphere.Color:Lerp(Color3.fromRGB(163,202,190),moon)
		atmosphere.Decay = Color3.fromRGB(65,55,99):Lerp(Color3.fromRGB(63,94,83),moon)
		atmosphere.Density += .107*moon
		atmosphere.Haze += .65*moon
		colorCorrection.TintColor = colorCorrection.TintColor:Lerp(lightProfile.NightTint,moon)
		colorCorrection.Saturation -= .34*moon

		bloom.Intensity -= .12*moon
		-- Weather is blended after the time-of-day profile, never accumulated.
		local shade = Color3.fromRGB(168,195,223)
		Lighting.Brightness *= 1 + .14*sunny*daylight - .54*cover
		Lighting.ExposureCompensation += .07*sunny + .09*cover
		Lighting.Ambient = Lighting.Ambient:Lerp(Color3.fromRGB(100,109,134),cover)
		Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(Color3.fromRGB(103,117,138),cover)
			:Lerp(Color3.fromRGB(168,77,83),blood)
		Lighting.ColorShift_Top = Lighting.ColorShift_Top:Lerp(Color3.fromRGB(49,30,9),sunny)
			:Lerp(Color3.fromRGB(166,28,12),blood)
		atmosphere.Color = atmosphere.Color:Lerp(shade,cover):Lerp(Color3.fromRGB(235,95,78),blood)
		atmosphere.Decay = atmosphere.Decay:Lerp(Color3.fromRGB(117,31,43),blood)
		atmosphere.Haze += cover*1.15
		colorCorrection.TintColor = colorCorrection.TintColor:Lerp(Color3.fromRGB(255,245,226),sunny)
			:Lerp(shade,cover*.55):Lerp(Color3.fromRGB(255,165,146),blood)
		colorCorrection.Saturation -= .36*cover
		local bank = smoothStep((fog-WeatherData.FogStart)/(1-WeatherData.FogStart))
		local fade = WeatherData.RangeFade
		local veil = fade.Clear + (fade.Rain - fade.Clear)*rainAmount
		local opacity = veil + (fade.Fog - veil)*bank
		local ridge = model:FindFirstChild("KiriRange")
		if ridge then ridge.Transparency = opacity end
		local valley = model:FindFirstChild("ValleyDetails")
		if valley then
			for _,name in {"WestRange","EastRange"} do
				local peak = valley:FindFirstChild(name)
				if peak then peak.Transparency = opacity end
			end
		end
		atmosphere.Color = atmosphere.Color:Lerp(WeatherData.FogColor,bank)
		atmosphere.Decay = atmosphere.Decay:Lerp(WeatherData.FogColor,bank)
		if blood>0 and fog>WeatherData.Undertow.FogLift then
			local bruised=require(script.Parent:WaitForChild("RiverEclipse")).density(blood,fog)
			atmosphere.Color=atmosphere.Color:Lerp(WeatherData.Undertow.Air,bruised*.28)
			atmosphere.Decay=atmosphere.Decay:Lerp(WeatherData.Undertow.Air,bruised*.5)
		end
		atmosphere.Density += (WeatherData.FogDensity-atmosphere.Density)*bank
		atmosphere.Haze += (WeatherData.FogHaze-atmosphere.Haze)*bank
		-- Рассвет остаётся холодным даже в ясную погоду. Фонари не теряют тепло.
		local grey = daylight * (1 - blood)
		local haze = lightProfile.MistFloor * grey * (1-bank)
		atmosphere.Density += math.min(haze,math.max(0,lightProfile.MistCeiling-atmosphere.Density))
		atmosphere.Haze += lightProfile.ValleyHaze * grey
		atmosphere.Color = atmosphere.Color:Lerp(lightProfile.GreySky,grey*.72)
		atmosphere.Decay = atmosphere.Decay:Lerp(lightProfile.GreySky,grey*.57)
		colorCorrection.TintColor = colorCorrection.TintColor:Lerp(lightProfile.GreyLight,grey*.60)
		colorCorrection.Saturation -= lightProfile.Desaturation*grey + lightProfile.NightDesaturation*night + lightProfile.FogDesaturation*bank
		colorCorrection.TintColor = colorCorrection.TintColor:Lerp(lightProfile.FogTint,bank*lightProfile.FogBlend*(1-blood))
		sky.StarCount = math.floor(starlight * lightProfile.StarCount * (1-cover))
		local glow = math.min(night,starlight*1.14) * (lightProfile.NightOpacity - lightProfile.FogAttenuation*fog - lightProfile.RainAttenuation*rainAmount)
		for _, layer in nightLayers do
			layer.Parent.Enabled = glow > .001
			layer.ImageTransparency = 1 - glow
			layer.ImageColor3 = lightProfile.SkyTint:Lerp(Color3.fromRGB(185,175,145),cover):Lerp(Color3.fromRGB(255,45,33),blood)
		end
		groveLight(daylight,blood,rainAmount,room~="outside")
		nightMap(elapsed,room=="outside" and starlight^1.37*(1-.98*math.max(cover,rainAmount,fog)) or 0,blood)
		local visibility = math.clamp((night-.59)*4,0,1)*(1-rainAmount*WeatherData.RainFireflyFade)
		for _, fly in fireflies do
			fly.part.Transparency = 1-visibility*(.14+.85*(.5+.5*math.sin(elapsed*1.55+fly.phase))^2)
		end
		petals.Rate = math.floor(20 + rainAmount * 18 + windSpeed * 2)
		rain.Enabled = rainAmount > 0.035
		rain.Rate = math.floor(rainAmount * WeatherData.RainRate)
		rain.Acceleration = Vector3.new(wind.X * 5, -28, wind.Z * 5)
		rain.Rotation = NumberRange.new(90+math.deg(math.atan(wind.X*.045)))
		local cave=Workspace:GetAttribute("InsideStar")
		local inside=cave or Workspace:GetAttribute("InsideHall")
		ambience(rainAmount,storm,gust*math.max(storm,.18),inside and 0 or 1)
		local audible=if inside then 0 else math.max(visibility,bank)*(1-rainAmount)
		crickets.Volume=WeatherData.CricketVolume*audible
		if audible>0 and not crickets.Playing then crickets:Play()
		elseif audible==0 and crickets.Playing then crickets:Pause() end
		Lighting.OutdoorAmbient=Lighting.OutdoorAmbient:Lerp(WeatherData.FogLight,bank)
		Lighting.ExposureCompensation+=WeatherData.FogExposure*bank
		if light then
			local dusk=math.clamp((math.abs(Lighting.ClockTime-12)-6)*1.5,0,1)
			light.Enabled=math.max(dusk,bank)>0
			light.Range=23+(WeatherData.FogLampRange-23)*bank
			light.Brightness=math.max(3.4*dusk,WeatherData.FogLampPower*bank)
			halo.ImageTransparency=1-bank*WeatherData.HaloOpacity
		end
		if cave or Workspace:GetAttribute("InsideHall") then
			Lighting.Ambient=cave and Passage.CaveAmbient or Passage.HallAmbient
			Lighting.OutdoorAmbient=Lighting.Ambient
			Lighting.ColorShift_Top=Color3.new()
			Lighting.EnvironmentDiffuseScale=Passage.Diffuse
			Lighting.Brightness=Passage.Brightness
			Lighting.ExposureCompensation=cave and Passage.Exposure or Passage.HallExposure-Passage.CrownDimming*crownFade
			colorCorrection.TintColor=Color3.new(1,1,1)
			colorCorrection.Contrast=0
			colorCorrection.Saturation=cave and Passage.CaveSaturation or Passage.HallSaturation
			colorCorrection.Brightness=0
			rain.Enabled=false
			atmosphere.Color=Color3.fromRGB(129,150,176)
			atmosphere.Decay=Color3.fromRGB(47,65,84)
			atmosphere.Density=.085
			atmosphere.Haze=.75
			if Workspace:GetAttribute("ArmoryOpen") then
				Lighting.ClockTime=FoundryLight.Clock
				Lighting.Ambient=FoundryLight.ShadowAmbient
				Lighting.OutdoorAmbient=FoundryLight.ShadowAmbient
				Lighting.Brightness=0
				Lighting.ExposureCompensation=FoundryLight.Exposure
				atmosphere.Density=.14
			end
		end
	end
	switchLighting = function(inLobby)
		if arenaWeather then
			arenaWeather:Disconnect()
			arenaWeather=nil
			rain.Enabled=false
			rain:Clear()
			rainHolder.Position=ORIGIN+WeatherData.RainVolumeOffset
		end
		if riparian then riparian:SetAttribute("SceneryPaused", not inLobby or Workspace:GetAttribute("InsideHall")==true) end
		if not inLobby then Workspace:SetAttribute("EclipseDrain",nil) end
		if tree then tree:SetAttribute("WindEnabled", inLobby) end
		if inLobby then
			lastEnvironmentUpdate = -math.huge
			lastMotionUpdate = -math.huge
			petals.Enabled = not userPetals
			dynamicsCallback()
			return
		end
		-- The lobby can be foggy or rainy when a match starts. Apply a stable
		-- courtyard look and stop the off-screen lobby emitters during combat.
		for _, emitter in { rain, petals } do
			emitter.Enabled = false
			emitter.Rate = 0
			emitter:Clear()
		end
		Lighting.ExposureCompensation = lightProfile.ArenaExposure
		Lighting.EnvironmentDiffuseScale = .68
		Lighting.ColorShift_Top = Color3.new()
		Lighting.ClockTime = 19.7
		Lighting.Brightness = lightProfile.ArenaPower
		Lighting.Ambient = Color3.fromRGB(124, 126, 139)
		Lighting.OutdoorAmbient = Color3.fromRGB(108, 118, 134)
		atmosphere.Color = lightProfile.ArenaSky
		atmosphere.Decay = Color3.fromRGB(65,55,99)
		atmosphere.Density = lightProfile.ArenaMist
		atmosphere.Haze = lightProfile.ArenaHaze
		colorCorrection.TintColor = lightProfile.ArenaLight
		colorCorrection.Saturation = -.12
		colorCorrection.Brightness = .004
		colorCorrection.Contrast = 0.04
		bloom.Intensity = 0.3
		Workspace.GlobalWind = originalWind

		groveLight(0,0,0,true)
		nightMap(0,0,0)
		sunbreaks(0,0)
		sky.StarCount = 400
		crickets:Pause()
		ambience(0,0,0,0)
		Workspace:SetAttribute("ValleyVeil",nil)
		Workspace:SetAttribute("EclipseTint",nil)
		keep(0,0)
		twinkle(0,0)
		local elapsed = 0
		arenaWeather = RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed < WeatherData.ArenaInterval then return end
			elapsed = 0
			local preview = RunService:IsStudio() and Workspace:GetAttribute("CombatCoreArenaWeatherSeconds")
			local phase = ((preview or Workspace:GetServerTimeNow()) % WeatherData.ArenaPeriod)/WeatherData.ArenaPeriod
			local mist = smoothStep(1-math.abs(phase-WeatherData.MistPeak)/WeatherData.MistWidth)
			local shower = smoothStep(1-math.abs(phase-WeatherData.ShowerPeak)/WeatherData.ShowerWidth)
			atmosphere.Density = lightProfile.ArenaMist + (WeatherData.ArenaFogDensity-lightProfile.ArenaMist)*mist + WeatherData.ArenaRainDensity*shower
			atmosphere.Haze = lightProfile.ArenaHaze + mist*WeatherData.ArenaMistHaze + shower
			atmosphere.Color = lightProfile.ArenaSky:Lerp(WeatherData.FogColor,mist)
			Lighting.Brightness = lightProfile.ArenaPower-WeatherData.ArenaRainDimming*shower
			local camera = Workspace.CurrentCamera
			if camera then
				rainHolder.Position=WeatherData.ArenaRainOffset+Vector3.new(camera.CFrame.X,0,0)
			end
			rain.Rate = math.floor(shower*WeatherData.ArenaRainRate)
			rain.Acceleration = WeatherData.ArenaRainAcceleration
			rain.Rotation = WeatherData.RainRotation
			rain.Enabled = rain.Rate>0
			ambience(shower,shower*.8,shower*.28,WeatherData.Audio.Arena)
		end)
		for _, layer in nightLayers do layer.Parent.Enabled = false end
	end
	dynamicsConnection = RunService.RenderStepped:Connect(dynamicsCallback)

	return model, waitForScenery
end

function LobbyScene.setActive(active)
	if active then
		if not dynamicsConnection and dynamicsCallback then
			switchLighting(true)
			dynamicsConnection = RunService.RenderStepped:Connect(dynamicsCallback)
		end
	elseif dynamicsConnection then
		dynamicsConnection:Disconnect()
		dynamicsConnection = nil
		switchLighting(false)
	end
end

-- Камера: неподвижная точка, плавное покачивание. Возвращает функцию остановки.
function LobbyScene.startCamera()
	if stopCurrentCamera then stopCurrentCamera() end
	-- Aim a little left of the trunk: the sakura frames the right side while
	-- the player can still read the river and valley behind the menu.
	local focus = ORIGIN + LunarData.CameraFocus
	local start = os.clock()
	local active = true
	local binding = "CombatCoreLobbyCamera"
	local screen = Instance.new("ScreenGui")
	screen.Name = "RootPassage"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = -10
	local shade = Instance.new("Frame")
	shade.Size = UDim2.fromScale(1,1)
	shade.BackgroundColor3 = Color3.fromRGB(9,12,25)
	shade.BackgroundTransparency = 1
	shade.BorderSizePixel = 0
	shade.Parent = screen
	screen.Parent = game.Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local travel=require(script.Parent:WaitForChild("ChamberTravel")).new(ORIGIN,shade)
	local function update(delta)
		if not active then return end
		-- Roblox can replace CurrentCamera or restore Custom during respawn.
		-- Resolve it each frame and apply after the default camera controller.
		local camera = Workspace.CurrentCamera
		if not camera then return end
		camera.CameraType = Enum.CameraType.Scriptable
		local t = os.clock() - start
		local sway = if game:GetService("GuiService").ReducedMotionEnabled then Vector3.zero else Vector3.new(math.sin(t * 0.12) * 2.2, math.sin(t * 0.09) * 0.8, 0)
		local position = ORIGIN + LunarData.CameraOffset + sway
		local frame = CFrame.lookAt(position, focus)
		-- Во время затмения сохраняем саму башню в мире. На узком экране
		-- наводим камеру так, чтобы устья не оказались под кнопками.
		local size=camera.ViewportSize
		if eclipse>0 and size.X>0 and size.Y>0 then
			local halfHeight=math.tan(math.rad(LunarData.Orbit.HalfFov))
			local rel=frame:PointToObjectSpace(ORIGIN+orbCenter)
			local right=compact.MaxMenuWidth+compact.Margin
			local narrow=size.X<=compact.WidthThreshold
			local goal=math.min(size.X*.728,right+size.Y*.215)
			local angle=math.atan((2*goal-size.X)/size.Y*halfHeight)
			local yaw=math.max(0,angle-math.atan2(rel.X,-rel.Z))
			local pitch=0
			if narrow then
				local bottom=compact.MenuTop+(compact.RowHeight+compact.Gap)*3+compact.TeamHeight
				if size.Y>bottom+140 then
					yaw=-math.atan2(rel.X,-rel.Z)
					pitch=math.atan2(rel.Y,Vector2.new(rel.X,rel.Z).Magnitude)+math.atan((2*bottom/size.Y-.65)*halfHeight)
				else
					yaw=math.atan((right+size.Y*.28)/size.Y*halfHeight)-math.atan2(rel.X,-rel.Z)
				end
			end
			local amount=eclipse*eclipse*(3-2*eclipse)
			frame*=CFrame.Angles(0,yaw*amount,0)*CFrame.Angles(pitch*amount,0,0)
		end
		crownFade=travel(camera,delta,t,frame,hollowCamera,hallCamera,chasmCamera)
		if revealCrown then revealCrown(crownFade,t) end
	end
	RunService:BindToRenderStep(binding, Enum.RenderPriority.Camera.Value + 1, update)
	update()
	local function stop()
		if not active then return end
		active = false
		Workspace:SetAttribute("EclipseTint",nil)
		Workspace:SetAttribute("EclipseDrain",nil)
		Workspace:SetAttribute("ValleyVeil",nil)
		Workspace:SetAttribute("InsideCrown",false)
		Workspace:SetAttribute("InsideStar",false)
		Workspace:SetAttribute("InsideHall",false)
		Workspace:SetAttribute("ChamberSettled",nil)
		Workspace:SetAttribute("StandsOutOfSight",true)
		RunService:UnbindFromRenderStep(binding)
		screen:Destroy()
		if stopCurrentCamera == stop then stopCurrentCamera = nil end
	end
	stopCurrentCamera = stop
	return stop
end

return LobbyScene