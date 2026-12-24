local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HeroVisual = require(Shared:WaitForChild("HeroVisual"))
local PreviewConfig = require(Shared:WaitForChild("Config"))
local AttackTiming = PreviewConfig.AttackTiming
local stageData = require(script.Parent:WaitForChild("PreviewStageData"))

local UltimateEffects = require(script.Parent:WaitForChild("UltimateEffects"))

local AbilityPreview = {}
local activeStage

local effects = {
	AdaptiveShield = { target = "self", style = "shield", text = tr("Щит от зарядов адаптации") },
	ShieldSelf = { target = "self", style = "shield", text = tr("Щит героя") },
	ShieldTeam = { target = "allies", style = "shield", text = tr("Щиты всей команды") },
	HealTeam = { target = "allies", style = "heal", text = tr("Лечение всей команды") },
	HealOverTime = { target = "allies", style = "heal", text = tr("Лечение импульсами") },
	HealAll = { target = "allies", style = "heal", text = tr("Лечение всей команды") },
	Astral = { target = "self", style = "astral", text = tr("Переход в астрал") },
	Custom = { target = "self", style = "shield", text = tr("Иммунитет после катсцены") },
	DamageAll = { target = "enemies", style = "impact", text = tr("Удар по всем противникам") },
	DisarmAll = { target = "enemies", style = "lock", text = tr("Все противники теряют возможность атаковать") },
	DisarmSingle = { target = "enemy", style = "lock", text = tr("Цель теряет возможность атаковать") },
	DisarmStrike = { target = "enemy", style = "lock", text = tr("Удар и разоружение") },
	ManaBurn = { target = "enemy", style = "mana", text = tr("Удар и сжигание маны") },
	MarkStrike = { target = "enemy", style = "lock", text = tr("Удар оставляет метку") },
	ParryStrike = { target = "enemy", style = "impact", text = tr("Ответ после парирования") },
	DrainStrike = { target = "enemy", style = "heal", text = tr("Похищение жизненной силы") },
	ChargeNextAttack = { target = "self", style = "charge", text = tr("Заряд расходуется на следующий удар") },
	Strike = { target = "enemy", style = "impact", text = tr("Удар по выбранной цели") },
}

local function part(parent, name, size, cf, color, shape, material)
	local object = Instance.new("Part")
	object.Name = name
	object.Anchored = true
	object.CanCollide = false
	object.Size = size
	object.CFrame = cf
	object.Color = color
	object.Shape = shape or Enum.PartType.Block
	object.Material = material or Enum.Material.Neon
	object.Parent = parent
	return object
end

function AbilityPreview.mount(view, stageLabel, heroId, hero, skill, timeline)
	local effect = effects[skill.kind] or effects.Strike
	local storm = heroId=="storm_duelist" and require(script.Parent:WaitForChild("StormEffects"))
	local stormData = storm and require(script.Parent:WaitForChild("StormEffectData"))
	local chargedPreview = (storm or heroId=="iron_warden") and skill.kind == "ChargeNextAttack"
	local selfEffect = effect.target == "self" and not chargedPreview
	local iron = heroId == "iron_warden" and require(script.Parent:WaitForChild("WardenSigils"))
	local ironData = iron and require(script.Parent:WaitForChild("WardenSigilData"))
	local layout = skill.allyWard and stageData.Relief or selfEffect and stageData.Solo or skill.kind == "ParryStrike" and stageData.Counter or storm and skill.kind=="DamageAll" and stormData.Preview or (iron or heroId == "undead_king") and skill.sceneTime and stageData.Court or stageData.Duel
	-- Один раз переносим всю миниатюру к текущему ракурсу. Далеко от камеры
	-- зала движущиеся фигуры иногда пропадали, хотя помост оставался виден.
	local mainCamera = workspace.CurrentCamera
	local offset = mainCamera and mainCamera.CFrame * stageData.Anchor or Vector3.zero
	layout = table.clone(layout)
	layout.Focus += offset
	local world = Instance.new("WorldModel")
	world.Parent = view
	-- Одна группа для всех фигур. При раздельных Humanoid в миниатюре
	-- отдельные цели исчезали во время разряда даже после загрузки мешей.
	local ensemble = Instance.new("Model")
	ensemble.Name = "PreviewEnsemble"
	local controller = Instance.new("Humanoid")
	controller.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	controller.RequiresNeck = false
	controller.BreakJointsOnDeath = false
	controller.Parent = ensemble
	if activeStage and activeStage.Parent then
		ensemble:SetAttribute("DirectPreview", true)
		ensemble.Parent = view
	else
		activeStage = view
		ensemble.Parent = world
	end
	view.Ambient = Color3.fromRGB(195, 182, 211)
	view.LightColor = Color3.fromRGB(255, 225, 230)
	view.LightDirection = Vector3.new(-1, -1, -2)
	local camera = Instance.new("Camera")
	camera.FieldOfView = stageData.Fov
	local homeCamera
	local homeLight = view.LightColor
	local guiService = game:GetService("GuiService")
	local function frameStage()
		local size = view.AbsoluteSize
		local aspect = math.max(stageData.MinAspect, size.X / math.max(size.Y, 1))
		local depth = math.max(layout.Height, layout.Width / aspect) / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
		local axis = Vector3.new(0, math.sin(stageData.Tilt), math.cos(stageData.Tilt))
		homeCamera = CFrame.lookAt(layout.Focus + axis * depth, layout.Focus)
		camera.CFrame = homeCamera
		camera.Focus = CFrame.new(layout.Focus)
	end
	frameStage()
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(frameStage)
	camera.Parent = view
	view.CurrentCamera = camera
	local accent = HeroVisual.schoolColor(skill.damageType or hero.attackType, Color3.fromRGB(237, 177, 215))
	local skinModule = script.Parent:FindFirstChild("Skin_" .. heroId)
	local skin = skinModule and require(skinModule)
	local stone = stageData.Stone:Lerp(skin and skin.Base or accent, stageData.Tint)
	local rim = stageData.Rim:Lerp(skin and skin.Accent or accent, stageData.RimTint)
	local function disc(name, center, top, depth, width, tint, material)
		local cf = CFrame.new(center.X, offset.Y + top - depth / 2, center.Z) * CFrame.Angles(0, 0, math.pi / 2)
		return part(world, name, Vector3.new(depth, width, width), cf, tint, Enum.PartType.Cylinder, material)
	end
	local lip = stageData.Lip
	disc("Plinth", layout.Focus, -lip, stageData.Thickness, layout.Diameter, stone, Enum.Material.Slate)
	disc("Inlay", layout.Focus, 0, lip, layout.Diameter, rim, Enum.Material.Metal)
	disc("TrainingFloor", layout.Focus, lip / 2, lip, layout.Diameter - stageData.Inset, stone, Enum.Material.Slate)
	local function footing(center)
		disc("FootRing", center, lip, lip, stageData.Footing, rim, Enum.Material.Metal)
		disc("Footing", center, lip * 1.25, lip, stageData.Footing - stageData.Inset,
			stone:Lerp(rim, stageData.PadTint), Enum.Material.Slate)
	end

	local allied = effect.target == "allies"
	local origin = offset + Vector3.new(selfEffect and 0 or -5.5, 3.2, 1)
	local casterHome = CFrame.lookAt(origin, origin + (selfEffect and stageData.SoloFacing or stageData.DuelFacing))
	footing(origin)
	local caster = HeroVisual.create(heroId, hero.attackType, casterHome, 1, false)
	caster:SetAttribute("Skill1Kind",hero.skills[1].kind)
	caster:SetAttribute("Skill2Kind",hero.skills[2].kind)
	caster.Name = "PreviewCaster"
	caster.Parent = ensemble
	local casterActor = { model = caster, home = casterHome }
	local relief
	if skill.allyWard then
		local spot = offset + layout.Ally
		footing(spot)
		relief = HeroVisual.create("lotus_healer", "Magical", CFrame.lookAt(spot, spot + stageData.SoloFacing), 1, false)
		relief.Name = "PracticeAlly"
		relief.Parent = ensemble
	end
	local targets = {}
	local function addTarget(x, z)
		local home = CFrame.lookAt(offset + Vector3.new(x, 3.2, z), casterHome.Position)
		footing(home.Position)
		local other = allied and "lotus_healer" or "iron_warden"
		if storm then
			other = ({"iron_warden","ash_hunter","lotus_healer"})[#targets+1]
		elseif iron then
			other = #targets > 0 and "storm_duelist" or allied and "lotus_healer" or "ash_hunter"
		end
		local model = HeroVisual.create(other, other=="lotus_healer" and "Magical" or "Physical", home, 1, false)
		model.Name = allied and "PracticeAlly" or "PracticeOpponent"
		model.Parent = ensemble
		local actor = { model = model, home = home }
		table.insert(targets, actor)
	end
	if storm and skill.kind=="DamageAll" then
		for _,spot in stormData.Preview.Spots do addTarget(spot[1],spot[2]) end
	elseif not selfEffect then
		addTarget(5.2, 1)
		if allied or effect.target == "enemies" then addTarget(1.7, -3.6) end
	end
	if allied or selfEffect or skill.kind == "DrainStrike" then table.insert(targets, casterActor) end

	local castingHand
	for _, target in targets do
		target.heal = effect.style == "heal" and (skill.kind ~= "DrainStrike" or target == casterActor)
		local hue = target.heal and Color3.fromRGB(155, 244, 187)
			or effect.style == "mana" and Color3.fromRGB(112, 176, 255) or accent
		target.flash = part(world, "AbilityEffect", Vector3.one, target.home, hue, Enum.PartType.Block, Enum.Material.Glass)
		target.flash.Transparency = 1
	end
	local castGlow = part(world, "CastGlow", Vector3.one, casterHome, accent, Enum.PartType.Block, Enum.Material.Glass)
	castGlow.Transparency = 1
	local windup = skill.sceneTime or PreviewConfig.SkillTiming.ImpactByKind[skill.kind] or PreviewConfig.SkillTiming.DefaultImpact
	local castDuration=skill.sceneTime or (windup==0 and PreviewConfig.SkillTiming.InstantDuration or math.max(PreviewConfig.SkillTiming.MinDuration,windup/AttackTiming.ImpactFraction))
	local periodic = skill.kind == "HealOverTime"
	local teamHealing = periodic or skill.kind == "HealTeam"
	local lotusHeal = heroId == "lotus_healer" and teamHealing
	local lotusWard = heroId == "lotus_healer" and skill.kind == "ShieldTeam"
	local lotusPulseKind = lotusWard and "LotusWard" or skill.kind
	local reaperSkill = heroId == "soul_reaper" and not skill.sceneTime
	local wandererStrike = heroId == "pale_wanderer" and (skill.kind == "DrainStrike" or skill.kind == "ManaBurn")
	local voidSkill = heroId == "void_binder" and not skill.sceneTime
	local winter = heroId == "undead_king" and require(script.Parent:WaitForChild("FrostTribute"))
	local effectCleanups = {}
	local function clearTimedEffects()
		for _, stop in effectCleanups do stop() end
		table.clear(effectCleanups)
	end
	local chargeAttribute = skill.kind == "ChargeNextAttack" and (heroId == "storm_duelist" and "StormBladeCharged"
		or heroId == "ash_hunter" and "AshBowCharged")
	local wandererAstral = heroId == "pale_wanderer" and skill.kind == "Astral"
	local guardianUltimate = heroId == "mahoraga" and skill == hero.ult
	local guardianCounter = heroId == "mahoraga" and skill.kind == "ParryStrike"
	local guardianShield = skill.kind == "AdaptiveShield"
	local ward = PreviewConfig.GuardianWardVisual
	local prelude = guardianCounter and (ward.PreviewBlock + math.min(ward.PreviewReply,skill.parryWindow)) or 0
	local charges = guardianShield and skill.perStack > 0 and ward.PreviewCharges or 0
	local shieldLabel
	if guardianShield then
		local fraction = skill.maxHp + charges*skill.perStack
		shieldLabel = ((charges>0 and (tr("%d зарядов · ")):format(charges) or "") .. (tr("Щит %.1f%% ХП")):format(fraction*100)):gsub("%.",",")
	end
	local ironKind = iron and ({ShieldTeam="IronWard", ChargeNextAttack="WarMarch", DisarmStrike="IronSeal", DisarmAll="IronVerdict"})[skill.kind]
	local activeTime = storm and chargedPreview and stormData.ChargeTime or ironKind and (ironKind=="WarMarch" and ironData.PreviewCharge or skill.duration or ironData.WardTime)
		or winter and skill.kind == "DisarmStrike" and skill.duration or wandererAstral and PreviewConfig.Astral.Duration
		or (relief or guardianShield) and ward.Lifetime or guardianUltimate and PreviewConfig.Adaptation.UltFullDuration or periodic and (skill.duration or 4) or 1.15
	local tickCount = periodic and math.max(1, math.floor(activeTime / (skill.tickInterval or 1))) or 1
	local tickSpacing = periodic and activeTime / tickCount or 0
	local period = prelude + windup + (voidSkill and skill.kind == "DisarmStrike" and skill.duration or activeTime) + 1.1
	local action = skill.sceneTime and "Cutscene" or (skill == hero.skills[2] and "Skill2" or "Skill1")
	local clearUltimate
	local shownCycle, releasedCycle = -1,-1
	local healingCycle, shownTick = -1, 0
	local shownStrike = -1
	local elapsed = 0
	local screen = view:FindFirstAncestorOfClass("ScreenGui")
	local chargeStep, parryStep = 0, 0
	local ready = false
	local firstPose, waiting = nil, os.clock()
	local function assembled()
		if not caster:GetAttribute("MeshSize") or (relief and not relief:GetAttribute("MeshSize")) then return false end
		for _, actor in targets do
			if not actor.model:GetAttribute("MeshSize") then return false end
		end
		return true
	end
	local function draw()
		if not ready then
			if timeline then timeline.Size = UDim2.fromScale(0,1) end
			elapsed = 0
			local now = os.clock()
			if not assembled() then
				stageLabel.Text = now - waiting < stageData.LoadTimeout and tr("Загружаем героев…") or tr("Герои не загрузились. Нажмите «Повторить»")
				view.ImageTransparency = 1
				return
			end
			firstPose = firstPose or now
			local blend = math.min(1, (now - firstPose) / stageData.Reveal)
			view.ImageTransparency = 1 - blend * blend * (3 - 2 * blend)
			stageLabel.Text = ""
			if blend < 1 then return end
			ready = true
		end
		local playhead = elapsed % period
		local t = playhead - prelude
		local cycle = math.floor(elapsed / period)
		if cycle ~= shownCycle and caster:GetAttribute("MeshSize") then
			clearTimedEffects()
			shownCycle = cycle
			chargeStep = 0
			if guardianCounter then
				parryStep = 0
				HeroVisual.playAction(targets[1].model,"Attack",ward.PreviewBlock+ward.PreviewRecovery,{
					sequence=cycle,timelinePreview=true,impactIn=ward.PreviewBlock,serverTime=workspace:GetServerTimeNow()-playhead})
				HeroVisual.playAction(caster,"BlockPressed",prelude,{sequence=cycle,timelinePreview=true,
					impactIn=ward.PreviewBlock,serverTime=workspace:GetServerTimeNow()-playhead})
			else
				HeroVisual.playAction(caster,action,castDuration,{sequence=cycle,kind=skill.kind,timelinePreview=true,impactIn=windup,releaseIn=castDuration*AttackTiming.ReleaseFraction,serverTime=workspace:GetServerTimeNow()-t})
			end
			if wandererAstral then
				local start = workspace:GetServerTimeNow() - t + windup
				caster:SetAttribute("AstralStartedAt", start)
				caster:SetAttribute("AstralEndsAt", start + activeTime)
			end
			if lotusHeal or lotusWard then UltimateEffects.lotusCast(world, caster, skill.kind, windup, t, cycle) end
			if reaperSkill and targets[1] then
				UltimateEffects.reaperSkill(world, caster, targets[1].model.PrimaryPart, skill.kind, windup, t, cycle)
			end
			if skill.sceneTime then
				if clearUltimate then clearUltimate() end
				clearUltimate = UltimateEffects.play(heroId, world, caster, skill.sceneTime, t,
					targets[1] and targets[1].model.PrimaryPart, nil, cycle)
			end
		end
 		local releaseAt=castDuration*AttackTiming.ReleaseFraction
		if heroId=="ash_hunter" and not skill.sceneTime and skill.delivery=="Projectile" and shownCycle==cycle
			and releasedCycle~=cycle and t>=releaseAt and t<windup and targets[1] then
			releasedCycle=cycle
			HeroVisual.releaseAction(caster,targets[1].model.PrimaryPart,
				{sequence=cycle,serverTime=workspace:GetServerTimeNow()-(t-releaseAt),flightDuration=windup-releaseAt,arcHeight=skill.kind=="DamageAll" and 6 or 0},world)
		end
		local effectTime = t - windup
		if storm then
			local data = stormData.Preview
			local contactAt = chargedPreview and activeTime + AttackTiming.MaxDuration * AttackTiming.ImpactFraction or 0
			local since = effectTime - contactAt
			local light = math.clamp(1 - math.abs(since) / (since < 0 and stageData.Advance or data.Fade), 0, 1)
			local steady = guiService.ReducedMotionEnabled
			view.LightColor = homeLight:Lerp(data.Light,steady and 0 or data.LightMix * light)
			-- Один мягкий перевод взгляда с героя на цели. К концу цикла камера точно в исходной точке.
			local beat = math.sin(math.pi * t / period)^2
			local drift = math.sin(2 * math.pi * t / period) * beat
			camera.CFrame = steady and homeCamera or homeCamera * CFrame.new(
				-data.Pan * drift, skill.sceneTime and data.Lift * beat or 0, -data.Push * beat)
		end
		if guardianShield and effectTime >= 0 and shownStrike ~= cycle then
			shownStrike = cycle
			table.insert(effectCleanups,UltimateEffects.guardianWard(world,caster,effectTime))
		end
		if guardianCounter and shownCycle == cycle and targets[1] then
			local target = targets[1].model.PrimaryPart
			local sinceBlock = playhead - ward.PreviewBlock
			local approach = math.clamp(1 - math.abs(sinceBlock)/(sinceBlock < 0 and ward.PreviewBlock or ward.PreviewRecovery),0,1)
			local steady = guiService.ReducedMotionEnabled
			local shift = math.sin(math.pi * math.min(1,playhead/(prelude+windup+ward.PreviewRecovery)))^2
			camera.CFrame = steady and homeCamera or homeCamera*CFrame.new(0,0,-ward.PreviewPush*shift)
			targets[1].model:PivotTo(targets[1].home - Vector3.xAxis *
				(steady and 0 or ward.PreviewApproach*approach*approach*(3-2*approach)))
			if sinceBlock>=0 and parryStep==0 then
				parryStep=1
				table.insert(effectCleanups,UltimateEffects.guardianWard(world,caster,sinceBlock,target))
			end
			if t>=0 and parryStep==1 then
				parryStep=2
				HeroVisual.playAction(caster,action,castDuration,{sequence=cycle,kind=skill.kind,timelinePreview=true,
					impactIn=windup,releaseIn=releaseAt,serverTime=workspace:GetServerTimeNow()-t})
			end
			if t >= releaseAt and t < windup and releasedCycle ~= cycle then
				releasedCycle = cycle
				UltimateEffects.guardianCounterRelease(world, caster, target, {
					sequence = cycle, serverTime = workspace:GetServerTimeNow() - (t - releaseAt),
					flightDuration = windup - releaseAt,
				})
			end
			if effectTime >= 0 and shownStrike ~= cycle then
				shownStrike = cycle
				if not steady then
					HeroVisual.reactToHit(targets[1].model,caster.PrimaryPart.Position,PreviewConfig.BattlePresentation.HitReaction.HeavyHealthFraction,effectTime)
				end
				if relief then
					table.insert(effectCleanups, UltimateEffects.guardianWard(world,relief,effectTime,nil,caster))
				end
				UltimateEffects.guardianCounterImpact(world, caster, target, {
					sequence = cycle, serverTime = workspace:GetServerTimeNow() - effectTime, damage = 1,
				})
			end
		end
		if guardianUltimate and effectTime >= 0 and effectTime < activeTime and shownCycle == cycle and shownStrike ~= cycle then
			shownStrike = cycle
			UltimateEffects.syncGuardianSeal(caster, workspace:GetServerTimeNow() - effectTime + activeTime)
		end
		if chargeAttribute then
			local charged = effectTime >= 0 and effectTime < activeTime
			if caster:GetAttribute(chargeAttribute) ~= charged then
				caster:SetAttribute(chargeAttribute, charged)
			end
		end
		if wandererStrike and effectTime >= 0 and shownCycle == cycle and shownStrike ~= cycle and targets[1] then
			shownStrike = cycle
			UltimateEffects.wandererImpact(world, caster, targets[1].model.PrimaryPart, skill.kind, {
				damage = 1, healed = skill.kind == "DrainStrike" and 1 or 0, manaBurned = skill.kind == "ManaBurn" and 1 or 0,
				serverTime = workspace:GetServerTimeNow() - effectTime,
			})
		end
		if voidSkill and effectTime >= 0 and shownCycle == cycle and shownStrike ~= cycle then
			shownStrike = cycle
			for _, target in targets do
				UltimateEffects.voidImpact(world, caster.PrimaryPart, target.model.PrimaryPart,
					skill.kind == "ShieldTeam" and "VoidWard" or skill.kind,
					{disarmFor=skill.duration,manaBurned=1,serverTime=workspace:GetServerTimeNow()-effectTime})
			end
		end
		if (teamHealing or lotusWard) and effectTime >= 0 and shownCycle == cycle then
			if healingCycle ~= cycle then healingCycle, shownTick = cycle, 0 end
			local tick = periodic and math.min(tickCount, math.floor(effectTime / tickSpacing)) or 1
			if tick > shownTick then
				shownTick = tick
				for _, target in targets do
					UltimateEffects.lotusPulse(world, target.model.PrimaryPart, lotusPulseKind, effectTime - tick * tickSpacing)
				end
			end
		end
		local active = effectTime >= 0 and effectTime < activeTime
		local impact = active and math.sin(math.pi * math.clamp(effectTime / activeTime, 0, 1)) or 0
		local melee = not storm and not chargedPreview and heroId~="ash_hunter" and heroId~="undead_king" and not (reaperSkill or voidSkill) and not selfEffect and not allied and effect.target ~= "enemies" and not skill.sceneTime
		melee = melee and not guardianCounter
		local advance = math.min(stageData.Advance, windup)
		local amount = melee and advance > 0 and math.max(0, 1 - math.abs(effectTime) /
			(effectTime < 0 and advance or stageData.Return)) or 0
		local lunge = amount * amount * (3 - 2 * amount)
		if storm and effectTime>=0 and shownCycle==cycle and shownStrike~=cycle then
			shownStrike=cycle
			if chargedPreview then
				table.insert(effectCleanups,storm.charge(world,caster.PrimaryPart,effectTime,activeTime))
			else
				for i,target in targets do
					table.insert(effectCleanups,storm.impact(world,caster.PrimaryPart,target.model.PrimaryPart,
						skill.sceneTime and "Tempest" or skill.kind,effectTime,i))
				end
			end
		end
		if ironKind and effectTime >= 0 and shownCycle == cycle and shownStrike ~= cycle then
			shownStrike = cycle
			for _, target in chargedPreview and {casterActor} or targets do
				table.insert(effectCleanups,iron.play(world,target.model.PrimaryPart,ironKind,effectTime,activeTime))
			end
		end
		if winter and effectTime >= 0 and shownCycle == cycle and shownStrike ~= cycle then
			shownStrike = cycle
			for _, target in targets do
				local root = target.model.PrimaryPart
				if skill.kind == "DisarmStrike" then
					table.insert(effectCleanups, winter.bind(world, root, skill.duration, effectTime))
				elseif skill.kind == "DrainStrike" then
					if target ~= casterActor then
						table.insert(effectCleanups, winter.tribute(world, caster.PrimaryPart, root, effectTime))
					end
				else
					table.insert(effectCleanups, winter.crown(world, root, allied and "WinterWard" or "WinterShatter", nil, effectTime))
				end
			end
		end
		if chargedPreview then
			local age = effectTime-activeTime
			local span = AttackTiming.MaxDuration
			local contact = span*AttackTiming.ImpactFraction
			local release = span*AttackTiming.ReleaseFraction
			local target = targets[1].model
			local function strike(kind,offset)
				local stop = require(script.Parent:WaitForChild("StrikeEffects")).handle(world,caster,{
					type=kind,sequence=cycle,charged=true,timeline=true,flightDuration=contact-release,
					serverTime=workspace:GetServerTimeNow()-(age-offset),
				},target)
				if stop then table.insert(effectCleanups,stop) end
			end
			impact = 0
			if age>=0 and chargeStep==0 then
				chargeStep=1
				HeroVisual.playAction(caster,"Attack",span,{sequence=cycle,timelinePreview=true,impactIn=contact,
					releaseIn=release,serverTime=workspace:GetServerTimeNow()-age})
			end
			if age>=release and chargeStep==1 then
				chargeStep=2
				strike("AttackRelease",release)
			end
			if age>=contact then
				if chargeStep==2 then
					chargeStep=3
					strike("Attack",contact)
				end
				impact = math.sin(math.pi*math.clamp((age-contact)/stageData.Return,0,1))
			end
		end
		local fade = effect.style == "astral" and not wandererAstral and impact * .68 or 0
		castGlow.Transparency = not storm and not ironKind and not winter and not skill.sceneTime and not (lotusHeal or lotusWard or reaperSkill or guardianCounter or guardianShield) and t < windup and .76 - .36 * (t / math.max(.001,windup)) or 1
		castGlow.Size = stageData.Sigil * (stageData.WindupSize + math.min(t / math.max(.001,windup), 1) * stageData.WindupGain)
		caster:PivotTo(casterHome + Vector3.new(lunge * stageData.Lunge, 0, 0))
		caster:SetAttribute("PreviewFade",fade)
		HeroVisual.poseAdaptive(caster,elapsed,guardianShield and charges/PreviewConfig.Adaptation.MaxStacks
			or guardianUltimate and (active and 1 or 0) or impact)
		if relief then HeroVisual.poseAdaptive(relief,elapsed,0) end
		if castGlow.Transparency < 1 then
			if not castingHand or not castingHand.Parent then
				castingHand = caster:FindFirstChild(heroId == "ash_hunter" and "LeftHand" or "RightHand", true)
			end
			castGlow.CFrame = (castingHand or caster.PrimaryPart).CFrame*CFrame.new(stageData.GlowOffset)*CFrame.Angles(t,t,t)
		end
		if effect.style == "astral" and not caster:GetAttribute("MeshPreview") then
			for _, limb in caster:GetChildren() do
				if limb:IsA("BasePart") then limb.Transparency = fade end
			end
		end
		for _, target in targets do
			if target.model ~= caster then HeroVisual.poseAdaptive(target.model,elapsed,0) end
			local flash = target.flash
			
			local shield = effect.style == "shield"
			local heal = target.heal
			flash.Transparency = active and not storm and not ironKind and not winter and not (teamHealing or lotusWard or reaperSkill or wandererAstral or wandererStrike or voidSkill or guardianUltimate or guardianCounter or guardianShield) and (shield and .86 - .26 * impact or 1 - .72 * impact) or 1
			flash.CFrame = CFrame.new(target.home.Position + Vector3.new(0, heal and impact * stageData.HealRise or 0, 0))*CFrame.Angles(0,elapsed,shield and 0 or math.pi/4)
			flash.Size = shield and stageData.Barrier or stageData.Sigil * (stageData.FlashSize + stageData.FlashGain * impact)
			if target ~= casterActor and not allied and not (reaperSkill or voidSkill or guardianCounter) then
				target.model:PivotTo(target.home + Vector3.new(impact * .42, 0, -impact * .15))
			end
		end
		local stage = guardianCounter and playhead < ward.PreviewBlock and tr("Входящий удар")
			or guardianCounter and t < 0 and tr("Удар отражён")
			or t < windup and (skill.sceneTime and tr("Подготовка ультимейта") or guardianCounter and tr("Ответ") or tr("Подготовка навыка"))
			or relief and active and (tr("Щит союзника · %.0f%% макс. ХП")):format(skill.allyWard*100)
			or guardianShield and shieldLabel
			or guardianUltimate and (active and (hero.attackType == "Spiritual" and tr("Иммунитет к магии и духовному урону")
				or tr("Полная адаптация, кроме чистого урона")) or tr("Защита завершилась"))
			or chargedPreview and not active and tr("Усиленная атака")
			or ironKind and not active and (ironKind=="IronWard" and tr("Щиты наложены") or tr("Разоружение завершилось"))
			or wandererAstral and not active and tr("Возвращение из астрала")
			or effect.text
		if stageLabel.Text ~= stage then stageLabel.Text = stage end
		if timeline then timeline.Size = UDim2.fromScale(playhead / period, 1) end
	end
	local connection = RunService.RenderStepped:Connect(function(dt)
		if screen and not screen.Enabled then return end
		elapsed += dt
		draw()
	end)
	view.Destroying:Once(function()
		connection:Disconnect()
		if activeStage == view then activeStage = nil end
		clearTimedEffects()
		HeroVisual.cancelAction(caster)
		if guardianCounter then HeroVisual.cancelAction(targets[1].model) end
		UltimateEffects.cancelLotusCast(caster)
		UltimateEffects.cancelReaperSkill(caster)
		UltimateEffects.clearGuardianCounter(caster)
		if clearUltimate then clearUltimate() end
	end)
	draw()
	return function()
		if not ready and os.clock() - waiting >= stageData.LoadTimeout then
			waiting = os.clock()
			local function retry(model)
				if not model:GetAttribute("MeshSize") then
					HeroVisual.attachMesh(model, model:GetAttribute("HeroId"))
				end
			end
			retry(caster)
			if relief then retry(relief) end
			for _, actor in targets do
				if actor ~= casterActor then retry(actor.model) end
			end
		end
		UltimateEffects.cancelLotusCast(caster)
		UltimateEffects.cancelReaperSkill(caster)
		UltimateEffects.clearGuardianCounter(caster)
		if guardianUltimate then UltimateEffects.syncGuardianSeal(caster, nil) end
		clearTimedEffects()
		elapsed = 0
		shownCycle, releasedCycle = -1,-1
		healingCycle, shownTick = -1,0
		shownStrike = -1
		draw()
	end
end

return AbilityPreview