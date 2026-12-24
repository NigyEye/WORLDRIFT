-- Тактический противник: выбирает момент ульты и собирает предметы.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local ItemData = require(ReplicatedStorage.Shared.ItemData)

local SkillService = require(script.Parent.SkillService)
local Bot = {}
local AI = Config.BotAI

local function hasItem(unit, itemId)
	return table.find(unit.inventory, itemId) ~= nil
end

local function chooseItem(unit, enemies)
	for _, enemy in enemies do
		if (enemy.heroId == "mahoraga" or (enemy.def.reflect or 0) > 0)
			and not hasItem(unit, "SealBreaker")
		then
			return "SealBreaker"
		end
	end

	if unit.def.role == "Саппорт" and not hasItem(unit, "LifePearl") then
		return "LifePearl"
	end
	if unit.hp / unit.maxHp < AI.BuyHealHp and not hasItem(unit, "VampireFang") then
		return "VampireFang"
	end
	if unit.def.attackType == "Physical" and not hasItem(unit, "Splitter") then
		return "Splitter"
	end
	if unit.def.attackType ~= "Physical" and not hasItem(unit, "EtherBlade") then
		return "EtherBlade"
	end
	return nil
end

local function shouldCastUlt(unit, match, now, enemies, target)
	local ult = unit.def.ult
	if not ult
		or now < AI.UltMinCombatTime
		or now < unit.ultReadyAt
		or unit.mana < ult.manaCost
		or not unit:CanAct(now)
	then
		return false
	end

	local kind = ult.kind
	if kind == "HealAll" then
		for _, ally in match:AliveTeam(unit.team) do
			if ally.hp / ally.maxHp <= AI.UltHealAllyHp then
				return true
			end
		end
	elseif kind == "DamageAll" then
		return #enemies >= AI.UltMinEnemies or (target and target.hp / target.maxHp <= AI.UltDamageTargetHp)
	elseif kind == "DisarmAll" then
		local active = 0
		for _, enemy in enemies do
			if not enemy:HasStatus("Disarmed", now) then
				active += 1
			end
		end
		-- В дуэли и после гибели остальных врагов бережём контроль до добивания.
		return active >= AI.UltMinEnemies or (#enemies == 1 and active == 1 and target
			and target.hp / target.maxHp <= AI.UltSingleTargetHp)
	elseif kind == "DisarmSingle" then
		return target ~= nil and target.hp / target.maxHp <= AI.UltSingleTargetHp
	elseif kind == "Custom" then
		return #enemies > 0 and (unit.hp / unit.maxHp <= AI.UltHealAllyHp or #enemies >= AI.UltMinEnemies)
	end
	return false
end

-- Сначала оцениваем пользу, затем передаём выбор обычной серверной проверке навыков.
local function priority(unit, match, now, target, skill)
	local rank = AI.SkillPriority
	local kind = skill.kind
	if kind == "ParryStrike" then
		if SkillService.ParryTarget(unit, match, now, skill) then
			return rank.Counter
		end
		return 0
	elseif kind == "HealTeam" or kind == "HealOverTime" then
		for _, ally in match.byTeam[unit.team] do
			if ally.alive and ally.hp < ally.maxHp * AI.SkillHealBelow then return rank.Rescue end
		end
		return 0
	elseif kind == "ShieldTeam" then
		for _, ally in match.byTeam[unit.team] do
			if ally.alive and ally.shield <= 0 then return rank.Setup end
		end
		return 0
	elseif kind == "ShieldSelf" or kind == "AdaptiveShield" then
		return unit.shield <= 0 and rank.Setup or 0
	elseif kind == "Astral" then
		return unit.hp < unit.maxHp * AI.EvadeBelow and rank.Rescue or 0
	elseif not target then
		return 0
	elseif kind == "DisarmStrike" then
		return target:HasStatus("Disarmed", now) and 0 or rank.Control
	elseif kind == "ManaBurn" then
		return target.mana > target.maxMana * AI.LowManaFraction and rank.Setup or rank.Damage
	elseif kind == "ChargeNextAttack" or kind == "MarkStrike" then
		return rank.Setup
	end
	return rank.Damage
end

local function trySkill(unit, match, now, target, enemies)
	if now < (unit.botSkillAt or AI.SkillOpening) or unit.pendingAttack or not unit:CanAct(now) then return end
	local ult = unit.def.ult
	local ready = math.max(unit.ultReadyAt, AI.UltMinCombatTime)
	-- Один оставшийся противник с полным здоровьем не требует сейчас
	-- ультимейта для добивания. За время размена восстановится часть маны.
	if #enemies == 1 and ult and target and
		(ult.kind == "DisarmAll" or ult.kind == "DamageAll") and target.hp > target.maxHp * AI.UltSingleTargetHp then
		ready = math.max(ready, now + AI.DuelReserveDelay)
	end
	local reserve = ult and math.max(0, ult.manaCost - math.max(0, ready - now) * Config.Stats.ManaRegenPerSecond) or 0
	-- После ульты копим на массовый удар, пока у противника ещё есть группа.
	-- Иначе дешёвая метка постоянно расходует ману раньше второго навыка.
	local useVolley = #enemies == 1 and now >= AI.DuelAoEAfter
	if useVolley or (now < unit.ultReadyAt and #enemies >= AI.UltMinEnemies) then
		for index, skill in unit.def.skills or {} do
			if skill.kind == "DamageAll" and (not useVolley or skill.shards) and now >= (unit.skillReadyAt[index] or 0)
				and unit.maxMana >= skill.manaCost + reserve then
				if unit.mana >= skill.manaCost + reserve and match:CastSkill(unit, index) then
					unit.botSkillAt = now + (match.guidedPractice and AI.PracticeSpacing or AI.SkillSpacing)
				end
				return
			end
		end
	end
	local best, score = nil, 0
	for index, skill in unit.def.skills or {} do
		if now < (unit.skillReadyAt[index] or 0) or unit.mana - skill.manaCost < reserve then continue end
		local value = priority(unit, match, now, target, skill)
		if value > score then best, score = index, value end
	end
	if best and match:CastSkill(unit, best) then
		unit.botSkillAt = now + (match.guidedPractice and AI.PracticeSpacing or AI.SkillSpacing)
	end
end

-- Первое решение может сделать героя недоступным для второй стороны.
-- Жребий один раз за матч, порядок мест и идентификаторы для клиента сохраняются.
local function turnOrder(match)
	if match.botTurnOrder then return match.botTurnOrder end
	local order = {}
	local function append(team)
		for _, unit in team do
			if unit.isBot then table.insert(order, unit) end
		end
	end
	local a, b = match.byTeam[1], match.byTeam[2]
	if b and Config.Rng:NextNumber() < AI.SecondSideFirstChance then a, b = b, a end
	if a then append(a) end
	if b then append(b) end
	match.botTurnOrder = order
	match.botEnemies = {}
	return order
end

function Bot.Update(match, now)
	if match.ended then return end
	local order = turnOrder(match)
	local enemies = match.botEnemies
	local team
	for _, unit in order do
		if not unit.alive then continue end

		-- Союзники идут подряд. Урон разрешается в Match:Tick, до него список общий.
		if team ~= unit.team then
			team = unit.team
			table.clear(enemies)
			for _, enemy in match.units do
				if enemy.alive and enemy.team ~= team then table.insert(enemies, enemy) end
			end
		end
		local target = unit.target
		if not target or not target.alive or not target:IsTargetable(now) then
			target = match:PickTarget(unit, now)
			unit.target = target
		end

		if now >= unit.botThinkAt then
			unit.botThinkAt = now + AI.ThinkInterval
			if not unit.pendingSkill then
				if shouldCastUlt(unit, match, now, enemies, target) then
					match:CastUlt(unit)
				else
					trySkill(unit, match, now, target, enemies)
				end
			end

			if now >= unit.botBuyAt then
				unit.botBuyAt = now + AI.BuyThinkInterval
				local itemId = chooseItem(unit, enemies)
				if itemId and ItemData.Items[itemId] then
					match:Buy(unit, itemId)
				end
			end
		end
	end
end

return Bot
