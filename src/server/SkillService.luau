-- Две активные способности на каждого героя. Все параметры и балансы берутся из HeroData.
-- Клиент отправляет только свой unitId и номер способности; цель/ресурсы проверяет сервер.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local DamageService = require(script.Parent.DamageService)

local SkillService = {}

local function castDamage(caster, target, now, skill, index, multiplier)
	if not target or not target.alive or target.team == caster.team then return 0 end
	local hit = {
		source = caster, target = target,
		amount = caster.attackDamage * (multiplier or Config.SkillMultiplier(skill)),
		damageType = skill.damageType or caster.def.attackType,
		pctMax = skill.pctMax, pctMana = skill.pctMana,
		tag = "skill", skillId = skill.id or (caster.heroId .. "_skill_" .. index), now = now,
	}
	return DamageService.Apply(hit), hit
end

-- Парирование запоминает нападавшего независимо от выбранной цели автоатак.
function SkillService.ParryTarget(caster, match, now, skill)
	if not caster.lastParryTargetId or not skill or skill.kind ~= "ParryStrike" then return nil end
	local age = now - caster.lastParryAt
	if age < 0 or age > skill.parryWindow then return nil end
	local attacker = match.byId[caster.lastParryTargetId]
	if attacker and attacker.team ~= caster.team and attacker:IsTargetable(now) then
		return attacker, skill.parryWindow - age
	end
	return nil
end

local function prepare(caster, match, now, index)
	if match.ended then return nil, "match_ended" end
	if caster.pendingSkill then return nil,"already_casting" end
	local skill = caster.def.skills and caster.def.skills[index]
	if not skill then return nil, "no_skill" end
	if not caster:CanAct(now) then return nil, "cannot_act" end
	if now < (caster.skillReadyAt[index] or 0) then return nil, "cooldown" end
	if caster.mana < (skill.manaCost or 0) then return nil, "not_enough_mana" end
	local target = caster.target
	if skill.kind == "ParryStrike" then
		target = SkillService.ParryTarget(caster, match, now, skill)
		if not target then return nil, "needs_parry" end
	elseif not target or target.team == caster.team or not target:IsTargetable(now) then
		target = match:PickTarget(caster, now)
	end
	if (skill.kind == "DamageAll" or skill.kind == "Strike" or skill.kind == "DrainStrike" or skill.kind == "DisarmStrike" or skill.kind == "ManaBurn" or skill.kind == "MarkStrike") and not target then
		return nil, "no_target"
	end
	local supported = { ShieldSelf=true, AdaptiveShield=true, ShieldTeam=true, HealTeam=true, HealOverTime=true, Astral=true, DamageAll=true, Strike=true, ParryStrike=true, DrainStrike=true, DisarmStrike=true, ManaBurn=true, MarkStrike=true, ChargeNextAttack=true }
	if not supported[skill.kind] then return nil, "unsupported_skill" end
	if skill.kind == "ChargeNextAttack" and caster.nextAttackMultiplier > 1 and now <= caster.nextAttackExpiresAt then
		return nil, "already_charged"
	end
	caster.mana -= skill.manaCost or 0
	caster.skillReadyAt[index] = now + (skill.cooldown or 10)
	caster.stats.skills = (caster.stats.skills or 0) + 1
	if skill.kind=="ParryStrike" then
		caster.lastParryAt=-math.huge;caster.lastParryTargetId=nil
	end
	local single={Strike=true,ParryStrike=true,DrainStrike=true,DisarmStrike=true,ManaBurn=true,MarkStrike=true}
	return {caster=caster,skill=skill,index=index,target=target,single=single[skill.kind],projectile=skill.delivery=="Projectile"}
end

local function healTeam(cast, match, fraction, tick)
	local caster = cast.caster
	local recipients = {}
	for _, ally in match:AliveTeam(caster.team) do
		ally:Heal(ally.maxHp * fraction, caster)
		table.insert(recipients, ally.id)
	end
	if #recipients > 0 then
		match:Emit({type="HealingPulse", caster=caster.id, index=cast.index, kind=cast.skill.kind,
			sequence=cast.sequence, tick=tick, recipients=recipients, serverTime=workspace:GetServerTimeNow()})
	end
end

local function apply(cast,match,now)
	local caster,skill,index,target=cast.caster,cast.skill,cast.index,cast.target

	if skill.kind == "ShieldSelf" then
		caster:AddShield(caster.maxHp * (skill.maxHp or 0.1))
	elseif skill.kind == "AdaptiveShield" then
		local stacks = caster.adaptation and caster.adaptation:CountActive(now) or 0
		local A = Config.Adaptation
		stacks = Config.SoftBonus(stacks, A.ShieldKnee, A.ShieldSpan)
		cast.shieldGain = caster.maxHp * (skill.maxHp + stacks * skill.perStack + (caster.mods.SpiritShield or 0))
		caster:AddShield(cast.shieldGain)
	elseif skill.kind == "ShieldTeam" then
		local allies = match:AliveTeam(caster.team)
		for _, ally in allies do ally:AddShield(ally.maxHp * (skill.maxHp or 0.08)) end
		-- Сначала прикрываем живых. Если в строю остался один или два
		-- героя, свободные лепестки летят в текущую цель, одним пакетом.
		if skill.sparePetal and #allies < Config.TeamSize then
			if not target or not target:IsTargetable(now) then target = match:PickTarget(caster,now) end
			if target then
				local count = Config.TeamSize - #allies
				cast.target, cast.petals = target, count
				cast.damage = castDamage(caster,target,now,skill,index,count * skill.sparePetal)
			end
		end
		local ward = caster.heroId == "lotus_healer" and "LotusWard" or caster.heroId == "void_binder" and "VoidWard"
			or caster.heroId == "undead_king" and "WinterWard" or caster.heroId == "iron_warden" and "IronWard"
		if ward and #allies > 0 then
			local recipients = {}
			for i, ally in allies do recipients[i] = ally.id end
			match:Emit({type=ward, caster=caster.id, sequence=cast.sequence, recipients=recipients,
				serverTime=workspace:GetServerTimeNow()})
		end
	elseif skill.kind == "HealTeam" then
		healTeam(cast, match, skill.maxHp or 0.1, 1)
	elseif skill.kind == "HealOverTime" then
		local ticks = math.max(1, math.floor((skill.duration or 4) / (skill.tickInterval or 1)))
		local amountPerTick = (skill.maxHp or 0.1) / ticks
		for tick = 1, ticks do
			match:Schedule(now + tick * ((skill.duration or 4) / ticks), function()
				if match.ended then return end
				healTeam(cast, match, amountPerTick, tick)
			end)
		end
	elseif skill.kind == "Astral" then
		caster:EnterAstral(now)
	elseif skill.kind == "DamageAll" or skill.kind == "Strike" then
		local victims = skill.kind == "DamageAll" and match:AliveEnemies(caster.team) or {target}
		-- Число доступных целей фиксируем до первого попадания, чтобы
		-- добивание первого врага не удвоило урон по второму.
		local available = {}
		for _,enemy in victims do
			if enemy:IsTargetable(now) then table.insert(available,enemy) end
		end
		local scale = Config.SkillMultiplier(skill, #available)
		cast.recipients,cast.damage = {},0
		for _,enemy in available do
			local damage,hit = castDamage(caster,enemy,now,skill,index,scale)
			cast.damage += damage
			if damage>0 or (hit and (hit.absorbed or 0)>0) then
				table.insert(cast.recipients,enemy.id)
			end
		end
	elseif skill.kind == "ParryStrike" then
		cast.damage = castDamage(caster, target, now, skill, index)
		-- Сравниваем запас здоровья вместе с уже наложенными щитами в момент попадания.
		if skill.allyWard and cast.damage > 0 then
			local recipient, minimum = nil, math.huge
			for _, ally in match.byTeam[caster.team] do
				if ally ~= caster and ally.alive then
					local reserve = (ally.hp + ally.shield) / ally.maxHp
					if reserve < minimum then
						recipient, minimum = ally, reserve
					end
				end
			end
			if recipient then
				cast.shieldGain = recipient.maxHp * skill.allyWard
				recipient:AddShield(cast.shieldGain)
				cast.recipients = {recipient.id}
			end
		end
	elseif skill.kind == "DrainStrike" then
		local dealt, hit = castDamage(caster, target, now, skill, index)
		local restored = caster:Heal(dealt * (skill.heal or 0.3))
		if caster.heroId == "pale_wanderer" then
			caster.stats.lifeRestored = (caster.stats.lifeRestored or 0) + restored
		end
		cast.healed = restored + (hit and hit.healed or 0)
		cast.damage = dealt
	elseif skill.kind == "DisarmStrike" then
		local dealt, hit = castDamage(caster, target, now, skill, index)
		cast.damage = dealt
		if target.alive and hit and not hit.immune and (dealt>0 or (hit.absorbed or 0)>0) then
			local duration = skill.duration or 2
			target:AddStatus("Disarmed", now + duration)
			cast.disarmFor = duration
		end
	elseif skill.kind == "ManaBurn" then
		local dealt, hit = castDamage(caster, target, now, skill, index)
		cast.manaBurned = hit and hit.manaBurned
		if caster.heroId == "soul_reaper" then
			caster.stats.manaReaped = (caster.stats.manaReaped or 0) + (cast.manaBurned or 0)
		end
		cast.damage = dealt
	elseif skill.kind == "MarkStrike" then
		local dealt, hit = castDamage(caster, target, now, skill, index)
		cast.damage = dealt
		if target.alive and hit and not hit.immune and (dealt>0 or (hit.absorbed or 0)>0) then
			local hits = skill.markHits or 3
			caster.marks[target.id] = { multiplier = skill.markMultiplier or 1.2, hitsRemaining = hits, maxHits = hits,
				expiresAt = now + (skill.markDuration or 12) }
			caster.stats.ashTechniques = (caster.stats.ashTechniques or 0) + 1
		end
	elseif skill.kind == "ChargeNextAttack" then
		caster.nextAttackMultiplier = skill.nextAttackMultiplier or 1.5
		caster.nextAttackExpiresAt = now + (skill.duration or 8)
		caster:AddStatus("ChargedAttack", caster.nextAttackExpiresAt)
	end
	return true
end

-- Synchronous primitive retained for deterministic logic tests.
function SkillService.Cast(caster,match,now,index)
	local cast,reason=prepare(caster,match,now,index)
	if not cast then return false,reason end
	match:Emit({type="SkillCast",caster=caster.id,skill=cast.skill.name,index=index,target=cast.target and cast.target.id})
	apply(cast,match,now)
	return true
end

function SkillService.CancelPending(match,caster,reason)
	local cast=caster.pendingSkill
	if not cast then return false end
	if reason=="action_replaced" and cast.released and cast.projectile then return false end
	caster.pendingSkill=nil
	match:Emit({type="SkillCancelled",caster=caster.id,index=cast.index,target=cast.target and cast.target.id,
		sequence=cast.sequence,reason=reason,serverTime=workspace:GetServerTimeNow()})
	return true
end

function SkillService.ValidatePending(match,caster,now)
	local cast=caster.pendingSkill
	if not cast then return false end
	local reason
	if match.ended then reason="match_ended"
	elseif not (cast.projectile and cast.released) and not caster:CanAct(now) then reason="cannot_act"
	elseif cast.single and (not cast.target.alive or not cast.target:IsTargetable(now)) then reason="target_unavailable" end
	if reason then SkillService.CancelPending(match,caster,reason);return false end
	return true
end

function SkillService.BeginCast(caster,match,now,index,automatic)
	local cast,reason=prepare(caster,match,now,index)
	if not cast then return false,reason end
	local timing=Config.SkillTiming
	local delay=timing.ImpactByKind[cast.skill.kind]
	if delay==nil then delay=timing.DefaultImpact end
	local duration=delay==0 and timing.InstantDuration or math.max(timing.MinDuration,delay/Config.AttackTiming.ImpactFraction)
	caster.skillSequence=(caster.skillSequence or 0)+1
	cast.sequence="skill:"..caster.skillSequence
	cast.releaseAt=now+duration*Config.AttackTiming.ReleaseFraction
	cast.impactAt=now+delay
	cast.duration=duration
	caster.pendingSkill=cast
	match:Emit({type="SkillCast",automatic=automatic,timeline=true,caster=caster.id,skill=cast.skill.name,kind=cast.skill.kind,index=index,
		target=cast.target and cast.target.id,sequence=cast.sequence,duration=duration,projectile=cast.projectile,
		serverTime=workspace:GetServerTimeNow(),releaseIn=cast.releaseAt-now,impactIn=delay})
	local function impact(t)
		if caster.pendingSkill~=cast or not SkillService.ValidatePending(match,caster,t) then return end
		caster.pendingSkill=nil
		apply(cast,match,t)
		match:Emit({type="SkillImpact",timeline=true,caster=caster.id,index=index,kind=cast.skill.kind,
			target=cast.target and cast.target.id,sequence=cast.sequence,serverTime=workspace:GetServerTimeNow(),
			petals=cast.petals,shieldGain=cast.shieldGain,healed=cast.healed,manaBurned=cast.manaBurned,damage=cast.damage,disarmFor=cast.disarmFor,recipients=cast.recipients})
	end
	if delay==0 then impact(now);return true end
	match:Schedule(cast.releaseAt,function(t)
		if caster.pendingSkill~=cast or not SkillService.ValidatePending(match,caster,t) then return end
		cast.released=true
		match:Emit({type="SkillRelease",caster=caster.id,index=index,kind=cast.skill.kind,projectile=cast.projectile,
			target=cast.target and cast.target.id,sequence=cast.sequence,serverTime=workspace:GetServerTimeNow(),flightDuration=math.max(0,cast.impactAt-t)})
	end)
	match:Schedule(cast.impactAt,impact)
	return true
end

return SkillService
