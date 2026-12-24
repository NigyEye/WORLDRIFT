-- Боевая единица: герой в матче. Всё время передаётся параметром now (секунды), поэтому легко тестировать.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local HeroData = require(ReplicatedStorage.Shared.HeroData)
local AspectData = require(ReplicatedStorage.Shared.AspectData)
local ItemData = require(ReplicatedStorage.Shared.ItemData)
local Passives = require(script.Parent.Passives)

local Unit = {}
Unit.__index = Unit

local nextId = 0

local function overlap(startAt, endAt, dt, now)
	return math.max(0, math.min(now, endAt) - math.max(now - dt, startAt))
end

function Unit.new(heroId, team, opts)
	local sourceDef = HeroData[heroId]
	assert(sourceDef, "unknown hero: " .. tostring(heroId))
	opts = opts or {}
	local def = sourceDef
	if opts.attackType and sourceDef.attackTypes and table.find(sourceDef.attackTypes, opts.attackType) then
		def = table.clone(sourceDef)
		def.attackType = opts.attackType
	end
	local selectedAspect = AspectData.Get(heroId, opts.aspect or AspectData.GetDefault(heroId))
	if selectedAspect then
		def = AspectData.Apply(def, selectedAspect)
	end

	nextId += 1
	local self = setmetatable({}, Unit)
	self.id = nextId
	self.heroId = heroId
	self.def = def
	self.team = team
	self.owner = opts.owner
	-- `aspect` remains the passive configuration key; aspectId is the account choice.
	self.aspectId = opts.aspect or AspectData.GetDefault(heroId) or def.defaultAspect
	self.aspect = selectedAspect and (selectedAspect.combatAspect or def.defaultAspect) or (opts.aspect or def.defaultAspect)
	self.attrs = table.clone(def.attributes)
	self.inventory = {}
	self.inventoryVersion = 0
	self.bonus = {}
	self.statuses = {}
	self.hooks = {}
	self.nextAttackAt = 0
	self.guardCharges = Config.Block.Charges
	self.guardFocus = Config.Block.InitialFocus
	self.guardBrokenUntil = 0
	self.guardNextAt = 0
	self.guardRegenAt = math.huge
	self.lastParryAt = -math.huge
	self.lastParryTargetId = nil
	self.nextAttackMultiplier = 1
	self.nextAttackExpiresAt = -math.huge
	self.marks = {}
	self.attackCount = 0
	self.shield = 0
	self.ultReadyAt = 0
	self.skillReadyAt = {}
	self.gold = 0
	self.alive = true
	self.isBot = opts.isBot == true
	self.botSkill = opts.botSkill or 0
	self.botThinkAt = 0
	self.botBuyAt = 0
	self.stats = { damage = 0, counters = 0, ults = 0 } -- для целей дерева резонанса
	self.mods = {} -- числовые модификаторы врождёнок (от дерева резонанса)
	self.resonance = {} -- выбранные узлы дерева
	self.astralUntil = -math.huge
	self.astralReadyAt = -math.huge
	self.astralArmedUntil = -math.huge

	self:Recalculate()
	if opts.resonance then
		self:SetResonance(opts.resonance)
	end
	self.hp = self.maxHp
	self.mana = self.maxMana

	-- Дренаж астрала: каждую секунду теряется часть макс. ХП (по умолчанию не убивает).
	self:AddHook("Tick", function(unit, dt, now)
		-- An impact may start astral inside Match:Tick, before this hook.
		local from = unit.astralDrainFrom
		if not from or dt <= 0 then return end
		local active = overlap(from, unit.astralUntil, dt, now)
		local tail = unit.astralDrainTail
		if tail then
			active += overlap(tail.from, tail.untilAt, dt, now)
			unit.astralDrainTail = nil
		end
		unit.astralDrainFrom = if now >= unit.astralUntil then nil else math.max(from, now)
		if active <= 0 then return end
		local rate = math.max(0, Config.Astral.DrainPerSecond + (unit.mods.AstralDrain or 0))
		local floor = Config.Astral.CanKill and 0 or math.min(1, unit.hp)
		unit.hp = math.max(floor, unit.hp - unit.maxHp * rate * active)
		if unit.hp <= 0 then
			unit.alive = false
		end
	end)

	Passives.Attach(self)
	return self
end

-- Хуки -----------------------------------------------------------------

function Unit:AddHook(name, fn)
	local list = self.hooks[name]
	if not list then
		list = {}
		self.hooks[name] = list
	end
	table.insert(list, fn)
end

function Unit:Fire(name, ...)
	local list = self.hooks[name]
	if list then
		for _, fn in list do
			fn(self, ...)
		end
	end
end

-- Статы ------------------------------------------------------------------

function Unit:GetAttr(name)
	return self.attrs[name] + (self.bonus[name] or 0)
end

local function addSource(bonus, def)
	for k, v in def.stats or {} do
		bonus[k] = (bonus[k] or 0) + v
	end
	for k, v in def.flags or {} do
		bonus[k] = bonus[k] or v
	end
end

function Unit:RebuildBonuses()
	local bonus = {}
	for _, itemId in self.inventory do
		local def = ItemData.Items[itemId]
		if def then
			addSource(bonus, def)
		end
	end
	for _, node in self.resonance do
		addSource(bonus, node)
	end
	self.bonus = bonus
	self:Recalculate()
end

-- Узлы дерева резонанса: { stats = {...}, flags = {...}, mods = {...} }
function Unit:SetResonance(nodes)
	self.resonance = nodes
	local mods = {}
	for _, node in nodes do
		for k, v in node.mods or {} do
			mods[k] = (mods[k] or 0) + v
		end
	end
	self.mods = mods
	self:RebuildBonuses()
end

function Unit:Recalculate()
	local S = Config.Stats
	local b = self.bonus
	local might = self:GetAttr("Might")
	local arcanum = self:GetAttr("Arcanum")
	local essence = self:GetAttr("Essence")
	local fortitude = self:GetAttr("Fortitude")
	local agility = self:GetAttr("Agility")

	local oldMax = self.maxHp
	self.maxHp = S.BaseHp + fortitude * S.HpPerFortitude + (b.MaxHp or 0)
	self.maxMana = S.BaseMana + arcanum * S.ManaPerArcanum
	if self.hp and oldMax and self.maxHp > oldMax then
		self.hp += self.maxHp - oldMax
	end

	self.attackDamage = Config.AttackDamage(might, arcanum, essence, self.def.attackType, b.AttackDamage)

	self.armor = might * S.ArmorPerMight + fortitude * S.ArmorPerFortitude + (b.Armor or 0)
	self.magicResist = math.clamp(
		arcanum * S.MagicResistPerArcanum + fortitude * S.MagicResistPerFortitude + (b.MagicResist or 0),
		0,
		Config.MaxResist
	)
	self.spiritualResist = math.clamp(essence * S.SpiritResistPerEssence + (b.SpiritualResist or 0), 0, Config.MaxResist)

	self.attackInterval = Config.AttackPeriod(agility, b.AttackSpeed)
end

-- Состояния --------------------------------------------------------------

function Unit:AddStatus(name, untilTime)
	self.statuses[name] = math.max(self.statuses[name] or 0, untilTime)
end

function Unit:RemoveStatus(name)
	self.statuses[name] = nil
end

function Unit:HasStatus(name, now)
	local expires = self.statuses[name]
	if expires == nil then
		return false
	end
	if expires > now then
		return true
	end
	self.statuses[name] = nil
	return false
end

function Unit:IsTargetable(now)
	return self.alive and not self:HasStatus("Untargetable", now)
end

function Unit:CanAct(now)
	return self.alive and not self:HasStatus("Stunned", now)
end

function Unit:CanAttack(now)
	return self:CanAct(now) and not self:HasStatus("Disarmed", now)
end

-- Здоровье ---------------------------------------------------------------

function Unit:Heal(amount, caster)
	if self.alive and amount > 0 then
		local before = self.hp
		self.hp = math.min(self.maxHp, self.hp + amount)
		local restored = self.hp - before
		if self.passiveHealRoom then self.passiveHealRoom = math.max(0, self.passiveHealRoom - restored) end
		if caster and caster.heroId == "lotus_healer" then
			caster.stats.healing = (caster.stats.healing or 0) + restored
		end
		return restored
	end
	return 0
end

function Unit:Regenerate(amount, caster)
	return self:Heal(math.min(amount, self.passiveHealRoom or amount), caster)
end

function Unit:AddShield(amount)
	self.shield += amount
end

-- Блок / контра ------------------------------------------------------------

-- Абсолютное время матча позволяет восстановить пропущенные заряды даже
-- при длинном тике. Отдельный щит поглощает урон независимо от стойки.
function Unit:RefreshGuard(now)
	local B = Config.Block
	if self.guardBrokenUntil > 0 then
		if now < self.guardBrokenUntil then return end
		self.guardCharges = B.Charges
		self.guardBrokenUntil = 0
		self.guardFocus = B.InitialFocus
		self.guardRegenAt = math.huge
	elseif now >= self.guardRegenAt then
		local count = math.floor((now - self.guardRegenAt) / B.RechargeStep) + 1
		self.guardCharges = math.min(B.Charges, self.guardCharges + count)
		self.guardRegenAt = self.guardCharges < B.Charges and self.guardRegenAt + count * B.RechargeStep or math.huge
	end
end

function Unit:GuardGain(attacker, reply)
	local B = Config.Block
	local tempo = (attacker.attackInterval / B.BaselineInterval - 1) * B.TempoWeight
	local bonus = (self.bonus.BlockWindow or 0) * B.WindowWeight
	return math.clamp(B.BaseGain + tempo + bonus + (reply and B.CounterGain or 0), B.MinGain, B.MaxGain)
end

-- Вызывать ровно при контакте. Отменённые замахи и уклонение не меняют стойку.
function Unit:TryGuard(now, attacker, reply)
	self:RefreshGuard(now)
	local B = Config.Block
	if self.guardCharges <= 0 or not self:CanAct(now) then return false end
	if self.guardCharges < B.Charges then self.guardRegenAt = now + B.QuietTime end
	if now < self.guardNextAt then return false end
	self.guardFocus += self:GuardGain(attacker, reply)
	if self.guardFocus < 1 then return false end
	self.guardFocus -= 1
	self.guardNextAt = now + B.ContactGap
	self.guardCharges -= 1
	self.stats.guards = (self.stats.guards or 0) + 1
	if self.guardCharges == 0 then
		self.guardBrokenUntil = now + B.BreakTime
		self.guardFocus = 0
		self.guardRegenAt = math.huge
		self.stats.breaks = (self.stats.breaks or 0) + 1
	else
		self.guardRegenAt = now + B.QuietTime
	end
	return true
end

function Unit:GetCounter(atk)
	local c = self.counter
	if type(c) == "function" then
		return c(self, atk)
	end
	return c
end

function Unit:CanCounterCounter()
	return self.canCounterCounter == true
end

-- Астрал ---------------------------------------------------------------------

function Unit:IsInAstral(now)
	return now < self.astralUntil
end

function Unit:EnterAstral(now)
	local A = Config.Astral
	-- A refresh extends the current window. On a delayed heartbeat an old
	-- window can instead end before the new one begins; retain only its tail.
	if not self.astralDrainFrom or now > self.astralUntil then
		if self.astralDrainFrom then
			self.astralDrainTail = {from = self.astralDrainFrom, untilAt = self.astralUntil}
		end
		self.astralDrainFrom = now
	end
	self.astralUntil = now + A.Duration + (self.bonus.AstralDuration or 0)
	self.astralReadyAt = now + A.ItemCooldown
	self.astralArmedUntil = -math.huge
	self:AddStatus("Untargetable", self.astralUntil)
	self:AddStatus("Disarmed", self.astralUntil)
	self:Fire("AstralEntered", now)
end

-- Для героя со способностью «астрал»: нажать заранее, следующий удар (в течение ArmWindow) уйдёт в астрал.
function Unit:ArmAstral(now)
	if not self:CanAct(now) or now < self.astralReadyAt then
		return false
	end
	self.astralArmedUntil = now + Config.Astral.ArmWindow
	return true
end

-- Вызывается при входящем ударе. Возвращает true, если удар ушёл в астрал.
-- Предмет и заранее нажатая способность дают один и тот же эффект.
function Unit:TryAstralDodge(now)
	if now < self.astralReadyAt then
		return false
	end
	if now <= self.astralArmedUntil or self.bonus.AstralOnHit then
		self:EnterAstral(now)
		return true
	end
	return false
end

return Unit
