-- Автоатака с откатом, парирование (блок), контратака, контр-контратака.
--
-- Обычный контакт пополняет стойку. Парирование расходует один заряд,
-- контратака и ответ стража вычисляются единожды в момент удара.
-- Астрал: удар по цели с предметом «Астральный покров» (или заранее нажатой способностью) уходит в пустоту.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local DamageService = require(script.Parent.DamageService)

local AttackService = {}

local function prepare(attacker, target, now)
	if attacker.pendingSkill then return nil,"casting" end
	if attacker.pendingAttack then return nil, "attack_pending" end
	if not attacker:CanAttack(now) then
		return nil, "cannot_act"
	end
	if now < attacker.nextAttackAt then
		return nil, "cooldown"
	end
	if not target.alive or attacker.team == target.team then
		return nil, "bad_target"
	end
	if not target:IsTargetable(now) then
		return nil, "untargetable"
	end
	local attackMultiplier = 1
	if now <= attacker.nextAttackExpiresAt then
		local curve = Config.BattleCurve
		attackMultiplier = Config.SoftBonus(math.max(0, attacker.nextAttackMultiplier or 1), curve.ChargeKnee, curve.ChargeSpan)
	end
	attacker.nextAttackMultiplier = 1
	attacker.nextAttackExpiresAt = -math.huge
	attacker:RemoveStatus("ChargedAttack")

	attacker.attackCount += 1
	local interval = attacker.attackInterval
	attacker.nextAttackAt = now + interval

	local atk = {
		attacker = attacker,
		target = target,
		now = now,
		damageType = attacker.def.attackType,
		amount = attacker.attackDamage * attackMultiplier,
		skillId = "basic_" .. attacker.heroId,
		projectile = attacker.def.attackDelivery == "Projectile",
		charged = attackMultiplier > 1,
		flags = {}, -- uncounterable, unblockable
	}
	attacker:Fire("AttackStart", atk)
	atk.startedAt, atk.interval = now, interval
	return atk
end

local function resolve(atk, now)
	local attacker, target = atk.attacker, atk.target
	local interval = atk.interval
	atk.now = now

	local result = { ok = true, blocked = false, countered = false, clash = false, damage = 0 }
	local B = Config.Block

	-- Астрал (предмет или способность) уводит удар в пустоту
	if target:TryAstralDodge(now) then
		result.astral = true
		return result
	end

	-- Парирование
	attacker:Fire("AttackContact", atk)
	if not atk.flags.unblockable and target:TryGuard(now, attacker) then
		result.guardBroken = target.guardCharges == 0
		result.guardPose = not target.pendingSkill and not target.pendingAttack
		target.lastParryAt = now
		target.lastParryTargetId = attacker.id
		result.blocked = true
		attacker.nextAttackAt = atk.startedAt + interval * B.BlockedCooldownMult
		target:Fire("Parried", atk)

		local counter = target:GetCounter(atk)
		local counterable = (not atk.flags.uncounterable) or target.bonus.CanCounterUncounterable
		if counter and counterable then
			if attacker:CanCounterCounter() and attacker:TryGuard(now, target, true) then
				result.returnBroken = attacker.guardCharges == 0
				-- Контратака отбита: защита оглушает того, кто контратаковал. Сам атакующий не оглушён.
				result.clash = true
				target:AddStatus("Stunned", now + B.ClashStun)
			else
				result.countered = true
				target.stats.counters += 1
				attacker.nextAttackAt = atk.startedAt + interval * B.CounteredCooldownMult
				result.damage = DamageService.Apply({
					source = target,
					target = attacker,
					amount = target.attackDamage * counter.multiplier,
					damageType = counter.damageType,
					tag = "counter",
					skillId = "counter_" .. target.heroId,
					now = now,
				})
			end
		end
		return result
	end

	-- Обычный удар
	local hit = {
		source = attacker,
		target = target,
		amount = atk.amount,
		damageType = atk.damageType,
		pctMax = (attacker.def.innatePctMax or 0) + (attacker.bonus.PercentHpMax or 0),
		pctCurrent = attacker.bonus.PercentHpCurrent,
		pctMana = attacker.def.innatePctMana,
		tag = "attack",
		skillId = atk.skillId,
		now = now,
		flags = atk.flags,
	}
	local shieldBefore = attacker.shield
	result.damage = DamageService.Apply(hit)
	if result.damage > 0 then
		if attacker.heroId == "storm_duelist" and (atk.charged or atk.stormTechnique) then
			attacker.stats.stormHits = (attacker.stats.stormHits or 0) + 1
		elseif attacker.heroId == "ash_hunter" and atk.charged then
			attacker.stats.ashTechniques = (attacker.stats.ashTechniques or 0) + 1
		end
	end
	if attacker.heroId == "pale_wanderer" then result.healed = hit.healed end
	if attacker.heroId == "void_binder" then
		result.manaBurned = hit.manaBurned
		if (hit.manaBurned or 0) > 0 or attacker.shield > shieldBefore then
			attacker.stats.voidHits = (attacker.stats.voidHits or 0) + 1
		end
	end

	if attacker.bonus.StripAdaptation then
		target:Fire("StripAdaptation", atk.damageType, 1)
	end
	return result
end

-- Immediate resolver remains available for deterministic combat tests/tools.
function AttackService.TryAttack(attacker,target,now)
	local atk,reason = prepare(attacker,target,now)
	if not atk then return {ok=false,reason=reason} end
	return resolve(atk,now)
end

function AttackService.CancelPending(match,attacker,reason)
	local atk = attacker.pendingAttack
	if not atk then return false end
	-- An arrow already released is independent of the caster's next action.
	if reason=="action_replaced" and atk.projectile and atk.released then return false end
	attacker.pendingAttack = nil
	atk.cancelled = true
	match:Emit({type="AttackCancelled",attacker=attacker.id,target=atk.target.id,
		sequence=atk.sequence,reason=reason,serverTime=workspace:GetServerTimeNow()})
	return true
end

function AttackService.ValidatePending(match,attacker,now)
	local atk = attacker.pendingAttack
	if not atk then return false end
	local reason
	if match.ended then reason="match_ended"
	elseif not (atk.projectile and atk.released) and not attacker:CanAttack(now) then reason="cannot_act"
	elseif not atk.target.alive then reason="target_dead"
	elseif not atk.target:IsTargetable(now) then reason="untargetable" end
	if reason then AttackService.CancelPending(match,attacker,reason);return false end
	return true
end

function AttackService.BeginAttack(match,attacker,target,now)
	local atk,reason = prepare(attacker,target,now)
	if not atk then return {ok=false,reason=reason} end
	local timing = Config.AttackTiming
	local duration = math.clamp(atk.interval*timing.DurationFraction,
		math.min(timing.MinDuration,atk.interval),math.min(timing.MaxDuration,atk.interval))
	attacker.attackSequence = (attacker.attackSequence or 0)+1
	atk.sequence = attacker.attackSequence
	atk.duration = duration
	atk.releaseAt = now+duration*timing.ReleaseFraction
	atk.impactAt = now+duration*timing.ImpactFraction
	attacker.pendingAttack = atk
	match:Emit({type="AttackWindup",attacker=attacker.id,target=target.id,sequence=atk.sequence,
		projectile=atk.projectile,charged=atk.charged or atk.piercing,serverTime=workspace:GetServerTimeNow(),
		duration=duration,releaseIn=atk.releaseAt-now,impactIn=atk.impactAt-now})
	match:Schedule(atk.releaseAt,function(t)
		if attacker.pendingAttack~=atk or not AttackService.ValidatePending(match,attacker,t) then return end
		atk.released = true
		match:Emit({type="AttackRelease",attacker=attacker.id,target=target.id,sequence=atk.sequence,
			projectile=atk.projectile,serverTime=workspace:GetServerTimeNow(),flightDuration=math.max(0,atk.impactAt-t)})
	end)
	match:Schedule(atk.impactAt,function(t)
		if attacker.pendingAttack~=atk or not AttackService.ValidatePending(match,attacker,t) then return end
		attacker.pendingAttack = nil
		local result = resolve(atk,t)
		match:Emit({type="Attack",attacker=attacker.id,target=target.id,sequence=atk.sequence,
			piercing=atk.piercing, timeline=true,serverTime=workspace:GetServerTimeNow(),blocked=result.blocked,countered=result.countered,clash=result.clash,astral=result.astral,
			guardBroken=result.guardBroken,guardPose=result.guardPose,returnBroken=result.returnBroken,
			damage=result.damage,healed=result.healed,manaBurned=result.manaBurned,charged=atk.charged})
	end)
	return {ok=true,sequence=atk.sequence,duration=duration}
end

return AttackService
