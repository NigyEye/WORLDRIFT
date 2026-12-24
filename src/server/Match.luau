-- Матч: все герои обеих команд, тики, автоатака, отложенные события, победитель.
-- Вызывайте match:Tick(dt) из Heartbeat. Игроки управляют через SetTarget / CastUlt / Buy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Unit = require(script.Parent.Unit)
local AttackService = require(script.Parent.AttackService)
local CutsceneService = require(script.Parent.CutsceneService)
local DamageService = require(script.Parent.DamageService)
local ItemService = require(script.Parent.ItemService)
local SkillService = require(script.Parent.SkillService)

local Match = {}
Match.__index = Match

-- teams = { [1] = { {heroId = "...", aspect = "...", owner = player}, ... }, [2] = { ... } }
function Match.new(teams, opts)
	local self = setmetatable({}, Match)
	self.time = 0
	self.units = {}
	self.byId = {}
	self.byTeam = {}
	self.pending = {}
	self.autoSkills = {}
	self.ended = false
	self.winner = nil
	self.onEvent = opts and opts.onEvent
	self.activity = opts and opts.rated and {} or nil

	for teamId, list in teams do
		self.byTeam[teamId] = {}
		for _, entry in list do
			local unit = Unit.new(entry.heroId, teamId, entry)
			unit.gold = Config.Gold.Start
			unit.goldPerDamage = Config.Gold.PerDamage
			table.insert(self.units, unit)
			table.insert(self.byTeam[teamId], unit)
			self.byId[unit.id] = unit
			if self.activity and unit.owner then
				self.activity[unit.owner] = {lastAt = self.time, warned = false, team = teamId}
			end
		end
	end
	return self
end

function Match:Emit(event)
	-- Accepted replacement actions interrupt a basic windup/projectile. Rejected
	-- actions emit no event and therefore do not consume the pending attack.
	if event.type == "SkillCast" or event.type == "Cutscene" then
		local actor = self.byId[event.caster or event.unit]
		if actor then
			if not event.automatic then self:RecordActivity(actor) end
			AttackService.CancelPending(self,actor,"action_replaced")
			if event.type~="SkillCast" then SkillService.CancelPending(self,actor,"action_replaced") end
		end
	end
	if self.onEvent then
		self.onEvent(event)
	end
end

function Match:RecordActivity(unit)
	local entry = self.activity and unit and self.activity[unit.owner]
	if self.ended or not entry then return end
	entry.lastAt = self.time
	if entry.warned then
		entry.warned = false
		self:Emit({type = "IdleResumed", recipient = unit.owner})
	end
end

function Match:Finish(winner, reason)
	if self.ended then return false end
	self.ended, self.winner, self.finishReason = true, winner, reason
	table.clear(self.pending)
	for _, unit in self.units do
		AttackService.CancelPending(self, unit, "match_ended")
		SkillService.CancelPending(self, unit, "match_ended")
	end
	self:Emit({type = "MatchEnded", winner = winner, reason = reason})
	return true
end

function Match:UpdateActivity()
	if not self.activity or self.ended then return end
	local idleTeams = {}
	for player, entry in self.activity do
		local canStillPlay = false
		for _, unit in self.byTeam[entry.team] do
			if unit.owner == player and unit.alive then
				canStillPlay = true
				break
			end
		end
		if not canStillPlay then
			if entry.warned then
				entry.warned = false
				self:Emit({type = "IdleResumed", recipient = player})
			end
			continue
		end
		local idleFor = self.time - entry.lastAt
		if idleFor >= Config.PlayerActivity.ForfeitAfter then
			idleTeams[entry.team] = true
		elseif idleFor >= Config.PlayerActivity.WarnAfter and not entry.warned then
			entry.warned = true
			self:Emit({type = "IdleWarning", recipient = player, remaining = math.ceil(Config.PlayerActivity.ForfeitAfter - idleFor)})
		end
	end
	if next(idleTeams) then
		local winner
		for team in self.byTeam do
			if not idleTeams[team] then winner = team end
		end
		self:Finish(winner, "idle")
	end
end

function Match:ForfeitPlayer(player)
	if self.ended then return false end
	for _, unit in self.units do
		if unit.owner == player then
			for team in self.byTeam do
				if team ~= unit.team then return self:Finish(team, "disconnect") end
			end
		end
	end
	return false
end

function Match:Schedule(at, fn)
	-- NaN в начале очереди заблокировал бы каждый следующий контакт.
	if type(at) ~= "number" or at ~= at then return end
	-- Внутри одного Heartbeat сначала срабатывает более ранний контакт.
	-- При равном сроке сохраняем порядок постановки, в том числе из колбэков.
	local i = #self.pending
	while i > 0 and self.pending[i].at > at do
		i -= 1
	end
	table.insert(self.pending, i + 1, { at = at, fn = fn })
end

function Match:AliveTeam(team)
	local out = {}
	for _, u in self.byTeam[team] or {} do
		if u.alive then
			table.insert(out, u)
		end
	end
	return out
end

function Match:AliveEnemies(team)
	local out = {}
	for _, u in self.units do
		if u.alive and u.team ~= team then
			table.insert(out, u)
		end
	end
	return out
end

-- Управление игроком -------------------------------------------------------

function Match:SetTarget(unit, enemy)
	if enemy and enemy.alive and enemy.team ~= unit.team then
		if unit.target ~= enemy then self:RecordActivity(unit) end
		unit.target = enemy
		if self.guidedPractice and unit.owner then
			self:Emit({ type = "TargetSelected", unit = unit.id, target = enemy.id })
		end
		return true
	end
	return false
end

function Match:SetSquadTarget(unit, enemy)
	if not unit or not unit.owner or not unit.alive or self.byId[unit.id] ~= unit
		or not enemy or self.byId[enemy.id] ~= enemy or not enemy.alive or enemy.team == unit.team then
		return false
	end
	for _, ally in self.byTeam[unit.team] do
		if ally.alive and ally.owner == unit.owner then
			if ally == unit then self:SetTarget(ally,enemy) else ally.target = enemy end
		end
	end
	return true
end

function Match:CastUlt(unit)
	return CutsceneService.Cast(unit, self, self.time, unit.target)
end

function Match:CastSkill(unit, index)
	return SkillService.BeginCast(unit, self, self.time, index)
end

function Match:SetAutoSkills(player, enabled)
	if self.ended or not self.started or typeof(enabled) ~= "boolean" then return false end
	for _, unit in self.units do
		if unit.owner == player and player and unit.alive then
			self.autoSkills[player] = enabled or nil
			return true
		end
	end
	return false
end

local function tryAuto(match, unit, now)
	if not match.autoSkills[unit.owner] or unit.pendingSkill or unit.pendingAttack
		or now < (unit.autoThinkAt or 0) or not unit:CanAct(now) then return end
	unit.autoThinkAt = now + Config.AutoSkills.ThinkInterval
	local ult = unit.def.ult
	local reserve = ult and math.max(0,(ult.manaCost or 0) - math.max(0,unit.ultReadyAt-now)*Config.Stats.ManaRegenPerSecond) or 0
	for index, skill in unit.def.skills or {} do
		if unit.mana - (skill.manaCost or 0) < reserve then continue end
		if skill.kind == "HealTeam" or skill.kind == "HealOverTime" then
			local injured = false
			for _, ally in match.byTeam[unit.team] do
				if ally.alive and ally.hp < ally.maxHp * Config.AutoSkills.HealBelow then injured = true break end
			end
			if not injured then continue end
		end
		if SkillService.BeginCast(unit, match, now, index, true) then return end
	end
end

function Match:Buy(unit, itemId)
	local ok, result = ItemService.Buy(unit, itemId)
	if ok then self:RecordActivity(unit) end
	return ok, result
end

-- Внутреннее ---------------------------------------------------------------

function Match:PickTarget(unit, now)
	local best, bestHp
	for _, enemy in self:AliveEnemies(unit.team) do
		if enemy:IsTargetable(now) and (not bestHp or enemy.hp < bestHp) then
			best, bestHp = enemy, enemy.hp
		end
	end
	return best
end

function Match:CheckWinner()
	local aliveTeams, last = 0, nil
	for teamId, list in self.byTeam do
		for _, u in list do
			if u.alive then
				aliveTeams += 1
				last = teamId
				break
			end
		end
	end
	if aliveTeams <= 1 then
		self:Finish(if aliveTeams == 1 then last else nil)
	end
end

function Match:Tick(dt)
	if self.ended then
		return
	end
	local previous = self.time
	self.time += dt
	local now = self.time
	self:UpdateActivity()
	if self.ended then return end

	for _,unit in self.units do
		-- Отложенный контакт в конце шага не должен задним числом давать
		-- лечение за секунды, пока цель ещё была невредима.
		unit.passiveHealRoom = math.max(0, unit.maxHp - unit.hp)
		AttackService.ValidatePending(self,unit,now)
		SkillService.ValidatePending(self,unit,now)
	end

	-- Отложенные события (конец кастсцен и т.п.)
	while self.pending[1] and self.pending[1].at <= now do
		local p = table.remove(self.pending, 1)
		p.fn(now)
		-- A callback can synchronously finish this match. Do not start another phase.
		if self.ended then return end
	end

	-- Реген, золото, ауры, хуки Tick
	for _, u in self.units do
		if u.alive then
			u:RefreshGuard(now)
			u.mana = math.min(u.maxMana, u.mana + Config.Stats.ManaRegenPerSecond * dt)
			u.gold += Config.Gold.PerSecond * dt

			local aura = 0
			for _, ally in self.byTeam[u.team] do
				if ally.alive then
					aura += ally.bonus.AuraHpRegen or 0
				end
			end
			u:Regenerate(((u.bonus.HpRegen or 0) + aura) * dt)

			u:Fire("Tick", dt, now, self)
		end
	end

	for _, u in self.units do u.passiveHealRoom = nil end

	-- Внезапная смерть против затягивания
	local sd = Config.SuddenDeath
	if now > sd.StartAt then
		-- Never bill the safe part of a crossing frame. Keep the existing end-of-step rate.
		local activeDt = if previous < sd.StartAt then now - sd.StartAt else dt
		local rate = sd.PctPerSecond * (1 + (now - sd.StartAt) / sd.RampSeconds)
		for _, u in self.units do
			if u.alive then
				DamageService.Apply({
					target = u,
					amount = u.maxHp * rate * activeDt,
					damageType = "Pure",
					tag = "rift",
					now = now,
					flags = { raw = true, noReflect = true, noGold = true },
				})
			end
		end
	end

	-- Автоатака по выбранной цели (или по самой слабой, если цели нет)
	for _, u in self.units do
		if u.alive then
			if not (u.target and u.target.alive) then
				u.target = self:PickTarget(u, now)
			end
			if u.target then
				tryAuto(self,u,now)
				if not u.pendingSkill then AttackService.BeginAttack(self,u,u.target,now) end
			end
		end
	end

	self:CheckWinner()
end

return Match
