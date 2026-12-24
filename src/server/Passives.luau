-- Врождённые способности героев. Каждая вешает хуки на Unit.
-- Хуки: DealDamage(ctx) до расчёта у атакующего, BeforeDamage(ctx) у цели,
-- TookDamage(ctx) / DealtDamage(ctx) после, AttackStart(atk), Tick(dt, now, match), StripAdaptation(type, n)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Passives = {}

local function mahoraga(unit)
	local A = Config.Adaptation
	local state = {
		stacks = { Physical = 0, Magical = 0, Spiritual = 0 },
		lastHit = { Physical = -math.huge, Magical = -math.huge, Spiritual = -math.huge },
		lastType = nil,
		fullUntil = {}, -- skillId -> время окончания полной адаптации
		allFullUntil = 0,
	}
	unit.adaptation = state

	-- У каждой школы свой срок памяти. Чтение из снимка не меняет боевое состояние.
	local function expired(school, now)
		return now - state.lastHit[school] > A.DecayTime + (unit.mods.DecayTime or 0)
	end

	function state:CountActive(now)
		local total = 0
		for school, n in self.stacks do
			if n > 0 and not expired(school, now) then total += n end
		end
		return total
	end

	local function cfg()
		return A.Aspects[unit.aspect] or A.Aspects.Damage
	end

	-- Контратака того же типа, что и входящий удар.
	unit.counter = function(self, atk)
		local bonus = cfg().CounterBonus or 1
		local extra = self.mods.CounterMult or 0 -- от дерева резонанса
		local t = atk.damageType
		if t == "Magical" then
			return { damageType = "Magical", multiplier = (A.Counter.Magical + extra) * bonus }
		elseif t == "Physical" then
			return { damageType = "Physical", multiplier = (A.Counter.Physical + extra) * bonus }
		end
		return { damageType = "Pure", multiplier = (A.Counter.Spiritual + extra) * bonus }
	end

	unit:AddHook("BeforeDamage", function(self, ctx)
		local c = cfg()
		local t = ctx.damageType

		-- Аспект «Духовная стойкость»: адаптации нет.
		if c.SpiritFortitude then
			local sf = c.SpiritFortitude
			if t == "Magical" or t == "Spiritual" then
				if state.allFullUntil > ctx.now then
					ctx.immune = true
					return
				end
				local cut = math.min(sf.Max, sf.Base + self:GetAttr("Essence") * sf.PerEssence
					+ (self.mods.SpiritFortitude or 0))
				ctx.mult *= 1 - cut
				if cut > 0 and ctx.amount > 0 and ctx.source and ctx.source.team ~= self.team then
					self.stats.spiritGuards = (self.stats.spiritGuards or 0) + 1
				end
			else
				ctx.mult *= sf.PhysPureTaken + (self.mods.SpiritPhysTaken or 0)
			end
			return
		end

		if t == "Pure" then
			return -- к чистому урону не адаптируется
		end

		local now = ctx.now
		if state.allFullUntil > now then
			ctx.immune = true
			return
		end

		if expired(t, now) then
			state.stacks[t] = 0
		end

		local skill = ctx.skillId or "unknown"
		if (state.fullUntil[skill] or 0) > now then
			ctx.immune = true
			return
		end

		local stacks = state.stacks[t]
		local chance = math.min(
			A.MaxChance + (self.mods.MaxChance or 0),
			stacks * (A.ChancePerStack + (self.mods.ChancePerStack or 0))
		)
		if chance > 0 and Config.Rng:NextNumber() < chance then
			state.fullUntil[skill] = now + A.FullDuration
			self.stats.fullAdaptations = (self.stats.fullAdaptations or 0) + 1 -- для цели дерева резонанса
			ctx.immune = true
			if c.ShieldOnFull then
				self:AddShield(self.maxHp * c.ShieldOnFull)
			end
			return
		end

		ctx.extraResist = math.min(c.ResistCap, stacks * c.ResistPerStack)
	end)

	unit:AddHook("TookDamage", function(self, ctx)
		if ctx.flags.raw then return end
		local t = ctx.damageType
		if state.stacks[t] ~= nil and not cfg().SpiritFortitude then
			state.stacks[t] = math.min(A.MaxStacks, state.stacks[t] + 1)
			state.lastHit[t] = ctx.now
			state.lastType = t
		end
	end)

	unit:AddHook("DealDamage", function(self, ctx)
		local c = cfg()
		if c.DamagePerStack then
			local total = state:CountActive(ctx.now)
			ctx.amount *= 1 + math.min(c.DamageCap, total * c.DamagePerStack)
		end
	end)

	-- Предмет «Разрыв печати» срывает стаки.
	unit:AddHook("StripAdaptation", function(self, damageType, n)
		if state.stacks[damageType] then
			state.stacks[damageType] = math.max(0, state.stacks[damageType] - n)
		end
		table.clear(state.fullUntil)
	end)

	-- Ульт: полная адаптация ко всему (кроме чистого) на несколько секунд.
	unit.ultRun = function(self, match, now)
		state.allFullUntil = now + A.UltFullDuration
	end
end

local function paleWanderer(unit)
	local innate = unit.def.innate
	-- Астрал теперь общая механика Unit (предмет «Астральный покров» или способность героя).
	-- Лайфстил зависит от основных атрибутов.
	unit:AddHook("DealtDamage", function(self, ctx)
		if ctx.flags.noLifesteal or ctx.final <= 0 then
			return
		end
		if innate and innate.skillLifestealOnly and ctx.tag ~= "skill" then return end
		local L = Config.Lifesteal
		local base = self:GetAttr("Arcanum") * L.PerArcanum + self:GetAttr("Might") * L.PerMight
		local pct = math.min(math.max(0,L.Cap - (ctx.usedLifesteal or 0)), base * (innate and innate.lifestealMultiplier or 1))
		local restored = self:Heal(ctx.final * pct)
		self.stats.lifeRestored = (self.stats.lifeRestored or 0) + restored
		ctx.healed = (ctx.healed or 0) + restored
	end)
end

local function ironWarden(unit)
	unit.counter = { damageType = "Physical", multiplier = 1.5 }
	unit.canCounterCounter = true -- врождёнка «Контр-реакция»
end

local function stormDuelist(unit)
	local innate = unit.def.innate
	unit:AddHook("AttackStart", function(self, atk)
		if self.attackCount % innate.attackCycle ~= 0 then return end
		atk.stormTechnique = true
		if innate.attackCycleBonus then
			atk.amount *= innate.attackCycleBonus
		else
			atk.flags.uncounterable = true
		end
	end)
end

-- Считаем дошедшие до противника стрелы. Срывы замаха и уход в астрал
-- не тратят накопленную серию. Щит продолжает поглощать пробивающий удар.
local function ashHunter(unit)
	local innate = unit.def.innate
	local targetId, contacts
	unit:AddHook("AttackStart", function(_, atk)
		atk.piercing = targetId == atk.target.id and contacts == innate.focusCycle - 1
	end)
	unit:AddHook("AttackContact", function(self, atk)
		if targetId ~= atk.target.id then
			targetId, contacts = atk.target.id, 0
		end
		contacts += 1
		if contacts < innate.focusCycle then return end
		contacts = 0
		atk.piercing = true
		atk.flags.unblockable = true
		atk.amount *= innate.focusBonus
		self.stats.piercingShots = (self.stats.piercingShots or 0) + 1
	end)
end

local function soulReaper(unit)
	local mana = unit.def.innate and unit.def.innate.manaOnAttack
	if not mana then return end
	unit:AddHook("DealtDamage", function(self, ctx)
		if self.alive and ctx.tag == "attack" and ctx.final > 0 then
			self.mana = math.min(self.maxMana, self.mana + mana)
		end
	end)
end

local function voidBinder(unit)
	local innate = unit.def.innate
	if not innate then return end
	unit:AddHook("DealtDamage", function(self, ctx)
		if self.alive and ctx.tag == "attack" and ctx.final > 0 then
			local room = math.max(0, self.maxHp * innate.shieldCap - self.shield)
			self:AddShield(math.min(room, ctx.final * innate.shieldOnAttack))
		end
	end)
end

local function lotusHealer(unit)
	unit:AddHook("Tick", function(self, dt, now, match)
		if not match or not self.alive then
			return
		end
		for _, ally in match.byTeam[self.team] do
			if ally.alive and ally.hp < ally.maxHp then
				ally:Regenerate(ally.maxHp * self.def.innate.auraHpPerSecond * dt, self)
			end
		end
	end)
end

local function undeadKing(unit)
	local innate = unit.def.innate
	local hits = 0
	unit:AddHook("DealtDamage", function(self, ctx)
		if not self.alive or ctx.tag ~= "attack" or ctx.final <= 0 then return end
		hits += 1
		if hits < innate.cycle then return end
		hits = 0
		self.stats.winterCycles = (self.stats.winterCycles or 0) + 1
		local room = math.max(0, self.maxHp * innate.shieldCap - self.shield)
		self:AddShield(math.min(room, self.maxHp * innate.frostShield))
	end)
end

local registry = {
	mahoraga = mahoraga,
	ash_hunter = ashHunter,
	pale_wanderer = paleWanderer,
	undead_king = undeadKing,
	iron_warden = ironWarden,
	storm_duelist = stormDuelist,
	soul_reaper = soulReaper,
	void_binder = voidBinder,
	lotus_healer = lotusHealer,
}

function Passives.Attach(unit)
	local attach = registry[unit.heroId]
	if attach then
		attach(unit)
	end
end

return Passives
