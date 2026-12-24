local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local templates = {}
local styles = require(script.Parent:WaitForChild("ClassicStyleData"))
local attached = setmetatable({}, {__mode = "k"})
local HeroMesh = {}
local Motion = require(script.Parent:WaitForChild("HeroMotion"))
local ImportedHeroRig = require(script.Parent:WaitForChild("ImportedHeroRig"))
HeroMesh.reactToHit = Motion.reactToHit

function HeroMesh.playAction(model, action, duration, context)
	if not ImportedHeroRig.playAction(model, action, duration, context) then
		Motion.play(model, action, duration, context)
	end
end

function HeroMesh.cancelAction(model,sequence)
	if not ImportedHeroRig.cancelAction(model,sequence) then Motion.cancel(model,sequence) end
end
HeroMesh.releaseAction=ImportedHeroRig.releaseAction

-- The Blender limbs are grouped with their carried props, so a hand gesture moves
-- the lantern, blade, or talisman with its owner's arm.
local idleGestures = {
	ash_hunter = {"ArmR", -.17, .09, .72},
	iron_warden = {"ArmL", -.08, -.05, .48},
	lotus_healer = {"ArmL", -.20, .12, .61},
	mahoraga = {"ArmR", -.11, -.08, .43},
	pale_wanderer = {"Head", .08, .16, .55},
	soul_reaper = {"Head", -.07, -.18, .40},
	storm_duelist = {"ArmR", -.22, .08, .86},
	undead_king = {"Head", .08, -.14, .4},
	void_binder = {"ArmL", -.16, -.14, .62},
}
local skirtPhases = {SkirtFrontL = .4, SkirtFrontR = 1.7, SkirtBackL = 2.8, SkirtBackR = 3.9}

local equipmentSockets = {WardenShield = "ArmL", WardenHammer = "ArmR"}

local mastery = require(script.Parent:WaitForChild("ProgressionConfig"))
local starlight = setmetatable({}, {__mode="k"})

-- Нити крепятся к спине и следуют за корпусом во время жестов и атак.
local function addFilaments(torso, color, preview, owned)
	local ribbons = {}
	for _, side in {-1,1} do
		for row=1,3 do
			local ribbon = {side=side, row=row}
			if preview then
				-- ViewportFrame не рисует Beam.
				ribbon.parts = {}
				for i=1,9 do
					local piece = Instance.new("Part")
					piece.Name = "StellarFilament"
					piece.Anchored, piece.CanCollide, piece.CanQuery, piece.CanTouch = true,false,false,false
					piece.Material, piece.Color = Enum.Material.Neon, color:Lerp(Color3.new(1,1,1),.38)
					piece.CastShadow = false
					piece.Parent = torso.Parent.Parent
					table.insert(owned,piece)
					ribbon.parts[i] = piece
				end
			else
				local a,b = Instance.new("Attachment"),Instance.new("Attachment")
				a.Parent, b.Parent = torso, torso
				table.insert(owned,a)
				table.insert(owned,b)
				local light = Instance.new("Beam")
				light.Name = "StellarFilament"
				light.Attachment0,light.Attachment1 = a,b
				light.LightEmission, light.LightInfluence = 1,0
				light.Color = ColorSequence.new(Color3.new(1,.95,.8),color)
				light.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0,.12),NumberSequenceKeypoint.new(.65,.38),NumberSequenceKeypoint.new(1,1)})
				light.Segments,light.FaceCamera = 22,true
				light.Parent = a
				ribbon.beam = light
			end
			table.insert(ribbons,ribbon)
		end
	end
	return function(t, scale, fade)
		for _, ribbon in ribbons do
			local side,row = ribbon.side,ribbon.row
			local wave = math.sin(t*1.7-row*.45)
			local root = Vector3.new(.64*side,.06,.36)*scale
			local tip = Vector3.new(side*(4.7-row*.38),2.6-row*1.12+.4*wave,1.1+.23*wave)*scale
			local bend = Vector3.new(side,1.26-row*.2+.22*wave,.45).Unit
			local endAxis = Vector3.new(side,.6*wave+.25,.1).Unit
			local arc = scale*(2.5-row*.22)
			local width = scale*(.26-row*.034)*(1-fade)
			if ribbon.beam then
				local light = ribbon.beam
				light.Enabled = fade < 1
				light.Attachment0.CFrame = CFrame.fromMatrix(root,bend,bend:Cross(Vector3.zAxis).Unit)
				light.Attachment1.CFrame = CFrame.fromMatrix(tip,endAxis,endAxis:Cross(Vector3.zAxis).Unit)
				light.CurveSize0,light.CurveSize1 = arc,arc
				light.Width0, light.Width1 = width,.02*scale
			else
				local prev = root
				for i,piece in ribbon.parts do
					local u = i/#ribbon.parts
					local v = 1-u
					local point = v^3*root + 3*v*v*u*(root+bend*arc) + 3*v*u*u*(tip-endAxis*arc) + u^3*tip
					local r = math.max(.02,width*(1-.85*u))
					piece.Size = Vector3.new(r,r,(point-prev).Magnitude+.01)
					piece.CFrame = torso.CFrame*CFrame.lookAt((prev+point)*.5,point)
					piece.Transparency = 1-(1-.12-.65*u*u)*(1-fade)
					prev = point
				end
			end
		end
	end
end

local function poseStars(model,t)
	local rank = model:GetAttribute("StarCount")
	local state = starlight[model]
	if state and (state.rank ~= rank or not state.torso:IsDescendantOf(model)) then
		for _,object in state.owned do object:Destroy() end
		for part,original in state.originals do
			if part.Parent then part.Color,part.Material = original.color,original.material end
		end
		state = nil
		starlight[model] = nil
	end
	if not mastery.Stars[rank] or not model.PrimaryPart then return end
	local finish = mastery.StarFinish
	if not state then
		local rig = model:FindFirstChild("ImportedHeroRig")
		local torso = rig and rig:FindFirstChild("UpperTorso")
		if not torso then return end
		local hero = model:GetAttribute("HeroId")
		if hero=="mahoraga" and attached[model]==true and not model:FindFirstChild("Halo") then return end
		local preview = model:GetAttribute("MeshPreview")
		local accents = mastery.StarAccents[hero]
		if not accents or not accents[rank] then return end
		local star = accents[rank]
		state = {preview=preview,rank=rank,torso=torso,owned={},originals={}}
		starlight[model] = state
		local source
		local palette = {}
		for level=1,rank do
			for _,key in accents[level].pieces do palette[key] = accents[level] end
		end
		for _,part in model:GetDescendants() do
			if not part:IsA("BasePart") then continue end
			local key = part.Name:gsub("^Armor_", ""):gsub("%d+$", "")
			local detail = palette[key]
			if not detail then continue end
			state.originals[part] = {material=part.Material,color=part.Color}
			local trim = math.min(part.Size.X,part.Size.Y,part.Size.Z)<finish.TrimWidth
			part.Material = trim and Enum.Material.Neon or Enum.Material.Metal
			part.Color = part.Color:Lerp(detail.color,trim and finish.TrimTint or finish.MetalTint)
			if detail == star then source = source or part end
		end
		if not preview then
			local glow = Instance.new("PointLight")
			glow.Name,glow.Color,glow.Range = "StarGlow",star.color,finish.LightRange+rank
			glow.Parent = source or torso
			state.glow = glow
			table.insert(state.owned,glow)
			local sparks = Instance.new("ParticleEmitter")
			sparks.Name = "StarDust"
			sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			sparks.Color = ColorSequence.new(star.color,Color3.new(1,.98,.89))
			sparks.LightEmission, sparks.Rate = 1, 3*rank
			sparks.Lifetime, sparks.Speed = NumberRange.new(.55,1.25), NumberRange.new(1.2,2.8)
			sparks.Size = NumberSequence.new(.24,0)
			sparks.Transparency = NumberSequence.new(.12,1)
			sparks.SpreadAngle = Vector2.new(55,55)
			sparks.Parent = torso
			state.sparks = sparks
			table.insert(state.owned,sparks)
		end
		if hero=="ash_hunter" and rank==#mastery.Stars then
			state.wings = addFilaments(torso,star.color,preview,state.owned)
		end
	end
	local fade = state.preview and (model:GetAttribute("PreviewFade") or 0) or model.PrimaryPart.Transparency
	if state.glow then
		state.glow.Brightness = (finish.LightBase+finish.LightStep*rank+finish.Pulse*math.sin(finish.Speed*t))*(1-fade)
		state.sparks.Enabled = fade<.8
	end
	if state.wings then state.wings(t,model:GetScale(),fade) end
end

function HeroMesh.pose(model,t,charge)
	ImportedHeroRig.pose(model, t)
	if RunService:IsClient() then poseStars(model,t) end
	local state = attached[model]
	if type(state) ~= "table" or not model.PrimaryPart then return end
	local root = model.PrimaryPart
	local scale = model:GetAttribute("BattleScale") or model:GetScale()
	local fade = model:GetAttribute("MeshPreview") and (model:GetAttribute("PreviewFade") or 0) or root.Transparency
	local astralStart = model:GetAttribute("AstralStartedAt")
	local astralEnd = astralStart and model:GetAttribute("AstralEndsAt")
	local astralNow = astralEnd and workspace:GetServerTimeNow()
	local astral = astralNow and astralNow >= astralStart and astralNow < astralEnd + .55 and fade < 1
	local faded = state.fade ~= fade
	state.fade = fade
	local clothPose = state.hasSkirt and Motion.sample(model, .1)
	local pose = Motion.sample(model)
	local energy = math.clamp(charge or 0, 0, 1)
	local wingMotion = pose and pose[10] or Vector3.zero
	local rig = model:FindFirstChild("ImportedHeroRig")
	local head = rig and rig:FindFirstChild("Head")
	local showcase = model:GetAttribute("ShowcaseMotion")
	if showcase and not pose then pose = Motion.sampleShowcase(model, t) end
	local gesture = not showcase and idleGestures[model:GetAttribute("HeroId")]
	local waist = CFrame.new(0, -.77 * scale, 0)
	local hit = Motion.hitRotation(model, t)
	local leaningRoot = hit ~= CFrame.identity and root.CFrame * waist * hit * waist:Inverse() or root.CFrame
	for _,s in state.sections do
		local jointName = equipmentSockets[s.part.Name] or s.part.Name
		local cf = CFrame.new(s.center*scale)
		local sectionFade = fade
		local sectionScale = scale
		local sectionSize = s.size
		if astral then
			local height = math.clamp((s.center.Y + 2.4) / 5.2, 0, 1)
			local dissolve = math.clamp((astralNow - astralStart - (1 - height) * .14) / .24, 0, 1)
			local rejoin = math.clamp((astralNow - astralEnd - height * .21) / .30, 0, 1)
			local phase = dissolve * (1 - rejoin)
			phase = phase * phase * (3 - 2 * phase)
			local side = math.sign(s.center.X)
			local drift = math.sin(t * 3.1 + height * 2.6) * .07
			cf += Vector3.new(side * .31 + drift, .07 + height * .14, .16 + drift) * phase * scale
			sectionFade = fade + (1 - fade) * phase * (.64 + height * .13)
		end
		if s.part.Name == "Halo" then
			local center = head and head.Position or root.Position + Vector3.yAxis * (s.pivot.Y-1.48)*scale
			local expansion = pose and pose[12] or 0
			local extraTurn = pose and pose[13] or 0
			local radiusScale = 1 + .21 * energy + expansion
			local radial = Vector3.new(radiusScale, 1 + .21 * energy + expansion * .18, radiusScale)
			sectionSize *= radial
			cf = CFrame.new(center + Vector3.yAxis * (1.48 + .28 * energy + .26 * expansion) * scale)
				-- Не наследуем крен корпуса и отдачу при попадании.
				* CFrame.Angles(0,t*.55 + extraTurn,0)
		elseif s.part.Name == "WingR" or s.part.Name == "WingL" then
			local sign = s.part.Name == "WingL" and -1 or 1
			local hover = math.sin(t * 1.8 + sign * .55)
			sectionScale *= 1 + .16 * energy
			cf += Vector3.new(sign * (energy * .45 + wingMotion.X), hover * .11, wingMotion.Y) * scale
			cf *= CFrame.Angles(hover * .035, 0, math.rad(sign * wingMotion.Z))
		elseif skirtPhases[s.part.Name] and state.joints[s.part.Name] then
			local phase = skirtPhases[s.part.Name]
			local joint = state.joints[s.part.Name] * scale
			local axis = Vector3.new(-joint.Z, 0, joint.X).Unit
			local lift = clothPose and math.max(0, -(clothPose[8] or 0)) or 0
			local flutter = math.sin(t * 2.6 + phase)
			local spread = .017 + .011 * flutter + lift * (.21 + .036 * flutter)
			cf = CFrame.new(joint) * CFrame.fromAxisAngle(axis, spread) * CFrame.new(s.center*scale - joint)
		elseif gesture and jointName == gesture[1] then
			local beat = (.5-.5*math.cos(t*gesture[4]))^2
			local pivot = state.joints[jointName] * scale
			cf = CFrame.new(pivot)*CFrame.Angles(beat*gesture[2],beat*gesture[3],0)*CFrame.new(s.center*scale-pivot)
		end
		local leg = jointName == "LegL" or jointName == "LegR"
		local transform = if s.part.Name == "Halo" then cf
			else (leg and root.CFrame or leaningRoot) * Motion.transform(jointName, pose, state.joints, scale) * cf
		if s.part.CFrame ~= transform then s.part.CFrame = transform end
		local size = sectionSize * sectionScale
		if s.drawnSize ~= size then
			s.part.Size = size
			s.drawnSize = size
		end
		if faded or astral or state.wasAstral then s.part.Transparency = sectionFade end
	end
	state.wasAstral = astral
end

function HeroMesh.attach(model,hero)
	if not RunService:IsClient() or attached[model] then return end
	attached[model] = true
	task.defer(function()
		local imported = model.Parent and model.PrimaryPart and ImportedHeroRig.attach(model, hero)
		if styles[hero] then
			if not imported then
				local rigs = RS:WaitForChild("ImportedHeroRigs",30)
				if rigs then rigs:WaitForChild(hero,30) end
				imported = model.Parent and model.PrimaryPart and ImportedHeroRig.attach(model, hero)
			end
			if not imported then attached[model] = nil return end
			if hero ~= "mahoraga" then return end
		elseif imported then return end
		local library = RS:WaitForChild("CombatCoreHeroTemplates",30)
		local group = library and library:WaitForChild(hero,90)
		if not imported and model.Parent and model.PrimaryPart and ImportedHeroRig.attach(model, hero) then return end
		if not group then attached[model] = nil return end
		if not templates[hero] then
			local assets = {}
			local count = group:GetAttribute("Count")
			if not count then attached[model] = nil return end
			while #group:GetChildren() < count and model.Parent and group.Parent do task.wait() end
			if not model.Parent or not group.Parent then return end
			for _,part in group:GetChildren() do
				table.insert(assets,{part=part,rig=part:GetAttribute("Rig"),center=part:GetAttribute("Center"),size=part.Size})
			end
			templates[hero] = assets
		end
		if not model.Parent or not model.PrimaryPart then return end
		local preview = model:FindFirstAncestorOfClass("ViewportFrame") ~= nil
		model:SetAttribute("MeshPreview",preview)
		if imported then
			local orbit = model:FindFirstChild("AdaptiveOrbit")
			if orbit then orbit:Destroy() end
		else
			for _,p in model:GetDescendants() do
				if p:IsA("BasePart") then
					if preview then p.Transparency = 1 else p.LocalTransparencyModifier = 1 end
				end
			end
		end
		local pivot,total = Vector3.zero,0
		for _,s in templates[hero] do
			if s.rig=="Halo" then pivot += s.center total += 1 end
		end
		local state = {}
		local lo, hi = Vector3.one*math.huge,-Vector3.one*math.huge
		for _,s in templates[hero] do
			local copy = s.part:Clone()
			copy.Name = s.rig
			if copy.Name == "Halo" then
				copy.Color = Color3.new(1,1,1):Lerp(model:GetAttribute("SchoolColor") or Color3.new(1,1,1), .11)
			end
			lo, hi = lo:Min(s.center-s.size*.5),hi:Max(s.center+s.size*.5)
			copy.Parent = model
			table.insert(state,{part=copy,center=s.center,size=s.size,pivot=pivot/math.max(1,total)})
		end
		if imported then
			local center,half = model:GetAttribute("MeshCenter"),model:GetAttribute("MeshSize")*.5
			lo,hi = lo:Min(center-half),hi:Max(center+half)
		end
		model:SetAttribute("MeshCenter",(lo+hi)*.5)
		model:SetAttribute("MeshSize",hi-lo)
		local joints = {}
		for _,s in state do
			if s.part.Name == "Body" then
				-- Shoulder pivots are based on the torso, independent of the weapon bounds.
				local at = s.center + Vector3.new(0,s.size.Y*.34,0)
				local half = math.clamp(s.size.X*.43,.61,1.2)
				joints.ArmR = at + Vector3.new(half,0,0)
				joints.ArmL = at - Vector3.new(half,0,0)
			elseif s.part.Name == "Head" then
				joints.Head = s.center - Vector3.new(0,s.size.Y*.35,0)
			elseif s.part.Name == "LegR" or s.part.Name == "LegL" then
				joints[s.part.Name] = s.center + Vector3.yAxis * (s.size.Y * .5)
			end
		end
		for _, name in {"ArmR", "ArmL", "Head"} do
			joints[name] = group:GetAttribute("Joint" .. name) or joints[name]
		end
		for name in skirtPhases do
			joints[name] = group:GetAttribute("Joint" .. name)
		end
		attached[model] = {sections=state,joints=joints,hasSkirt=joints.SkirtFrontL ~= nil}
		HeroMesh.pose(model,0,0)
	end)
end
return HeroMesh
