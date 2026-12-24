-- Ульты-кастсцены. Во время сцены кастер оглушён и неуязвим, эффект применяется после её конца.
-- Клиент по событию "Cutscene" проигрывает камеру/анимацию (длительность = ult.sceneTime).
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local DamageService = require(script.Parent.DamageService)

local CutsceneService = {}

local effects = {}

local function disarmTarget(caster, match, now, target)
	if target and target.team ~= caster.team and target:IsTargetable(now) then
		return target
	end
	return match:PickTarget(caster, now)
end

local function reservedByAlly(caster, match, enemy)
	for _, ally in match.byTeam[caster.team] do
		if ally ~= caster and ally.pendingDisarmTarget == enemy then return true end
	end
	return false
end

-- Долгое разоружение выгоднее потратить на опасного врага, который переживёт каст.
local function botDisarmTarget(caster, match, now)
	local best, score = nil, 0
	for _, enemy in match.units do
		if enemy.team == caster.team or reservedByAlly(caster, match, enemy) then continue end
		if enemy:IsTargetable(now) and not enemy:HasStatus("Disarmed", now) then
			local weight = math.min(1, enemy.hp / enemy.maxHp / Config.BotAI.DisarmFullWeightHp)
			local value = enemy.attackDamage / enemy.attackInterval * weight
			if value > score then best, score = enemy, value end
		end
	end
	return best
end

-- При потере цели за время сцены бот заново проверяет доступность контроля.
function effects.DisarmSingle(caster, match, now, ult, target)
	caster.pendingDisarmTarget = nil
	if caster.isBot then
		if not target:IsTargetable(now) or target:HasStatus("Disarmed", now) then
			target = botDisarmTarget(caster, match, now)
		end
	else
		target = disarmTarget(caster, match, now, target)
	end
	if target then
		local dealt
		if ult.multiplier then
			local hit = {source=caster,target=target,tag="ult",now=now,skillId=ult.id,
				amount=caster.attackDamage*ult.multiplier,damageType=ult.damageType or caster.def.attackType}
			dealt = DamageService.Apply(hit)
			if not target.alive or hit.immune then return end
		end
		local duration = Config.DisarmDuration(ult, #match:AliveEnemies(caster.team))
		target:AddStatus("Disarmed", now + duration)
		match:Emit({ type = "DisarmApplied", damage=dealt, disarmFor=duration, caster = caster.id, target = target.id, ult = ult.id,
			serverTime = workspace:GetServerTimeNow() })
	end
end

function effects.DisarmAll(caster, match, now, ult)
	local recipients = {}
	for _, enemy in match:AliveEnemies(caster.team) do
		enemy:AddStatus("Disarmed", now + ult.duration)
		table.insert(recipients,enemy.id)
	end
	if caster.heroId == "iron_warden" and #recipients > 0 then
		match:Emit({type="IronVerdict", caster=caster.id, recipients=recipients,
			disarmFor=ult.duration, serverTime=workspace:GetServerTimeNow()})
	end
end

function effects.DamageAll(caster, match, now, ult)
	local enemies = match:AliveEnemies(caster.team)
	if caster.heroId == "undead_king" and #enemies > 0 then
		local recipients = {}
		for i, enemy in enemies do recipients[i] = enemy.id end
		match:Emit({type="WinterShatter", caster=caster.id, recipients=recipients, serverTime=workspace:GetServerTimeNow()})
	end
	local stormHits = caster.heroId == "storm_duelist" and {} or nil
	local amount = Config.VolleyAmount(ult, #enemies)
	for _, enemy in enemies do
		local hit = {
			source = caster,
			target = enemy,
			amount = amount,
			damageType = ult.damageType,
			pctMax = ult.pctMax,
			tag = "ult",
			skillId = "ult_" .. caster.heroId,
			now = now,
		}
		local damage = DamageService.Apply(hit)
		if stormHits and (damage>0 or (hit.absorbed or 0)>0) then table.insert(stormHits,enemy.id) end
	end
	if stormHits and #stormHits>0 then
		match:Emit({type="TempestImpact",caster=caster.id,recipients=stormHits,serverTime=workspace:GetServerTimeNow()})
	end
end

function effects.HealAll(caster, match, now, ult)
	for _, ally in match:AliveTeam(caster.team) do
		ally:Heal(ally.maxHp * ult.pctMaxHp, caster)
	end
end

function effects.Custom(caster, match, now, ult)
	if caster.ultRun then
		caster:ultRun(match, now)
	end
end

-- Возвращает true | false, причина
function CutsceneService.Cast(caster, match, now, target)
	local ult = caster.def.ult
	if not ult then
		return false, "no_ult"
	end
	if not caster:CanAct(now) then
		return false, "cannot_act"
	end
	if now < caster.ultReadyAt then
		return false, "cooldown"
	end
	if caster.mana < ult.manaCost then
		return false, "not_enough_mana"
	end

	if ult.kind == "DisarmSingle" then
		if caster.isBot then
			target = botDisarmTarget(caster, match, now)
		else
			target = disarmTarget(caster, match, now, target)
		end
		if not target then return false, "no_target" end
		-- Бот учитывает и союзника-игрока, но игроку выбор цели не ограничиваем.
		caster.pendingDisarmTarget = target
	elseif ult.id == "ashfall" then
		target = disarmTarget(caster, match, now, target)
	end

	caster.stats.ults += 1
	caster.mana -= ult.manaCost
	caster.ultReadyAt = now + ult.cooldown

	local sceneEnd = now + ult.sceneTime
	caster:AddStatus("Stunned", sceneEnd)
	caster:AddStatus("Untargetable", sceneEnd)

	match:Emit({ type = "Cutscene", caster = caster.id, ult = ult.id, duration = ult.sceneTime, target = target and target.id,
		serverTime = workspace:GetServerTimeNow() })
	match:Schedule(sceneEnd, function(t)
		local apply = effects[ult.kind]
		if apply then
			apply(caster, match, t, ult, target)
		end
	end)
	return true
end

return CutsceneService
