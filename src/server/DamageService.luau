-- Единый конвейер урона. Любой урон в игре проходит через Apply.
--
-- ctx: { source?, target, amount, damageType, tag, skillId, now, flags?, pctMax?, pctCurrent?, pctMana? }
-- flags: raw (вторичный урон уже прошёл защиту, без повторных пассивок и процентов), noReflect, noLifesteal, noGold
--
-- Порядок: хуки атакующего -> процентный урон -> хуки цели (множители, сопротивление) ->
-- митигация по типу -> щит -> ХП -> отражение -> лайфстил -> золото -> события.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local DamageService = {}

function DamageService.Apply(ctx)
	local target, source = ctx.target, ctx.source
	if not target.alive or type(ctx.amount) ~= "number" or not (ctx.amount >= 0 and ctx.amount < math.huge) then
		return 0
	end
	-- Неуязвимую цель (астрал, кастсцена) обычный урон не берёт; raw (отражение, разлом) проходит.
	if not (ctx.flags and ctx.flags.raw) and target:HasStatus("Untargetable", ctx.now) then
		return 0
	end
	ctx.flags = ctx.flags or {}
	local flags = ctx.flags
	local now = ctx.now

	local activeMark
	if source and not flags.raw then
		source:Fire("DealDamage", ctx)
		local mark = source.marks and source.marks[target.id]
		if mark then
			if mark.expiresAt > now and mark.hitsRemaining > 0 then
				ctx.amount *= mark.multiplier
				activeMark = mark
			else
				source.marks[target.id] = nil
			end
		end
	end

	local amount = ctx.amount
	local manaBurn = 0

	-- Процентный урон от ХП и маны (с потолком на удар).
	if not flags.raw then
		local extra = 0
		if ctx.pctMax then
			extra += target.maxHp * ctx.pctMax
		end
		if ctx.pctCurrent then
			extra += target.hp * ctx.pctCurrent
		end
		if ctx.pctMana then
			manaBurn = target.mana * math.clamp(ctx.pctMana, 0, 1)
			extra += manaBurn
		end
		local limit = target.maxHp * Config.PercentHpDamageCap
		local fraction = if extra > limit then limit / extra else 1
		manaBurn *= fraction
		amount += math.clamp(extra, 0, limit)
	end

	ctx.mult = 1
	ctx.extraResist = 0
	if not flags.raw and amount > 0 then target:Fire("BeforeDamage", ctx) end

	if ctx.immune then
		ctx.final = 0
		return 0
	end
	local t = ctx.damageType
	local mitigation = flags.raw and 1 or Config.Mitigation(target,t,ctx.extraResist)
	local incoming = math.max(0, amount * math.clamp(ctx.mult,0,Config.BattleCurve.WeaknessLimit) * mitigation)
	local final = incoming
	if incoming <= 0 or not (incoming < math.huge) then ctx.final = 0 return 0 end
	-- Do not consume mana when adaptation or another immunity nullifies the hit.
	if manaBurn > 0 then
		local before = target.mana
		target.mana = math.max(0, target.mana - manaBurn)
		ctx.manaBurned = before - target.mana
	end

	if activeMark then
		activeMark.hitsRemaining -= 1
		if activeMark.hitsRemaining <= 0 then source.marks[target.id] = nil end
	end

	if target.shield > 0 and final > 0 then
		local absorbed = math.min(target.shield, final)
		ctx.absorbed = absorbed
		target.shield -= absorbed
		final -= absorbed
	end

	-- Only damage actually absorbed or suffered can generate secondary effects.
	ctx.overkill = math.max(0, final - target.hp)
	final = math.min(target.hp, final)
	incoming = final + (ctx.absorbed or 0)
	-- Итоги боя отдельно от прогресса. Считаем только потерянное ХП от врагов, включая отражение.
	if source and source.team ~= target.team and final > 0 then
		local loss = math.min(target.hp, final)
		target.resultTaken = (target.resultTaken or 0) + loss
		source.resultDealt = (source.resultDealt or 0) + loss
	end
	target.hp -= final
	if target.hp <= 0 then
		target.hp = 0
		target.alive = false
	end
	ctx.final = final

	-- Отражение (у героя и от предметов). «Разрыв печати» его игнорирует.
	local reflectPct = math.clamp((target.def.reflect or 0) + (target.bonus.Reflect or 0),0,Config.BattleCurve.ReflectionCap)
	if reflectPct > 0 and source and source.alive and not flags.raw and not flags.noReflect and not source.bonus.BreakReflect and incoming > 0 then
		DamageService.Apply({
			source = target,
			target = source,
			amount = incoming * reflectPct,
			damageType = t,
			tag = "reflect",
			now = now,
			flags = { raw = true, noReflect = true, noLifesteal = true, noGold = true },
		})
	end

	-- Лайфстил от предметов (герои с собственным лайфстилом делают это в хуке DealtDamage).
	if source and not flags.raw and not flags.noLifesteal and final > 0 then
		local ls = math.clamp(source.bonus.Lifesteal or 0, 0, Config.Lifesteal.Cap)
		ctx.usedLifesteal = ls
		if ls and ls > 0 then
			ctx.healed = source:Heal(final * ls)
		end
	end

	if source and source.stats and final > 0 and ctx.tag ~= "reflect" then
		source.stats.damage += final
	end

	if source and source.goldPerDamage and not flags.raw and not flags.noGold then
		source.gold += final * source.goldPerDamage
	end

	target:Fire("TookDamage", ctx)
	if source and not flags.raw then
		source:Fire("DealtDamage", ctx)
	end
	if not target.alive then
		target:Fire("Died", ctx)
	end

	return final
end

return DamageService
