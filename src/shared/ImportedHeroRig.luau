local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ClipProvider = game:GetService("AnimationClipProvider")
local Motion = require(script.Parent:WaitForChild("HeroMotion"))
local AnimationBindings = require(script.Parent:WaitForChild("HeroAnimationBindings"))
local ArcherPose = require(script.Parent:WaitForChild("ArcherPose"))
local ArcherFlight = require(script.Parent:WaitForChild("ArcherFlight"))
local StormArmorEffects = require(script.Parent:WaitForChild("StormArmorEffects"))

local ImportedHeroRig = {}
local active = setmetatable({}, { __mode = "k" })
local studioClipIds = setmetatable({}, { __mode = "k" })
local configurationWarnings = setmetatable({}, { __mode = "k" })
local bodyJoint = { "RightShoulder", "LeftShoulder", "Neck", "Waist", "RightElbow", "LeftElbow" }
local rad = math.pi / 180

local castHands = require(script.Parent:WaitForChild("Config")).CastHands
local function poseHands(model,state,scale)
	local style=state.castHands
	local phase,weight=Motion.castPhase(model)
	state.handReach = phase * phase * (3 - 2 * phase) * weight
	if weight==0 and state.restHands and state.handScale==scale then return end
	state.restHands,state.handScale=weight==0,scale
	for i,pair in state.digits do
		local peak=castHands.ChargeFraction+pair.index*castHands.FingerDelay
		local gather=math.sin(math.pi*math.min(phase/peak,1))^2*weight
		local open=math.max(0,(phase-peak)/(1-peak))*weight
		local spread=style.Spread*open*pair.direction
		local bend=style.Gather*gather-style.Spread*open
		local fold=style.Curl*gather
		if pair.thumb then
			local thumb=pair.thumb
			local rest=state.rest[thumb.Name]
			thumb.C0=(rest.Rotation+rest.Position*scale)*CFrame.Angles(0,0,rad*bend*pair.thumbSign*castHands.ThumbFlex)
		end
		local a,b=pair.root,pair.fold
		local ra,rb=state.rest[a.Name],state.rest[b.Name]
		a.C0=(ra.Rotation+ra.Position*scale)*CFrame.Angles(-rad*bend,0,rad*spread)
		b.C0=(rb.Rotation+rb.Position*scale)*CFrame.Angles(-rad*fold,0,0)
	end
end

local hipAngles = {LeftHip = "leftLeg", RightHip = "rightLeg"}
local function poseClassic(model, state, scale, time, hit)
	if state.archer and not state.action then
		ArcherPose.pose(state.archer, state, scale, time,
			state.showcase and not state.idle and Motion.showcaseWeight(time) or 0)
		local waist = state.motors.Waist
		if waist then
			local rest = state.rest.Waist
			waist.C0 = (rest.Rotation + rest.Position * scale) * hit
		end
		return
	end
	-- Отдельно учитываем действие и позу покоя. Разворот к сопернику
	-- сохраняется до начала действия и возвращается после него.
	local neutral
	if not state.action and not state.idle and state.template:GetAttribute("ClassicStyle") then
		neutral = Motion.sampleShowcase(model, time, state.showcase)
	end
	local actionPose = not state.action and Motion.sample(model, nil, neutral)
	local pose = actionPose or neutral
	if state.castHands then poseHands(model,state,scale) end
	local idle = math.sin(time * 1.35) * 0.014
	if state.stanceYaw then
		local now = os.clock()
		local dt = now - state.stanceTime
		state.stanceTime = now
		local goal = (actionPose or state.action) and 0 or state.stanceYaw
		state.stance += (goal - state.stance) * (1 - math.exp(-dt * state.stanceRate))
	end
	for index, name in bodyJoint do
		local motor = state.motors[name]
		if not motor then continue end
		local rest = state.rest[name]
		local rotation = CFrame.identity
		if pose then
			if index == 4 then
				rotation = CFrame.Angles((pose[7] or 0) * rad, pose[index] * rad, (pose[9] or 0) * rad)
			elseif index > 4 then
				rotation = CFrame.Angles((pose[index] or 0) * rad, 0, 0)
			else
				local angles = pose[index] * rad
				rotation = CFrame.Angles(angles.X, angles.Y, angles.Z)
			end
		elseif not state.action and index == 4 then
			rotation = CFrame.Angles(idle, 0, 0)
		end
		if state.template.Name=="mahoraga" then
			if name=="Waist" then rotation*=CFrame.Angles(-10*rad,0,0)
			elseif name=="Neck" then rotation*=CFrame.Angles(7*rad,0,0) end
		end
		if name == "Waist" and state.stance then
			rotation = CFrame.Angles(0, state.stance, 0) * rotation
		end
		motor.C0 = (rest.Rotation + rest.Position * scale) * (name == "Waist" and hit or CFrame.identity) * rotation
	end
	local paired = state.paired and Motion.pairedFrame(model,os.clock())
	if paired and not state.action then
		ArcherPose.paired(state,scale,time,paired)
	elseif not state.action then
		local ready = state.ready
		local caster = state.castHands ~= nil
		-- В локальных осях ладони пальцы сгибаются к +Z, большой палец смотрит вперёд.
		local reach = state.handReach or 0
		local pitch = caster and ready.CasterPitch + (ready.ReleasePitch - ready.CasterPitch) * reach or ready.WristPitch
		local yaw = caster and -ready.CasterYaw + (ready.CasterYaw - ready.ReleaseYaw) * reach or ready.WristYaw
		for _,side in {"Right","Left"} do
			local key=side.."Wrist"
			local rest=state.rest[key]
			if not rest then continue end
			local sign=side=="Right" and 1 or -1
			local shift=math.sin(time*ready.BreathRate+sign)
			state.motors[key].C0=(rest.Rotation+rest.Position*scale)
				*CFrame.Angles(pitch+shift*ready.WristSway,sign*yaw,ready.WristRoll*sign)
		end
	end
	if (state.storm or state.template:GetAttribute("ClassicStyle")) and state.motors.Root then
		if state.hasLegPose or (pose and (pose.leftLeg or pose.rightLeg)) then
			for name, key in hipAngles do
				local motor = state.motors[name]
				if not motor then continue end
				local rest = state.rest[name]
				local angles = (pose and pose[key] or Vector3.zero) * rad
				motor.C0 = (rest.Rotation + rest.Position * scale) * CFrame.Angles(angles.X, angles.Y, angles.Z)
			end
			state.hasLegPose = pose and (pose.leftLeg or pose.rightLeg) ~= nil
		end
		local rootRest = state.rest.Root
		local height = pose and -(pose[8] or 0) or 0
		state.motors.Root.C0 = rootRest.Rotation + (rootRest.Position + Vector3.yAxis * height) * scale
	end
end

local function animationId(state, action)
	local source = AnimationBindings.lookup(state.template, action, state.model:GetAttribute("AttackType"), RunService:IsStudio())
	if not source then return nil end
	if source.kind == "Published" then return source.animationId end
	local clip = source.sequence
	if not studioClipIds[clip] then
		studioClipIds[clip] = ClipProvider:RegisterAnimationClip(clip)
	end
	return studioClipIds[clip]
end

local function getTrack(state, action)
	local clip = AnimationBindings.resolve(state.template, action, state.model:GetAttribute("AttackType"))
	if not clip then return false end
	-- Keep separate tracks for semantic priorities/looping, while allowing an
	-- aspect change to select a different authored clip for the same action.
	local key = action .. "\0" .. clip
	local track = state.tracks[key]
	if track ~= nil then return track end
	local ok, result = pcall(function()
		local id = animationId(state, action)
		if not id then return false end
		local animation = Instance.new("Animation")
		animation.Name = action
		animation.AnimationId = id
		animation.Parent = state.animator
		return state.animator:LoadAnimation(animation)
	end)
	if ok and result then
		result.Looped = action == "Idle"
		result.Priority = action == "Idle" and Enum.AnimationPriority.Idle or Enum.AnimationPriority.Action
	elseif not ok then
		warn("[ImportedHeroRig]", state.template.Name, action, result)
	end
	state.tracks[key] = ok and result or false
	return state.tracks[key]
end

local function syncTrack(state, action, now)
	local track = action.track
	local length = track.Length
	if length <= 0 then return end
	if not action.points then
		action.points = AnimationBindings.timeline(state.template, action.clip, length, action.duration, action.context)
	end
	local position, speed, segment = AnimationBindings.sampleTimeline(action.points, now - action.start)
	if segment ~= action.segment then
		track.TimePosition = position
		track:AdjustSpeed(speed)
		action.segment = segment
	end
end

-- В дополнительных ViewportFrame движущиеся группы внутри WorldModel иногда
-- исчезают целиком. Для процедурной позы считаем дерево от корня в порядке
-- родитель → потомок. Никаких изменений суставов в бою и в обычном окне.
local function previewLinks(rig)
	local edges, count = {}, 0
	for _, part in rig:GetDescendants() do
		if part:IsA("BasePart") then
			count += 1
		elseif part:IsA("Weld") or part:IsA("WeldConstraint") or part:IsA("Motor6D") then
			local a, b = part.Part0, part.Part1
			if not a or not b or not part.Enabled then return nil end
			local children = edges[a] or {}
			edges[a] = children
			local motor = part:IsA("Motor6D") and part or nil
			table.insert(children, {parent=a, child=b, motor=motor,
				offset=not motor and a.CFrame:ToObjectSpace(b.CFrame) or nil})
		end
	end
	local order, seen = {}, {[rig.PrimaryPart]=true}
	local function visit(parent)
		if not edges[parent] then return true end
		for _, link in edges[parent] do
			if seen[link.child] then return false end
			seen[link.child] = true
			table.insert(order, link)
			if not visit(link.child) then return false end
		end
		return true
	end
	if visit(rig.PrimaryPart) and #order == count-1 then return order end
	return nil
end

local function followJoints(links)
	for _, link in links do
		local m = link.motor
		local offset = m and m.C0 * m.Transform * m.C1:Inverse() or link.offset
		link.child.CFrame = link.parent.CFrame * offset
	end
end

function ImportedHeroRig.pose(model, time)
	local state = active[model]
	if not state then return false end
	local root = model.PrimaryPart
	if not root then return true end
	local scale = model:GetAttribute("BattleScale") or model:GetScale()
	if state.scale ~= scale then
		state.rig:ScaleTo(state.baseScale * scale)
		state.scale = scale
	end
	time = time or os.clock()
	local hit = Motion.hitRotation(model, time)
	local renderRoot = root.CFrame
	if not state.motors and hit ~= CFrame.identity then
		local floor = CFrame.new(0, state.floor * scale, 0)
		renderRoot *= floor * hit * floor:Inverse()
	end
	state.rig:PivotTo(renderRoot * CFrame.new(state.offset * scale) * state.orientation)
	local fade = state.isPreview and (model:GetAttribute("PreviewFade") or 0) or root.Transparency
	if state.fade ~= fade then
		for part, transparency in state.parts do
			part.Transparency = 1 - (1 - transparency) * (1 - fade)
		end
		state.fade = fade
	end
	local action = state.action
	if action then
		local now = os.clock()
		if now >= action.start + action.duration then
			action.track:Stop(.08)
			state.action = nil
		else
			syncTrack(state, action, now)
		end
	end
	if state.motors then
		poseClassic(model, state, scale, time, state.orientation:Inverse() * hit * state.orientation)
		if state.previewLinks then
			if model.Parent and model.Parent:GetAttribute("DirectPreview") then
				followJoints(state.previewLinks)
			else
				state.previewLinks = nil
			end
		end
	end
	if state.storm then StormArmorEffects.pose(state.storm, scale, fade, model:GetAttribute("StormBladeCharged") == true) end
	return true
end

function ImportedHeroRig.playAction(model, action, duration, context)
	local state = active[model]
	if not state then return false end
	local desiredDuration = if typeof(duration) == "number" and duration > 0 then duration
		elseif action == "Attack" then .8
		elseif action == "BlockPressed" then .48
		else 1.1
	local age = context and context.serverTime and math.max(0, workspace:GetServerTimeNow() - context.serverTime) or 0
	if age >= desiredDuration then return true end
	if state.storm then StormArmorEffects.trigger(state.storm, action, duration) end
	state.sequence = context and context.sequence
	if state.archer then
		if context and context.timelinePreview then ArcherFlight.cancel(state.archer) end
		ArcherPose.play(state.archer, action, duration, context)
	end
	if state.action then state.action.track:Stop(.08);state.action=nil end
	local track = getTrack(state, action)
	local trackAction = action
	if not track and action == "BlockPressed" then
		trackAction = "Skill1"
		track = getTrack(state, "Skill1")
	end
	if not track then
		if state.motors then Motion.play(model, action, duration, context) end
		return true
	end
	local now = os.clock()
	local clip = AnimationBindings.resolve(state.template, trackAction, model:GetAttribute("AttackType"))
	track:Play(.08, 1, 0)
	state.action = {track = track, start = now - age, duration = desiredDuration, clip = clip, context = context}
	syncTrack(state, state.action, now)
	return true
end

function ImportedHeroRig.cancelAction(model, sequence)
	local state = active[model]
	if not state then return false end
	if state.archer then ArcherFlight.cancel(state.archer,sequence) end
	if sequence and state.sequence ~= sequence then return true end
	if state.action then state.action.track:Stop(.08); state.action=nil end
	Motion.cancel(model,sequence)
	if state.archer then
		ArcherPose.cancel(state.archer)
	end
	state.sequence=nil
	return true
end

function ImportedHeroRig.releaseAction(model,target,context,parent)
	local state = active[model]
	if not state or not state.archer then return false end
	if state.sequence ~= context.sequence then return false end
	ImportedHeroRig.pose(model,os.clock())
	ArcherFlight.start(state.archer,target,context,parent)
	return true
end

function ImportedHeroRig.attach(model, hero)
	local library = RS:FindFirstChild("ImportedHeroRigs")
	local template = library and library:FindFirstChild(hero)
	if not template or not template:IsA("Model") or not template.PrimaryPart then
		return false
	end
	local classic = template:GetAttribute("ClassicR15") == true
	if not template:FindFirstChildWhichIsA(classic and "Motor6D" or "Bone", true) then return false end
	if not classic then
		local attackType = model:GetAttribute("AttackType")
		local configured, failures = AnimationBindings.validate(template, AnimationBindings.RequiredCombatActions, attackType, RunService:IsStudio())
		model:SetAttribute("ImportedAnimationConfigured", configured)
		if not configured then
			-- A Bone rig cannot use the classic Motor6D motion fallback. Keep the
			-- working model visible instead of silently installing a static body.
			local warnings = configurationWarnings[template]
			if not warnings then warnings = {}; configurationWarnings[template] = warnings end
			local key = attackType or "default"
			if not warnings[key] then
				warnings[key] = true
				local actions = {}
				for _, failure in failures do table.insert(actions, failure.action .. ": " .. failure.reason) end
				warn("[ImportedHeroRig] incomplete Bone animation configuration", hero, key, table.concat(actions, "; "))
			end
			return false
		end
	end
	local rig = template:Clone()
	rig.Name = "ImportedHeroRig"
	local parts = {}
	for _, item in rig:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = not classic or item == rig.PrimaryPart
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
			parts[item] = item.Transparency
		end
	end
	local controller = rig:FindFirstChildOfClass("AnimationController")
		or rig:FindFirstChildOfClass("Humanoid")
	-- В общем превью двигатели каждой фигуры управляются своим Animator.
	-- В бою и в зале сохраняем исходный Humanoid.
	if classic and model.Parent.Name == "PreviewEnsemble" and controller and controller:IsA("Humanoid") then
		local animationController = Instance.new("AnimationController")
		local animator = controller:FindFirstChildOfClass("Animator")
		if animator then animator.Parent = animationController end
		animationController.Parent = rig
		controller:Destroy()
		controller = animationController
	end
	if not controller then
		controller = Instance.new("AnimationController")
		controller.Parent = rig
	elseif controller:IsA("Humanoid") then
		controller.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local animator = controller:FindFirstChildOfClass("Animator") or Instance.new("Animator", controller)

	local _, originalSize = rig:GetBoundingBox()
	local height = template:GetAttribute("HeightStuds") or 6.3
	local baseScale = rig:GetScale()
	if not classic then baseScale *= height / math.max(.01, originalSize.Y) end
	rig:ScaleTo(baseScale)
	local orientation = CFrame.Angles(0, math.rad(template:GetAttribute("FacingYawDegrees") or 0), 0)
	rig:PivotTo(orientation)
	local bounds, size = rig:GetBoundingBox()
	local floor = template:GetAttribute("FloorOffset") or -3.1
	local offset = if classic then Vector3.new(0, floor - (template:GetAttribute("RigBaseFloor") or -3.1), 0)
		else Vector3.new(-bounds.X, floor - bounds.Y + size.Y / 2, -bounds.Z)
	local isPreview = model:FindFirstAncestorOfClass("ViewportFrame") ~= nil
	local links
	if isPreview and classic and model.Parent:GetAttribute("DirectPreview") then
		local animated = false
		for _, action in {"Idle","Attack","BlockPressed","Skill1","Skill2","Cutscene"} do
			if AnimationBindings.lookup(template,action,model:GetAttribute("AttackType"),RunService:IsStudio()) then
				animated = true
				break
			end
		end
		if not animated then links = previewLinks(rig) end
		if not links then
			-- Для авторских клипов и неизвестной структуры оставляем симуляцию Roblox.
			local ensemble = model.Parent
			ensemble.Parent = ensemble.Parent:FindFirstChildOfClass("WorldModel")
			ensemble:SetAttribute("DirectPreview",nil)
		end
	end
	local orbit = template:GetAttribute("KeepAdaptiveOrbit") and model:FindFirstChild("AdaptiveOrbit")
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and not (orbit and item:IsDescendantOf(orbit)) then
			if isPreview then item.Transparency = 1 else item.LocalTransparencyModifier = 1 end
		end
	end
	model:SetAttribute("MeshPreview", isPreview)
	model:SetAttribute("MeshCenter", bounds.Position + offset)
	-- В миниатюре сразу помещаем сборку в точку показа.
	if isPreview then
		local scale = model:GetAttribute("BattleScale") or model:GetScale()
		rig:ScaleTo(baseScale * scale)
		rig:PivotTo(model.PrimaryPart.CFrame * CFrame.new(offset * scale) * orientation)
	end
	rig.Parent = model
	local state = { model = model, rig = rig, template = template, animator = animator, tracks = {}, parts = parts,
		offset = offset, orientation = orientation, floor = floor, baseScale = baseScale, isPreview = isPreview,
		showcase = model:GetAttribute("ShowcaseMotion") == true }
	if classic then
		state.motors, state.rest = {}, {}
		local config = require(script.Parent.Config)
		state.ready = config.BattlePresentation.ReadyPose
		state.paired = config.PairedPose[hero] ~= nil
		local team = model:GetAttribute("Team")
		if not isPreview and team and template:GetAttribute("ClassicStyle") then
			state.stanceYaw = math.rad(template:GetAttribute("StanceYaw")) * (team == 1 and -1 or 1)
			state.stanceRate = template:GetAttribute("StanceRate")
			state.stanceTime, state.stance = os.clock(), state.stanceYaw
		end
		for _, item in rig:GetDescendants() do
			if item:IsA("Motor6D") then
				state.motors[item.Name] = item
				state.rest[item.Name] = item.C0
			end
		end
	end
	if classic and castHands[hero] then
		state.castHands,state.digits=castHands[hero],{}
		for _,side in {"Right","Left"} do
			for i=1,4 do
				local root=state.motors[side.."Knuckle"..i.."Bend"]
				local fold=state.motors[side.."Finger"..i.."Bend"]
				if root and fold then
					table.insert(state.digits,{root=root,fold=fold,index=i-1,thumb=i==1 and state.motors[side.."ThumbBend"],thumbSign=side=="Right" and 1 or -1,direction=(i-2.5)*(side=="Right" and 1 or -1)})
				end
			end
		end
	end
	if classic and hero == "ash_hunter" and rig:GetAttribute("BowEquipped") then state.archer = ArcherPose.create(rig) end
	if classic and hero == "storm_duelist" then state.storm = StormArmorEffects.create(rig) end
	if links then state.previewLinks = links end
	active[model] = state
	-- Значение active ссылается на ключ через state.model. Одной слабой таблицы
	-- недостаточно для освобождения таблиц поз после закрытия окна.
	model.Destroying:Once(function()
		active[model] = nil
	end)
	ImportedHeroRig.pose(model)
	model:SetAttribute("MeshSize", size)
	local idle = getTrack(state, "Idle")
	if idle then
		state.idle = idle
		idle:Play(.12)
	end
	return true
end

return ImportedHeroRig
