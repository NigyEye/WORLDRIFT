-- Тесты логики ядра. Запускаются автоматически при Play в Studio, результат в Output.
-- Перед релизом удалите этот скрипт.
local RUN_TESTS = true
if not RUN_TESTS then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local ItemData = require(ReplicatedStorage.Shared.ItemData)
local Unit = require(script.Parent.Unit)
local Match = require(script.Parent.Match)
local DamageService = require(script.Parent.DamageService)
local AttackService = require(script.Parent.AttackService)
local ItemService = require(script.Parent.ItemService)
local SkillService = require(script.Parent.SkillService)

local passed, total = 0, 0
local function check(name, condition)
	total += 1
	if condition then
		passed += 1
	else
		warn("FAIL: " .. name)
	end
end

do
	local themeFor = require(script.Parent.ArenaService).ThemeForMatch
	local themes = Config.BattlePresentation.ArenaThemes
	check("В разных серверах первая арена может отличаться", themeFor(1,1) ~= themeFor(1,2))
	for start, theme in themes do
		check("Первый матч " .. theme, themeFor(1,start) == theme)
		check("Смена декораций после " .. theme, themeFor(2,start) ~= theme)
		check("Новый круг " .. theme, themeFor(1+#themes,start) == theme)
	end
end

do
	local owner, other = {}, {}
	local m = Match.new({
		{{heroId="lotus_healer",owner=owner},{heroId="ash_hunter",owner=owner},{heroId="iron_warden",owner=other}},
		{{heroId="storm_duelist"},{heroId="undead_king"}},
	})
	local a,b,c = table.unpack(m.byTeam[1])
	local x,y = table.unpack(m.byTeam[2])
	check("Squad focuses one target", m:SetSquadTarget(a,x) and a.target==x and b.target==x and c.target~=x)
	b.alive=false
	check("Fallen allies keep their target", m:SetSquadTarget(a,y) and b.target==x and a.target==y)
	check("Squad rejects dead leader and ally target", not m:SetSquadTarget(b,x) and not m:SetSquadTarget(a,c))
	x.alive=false
	check("Squad rejects dead and foreign targets", not m:SetSquadTarget(a,x) and not m:SetSquadTarget(a,{id=y.id,team=2,alive=true}) and a.target==y)
end

local function near(a, b, eps)
	return math.abs(a - b) <= (eps or 0.01)
end

local function hit(target, amount, damageType, now, extra)
	local ctx = { target = target, amount = amount, damageType = damageType, now = now, skillId = "test" }
	for k, v in extra or {} do
		ctx[k] = v
	end
	return DamageService.Apply(ctx)
end

local originalRng = Config.Rng
local function withRng(value, fn)
	Config.Rng = { NextNumber = function() return value end }
	fn()
	Config.Rng = originalRng
end

do
	local source, target = Unit.new("ash_hunter", 1), Unit.new("lotus_healer", 2)
	target.shield, target.hp = 25, 50
	hit(target, 35, "Pure", 0, {source = source})
	check("results exclude shields", source.resultDealt == 10 and target.resultTaken == 10)
	hit(target, 5, "Pure", 1)
	hit(target, 100, "Pure", 2, {source = source})
	check("results exclude environment and overkill", source.resultDealt == 45 and target.resultTaken == 45)
end

-- 1. Броня как в Dota: 15 брони режет 100 урона до ~52.6
do
	local u = Unit.new("iron_warden", 2)
	u.armor = 15
	local final = hit(u, 100, "Physical", 0)
	check("armor formula", near(final, 100 * (1 - 0.9 / 1.9), 0.05))
end

-- 2. Чистый урон игнорирует броню и сопротивления
do
	local u = Unit.new("iron_warden", 2)
	u.armor, u.magicResist, u.spiritualResist = 30, 0.7, 0.7
	check("pure ignores resists", near(hit(u, 100, "Pure", 0), 100))
end

-- 3. Духовный режется только духовным сопротивлением
do
	local u = Unit.new("iron_warden", 2)
	u.armor, u.magicResist, u.spiritualResist = 30, 0.7, 0.2
	check("spiritual only spirit resist", near(hit(u, 100, "Spiritual", 0), 80))
end

-- 4. Процентный урон ограничен потолком
do
	local u = Unit.new("iron_warden", 2)
	local final = hit(u, 0, "Pure", 0, { pctMax = 1.0 })
	check("percent damage cap", near(final, u.maxHp * Config.PercentHpDamageCap, 0.05))
end

-- 5. Блок + контратака + откат x1.2
do
	local m = Match.new({
		[1] = { { heroId = "storm_duelist" } },
		[2] = { { heroId = "iron_warden" } },
	})
	local a, b = m.units[1], m.units[2]
	b.guardFocus = 1
	local r = AttackService.TryAttack(a, b, 2.0)
	check("parried", r.blocked)
	check("countered", r.countered)
	check("counter cooldown x1.2", near(a.nextAttackAt, 2.0 + a.attackInterval * 1.2, 0.001))
	check("counter did damage", a.hp < a.maxHp)
	check("defender undamaged", b.hp == b.maxHp)
end

-- 6. Считаются контакты, а не кадры, и гарантии на первый удар нет.
do
	local a, b = Unit.new("storm_duelist", 1), Unit.new("iron_warden", 2)
	local before = b.guardFocus
	local r = AttackService.TryAttack(a,b,2)
	check("first hit builds focus", not r.blocked and b.hp < b.maxHp and b.guardFocus > before)
	local nextFocus = b.guardFocus
	check("invalid hit does not change focus", not AttackService.TryAttack(a,b,2).ok and nextFocus == b.guardFocus)
	local ordinary = b:GuardGain(a)
	b.bonus.BlockWindow = .03
	check("old gear and talent increase focus", b:GuardGain(a) > ordinary)
	b.bonus.BlockWindow = 1e5
	check("guard gain has a hard ceiling", b:GuardGain(a) == Config.Block.MaxGain)
	b:AddStatus("Stunned",5)
	check("stun bypasses guard", not b:TryGuard(4,a) and nextFocus == b.guardFocus)
end

-- 7. Все три заряда могут закончиться. После пробития нет ни защиты,
-- ни накопления, а щит из заклинания остаётся самостоятельным ресурсом.
do
	local a, b = Unit.new("ash_hunter",1), Unit.new("iron_warden",2)
	local B, now = Config.Block, 0
	b.shield = 17
	local count = 0
	repeat
		now += 1
		if b:TryGuard(now,a) then
			count += 1
			local focus = b.guardFocus
			check("same instant cannot parry twice", not b:TryGuard(now,a) and focus == b.guardFocus)
		end
	until count == B.Charges or now > 30
	check("several ordinary hits empty guard", b.guardCharges == 0 and b.guardBrokenUntil == now+B.BreakTime)
	check("guard break leaves shields alone", b.shield == 17 and b.stats.guards == B.Charges and b.stats.breaks == 1)
	local hp = b.hp
	local hit = AttackService.TryAttack(a,b,b.guardBrokenUntil-.01)
	check("unguarded hit spends shield then hp", hit.ok and not hit.blocked and b.hp < hp and b.shield == 0 and b.guardFocus == 0)
	b:RefreshGuard(now + B.BreakTime)
	check("break expires on the boundary", b.guardCharges == B.Charges and b.guardBrokenUntil == 0)
	now += B.BreakTime+1
	for _ = 1,2 do b.guardFocus = 1 b:TryGuard(now,a) now += 1 end
	b:RefreshGuard(now-1 + B.QuietTime - .001)
	check("quiet period enforced", b.guardCharges == B.Charges-2)
	b:RefreshGuard(now-1 + B.QuietTime)
	check("first regeneration gives one charge", b.guardCharges == B.Charges-1)
	b:RefreshGuard(now + B.QuietTime + B.RechargeStep * 8)
	check("lag cannot overfill guard", b.guardCharges == B.Charges)
end

-- 8. Каждая 4-я атака дуэлянта неконтрируема, предмет это отменяет
do
	for _, withSeal in { false, true } do
		local m = Match.new({
			[1] = { { heroId = "storm_duelist" } },
			[2] = { { heroId = "iron_warden" } },
		})
		local a, b = m.units[1], m.units[2]
		if withSeal then
			b.bonus.CanCounterUncounterable = true
		end
		local last
		for i = 1, 4 do
			local t = i * 3
			if i == 4 then b.guardFocus = 1 end
			last = AttackService.TryAttack(a, b, t)
		end
		check("4th attack blocked (seal=" .. tostring(withSeal) .. ")", last.blocked)
		check("4th attack counterable only with seal (seal=" .. tostring(withSeal) .. ")", last.countered == withSeal)
	end
end

-- 9. Адаптация Махораги: сопротивление растёт с каждым ударом
do
	withRng(0.99, function()
		local u = Unit.new("mahoraga", 2, { aspect = "Defense" })
		u.armor = 0
		local finals = {}
		for i = 1, 5 do
			finals[i] = hit(u, 50, "Physical", i)
		end
		local decreasing = true
		for i = 2, 5 do
			if finals[i] >= finals[i - 1] then
				decreasing = false
			end
		end
		check("adaptation resist grows", decreasing)
		check("adaptation resist capped", finals[5] > 0)
	end)
end

-- 10. Полная адаптация (шанс срабатывает) даёт иммунитет на то же умение
do
	withRng(0, function()
		local u = Unit.new("mahoraga", 2, { aspect = "Defense" })
		hit(u, 50, "Physical", 1)
		local second = hit(u, 50, "Physical", 2)
		check("full adaptation immunity", second == 0)
		check("defense aspect shield on full", u.shield > 0)
	end)
end

-- 11. Стаки сбрасываются после паузы
do
	withRng(0.99, function()
		local u = Unit.new("mahoraga", 2, { aspect = "Defense" })
		u.armor = 0
		local first = hit(u, 50, "Physical", 1)
		hit(u, 50, "Physical", 2)
		hit(u, 50, "Physical", 3)
		local later = hit(u, 50, "Physical", 3 + Config.Adaptation.DecayTime + 1)
		check("adaptation decays", near(first, later, 0.001))
	end)
end

-- 12. Духовная стойкость: режет магию/душу, физ и чистый +15%
do
	local u = Unit.new("mahoraga", 2, { aspect = "Spirit" })
	u.armor, u.magicResist, u.spiritualResist = 0, 0, 0
	local magic = hit(u, 100, "Magical", 1)
	check("spirit fortitude cuts magic", magic <= 50 + 0.01 and magic >= 25 - 0.01)
	local u2 = Unit.new("mahoraga", 2, { aspect = "Spirit" })
	u2.armor, u2.magicResist, u2.spiritualResist = 0, 0, 0
	check("pure taken +15%", near(hit(u2, 100, "Pure", 1), 115))
	local u3 = Unit.new("mahoraga", 2, { aspect = "Spirit" })
	u3.armor = 0
	check("physical taken +15%", near(hit(u3, 100, "Physical", 1), 115))
	local spirit = Unit.new("mahoraga", 2, { aspect = "spiritual_wheel" })
	spirit:ultRun(nil, 2)
	check("spiritual wheel ult blocks magic and spirit", hit(spirit, 40, "Magical", 3) == 0 and hit(spirit, 40, "Spiritual", 3) == 0)
	check("spiritual wheel ult preserves physical vulnerability", hit(spirit, 40, "Physical", 3) > 0 and hit(spirit, 40, "Pure", 3) > 0)
	check("spiritual wheel ult immunity expires", hit(spirit, 40, "Magical", 2 + Config.Adaptation.UltFullDuration) > 0)
	local enemy = Unit.new("iron_warden", 1)
	local spiritNodes = require(ReplicatedStorage.Shared.ResonanceData).GetTree("mahoraga","spiritual_wheel")
	local base = Unit.new("mahoraga", 2, { aspect = "spiritual_wheel" })
	local enhanced = Unit.new("mahoraga", 2, { aspect = "spiritual_wheel", resonance = {spiritNodes[2][1],spiritNodes[4][2]} })
	local baseline = hit(base, 100, "Magical", 1, {source=enemy})
	local guarded = hit(enhanced, 100, "Magical", 1, {source=enemy})
	check("spirit node improves magical reduction", guarded < baseline)
	check("spirit guard records actual enemy magic", enhanced.stats.spiritGuards == 1)
	local pure = hit(enhanced, 70, "Pure", 2, {source=enemy})
	check("spirit node cushions pure damage without recording a guard",
		pure < hit(base, 70, "Pure", 2, {source=enemy}) and enhanced.stats.spiritGuards == 1)
	enhanced:ultRun(nil, 3)
	hit(enhanced, 60, "Spiritual", 4, {source=enemy})
	check("full immunity does not count as reduced damage", enhanced.stats.spiritGuards == 1)
	local m = Match.new({[1]={{heroId="mahoraga",aspect="spiritual_wheel",resonance={spiritNodes[2][2]}}},
		[2]={{heroId="iron_warden"}}})
	local caster = m.units[1]
	SkillService.Cast(caster, m, 1, 1)
	check("spirit shield node strengthens first skill", near(caster.shield, caster.maxHp * (caster.def.skills[1].maxHp + .03)))
end

-- 13. Отражение 5% у Махораги
do
	local m = Match.new({
		[1] = { { heroId = "ash_hunter" } },
		[2] = { { heroId = "mahoraga" } },
	})
	local a, mah = m.units[1], m.units[2]
	local before = a.hp
	local final = hit(mah, 100, "Physical", 1, { source = a })
	check("reflect hurts attacker", a.hp < before and final > 0)
end

-- 14. Астрал-предмет: первый удар уходит в пустоту, дренаж 2.25%/с, откат, не убивает
do
	local m = Match.new({
		[1] = { { heroId = "storm_duelist" } },
		[2] = { { heroId = "iron_warden" } },
	})
	local a, b = m.units[1], m.units[2]
	b.inventory = { "AstralCloak" }
	b:RebuildBonuses()
	local r = AttackService.TryAttack(a, b, 1.0)
	check("astral dodges first hit", r.astral == true and b.hp == b.maxHp)
	check("astral untargetable", not b:IsTargetable(1.5))
	check("astral disarmed", not b:CanAttack(1.5))
	check("astral blocks damage", hit(b, 100, "Physical", 1.5) == 0)
	b:Fire("Tick", 1, 2.0, nil)
	check("astral drain", near(b.hp, b.maxHp * (1 - 0.0225), 0.5))
	local r2 = AttackService.TryAttack(a, b, 4.0)
	check("astral on cooldown, hit lands", not r2.astral and b.hp < b.maxHp)
	b.hp = 2
	b:EnterAstral(50)
	b:Fire("Tick", 1000, 51, nil)
	check("astral never kills", b.alive and b.hp == 1)
	b.hp = .25
	b:Fire("Tick", .25, 51.25, nil)
	check("astral never heals fractional HP", b.alive and b.hp == .25)
	local late = Unit.new("iron_warden", 2)
	late:EnterAstral(1)
	late:Fire("Tick", 1, 1, nil)
	check("astral entry does not drain elapsed time before activation", late.hp == late.maxHp)
	late:Fire("Tick", 3, 4, nil)
	check("astral expiry includes final active interval", near(late.hp, late.maxHp * (1 - 2.5 * .0225)))

end

-- 14b. Способность героя: нажать заранее, сработает как предмет
do
	local m = Match.new({
		[1] = { { heroId = "storm_duelist" } },
		[2] = { { heroId = "iron_warden" } },
	})
	local a, b = m.units[1], m.units[2]
	check("arm astral ok", b:ArmAstral(0.5))
	check("armed astral dodges", AttackService.TryAttack(a, b, 1.0).astral == true)

	local m2 = Match.new({
		[1] = { { heroId = "storm_duelist" } },
		[2] = { { heroId = "iron_warden" } },
	})
	local a2, b2 = m2.units[1], m2.units[2]
	b2:ArmAstral(0)
	local late = AttackService.TryAttack(a2, b2, 2.0)
	check("late astral does not dodge", not late.astral and b2.hp < b2.maxHp)
end

-- 14c. Контра отбита: оглушён тот, кто контратаковал, а не атакующий
do
	local m = Match.new({
		[1] = { { heroId = "iron_warden" } },
		[2] = { { heroId = "iron_warden" } },
	})
	local a, b = m.units[1], m.units[2]
	b.guardFocus = 1
	a.guardFocus = 1
	local r = AttackService.TryAttack(a, b, 2.0)
	check("clash happened", r.blocked and r.clash and not r.countered)
	check("counterer stunned 2s", b:HasStatus("Stunned", 2.1) and not b:HasStatus("Stunned", 4.1))
	check("attacker not stunned", not a:HasStatus("Stunned", 2.1))
	check("nobody damaged", a.hp == a.maxHp and b.hp == b.maxHp)
	local plain = Match.new({
		[1] = { { heroId = "storm_duelist" } },
		[2] = { { heroId = "iron_warden" } },
	})
	local pa, pb = plain.units[1], plain.units[2]
	pb.guardFocus = 1
	AttackService.TryAttack(pa, pb, 2.0)
	check("counter itself does not stun", not pa:HasStatus("Stunned", 2.1) and not pb:HasStatus("Stunned", 2.1))
end

-- 15. Лайфстил Странника растёт от Арканума
do
	local u = Unit.new("pale_wanderer", 1)
	local dummy = Unit.new("iron_warden", 2)
	dummy.armor = 0
	u.hp = 100
	hit(dummy, 100, "Pure", 1, { source = u })
	local expected = 100 * math.min(Config.Lifesteal.Cap, u:GetAttr("Arcanum") * Config.Lifesteal.PerArcanum + u:GetAttr("Might") * Config.Lifesteal.PerMight)
	check("lifesteal from attributes", near(u.hp, 100 + expected, 0.5))
	u.bonus.Arcanum = 1
	local before = u.hp
	hit(dummy, 100, "Pure", 2, { source = u })
	check("lifesteal scales with extra arcanum", near(u.hp - before, expected + 100 * Config.Lifesteal.PerArcanum))
end

-- 16. Сборка предметов: Клинок + Склянка = Клык вампира
do
	local u = Unit.new("ash_hunter", 1)
	u.gold = 2000
	local before = u.attackDamage
	check("fresh inventory", u.inventoryVersion == 0)
	check("buy blade", ItemService.Buy(u, "Blade"))
	check("first purchase version", u.inventoryVersion == 1)
	check("buy vial", ItemService.Buy(u, "BloodVial"))
	check("one version for complete recipe", u.inventoryVersion == 2)
	check("auto assemble", #u.inventory == 1 and u.inventory[1] == "VampireFang")
	check("assembled stats", near(u.attackDamage, before + 14) and near(u.bonus.Lifesteal, 0.10))
	local poor = Unit.new("ash_hunter", 1)
	poor.gold = 10
	local ok, reason = ItemService.Buy(poor, "VampireFang")
	check("not enough gold rejected", ok == false and reason == "not_enough_gold")
	check("failed purchase keeps snapshot", poor.gold == 10 and #poor.inventory == 0 and poor.inventoryVersion == 0)
	local full = Unit.new("lotus_healer", 1)
	full.gold = 2000
	for i=1,ItemData.Slots do ItemService.Buy(full,"VampireFang") end
	local gold, previous = full.gold, full.inventory
	local bought, why = ItemService.Buy(full,"Bandage")
	check("full bag keeps snapshot", not bought and why=="inventory_full" and full.inventoryVersion==ItemData.Slots
		and full.gold==gold and full.inventory==previous)
end

-- 17. Покупка готового предмета вычитает цену компонентов
do
	local u = Unit.new("ash_hunter", 1)
	u.gold = 1000
	ItemService.Buy(u, "Blade")
	local goldAfterBlade = u.gold
	ItemService.Buy(u, "VampireFang")
	check("recipe discount", near(goldAfterBlade - u.gold, ItemData.Items.VampireFang.cost - ItemData.Items.Blade.cost))
end

-- 18. Разрыв печати срывает адаптацию и отражение
do
	withRng(0.99, function()
		local m = Match.new({
			[1] = { { heroId = "ash_hunter" } },
			[2] = { { heroId = "mahoraga", aspect = "Defense" } },
		})
		local a, mah = m.units[1], m.units[2]
		a.inventory = { "SealBreaker" }
		a:RebuildBonuses()
		for i = 1, 3 do
			hit(mah, 10, "Physical", i)
		end
		check("stacks built", mah.adaptation.stacks.Physical == 3)
		local hpBefore = a.hp
		hit(mah, 100, "Physical", 4, { source = a })
		check("break reflect", a.hp == hpBefore)
	end)
end

-- 19. Длительность удержания — от попадания до окончания эффекта.
do
	local m = Match.new({
		[1] = { { heroId = "void_binder" } },
		[2] = { { heroId = "ash_hunter" } },
	})
	local caster, enemy = m.units[1], m.units[2]
	m:SetTarget(caster, enemy)
	check("cast ult", m:CastUlt(caster))
	check("ult on cooldown", not m:CastUlt(caster))
	for _ = 1, 4 do
		m:Tick(1)
	end
	check("target disarmed after scene", enemy:HasStatus("Disarmed", m.time))
	check("disarmed cannot attack", not enemy:CanAttack(m.time))
	local expires = caster.def.ult.sceneTime + caster.def.ult.duration
	check("disarm lasts until boundary", enemy:HasStatus("Disarmed", expires-.01))
	check("disarm ends", not enemy:HasStatus("Disarmed", expires))
end

-- Single-target ultimates only commit when an enemy can be reached.
do
	local m = Match.new({
		[1] = {{heroId="void_binder"}},
		[2] = {{heroId="ash_hunter"}, {heroId="iron_warden"}},
	})
	local caster, enemy, reserve = m.units[1], m.units[2], m.units[3]
	enemy:AddStatus("Untargetable", 12)
	reserve:AddStatus("Untargetable", 12)
	caster.target = caster
	local mana, cooldown, casts = caster.mana, caster.ultReadyAt, caster.stats.ults
	local ok, reason = m:CastUlt(caster)
	check("untargetable enemies reject targeted ult", not ok and reason == "no_target")
	check("rejected ult costs nothing", caster.mana == mana and caster.ultReadyAt == cooldown
		and caster.stats.ults == casts and #m.pending == 0 and caster:CanAct(0))

	m.time = 13
	caster.target = nil
	enemy.hp = 1
	check("targeted ult picks an enemy on cast", m:CastUlt(caster))
	enemy.alive = false
	local pending = m.pending[1]
	if pending then pending.fn(pending.at) end
	check("targeted ult switches after original dies", reserve:HasStatus("Disarmed", 17)
		and not enemy:HasStatus("Disarmed", 17))
end

-- 20. Матч завершается и определяет победителя
do
	local m = Match.new({
		[1] = { { heroId = "ash_hunter" } },
		[2] = { { heroId = "lotus_healer" } },
	})
	for _ = 1, 600 do
		m:Tick(0.5)
		if m.ended then
			break
		end
	end
	check("match ends", m.ended)
end

-- 21. Skills follow their descriptions: parry response, charge, mark, HoT, mana burn.
do
	local m = Match.new({
		[1] = { { heroId = "mahoraga" }, { heroId = "storm_duelist" }, { heroId = "lotus_healer" }, { heroId = "ash_hunter" }, { heroId = "soul_reaper" } },
		[2] = { { heroId = "iron_warden" }, { heroId = "ash_hunter" } },
	})
	local mah, storm, lotus, hunter, reaper = m.units[1], m.units[2], m.units[3], m.units[4], m.units[5]
	local enemy = m.units[6]
	for _, unit in m.units do
		unit.armor, unit.magicResist, unit.spiritualResist = 0, 0, 0
		unit.hp, unit.mana = unit.maxHp, unit.maxMana
	end

	-- Mahoraga cannot use the response before a parry, then spends that parry exactly once.
	mah.target = enemy
	local enemyHp = enemy.hp
	local ok, reason = SkillService.Cast(mah, m, 1, 2)
	check("parry response gated", not ok and reason == "needs_parry")
	mah.lastParryAt, mah.lastParryTargetId = 2, enemy.id
	ok = SkillService.Cast(mah, m, 2.1, 2)
	check("parry response hits", ok and enemy.hp < enemyHp and mah.lastParryAt == -math.huge)

	-- Duelist charge modifies one ordinary hit and is then consumed.
	enemy.alive = true; enemy.hp = enemy.maxHp
	storm.target = enemy
	ok = SkillService.Cast(storm, m, 1, 1)
	local chargedDamage = AttackService.TryAttack(storm, enemy, 1.01).damage
	storm.nextAttackAt = 0
	local normalDamage = AttackService.TryAttack(storm, enemy, 2).damage
	check("charged attack consumes multiplier", ok and chargedDamage > normalDamage * 1.5 and storm.nextAttackMultiplier == 1)

	-- Если герой не успел ударить, истёкший заряд не блокирует следующий.
	local chargedAt = storm.skillReadyAt[1]
	storm.mana = storm.maxMana
	check("duelist can charge again after hit", SkillService.Cast(storm, m, chargedAt, 1))
	local retryAt = math.max(storm.skillReadyAt[1], storm.nextAttackExpiresAt) + 0.01
	storm.mana = storm.maxMana
	check("expired unused charge can be replaced", SkillService.Cast(storm, m, retryAt, 1)
		and storm.nextAttackExpiresAt > retryAt)

	-- Ash mark increases subsequent attacks three times, then disappears.
	enemy.alive = true; enemy.hp = enemy.maxHp
	hunter.target = enemy
	local baseline = DamageService.Apply({source=hunter,target=enemy,amount=100,damageType="Pure",now=0})
	ok = SkillService.Cast(hunter, m, 1, 1)
	local firstMarked = DamageService.Apply({source=hunter,target=enemy,amount=100,damageType="Pure",now=1})
	local secondMarked = DamageService.Apply({source=hunter,target=enemy,amount=100,damageType="Pure",now=1})
	local thirdMarked = DamageService.Apply({source=hunter,target=enemy,amount=100,damageType="Pure",now=1})
	local afterMark = DamageService.Apply({source=hunter,target=enemy,amount=100,damageType="Pure",now=1})
	check("ash mark boosts follow-up", ok and firstMarked > baseline and secondMarked > baseline and thirdMarked > baseline and near(afterMark, baseline))

	-- Team heal happens over time rather than at cast time.
	lotus.alive = true
	lotus.hp -= 100
	local beforeHeal = lotus.hp
	ok = SkillService.Cast(lotus, m, 1, 2)
	check("healing starts over time", ok and lotus.hp == beforeHeal)
	local pendingTicks = table.clone(m.pending)
	for _, pending in pendingTicks do pending.fn(pending.at) end
	check("healing ticks", lotus.hp > beforeHeal)

	-- Mana burn uses current mana and strips the same fraction it converts to capped damage.
	enemy.alive = true; enemy.hp = enemy.maxHp
	reaper.target = enemy
	enemy.mana = 200
	local manaBefore = enemy.mana
	ok = SkillService.Cast(reaper, m, 1, 2)
	check("mana burn spends target mana", ok and enemy.mana < manaBefore)
end

-- Scheduled basic attacks: no early damage, fixed target, one commit, cancel.
do
	local function setup()
		local events = {}
		local m = Match.new({[1]={{heroId="ash_hunter"}},[2]={{heroId="lotus_healer"},{heroId="lotus_healer"}}},
			{onEvent=function(e) table.insert(events,e) end})
		return m,m.byTeam[1][1],m.byTeam[2][1],m.byTeam[2][2],events
	end
	local function runUntil(m,time)
		m.time=time
		local i=1
		while i<=#m.pending do
			local event=m.pending[i]
			if event.at<=time then table.remove(m.pending,i);event.fn(time) else i+=1 end
		end
	end
	local m,a,b,c,events=setup()
	local hp=b.hp
	local hooks=0
	a:AddHook("AttackStart",function() hooks+=1 end)
	a.nextAttackMultiplier=1.6;a.nextAttackExpiresAt=10
	local started=AttackService.BeginAttack(m,a,b,0)
	local pending=a.pendingAttack
	check("windup no early damage",started.ok and b.hp==hp and events[1].type=="AttackWindup")
	check("windup commits charge and count once",a.attackCount==1 and hooks==1 and a.nextAttackMultiplier==1)
	check("windup cannot duplicate",not AttackService.BeginAttack(m,a,b,0).ok and hooks==1)
	a.target=c
	runUntil(m,pending.releaseAt)
	check("release still no damage",b.hp==hp and events[#events].type=="AttackRelease")
	local impactCallback=m.pending[1].fn
	runUntil(m,pending.impactAt)
	local after=b.hp
	check("impact hits original target",after<hp and c.hp==c.maxHp and a.pendingAttack==nil)
	impactCallback(pending.impactAt)
	check("impact resolves once",b.hp==after and hooks==1)
	check("timeline impact contract",events[#events].type=="Attack" and events[#events].timeline==true and events[#events].sequence==started.sequence)

	m,a,b,c,events=setup()
	AttackService.BeginAttack(m,a,b,0);pending=a.pendingAttack;hp=b.hp
	b.guardFocus = 1
	runUntil(m,pending.impactAt)
	check("scheduled parry checked at impact",b.hp==hp and events[#events].blocked==true)
	check("scheduled penalty uses original start",near(a.nextAttackAt,pending.startedAt+pending.interval*Config.Block.BlockedCooldownMult))

	for _,kind in {"Stunned","Disarmed","death","target_dead","untargetable"} do
		m,a,b,c,events=setup();hp=b.hp
		AttackService.BeginAttack(m,a,b,0);pending=a.pendingAttack
		if kind=="death" then a.alive=false
		elseif kind=="target_dead" then b.alive=false
		elseif kind=="untargetable" then b:AddStatus("Untargetable",10)
		else a:AddStatus(kind,10) end
		runUntil(m,pending.impactAt)
		check("before release cancellation "..kind,b.hp==hp and a.pendingAttack==nil and events[#events].type=="AttackCancelled" and c.hp==c.maxHp)
	end


	for _,kind in {"SkillCast","Cutscene"} do
		m,a,b,c,events=setup();hp=b.hp
		AttackService.BeginAttack(m,a,b,0);pending=a.pendingAttack
		m:Emit({type=kind,caster=a.id})
		runUntil(m,pending.impactAt)
		check("accepted action replaces attack "..kind,b.hp==hp and a.pendingAttack==nil and events[#events].type==kind)
	end


	-- A released projectile survives its caster's interruption/death/new action.
	for _,kind in {"Stunned","Disarmed","death","SkillCast","Cutscene"} do
		m,a,b,c,events=setup();hp=b.hp
		AttackService.BeginAttack(m,a,b,0);pending=a.pendingAttack
		runUntil(m,pending.releaseAt)
		if kind=="death" then a.alive=false
		elseif kind=="Stunned" or kind=="Disarmed" then a:AddStatus(kind,10)
		else m:Emit({type=kind,caster=a.id}) end
		runUntil(m,pending.impactAt)
		check("released projectile survives "..kind,pending.projectile and b.hp<hp and events[#events].type=="Attack" and a.pendingAttack==nil)
	end
	for _,kind in {"target_dead","untargetable","match_ended"} do
		m,a,b,c,events=setup();hp=b.hp
		AttackService.BeginAttack(m,a,b,0);pending=a.pendingAttack
		runUntil(m,pending.releaseAt)
		if kind=="target_dead" then b.alive=false
		elseif kind=="untargetable" then b:AddStatus("Untargetable",10)
		else m.ended=true end
		runUntil(m,pending.impactAt)
		check("released projectile still cancels "..kind,b.hp==hp and events[#events].type=="AttackCancelled" and a.pendingAttack==nil)
	end
	m,a,b,c,events=setup();hp=b.hp
	-- Explicitly use a melee delivery to prove the released-arrow exception is narrow.
	a.def=table.clone(a.def);a.def.attackDelivery=nil
	AttackService.BeginAttack(m,a,b,0);pending=a.pendingAttack
	runUntil(m,pending.releaseAt);a:AddStatus("Disarmed",10)
	runUntil(m,pending.impactAt)
	check("melee interrupted after release still cancels",not pending.projectile and b.hp==hp and events[#events].type=="AttackCancelled")

	m,a,b,c,events=setup();a.attackInterval=.1
	AttackService.BeginAttack(m,a,b,0)
	check("fast attack duration fits interval",a.pendingAttack.duration<=a.attackInterval)
	m.ended=true;AttackService.ValidatePending(m,a,0)
	check("ended match cancels queued attack",a.pendingAttack==nil and events[#events].reason=="match_ended")
end

-- Exercise the production Match:Tick path, not only manually scheduled callbacks.
do
	local events={}
	local m=Match.new({[1]={{heroId="ash_hunter"}},[2]={{heroId="lotus_healer"}}},
		{onEvent=function(e)table.insert(events,e)end})
	local a,b=m.byTeam[1][1],m.byTeam[2][1]
	b.nextAttackAt=math.huge
	local hp=b.hp
	m:Tick(0)
	local pending=a.pendingAttack
	check("Match Tick creates windup without damage",pending~=nil and b.hp==hp and events[1].type=="AttackWindup")
	m:Tick(pending.releaseAt)
	check("Match Tick emits release before damage",b.hp==hp and events[#events].type=="AttackRelease")
	m:Tick(pending.impactAt-m.time)
	check("Match Tick resolves one impact",b.hp<hp and a.pendingAttack==nil and events[#events].type=="Attack")

	local m2=Match.new({[1]={{heroId="ash_hunter"}},[2]={{heroId="lotus_healer"}}})
	local c,d=m2.byTeam[1][1],m2.byTeam[2][1]
	d.nextAttackAt=math.huge
	m2:Tick(0);local attack=c.pendingAttack
	c:AddStatus("Disarmed",attack.impactAt+1)
	m2:Tick(attack.releaseAt*.5)
	check("Match Tick cancels status before release",c.pendingAttack==nil and d.hp==d.maxHp)
	m2:Tick(attack.impactAt-m2.time)
	check("Match Tick cancelled callbacks cannot hit",d.hp==d.maxHp)

	local m3=Match.new({[1]={{heroId="ash_hunter"}},[2]={{heroId="lotus_healer"}}})
	local e,f=m3.byTeam[1][1],m3.byTeam[2][1]
	f.nextAttackAt=math.huge
	m3:Tick(0)
	f.alive=false
	m3:Tick(.001)
	check("Match Tick round end clears pending",m3.ended and e.pendingAttack==nil)
end

-- The released projectile also survives caster death in the real Tick path,
-- provided a living ally keeps the round active.
do
	local m=Match.new({[1]={{heroId="ash_hunter"},{heroId="lotus_healer"}},
		[2]={{heroId="lotus_healer"},{heroId="lotus_healer"}}})
	local archer,ally=m.byTeam[1][1],m.byTeam[1][2]
	local target=m.byTeam[2][1]
	for _,unit in m.units do if unit~=archer then unit.nextAttackAt=math.huge end end
	archer.target=target
	local hp=target.hp
	m:Tick(0);local attack=archer.pendingAttack
	m:Tick(attack.releaseAt)
	archer.alive=false
	m:Tick(attack.impactAt-m.time)
	check("Match Tick released arrow survives caster death with living ally",ally.alive and not m.ended and target.hp<hp and archer.pendingAttack==nil)
end

-- A shield due 10 ms before a lethal mark must still save the Warden in one 16 ms tick.
do
	local m = Match.new({{{heroId="ash_hunter"}}, {{heroId="iron_warden"}}})
	local archer, guard = m.byTeam[1][1], m.byTeam[2][1]
	archer.nextAttackAt, guard.nextAttackAt, guard.hp = math.huge, math.huge, 1
	local mark = m:CastSkill(archer,1)
	local impact = Config.SkillTiming.ImpactByKind.MarkStrike
	m:Tick(impact - Config.SkillTiming.ImpactByKind.ShieldTeam - .010)
	local ward = m:CastSkill(guard,1)
	m:Tick(impact - .013 - m.time)
	m:Tick(.016)
	check("Earlier Iron Ward absorbs the mark in the same Heartbeat", mark and ward
		and not m.ended and guard.alive and guard.hp == 1 and guard.shield > 0
		and guard.shield < guard.maxHp * guard.def.skills[1].maxHp and archer.marks[guard.id] ~= nil)
end

-- Active skills commit once, apply at contact, and keep their original target.
do
	local function setup(hero)
		local events={}
		local m=Match.new({[1]={{heroId=hero or "ash_hunter"}},[2]={{heroId="iron_warden"},{heroId="iron_warden"}}},
			{onEvent=function(e) table.insert(events,e) end})
		return m,m.units[1],m.units[2],m.units[3],events
	end
	local function advance(m,t)
		m.time=t
		local i=1
		while i<=#m.pending do
			local p=m.pending[i]
			if p.at<=t then table.remove(m.pending,i);p.fn(t) else i+=1 end
		end
	end
	local m,a,b,c,events=setup();a.target=b
	local hp,mana=b.hp,a.mana
	local ok=SkillService.BeginCast(a,m,0,1);local cast=a.pendingSkill
	check("skill windup reserves without early damage",ok and b.hp==hp and a.mana<mana and a.stats.skills==1)
	local spent=a.mana
	check("skill duplicate rejected without cost",not SkillService.BeginCast(a,m,0,2) and a.mana==spent and a.stats.skills==1)
	check("casting prevents basic attack",not AttackService.BeginAttack(m,a,b,0).ok)
	a.target=c
	advance(m,cast.releaseAt)
	check("skill release no early damage",b.hp==hp and events[#events].type=="SkillRelease")
	local callback=m.pending[1].fn
	advance(m,cast.impactAt);local after=b.hp
	check("skill fixed target contact",after<hp and c.hp==c.maxHp and a.pendingSkill==nil and events[#events].type=="SkillImpact")
	callback(cast.impactAt)
	check("skill impact only once",b.hp==after)
	for _,kind in {"Stunned","death","target_dead"} do
		m,a,b,c,events=setup();a.target=b;hp=b.hp
		SkillService.BeginCast(a,m,0,1);cast=a.pendingSkill
		if kind=="death" then a.alive=false elseif kind=="target_dead" then b.alive=false else a:AddStatus(kind,10) end
		advance(m,cast.impactAt)
		check("skill cancel before release "..kind,b.hp==hp and a.pendingSkill==nil and events[#events].type=="SkillCancelled")
	end
	m,a,b,c,events=setup();a.target=b;hp=b.hp
	SkillService.BeginCast(a,m,0,1);cast=a.pendingSkill;a:AddStatus("Disarmed",10)
	advance(m,cast.impactAt)
	check("disarmed caster can complete spell",b.hp<hp and events[#events].type=="SkillImpact")
	m,a,b,c,events=setup();a.target=b;hp=b.hp
	SkillService.BeginCast(a,m,0,1);cast=a.pendingSkill;advance(m,cast.releaseAt);a.alive=false
	advance(m,cast.impactAt)
	check("released skill projectile survives caster death",b.hp<hp and a.pendingSkill==nil)
	m,a,b,c,events=setup("storm_duelist");a.target=b
	SkillService.BeginCast(a,m,0,1);cast=a.pendingSkill
	check("charge not granted during windup",a.nextAttackMultiplier==1)
	advance(m,cast.impactAt)
	check("charge granted at skill impact",a.nextAttackMultiplier>1)
	m,a,b,c,events=setup("pale_wanderer");a.target=b
	SkillService.BeginCast(a,m,0,2)
	check("astral remains immediate reactive spell",a:IsInAstral(0) and a.pendingSkill==nil)
	m,a,b,c,events=setup("lotus_healer");a.hp-=100;hp=a.hp
	SkillService.BeginCast(a,m,0,2);cast=a.pendingSkill
	advance(m,cast.impactAt)
	check("heal over time does not heal at cast contact",a.hp==hp)
	advance(m,cast.impactAt+1)
	check("heal over time starts after skill impact",a.hp>hp)
	local healed=a.hp;m.ended=true;advance(m,cast.impactAt+5)
	check("ended match blocks scheduled healing",a.hp==healed)
end

-- Ответ привязан к тому, чей удар заблокирован, даже при смене фокуса.
do
	local duel = Match.new({[1]={{heroId="mahoraga"}}, [2]={{heroId="iron_warden"},{heroId="ash_hunter"}}})
	local guard, focus, assailant = table.unpack(duel.units)
	for _,u in duel.units do u.nextAttackAt = math.huge end
	guard.target = focus
	local mana = guard.mana
	local skill = guard.def.skills[2]
	guard.lastParryAt, guard.lastParryTargetId = 0, assailant.id
	assailant:AddStatus("Untargetable", .4)
	check("нет подмены недоступного противника", not SkillService.BeginCast(guard,duel,.2,2)
		and guard.mana==mana and guard.lastParryTargetId==assailant.id)
	assailant.alive=false
	check("нет ответа выбывшему", not SkillService.BeginCast(guard,duel,.5,2) and guard.mana==mana)
	assailant.alive=true
	check("истёкшее окно ответа", not SkillService.BeginCast(guard,duel,skill.parryWindow+.01,2)
		and guard.mana==mana and guard.lastParryTargetId==assailant.id)
	duel.time=2
	guard.lastParryAt=duel.time
	local target, remaining = SkillService.ParryTarget(guard,duel,duel.time,skill)
	check("окно ответа для интерфейса",target==assailant and near(remaining,skill.parryWindow))
	local hp, otherHp=assailant.hp, focus.hp
	local ok=duel:CastSkill(guard,2)
	check("ответ при другой цели",ok and guard.pendingSkill.target==assailant and guard.target==focus)
	if ok then duel:Tick(guard.pendingSkill.impactAt-duel.time) end
	check("ответ по нападавшему сохраняет фокус",assailant.hp<hp and focus.hp==otherHp and guard.target==focus
		and not SkillService.ParryTarget(guard,duel,duel.time,skill))
	for _,aspect in {"magical_wheel","physical_wheel","spiritual_wheel"} do
		local impact
		local m=Match.new({[1]={{heroId="mahoraga",aspect=aspect}},[2]={{heroId="iron_warden"}}},
			{onEvent=function(e) if e.type=="SkillImpact" then impact=e end end})
		local caster=m.units[1]
		for _,u in m.units do u.nextAttackAt=math.huge end
		local ward=caster.def.skills[1]
		caster:AddShield(15)
		assert(m:CastSkill(caster,1))
		caster.adaptation.stacks.Physical=3
		caster.adaptation.lastHit.Physical=m.time
		local expected=caster.maxHp*(ward.maxHp+3*ward.perStack)
		m:Tick(caster.pendingSkill.impactAt)
		check("щит в момент применения "..aspect,impact and impact.kind=="AdaptiveShield"
			and near(impact.shieldGain,expected) and near(caster.shield,expected+15))
	end
end

do
	local function reply(aspect, mode)
		local impact
		local m=Match.new({[1]={{heroId="mahoraga",aspect=aspect},{heroId="lotus_healer"},{heroId="iron_warden"}},
			[2]={{heroId="ash_hunter"}}},{onEvent=function(e) if e.type=="SkillImpact" then impact=e end end})
		local caster,healer,guard,enemy=table.unpack(m.units)
		for _,u in m.units do u.nextAttackAt=math.huge end
		caster.lastParryAt,caster.lastParryTargetId=0,enemy.id
		caster.hp=caster.maxHp*.1
		guard.hp=guard.maxHp*.6
		healer.hp=healer.maxHp*.4
		assert(m:CastSkill(caster,2))
		healer:AddShield(healer.maxHp*.3)
		if mode=="dead" then guard.alive=false end
		if mode=="alone" then guard.alive=false healer.alive=false end
		if mode=="absorbed" then enemy:AddShield(enemy.maxHp) end
		m:Tick(caster.pendingSkill.impactAt)
		assert(impact)
		return impact,caster,healer,guard
	end
	local impact,caster,healer,guard=reply("physical_wheel")
	local fraction=caster.def.skills[2].allyWard
	check("Ответный разлом выбирает по сумме здоровья и щита при попадании",
		impact.recipients and impact.recipients[1]==guard.id and near(guard.shield,guard.maxHp*fraction)
		and near(impact.shieldGain,guard.shield) and near(healer.shield,healer.maxHp*.3) and caster.shield==0)
	impact,caster,healer,guard=reply("physical_wheel","dead")
	check("Ответный разлом пропускает выбывшего",impact.recipients and impact.recipients[1]==healer.id
		and near(healer.shield,healer.maxHp*(.3+fraction)) and guard.shield==0)
	impact,caster=reply("physical_wheel","alone")
	check("Ответный разлом без союзников не защищает себя",not impact.recipients and caster.shield==0)
	impact=reply("physical_wheel","absorbed")
	check("Поглощённый ответ не даёт щита",impact.damage==0 and not impact.recipients)
	for _,aspect in {"magical_wheel","spiritual_wheel"} do
		impact=reply(aspect)
		check("Щит союзника не переходит в "..aspect,not impact.recipients and not impact.shieldGain)
	end
end

-- Delayed support/parry contracts and the full current aspect skill map.
do
	local m=Match.new({[1]={{heroId="lotus_healer"},{heroId="iron_warden"}},[2]={{heroId="iron_warden"}}})
	local healer,ally=m.byTeam[1][1],m.byTeam[1][2]
	for _,u in m.units do u.nextAttackAt=math.huge end
	ally.hp=ally.maxHp-200
	SkillService.BeginCast(healer,m,0,2)
	local cast=healer.pendingSkill
	m:Tick(cast.impactAt)
	local hp=ally.hp
	healer.alive=false
	m:Tick(1)
	local expected=ally.maxHp*healer.def.skills[2].maxHp/4
	check("placed healing survives caster death",not m.ended and near(ally.hp-hp,expected))
	local after=ally.hp
	m.ended=true
	for _,pending in table.clone(m.pending) do pending.fn(cast.impactAt+5) end
	check("placed healing callbacks stop at match end",near(ally.hp,after))

	local p=Match.new({[1]={{heroId="mahoraga"}},[2]={{heroId="iron_warden"}}})
	local guardian,target=p.units[1],p.units[2]
	for _,u in p.units do u.nextAttackAt=math.huge end
	p.time=1.24;guardian.target=target
	guardian.lastParryAt=0;guardian.lastParryTargetId=target.id
	local before=target.hp
	local accepted=SkillService.BeginCast(guardian,p,p.time,2)
	local answer=guardian.pendingSkill
	check("parry answer consumes entitlement on acceptance",accepted and guardian.lastParryAt==-math.huge and guardian.lastParryTargetId==nil)
	if answer then p:Tick(answer.impactAt-p.time) end
	check("accepted parry answer lands after input window expires",accepted and answer.impactAt>1.25 and target.hp<before)

	local function answerDamage(aspect, charges)
		local duel = Match.new({[1]={{heroId="mahoraga",aspect=aspect}},[2]={{heroId="iron_warden"}}})
		local caster, defender = duel.units[1], duel.units[2]
		for _, unit in duel.units do unit.nextAttackAt = math.huge end
		caster.target = defender
		caster.lastParryAt, caster.lastParryTargetId = 0, defender.id
		for _, school in {"Physical","Magical","Spiritual"} do
			local count = math.min(charges, Config.Adaptation.MaxStacks)
			caster.adaptation.stacks[school] = count
			caster.adaptation.lastHit[school] = duel.time
			charges -= count
		end
		local hp = defender.hp
		assert(SkillService.BeginCast(caster,duel,0,2))
		duel:Tick(caster.pendingSkill.impactAt)
		return hp-defender.hp
	end
	local magicBase = answerDamage("magical_wheel",0)
	local magic = Config.Adaptation.Aspects.Damage
	check("magical answer gains damage from adaptation charges",
		magicBase > 0 and near(answerDamage("magical_wheel",4),magicBase*(1+4*magic.DamagePerStack)))
	check("magical answer respects the adaptation damage cap",
		near(answerDamage("magical_wheel",36),magicBase*(1+magic.DamageCap)))
	check("physical answer keeps its own fixed damage",
		near(answerDamage("physical_wheel",12),answerDamage("physical_wheel",0)))

	local HeroData=require(ReplicatedStorage.Shared.HeroData)
	local function copy(t)
		local c={} for k,v in t do c[k]=type(v)=="table" and copy(v) or v end return c
	end
	local function equal(a,b)
		if type(a)~="table" or type(b)~="table" then return a==b end
		for k,v in a do if not equal(v,b[k]) then return false end end
		for k in b do if a[k]==nil then return false end end
		return true
	end
	local original=copy(HeroData)
	local cases={
		{"mahoraga","magical_wheel","Magical","AdaptiveShield","ParryStrike"},
		{"mahoraga","physical_wheel","Physical","AdaptiveShield","ParryStrike"},
		{"mahoraga","spiritual_wheel","Spiritual","AdaptiveShield","ParryStrike"},
		{"pale_wanderer","blood_path","Physical","DrainStrike","Astral"},
		{"pale_wanderer","dusk_path","Magical","ManaBurn","Astral"},
		{"iron_warden","bastion","Physical","ShieldTeam","DisarmStrike"},
		{"iron_warden","war_march","Magical","ChargeNextAttack","DisarmStrike"},
		{"storm_duelist","storm_blade","Physical","ChargeNextAttack","Strike"},
		{"storm_duelist","lightning_core","Magical","ChargeNextAttack","DamageAll"},
		{"soul_reaper","harvest","Spiritual","Strike","ManaBurn"},
		{"soul_reaper","grave_chain","Magical","DisarmStrike","ManaBurn"},
		{"lotus_healer","petal_bloom","Magical","ShieldTeam","HealOverTime"},
		{"lotus_healer","moon_priest","Spiritual","ShieldTeam","HealTeam"},
		{"void_binder","void_knot","Magical","DisarmStrike","ManaBurn"},
		{"void_binder","echo_binder","Spiritual","DisarmStrike","ShieldTeam"},
		{"ash_hunter","ash_mark","Physical","MarkStrike","DamageAll"},
		{"ash_hunter","cinder_rite","Magical","ChargeNextAttack","DamageAll"},
	}
	for _,case in cases do
		local u=Unit.new(case[1],1,{aspect=case[2]})
		check("aspect skill map "..case[1].."/"..case[2],u.def.attackType==case[3] and u.def.skills[1].kind==case[4] and u.def.skills[2].kind==case[5])
		-- Editing a combat instance must never mutate the canonical hero definition.
		u.def.skills[1].manaCost=9999
	end
	check("all aspect definitions remain isolated from HeroData",equal(HeroData,original))
	local cinder=Unit.new("ash_hunter",1,{aspect="cinder_rite"})
	check("cinder charge does not inherit projectile delivery",cinder.def.skills[1].delivery==nil and cinder.def.skills[2].delivery=="Projectile")
end

-- Profile transaction contracts use a fake store; never touch a real account.
do
	local Session=require(script.Parent.ProfileSession)
	local original={coins=5,heroes={a={rank=1}},_session={token="old",expiresAt=100,jobId="A"}}
	check("profile live foreign lock refuses claim",Session.Claim(original,"new",99,180,"B")==nil)
	local claimed=Session.Claim(original,"new",100,180,"B")
	check("profile expired lock can be claimed",claimed._session.token=="new" and claimed._session.expiresAt==280)
	check("profile claim never mutates original",original._session.token=="old" and original._session.expiresAt==100)
	claimed.heroes.a.rank=4
	check("profile claim deeply isolates record",original.heroes.a.rank==1)
	local renewed=Session.Claim(original,"old",50,180,"A")
	check("profile own lock can be renewed",renewed._session.expiresAt==230)
	check("profile ownership rejects malformed or nil token",not Session.Owns({_session="bad"},"x") and not Session.Owns({},nil))
	local snapshot={coins=99,heroes={a={rank=7}}}
	local written=Session.Write(original,"old",snapshot,60,180,false)
	check("profile write includes latest snapshot and refreshes lock",written.coins==99 and written._session.token=="old" and written._session.expiresAt==240)
	written.heroes.a.rank=2
	check("profile write isolates snapshot and stored lock",snapshot.heroes.a.rank==7 and original._session.expiresAt==100)
	check("profile foreign write cannot overwrite",Session.Write(original,"new",snapshot,60,180,false)==nil)
	local released=Session.Write(original,"old",snapshot,60,180,true)
	check("profile release atomically saves latest data and removes lock",released.coins==99 and released.heroes.a.rank==7 and released._session==nil)
	check("profile release leaves caller inputs intact",original._session.token=="old" and snapshot._session==nil)

	local fake={record=Session.Clone(original),calls=0}
	function fake:UpdateAsync(key,transform)
		self.calls+=1
		local proposal=transform(Session.Clone(self.record))
		if proposal then self.record=Session.Clone(proposal) end
		return proposal
	end
	local status,result=Session.Commit(fake,"u_test","old",snapshot,60,180,false)
	check("profile commit reports committed save",status=="saved" and result.coins==99 and fake.calls==1)
	status,result=Session.Commit(fake,"u_test","old",{coins=123},61,180,true)
	check("profile commit reports atomic release",status=="released" and fake.record.coins==123 and fake.record._session==nil)

	local failed={record=Session.Clone(original)}
	function failed:UpdateAsync(key,transform)
		transform(Session.Clone(self.record))
		error("simulated failure after callback before commit")
	end
	status=Session.Commit(failed,"u_test","old",snapshot,60,180,true)
	check("profile callback execution does not prove release",status=="error" and failed.record.coins==5 and failed.record._session.token=="old")
	local conflict={record=Session.Clone(original)}
	function conflict:UpdateAsync(key,transform)
		transform(Session.Clone(self.record)) -- an abandoned candidate
		self.record._session.token="new"
		return transform(Session.Clone(self.record)) -- final retry cannot own lock
	end
	status=Session.Commit(conflict,"u_test","old",snapshot,60,180,true)
	check("profile retried release cannot inherit callback success",status=="ownership_lost" and conflict.record._session.token=="new" and conflict.record.coins==5)
	local retried={record=Session.Clone(original)}
	function retried:UpdateAsync(key,transform)
		local first=transform(Session.Clone(self.record))
		local second=transform(Session.Clone(self.record))
		self.record=second
		return second
	end
	status=Session.Commit(retried,"u_test","old",snapshot,60,180,true)
	check("profile repeated transform releases same latest snapshot",status=="released" and retried.record.coins==99 and retried.record._session==nil)
end

-- Alternative innate effects are resolved by the normal server damage and attack paths.
do
	local dusk = Unit.new("pale_wanderer", 1, { aspect = "dusk_path" })
	local target = Unit.new("iron_warden", 2)
	dusk.hp -= 100
	local start = dusk.hp
	AttackService.TryAttack(dusk, target, 1)
	check("dusk does not heal on basic attacks", dusk.hp == start)
	local damage = hit(target, 80, "Magical", 2, { source = dusk, tag = "skill" })
	local life = Config.Lifesteal
	local base = dusk:GetAttr("Arcanum") * life.PerArcanum + dusk:GetAttr("Might") * life.PerMight
	check("dusk heals from skill health damage", near(dusk.hp - start, damage * math.min(life.Cap, base * 1.65)))
	check("resonance records only restored life", near(dusk.stats.lifeRestored or 0, dusk.hp - start))
end

do
	local storm = Unit.new("storm_duelist", 1, { aspect = "lightning_core" })
	local target = Unit.new("iron_warden", 2)
	local basic = AttackService.TryAttack(storm, target, 1).damage
	storm.attackCount, storm.nextAttackAt = 3, 0
	local fourth = AttackService.TryAttack(storm, target, 2).damage
	check("lightning fourth attack deals thirty percent more", near(fourth, basic * 1.3))
	storm.attackCount, storm.nextAttackAt = 3, 0
	target.guardFocus = 1
	check("lightning fourth attack permits counter", AttackService.TryAttack(storm, target, 3).countered)
	local blade = Unit.new("storm_duelist", 1)
	local guard = Unit.new("iron_warden", 2)
	blade.attackCount = 3
	guard.guardFocus = 1
	local parry = AttackService.TryAttack(blade, guard, 1)
	check("storm blade fourth attack can be blocked but not countered", parry.blocked and not parry.countered)
	check("storm progress counts special hits but not blocks", storm.stats.stormHits == 1
		and (blade.stats.stormHits or 0) == 0)
end

do
	local reaper = Unit.new("soul_reaper", 1, { aspect = "grave_chain" })
	local target = Unit.new("iron_warden", 2)
	reaper.mana = reaper.maxMana - 10
	target.magicResist = 0
	local result = AttackService.TryAttack(reaper, target, 1)
	check("grave chain keeps reduced percent damage", near(result.damage, reaper.attackDamage + target.maxHp * 0.0125))
	check("grave chain refunds three mana on health hit", near(reaper.mana, reaper.maxMana - 7))
	reaper.nextAttackAt = 0
	target.shield = target.maxHp
	AttackService.TryAttack(reaper, target, 2)
	check("grave chain no refund when shield absorbs damage", near(reaper.mana, reaper.maxMana - 7))
end

do
	local echo = Unit.new("void_binder", 1, { aspect = "echo_binder" })
	local target = Unit.new("iron_warden", 2)
	local mana = target.mana
	local result = AttackService.TryAttack(echo, target, 1)
	check("echo converts health damage to shield instead of burning mana", target.mana == mana and near(echo.shield, result.damage * 0.225))
	echo.nextAttackAt = 0
	echo.shield = echo.maxHp * 0.08 - 1
	AttackService.TryAttack(echo, target, 2)
	check("echo personal shield observes its cap", near(echo.shield, echo.maxHp * 0.08))
	local knot = Unit.new("void_binder", 1)
	local blocked = AttackService.TryAttack(knot, target, 3)
	check("passive block stops mana burn and quest credit", blocked.blocked and target.mana == mana and not knot.stats.voidHits)
	AttackService.TryAttack(knot, target, 5)
	check("base void knot still burns mana and grants no shield", near(target.mana, mana * 0.96) and knot.shield == 0)
	check("both void aspects earn their signature progress", knot.stats.voidHits == 1 and echo.stats.voidHits == 2)
end

-- Аура лечит только живых союзников. Вклад не зависит от шага симуляции.
for _, aspect in {"petal_bloom", "moon_priest"} do
	local m = Match.new({{{heroId="lotus_healer",aspect=aspect},{heroId="iron_warden"},{heroId="ash_hunter"}},{{heroId="void_binder"}}})
	local healer, ally, fallen, enemy = table.unpack(m.units)
	ally.hp -= 100
	fallen.hp, fallen.alive = 0, false
	enemy.hp -= 100
	local start, other = ally.hp, enemy.hp
	local rate = healer.def.innate.auraHpPerSecond
	for i=1,30 do healer:Fire("Tick", 1/30, i/30, m) end
	check(aspect.." aura total", rate > 0 and near(ally.hp - start, ally.maxHp * rate))
	check(aspect.." aura credits effective healing", near(healer.stats.healing, ally.hp - start))
	check(aspect.." aura excludes enemy and fallen", enemy.hp == other and fallen.hp == 0)
end

-- Signature progression records actual server combat outcomes.
do
	local lotus = Unit.new("lotus_healer", 1)
	local ally = Unit.new("iron_warden", 1)
	ally.hp -= 10
	ally:Heal(120, lotus)
	ally:Heal(120, lotus)
	check("lotus resonance excludes overheal", near(lotus.stats.healing or 0, 10))
end

do
	local m = Match.new({[1]={{heroId="soul_reaper"}},[2]={{heroId="iron_warden"}}})
	local reaper, target = m.units[1], m.units[2]
	reaper.target = target
	local before = target.mana
	SkillService.Cast(reaper, m, 1, 2)
	check("reaper resonance uses actual burned mana",
		before > target.mana and near(reaper.stats.manaReaped or 0, before - target.mana))
end

for _, aspect in {"ash_mark", "cinder_rite"} do
	local m = Match.new({[1]={{heroId="ash_hunter", aspect=aspect}},[2]={{heroId="iron_warden"}}})
	local ash, target = m.units[1], m.units[2]
	ash.target = target
	SkillService.Cast(ash, m, 1, 1)
	if aspect == "cinder_rite" then AttackService.TryAttack(ash, target, 2) end
	check("both ash aspects earn signature progress: " .. aspect, ash.stats.ashTechniques == 1)
end

do
	local Migration = require(script.Parent.ProfileMigration)
	local Legacy = require(script.Parent.ProfileSession)
	local defaults = { coins = 0, portal = { opened = 0, capsules = 0 }, heroes = {} }
	local store = {
		record = { coins = 259, portal = { opened = 5 }, heroes = { guardian = { stats = { wins = 4 } } },
			_session = { token = "old", expiresAt = 123 } },
		writes = 0,
	}
	function store:UpdateAsync(_, transform)
		self.writes += 1
		local nextRecord = transform(self.record)
		if self.fail then error("simulated failure after transform") end
		if nextRecord then self.record = nextRecord end
		return nextRecord
	end
	local data = { coins = 0 }
	check("migration waits for existing legacy writer", not Migration.importLegacy(data, store, "test", defaults, 100)
		and data.coins == 0 and store.record._session.token == "old")
	store.fail = true
	check("migration only accepts committed legacy ownership", not Migration.importLegacy(data, store, "test", defaults, 124)
		and data._legacyImported == nil and store.record._session.token == "old")
	store.fail = false
	check("migration preserves progress and nested fields", Migration.importLegacy(data, store, "test", defaults, 124)
		and data._legacyImported and data.coins == 259 and data.portal.opened == 5 and data.portal.capsules == 0
		and data.heroes.guardian.stats.wins == 4 and data._session == nil)
	check("frozen profile rejects late legacy reader and writer", Legacy.Claim(store.record, "old", 125, 180, "server") == nil
		and Legacy.Write(store.record, "old", {coins = 0}, 125, 180, false) == nil)
	data.coins = 260
	local writes = store.writes
	check("migrated profile keeps new progress and skips old store", Migration.importLegacy(data, store, "test", defaults, 126)
		and data.coins == 260 and store.writes == writes)
	local retry = {}
	check("migration can resume from frozen data after interrupted transfer", Migration.importLegacy(retry, store, "test", defaults, 127)
		and retry.coins == 259 and retry._legacyImported)
end

do
	local CrossServerQueue = require(script.Parent.CrossServerQueue)
	local Persistence = require(script.Parent.ProfileSession)
	local Q = require(ReplicatedStorage.Shared.MatchQueueConfig)
	local map = { states = {} }
	function map:UpdateAsync(key, transform)
		-- Exercise rereads and callback retries without relying on side effects in the transform.
		transform(Persistence.Clone(self.states[key]))
		if self.fail then error("simulated failure before MemoryStore commit") end
		local nextState = transform(Persistence.Clone(self.states[key]))
		if nextState then self.states[key] = Persistence.Clone(nextState) end
		return nextState
	end
	function map:GetAsync(key)
		return Persistence.Clone(self.states[key])
	end
	local serverA, serverB = CrossServerQueue.new(map), CrossServerQueue.new(map)
	local a = { userId = 1, nonce = "q1", job = "a", size = 2, mmr = 1000 }
	local b = { userId = 2, nonce = "q2", job = "b", size = 2, mmr = 1050 }
	local incompatible = { userId = 3, nonce = "q3", job = "b", size = 1, mmr = 1000 }
	check("cloud queue accepts tickets by team-size bucket", serverA:join(a, 100) and serverB:join(incompatible, 100)
		and not serverA:reserve(2, "a", "m0", 100))
	check("cloud queue refuses replacement by different nonce", not serverB:join({
		userId = 1, nonce = "old", job = "b", size = 2, mmr = 1000,
	}, 101))
	serverB:join(b, 101)
	map.fail = true
	local failed, why = serverA:reserve(2, "a", "m1", 102)
	map.fail = false
	check("cloud queue does not dispatch a failed reservation write", not failed and why == "queue_unavailable")
	local pair = serverA:reserve(2, "a", "m1", 102)
	check("cloud queue reserves two different servers atomically", pair and pair[1].userId == 1 and pair[2].userId == 2
		and not serverB:reserve(2, "b", "m2", 102))
	check("cloud queue retries an existing reservation by token", #serverA:reserve(2, "a", "m1", 103) == 2)
	check("cloud queue cancellation releases the other player", serverB:cancel(b, 104)
		and not serverA:refresh(a, 104).reservation
		and not serverA:commit(pair, "m1", {accessCode = "old"}, 104))
	serverB:join(b, 105)
	local stale = serverA:reserve(2, "a", "stale", 106)
	local later = 106 + Q.ReservationTtl
	serverA:refresh(a, 110)
	serverB:refresh(b, 110)
	local fresh = serverB:reserve(2, "b", "fresh", later)
	check("cloud reservation expires without losing renewed tickets", stale and fresh and #fresh == 2
		and not serverA:commit(stale, "stale", {accessCode = "old"}, later))
	check("failed allocation releases both reservations without resetting queue age",
		serverB:releaseReservation(fresh, "fresh", later)
		and not serverA:refresh(a, later).reservation
		and not serverB:refresh(b, later).reservation
		and serverA:refresh(a, later).joinedAt == fresh[1].joinedAt
		and serverB:refresh(b, later).joinedAt == fresh[2].joinedAt)
	local failedPair = fresh
	fresh = serverB:reserve(2, "b", "fresh", later)
	check("both tickets can be reserved again immediately", fresh and #fresh == 2)
	check("late release for older token preserves current reservation",
		not serverA:releaseReservation(failedPair, "stale", later))
	local ready = serverB:commit(fresh, "fresh", { privateServerId = "reserved-id", accessCode = "code" }, later)
	check("release never clears published assignments", not serverB:releaseReservation(fresh, "fresh", later))
	local ticketA, ticketB = serverA:refresh(a, later), serverB:refresh(b, later)
	check("cloud commit assigns the same destination to both servers", ready and ticketA.assignment.accessCode == "code"
		and ticketA.assignment.privateServerId == ticketB.assignment.privateServerId)
	check("cloud commit is idempotent and assigned tickets cannot be cancelled", not serverA:cancel(a, later)
		and serverB:commit(fresh, "fresh", { accessCode = "other" }, later).accessCode == "code")
	local first = {userId = 1, token = "fresh", size = 2}
	local second = {userId = 2, token = "fresh", size = 2}
	check("reserved server accepts only the assigned private server and user", serverA:arrival(first, "reserved-id", later)
		and not serverA:arrival(first, "other", later)
		and not serverA:arrival({userId = 3, token = "fresh", size = 2}, "reserved-id", later))
	check("cloud assignment rejects wrong reserved-server token", not serverA:arrival({
		userId = 1, token = "stale", size = 2,
	}, "reserved-id", later))
	check("reserved match launch is locked to one job", serverA:claimMatch(first, second, "reserved-id", "actual-job", later)
		and serverA:claimMatch(first, second, "reserved-id", "actual-job", later)
		and not serverB:claimMatch(first, second, "reserved-id", "split-platform-job", later))
	check("departure cleanup preserves an already started match",
		not serverA:abandonDeparture(a, "fresh", later))
	local retryTime = later + Q.AssignmentTtl
	check("cloud assignments expire", not serverA:refresh(a, retryTime))
	serverA:join(a, retryTime)
	serverB:join(b, retryTime)
	local retryPair = serverA:reserve(2, "a", "retry", retryTime)
	serverA:commit(retryPair, "retry", {privateServerId = "retry-server", accessCode = "code"}, retryTime)
	check("outdated departure cannot clear a new assignment",
		not serverA:abandonDeparture(a, "fresh", retryTime))
	local nextTicket = table.clone(a)
	nextTicket.nonce = "rejoined"
	check("failed departure allows immediate requeue", serverA:abandonDeparture(a, "retry", retryTime)
		and serverA:join(nextTicket, retryTime))
	local oldA = {userId = 1, token = "retry", size = 2}
	local oldB = {userId = 2, token = "retry", size = 2}
	check("departed partner can return without launching the abandoned match",
		serverB:arrival(oldB, "retry-server", retryTime)
		and not serverB:claimMatch(oldA, oldB, "retry-server", "late-job", retryTime))

	-- A closer pair on other jobs must not hide a valid local candidate.
	local search = CrossServerQueue.new(setmetatable({ states = {} }, { __index = map }))
	local targetMmr = 1000
	local closeGap = math.floor(Q.BaseTolerance / 4)
	local localGap = Q.BaseTolerance - math.floor(closeGap / 2)
	local remoteA = { userId = 1, nonce = "r1", job = "remote-a", size = 2, mmr = targetMmr }
	local remoteB = { userId = 2, nonce = "r2", job = "remote-b", size = 2, mmr = targetMmr + closeGap }
	local localTicket = { userId = 3, nonce = "l1", job = "local", size = 2, mmr = targetMmr - localGap }
	search:join(remoteA, 100)
	search:join(remoteB, 100)
	search:join(localTicket, 100)
	check("cloud queue refuses pairs with neither player from the reserving job",
		not search:reserve(2, "unrelated", "none", 100))
	local localPair = search:reserve(2, "local", "local-pair", 100)
	check("cloud queue ranks eligible local pair despite closer remote-only pair",
		localPair and localPair[1].userId == remoteA.userId and localPair[2].userId == localTicket.userId)
end

do
	local Dispatch = require(script.Parent.MatchDispatch)
	local token = "12345678-9abc-4def-8123-456789abcdef"
	local data = {SourceGameId = 10, SourcePlaceId = 20, TeleportData = {token = token, size = 2}}
	local rider = Dispatch.readJoin(data, 10, 20, 7)
	check("reserved route uses actual Player userId", rider and rider.userId == 7 and rider.token == token)
	check("reserved route rejects another experience or place", not Dispatch.readJoin(data, 11, 20, 7)
		and not Dispatch.readJoin(data, 10, 21, 7))
	data.TeleportData.size = 0/0
	check("reserved route rejects invalid size", not Dispatch.readJoin(data, 10, 20, 7))
end

do
	local a, b = {}, {}
	local teams = {
		[1] = {{heroId = "ash_hunter", owner = a}},
		[2] = {{heroId = "iron_warden", owner = b}, {heroId = "lotus_healer", isBot = true}},
	}
	local events = {}
	local match = Match.new(teams, {rated = true, onEvent = function(e) table.insert(events, e) end})
	local attacker, defender = match.byTeam[1][1], match.byTeam[2][1]
	match.time = Config.PlayerActivity.WarnAfter
	match:RecordActivity(defender)
	match:UpdateActivity()
	check("idle warning goes only to inactive owner", #events == 1 and events[1].type == "IdleWarning" and events[1].recipient == a)
	attacker.target = defender
	match:SetTarget(attacker, defender)
	check("same target does not reset idle", match.activity[a].warned and match.activity[a].lastAt == 0)
	match:Emit({type = "Attack", target = attacker.id, blocked = true})
	check("automatic defences never extend idle time", match.activity[a].warned and match.activity[a].lastAt == 0)
	match:Emit({type = "SkillCast", caster = attacker.id})
	check("active choice clears idle warning", not match.activity[a].warned and match.activity[a].lastAt == match.time
		and events[#events - 1].type == "IdleResumed")
	match.time = Config.PlayerActivity.ForfeitAfter + Config.PlayerActivity.WarnAfter
	match:RecordActivity(defender)
	match:UpdateActivity()
	check("PvP ends after idle timeout with active opponent victory", match.ended and match.winner == 2 and match.finishReason == "idle")
	check("result can only be committed once", not match:Finish(1, "disconnect") and match.winner == 2)

	local both = Match.new(teams, {rated = true})
	both.time = Config.PlayerActivity.ForfeitAfter
	both:UpdateActivity()
	check("both idle players produce a draw", both.ended and both.winner == nil)

	local dead = Match.new(teams, {rated = true})
	dead.byTeam[2][1].alive = false
	dead.time = Config.PlayerActivity.ForfeitAfter
	dead:RecordActivity(dead.byTeam[1][1])
	dead:UpdateActivity()
	check("dead owner is exempt while allied bots keep fighting", not dead.ended)
	check("departure immediately ends PvP while allied bots are still alive", dead:ForfeitPlayer(b)
		and dead.ended and dead.winner == 1 and dead.finishReason == "disconnect")

	local training = Match.new(teams)
	training.time = Config.PlayerActivity.ForfeitAfter
	training:UpdateActivity()
	check("training has no idle deadline", not training.ended)
end

-- Authored clips must reach their contact poses on the server's timeline,
-- including when a client first plays the action with some age.
do
	local bindings = require(ReplicatedStorage.Shared.HeroAnimationBindings)
	local template = Instance.new("Folder")
	local context = {releaseIn = .32, impactIn = .64}
	template:SetAttribute("WingShotReleaseTime", .47)
	template:SetAttribute("WingShotImpactTime", 1.3)
	local timeline = bindings.timeline(template, "WingShot", 2.4, 1, context)
	local release = bindings.sampleTimeline(timeline, .32)
	local impact = bindings.sampleTimeline(timeline, .64)
	local late, lateSpeed = bindings.sampleTimeline(timeline, .82)
	check("authored release and impact follow combat points", math.abs(release - .47) < .001 and math.abs(impact - 1.3) < .001)
	check("late entry seeks to the correct recovery point", math.abs(late - 1.85) < .001 and lateSpeed > 3)
	template:SetAttribute("WingShotReleaseTime", 1.7)
	local impactOnly = bindings.timeline(template, "WingShot", 2.4, 1, context)
	check("invalid release retains valid impact", #impactOnly == 3 and impactOnly[2][2] == 1.3)
	local legacy = bindings.timeline(template, "UnmarkedClip", 2.4, 1, context)
	local midpoint, speed = bindings.sampleTimeline(legacy, .5)
	check("clips without markers keep proportional playback", #legacy == 2 and midpoint == 1.2 and speed == 2.4)
	template:Destroy()
end

do
	local owner, stranger = {}, {}
	local m = Match.new({{{heroId="iron_warden",owner=owner}},{{heroId="lotus_healer"}}},{rated=true})
	local u = m.byTeam[1][1]
	check("auto disabled before start", not m:SetAutoSkills(owner,true))
	m.started = true
	check("auto requires living owner and boolean", not m:SetAutoSkills(stranger,true) and not m:SetAutoSkills(owner,1))
	check("auto enabled by owner", m:SetAutoSkills(owner,true))
	m:Tick(.05)
	check("auto spends mana only on owned hero", u.mana < u.maxMana and m.byTeam[2][1].mana == m.byTeam[2][1].maxMana)
	check("auto does not reset idle", m.activity[owner].lastAt == 0)
	check("auto can be turned off", m:SetAutoSkills(owner,false) and not m.autoSkills[owner])
	m:Finish(1)
	check("auto disabled after finish", not m:SetAutoSkills(owner,true))
end

do
	local Bot = require(script.Parent.Bot)
	local function duel(hero)
		local m = Match.new({{{heroId=hero,isBot=true}},{{heroId="iron_warden"}}})
		m.started = true
		m.time = Config.BotAI.SkillOpening
		local u = m.byTeam[1][1]
		u.botBuyAt = math.huge
		u.ultReadyAt = math.huge
		return m,u,m.byTeam[2][1]
	end
	local m,u = duel("lotus_healer")
	m.guidedPractice = true
	u.hp = u.maxHp / 2
	Bot.Update(m,m.time)
	check("bot prioritizes recovery over shield", u.skillReadyAt[2] and not u.skillReadyAt[1])
	check("practice gives extra response time", u.botSkillAt == m.time + Config.BotAI.PracticeSpacing)
	local healthy,h = duel("lotus_healer")
	Bot.Update(healthy,healthy.time)
	check("healthy team gets protection instead of overheal", h.skillReadyAt[1] and not h.skillReadyAt[2])
	local reserve,r = duel("storm_duelist")
	r.ultReadyAt = 0
	r.mana = r.def.ult.manaCost
	Bot.Update(reserve,reserve.time)
	check("bot saves mana for upcoming ultimate", not next(r.skillReadyAt))
	local closed,b = duel("ash_hunter")
	closed:Finish(2,"disconnect")
	Bot.Update(closed,closed.time)
	check("bot does not act after opponent left", b.botThinkAt == 0 and not b.target and not next(b.skillReadyAt))
	local guard,g,t = duel("iron_warden")
	t:AddStatus("Disarmed",guard.time+2)
	Bot.Update(guard,guard.time)
	check("bot avoids overlapping disarms", g.skillReadyAt[1] and not g.skillReadyAt[2])
	for _,hero in {"iron_warden","ash_hunter"} do
		local last, actor, victim = duel(hero)
		last.time = Config.BotAI.UltMinCombatTime
		actor.ultReadyAt = 0
		actor.mana = actor.maxMana
		actor.botSkillAt = math.huge
		victim.hp = victim.maxHp / 2
		victim:AddStatus("Disarmed", last.time + Config.BotAI.ThinkInterval)
		Bot.Update(last,last.time)
		check("no duplicate ultimate disarm " .. hero, actor.stats.ults == 0)
		last.time += Config.BotAI.ThinkInterval + 0.01
		Bot.Update(last,last.time)
		check("ultimate against final enemy " .. hero, actor.stats.ults == 1)
	end
	local opener,o = duel("ash_hunter")
	opener.time = 0
	Bot.Update(opener,0)
	check("opening stays readable", not next(o.skillReadyAt))
	opener.time = Config.BotAI.SkillOpening
	Bot.Update(opener,opener.time)
	check("bot opens with mark", o.skillReadyAt[1] ~= nil)
	local area = Match.new({{{heroId="ash_hunter",isBot=true}},{{heroId="iron_warden"},{heroId="lotus_healer"}}})
	area.started = true
	area.time = Config.BotAI.SkillOpening
	local hunter = area.byTeam[1][1]
	hunter.ultReadyAt = area.time + hunter.def.ult.cooldown
	hunter.botBuyAt = math.huge
	hunter.mana = hunter.def.skills[1].manaCost
	Bot.Update(area,area.time)
	check("bot saves for area skill with multiple targets", not next(hunter.skillReadyAt))
	area.time += Config.BotAI.ThinkInterval
	hunter.mana = hunter.def.skills[2].manaCost
	Bot.Update(area,area.time)
	check("bot casts area skill when affordable", hunter.skillReadyAt[2] ~= nil and hunter.mana == 0)
end

do
	local king = Unit.new("undead_king", 1)
	local function hit()
		king:Fire("DealtDamage", {tag="attack", final=5})
	end
	king:Fire("DealtDamage", {tag="skill", final=5})
	king:Fire("DealtDamage", {tag="attack", final=0})
	hit()
	hit()
	check("king counts only damaging attacks", king.shield == 0)
	hit()
	check("king third hit protects", king.stats.winterCycles == 1 and king.shield == king.maxHp * king.def.innate.frostShield)
	for _ = 1, 12 do hit() end
	check("king shield cap", math.abs(king.shield - king.maxHp * king.def.innate.shieldCap) < .001)
	local legion = Unit.new("undead_king", 1, {aspect="frozen_host"})
	check("king aspect isolated", legion.def.skills[1].kind == "ShieldTeam" and king.def.skills[1].kind == "DrainStrike")
end

do
	local Bot = require(script.Parent.Bot)
	for _, id in {"void_binder", "pale_wanderer"} do
		local function trial(blocked)
			local picked
			local m = Match.new({{{heroId=id, isBot=true}}, {{heroId="lotus_healer"}, {heroId="ash_hunter"}}}, {
				onEvent = function(e) if e.type == "Cutscene" then picked = e.target end end,
			})
			local bot, weak, threat = table.unpack(m.units)
			m.time = Config.BotAI.UltMinCombatTime
			bot.target = weak
			weak.hp = weak.maxHp * .1
			if blocked then
				threat:AddStatus(blocked, m.time + bot.def.ult.duration)
				weak:AddStatus("Disarmed", m.time + bot.def.ult.duration)
			end
			local mana = bot.mana
			Bot.Update(m, m.time)
			if blocked then
				check(id.." skips "..blocked, not picked and bot.mana == mana and bot.stats.ults == 0)
			else
				check(id.." disarms threat without switching attacks", picked == threat.id and bot.target == weak)
				m:Tick(bot.def.ult.sceneTime)
				check(id.." applies control to selected enemy", threat:HasStatus("Disarmed", m.time) and not weak:HasStatus("Disarmed", m.time))
			end
		end
		trial(nil)
		trial("Disarmed")
		trial("Untargetable")
	end
end

do
	local Bot = require(script.Parent.Bot)
	for _, first in {1, 2} do
		local m = Match.new({{{heroId="lotus_healer", isBot=true}}, {{heroId="ash_hunter", isBot=true}}})
		local original = m.units[1]
		withRng(first == 2 and 0 or 1, function() Bot.Update(m, 0) end)
		check("initiative preserves roster "..first, m.botTurnOrder[1].team == first and m.units[1] == original)
		m.byTeam[first][1].alive = false
		Bot.Update(m, Config.BotAI.ThinkInterval)
		check("refresh live targets "..first, #m.botEnemies == 0 and m.botTurnOrder[1].team == first)
	end
end

do
	local Bot = require(script.Parent.Bot)
	local function duo()
		local m = Match.new({
			{{heroId="pale_wanderer", isBot=true}, {heroId="void_binder", isBot=true}},
			{{heroId="lotus_healer"}, {heroId="ash_hunter"}, {heroId="storm_duelist"}},
		})
		local a, b, weak = table.unpack(m.units)
		weak.hp = 1
		a.target, b.target = weak, weak
		m.time = Config.BotAI.UltMinCombatTime
		Bot.Update(m, m.time)
		return m, a, b, weak
	end
	local m, a, b, weak = duo()
	local x, y = a.pendingDisarmTarget, b.pendingDisarmTarget
	check("allies reserve distinct threats", x and y and x ~= y and x ~= weak and y ~= weak)
	m:Tick(a.def.ult.sceneTime)
	check("allies apply both disarms", x and y and x:HasStatus("Disarmed",m.time) and y:HasStatus("Disarmed",m.time))
	check("reservations released", not a.pendingDisarmTarget and not b.pendingDisarmTarget)
	local retry, first, second, fallback = duo()
	first.pendingDisarmTarget:AddStatus("Untargetable",retry.time + first.def.ult.duration)
	local reserved = second.pendingDisarmTarget
	retry:Tick(first.def.ult.sceneTime)
	check("lost target respects allied reservation", fallback:HasStatus("Disarmed",retry.time) and reserved:HasStatus("Disarmed",retry.time))
end

do
	local function winter(aspect)
		local log = {}
		local m = Match.new({
			{{heroId="undead_king", aspect=aspect}, {heroId="ash_hunter"}, {heroId="iron_warden"}},
			{{heroId="storm_duelist"}, {heroId="pale_wanderer"}},
		}, {onEvent=function(e) log[e.type]=e end})
		for _,u in m.units do u.nextAttackAt=math.huge end
		local king, target = m.byTeam[1][1], m.byTeam[2][1]
		king.target=target
		return m, king, target, log
	end
	local m,king,target,events = winter("frozen_host")
	local ally, fallen = m.byTeam[1][2],m.byTeam[1][3]
	fallen.alive=false
	m:CastSkill(king,1)
	check("no frost ward before impact",not events.WinterWard and ally.shield==0)
	m:Tick(Config.SkillTiming.ImpactByKind.ShieldTeam)
	local shield = events.WinterWard
	check("frost ward covers living allies",shield and #shield.recipients==2 and shield.recipients[1]==king.id
		and shield.recipients[2]==ally.id and ally.shield>0 and fallen.shield==0 and target.shield==0)
	m,king,target,events = winter("frost_throne")
	m:CastSkill(king,2)
	m:Tick(Config.SkillTiming.ImpactByKind.DisarmStrike)
	local effect=events.SkillImpact
	check("winter chains follow server duration",effect and effect.target==target.id
		and effect.disarmFor==king.def.skills[2].duration and target:HasStatus("Disarmed",m.time))
	m,king,target,events = winter("frost_throne")
	m:CastSkill(king,2)
	king:AddStatus("Stunned",king.def.skills[2].duration)
	m:Tick(Config.SkillTiming.ImpactByKind.DisarmStrike)
	check("interruption produces no chains",events.SkillCancelled and not events.SkillImpact and not target:HasStatus("Disarmed",m.time))
	m,king,target,events = winter("frost_throne")
	m:CastUlt(king)
	check("court telegraph precedes damage",not events.WinterShatter and target.hp==target.maxHp)
	m.byTeam[2][2].alive=false
	m:Tick(king.def.ult.sceneTime)
	local burst=events.WinterShatter
	check("court only hits remaining opponents",burst and #burst.recipients==1 and burst.recipients[1]==target.id and target.hp<target.maxHp)
end

do
	local function review(aspect)
		local log = {}
		local m = Match.new({
			{{heroId="iron_warden",aspect=aspect},{heroId="lotus_healer"},{heroId="ash_hunter"}},
			{{heroId="storm_duelist"},{heroId="void_binder"},{heroId="pale_wanderer"}},
		}, {onEvent=function(e) log[e.type]=e end})
		for _,u in m.units do u.nextAttackAt=math.huge end
		local caster = m.byTeam[1][1]
		caster.target=m.byTeam[2][1]
		return m,caster,log
	end
	local m,caster,log=review("bastion")
	local fallen=m.byTeam[1][2]
	fallen.alive=false
	m:CastSkill(caster,1)
	check("bastion waits for contact",not log.IronWard and caster.shield==0)
	m:Tick(Config.SkillTiming.ImpactByKind.ShieldTeam)
	local ward=log.IronWard
	check("bastion crests only for living allies",ward and ward.caster==caster.id and #ward.recipients==2
		and ward.recipients[1]==caster.id and ward.recipients[2]==m.byTeam[1][3].id
		and caster.shield>0 and fallen.shield==0 and caster.target.shield==0)
	m,caster,log=review("war_march")
	m:CastSkill(caster,1)
	m:Tick(Config.SkillTiming.ImpactByKind.ChargeNextAttack)
	check("march has charge without bastion",not log.IronWard and caster.shield==0 and caster:HasStatus("ChargedAttack",m.time))
	m,caster,log=review("bastion")
	m:CastSkill(caster,2)
	m:Tick(Config.SkillTiming.ImpactByKind.DisarmStrike)
	local impact=log.SkillImpact
	check("warden seal length",impact and impact.disarmFor==caster.def.skills[2].duration and impact.target==caster.target.id
		and caster.target:HasStatus("Disarmed",m.time))
	m,caster,log=review("bastion")
	m:CastSkill(caster,1)
	caster:AddStatus("Stunned",caster.def.skills[1].cooldown)
	m:Tick(Config.SkillTiming.ImpactByKind.ShieldTeam)
	check("cancelled ward is invisible",log.SkillCancelled and not log.IronWard and caster.shield==0)
	m,caster,log=review("bastion")
	m:CastUlt(caster)
	check("verdict waits for end of scene",not log.IronVerdict and not caster.target:HasStatus("Disarmed",m.time))
	m.byTeam[2][2].alive=false
	m:Tick(caster.def.ult.sceneTime)
	local verdict=log.IronVerdict
	check("verdict marks actual surviving opponents",verdict and verdict.disarmFor==caster.def.ult.duration and #verdict.recipients==2
		and verdict.recipients[1]==caster.target.id and verdict.recipients[2]==m.byTeam[2][3].id
		and caster.target:HasStatus("Disarmed",m.time) and not m.byTeam[2][2]:HasStatus("Disarmed",m.time))
end

do
	local function setupStorm(aspect)
		local log={}
		local m=Match.new({
			{{heroId="storm_duelist",aspect=aspect}},
			{{heroId="lotus_healer"},{heroId="iron_warden"},{heroId="ash_hunter"}},
		},{onEvent=function(e) log[e.type]=e end})
		local caster=m.byTeam[1][1]
		local a,b,c=table.unpack(m.byTeam[2])
		caster.target=b
		for _,u in m.units do u.nextAttackAt=math.huge end
		return m,log,caster,a,b,c
	end
	local m,log,d,a,b,c=setupStorm("storm_blade")
	m:CastSkill(d,2)
	check("squall waits for hit",not log.SkillImpact and b.hp==b.maxHp)
	m:Tick(Config.SkillTiming.ImpactByKind.Strike)
	local hit=log.SkillImpact
	check("squall only on selected target",hit and hit.kind=="Strike" and #hit.recipients==1 and hit.recipients[1]==b.id
		and b.hp<b.maxHp and a.hp==a.maxHp and c.hp==c.maxHp)
	m,log,d,a,b,c=setupStorm("lightning_core")
	m:CastSkill(d,2)
	a:AddShield(a.maxHp)
	b:AddStatus("Untargetable",d.def.skills[2].cooldown)
	m:Tick(Config.SkillTiming.ImpactByKind.DamageAll)
	hit=log.SkillImpact
	check("fork includes absorbed hit and omits astral",hit and hit.kind=="DamageAll" and #hit.recipients==2 and hit.recipients[1]==a.id
		and hit.recipients[2]==c.id and a.hp==a.maxHp and a.shield<a.maxHp and b.hp==b.maxHp and c.hp<c.maxHp)
	m,log,d,a,b,c=setupStorm("lightning_core")
	m:CastSkill(d,2)
	d:AddStatus("Stunned",d.def.skills[2].cooldown)
	m:Tick(Config.SkillTiming.ImpactByKind.DamageAll)
	check("cancelled fork emits no contact",log.SkillCancelled and not log.SkillImpact and a.hp==a.maxHp and c.hp==c.maxHp)
	m,log,d,a,b,c=setupStorm("storm_blade")
	m:CastUlt(d)
	check("tempest wind before hits",not log.TempestImpact and a.hp==a.maxHp)
	b:AddStatus("Untargetable",d.def.ult.cooldown)
	c.alive=false
	m:Tick(d.def.ult.sceneTime)
	hit=log.TempestImpact
	check("tempest impact skips unavailable enemies",hit and #hit.recipients==1 and hit.recipients[1]==a.id and a.hp<a.maxHp and b.hp==b.maxHp)
	m,log,d,a,b,c=setupStorm("lightning_core")
	m:CastSkill(d,1)
	m:Tick(Config.SkillTiming.ImpactByKind.ChargeNextAttack)
	check("storm primed without attacking",d:HasStatus("ChargedAttack",m.time) and not log.AttackWindup)
	d.nextAttackAt=m.time
	m:Tick(.01)
	check("charged windup consumes one charge",log.AttackWindup and log.AttackWindup.charged and not d:HasStatus("ChargedAttack",m.time))
	m:Tick(Config.AttackTiming.MaxDuration)
	check("storm contact retains charged flag",log.Attack and log.Attack.charged and b.hp<b.maxHp)
end

do
	local unit=Unit.new("pale_wanderer",1)
	local victim=Unit.new("iron_warden",2)
	unit.hp=100
	unit.bonus.Lifesteal=.48
	unit.goldPerDamage=1
	local before=unit.gold
	victim.hp=10
	victim.shield=5
	local ctx={target=victim,source=unit,tag="attack",damageType="Pure",amount=1000,now=1}
	local loss=DamageService.Apply(ctx)
	check("overkill pays only for real hp",loss==10 and ctx.overkill==985 and unit.gold-before==10 and unit.stats.damage==10)
	check("combined leech cap",near(unit.hp,100+10*Config.Lifesteal.Cap))
	check("armor monotone and bounded",Config.Mitigation({armor=-25},"Physical")>1 and Config.Mitigation({armor=-1e6},"Physical")<2)
	check("attack delay bounded",Config.AttackPeriod(300,10)>=Config.Stats.MinAttackInterval and Config.AttackPeriod(1,-1)<10)
	check("skill charge diminishing returns",Config.SoftBonus(3,2,1)>2 and Config.SoftBonus(3,2,1)<3)
end

-- Серия охотника отсчитывается по настоящим контактам, а не кликам.
do
	local function setup()
		local a = Unit.new("ash_hunter", 1)
		local b = Unit.new("pale_wanderer", 2)
		b.armor = 0
		for i=1,a.def.innate.focusCycle-1 do
			local r=AttackService.TryAttack(a,b,i*2)
			assert(r.ok)
		end
		b.guardFocus=1
		return a,b
	end
	local a,b=setup()
	local charges=b.guardCharges
	local r=AttackService.TryAttack(a,b,8)
	check("четвёртая стрела пронзает полную стойку",not r.blocked and near(r.damage,a.attackDamage*a.def.innate.focusBonus)
		and a.stats.piercingShots==1 and b.guardCharges==charges and b.guardFocus==1)
	check("стрела после пробоя парируется",AttackService.TryAttack(a,b,10).blocked and a.stats.piercingShots==1)
	a,b=setup()
	local c=Unit.new("lotus_healer",2)
	c.guardFocus=1
	check("смена цели сбрасывает серию",AttackService.TryAttack(a,c,8).blocked and AttackService.TryAttack(a,b,10).blocked
		and not a.stats.piercingShots)
	a,b=setup()
	b:AddShield(a.attackDamage*2)
	local before=b.hp
	r=AttackService.TryAttack(a,b,8)
	check("пробой не обходит щит",r.ok and not r.blocked and b.hp==before and b.shield>0 and b.shield<a.attackDamage)
	a,b=setup()
	b:ArmAstral(8)
	r=AttackService.TryAttack(a,b,8)
	check("уклонение не тратит пробой",r.astral and not a.stats.piercingShots)
	r=AttackService.TryAttack(a,b,10+Config.Astral.Duration)
	check("серия продолжается после астрала",r.ok and not r.blocked and a.stats.piercingShots==1)
end

-- Для залпа и лепестков проверяем результат на цели, независимо от формулы в интерфейсе.
do
	for n=1,Config.TeamSize do
		local slots={{heroId="lotus_healer"},{heroId="pale_wanderer"},{heroId="iron_warden"}}
		for _=n+1,Config.TeamSize do table.remove(slots) end
		local m=Match.new({slots,{{heroId="ash_hunter"}}})
		local lotus,hunter=m.byTeam[1][1],m.byTeam[2][1]
		hunter.magicResist=0
		local shield=lotus.def.skills[1]
		local sent=SkillService.Cast(lotus,m,0,1)
		check("лишние лепестки, союзников "..n,sent and near(hunter.maxHp-hunter.hp,
			(Config.TeamSize-n)*lotus.attackDamage*shield.sparePetal))
		local shielded=true
		for _,ally in m.byTeam[1] do
			shielded=shielded and near(ally.shield,ally.maxHp*shield.maxHp)
			ally.shield,ally.armor=0,0
		end
		check("лепестки прикрыли живых, союзников "..n,shielded)
		local volley=hunter.def.skills[2]
		local budget=hunter.attackDamage*volley.multiplier*volley.shards
		sent=SkillService.Cast(hunter,m,0,2)
		local equal=true
		for _,enemy in m.byTeam[1] do equal=equal and near(enemy.maxHp-enemy.hp,budget/n) end
		check("залп делится поровну, целей "..n,sent and equal and near(hunter.stats.damage,budget))
	end
	local m=Match.new({{{heroId="ash_hunter"}},{{heroId="pale_wanderer"}}})
	local hunter,target=table.unpack(m.units)
	local mana,ready=hunter.mana,hunter.skillReadyAt[2]
	target:EnterAstral(0)
	local ok,reason=SkillService.Cast(hunter,m,.1,2)
	check("нет цели, нет списания маны и отката",not ok and reason=="no_target" and hunter.mana==mana
		and ready==hunter.skillReadyAt[2] and (hunter.stats.skills or 0)==0)
end

do
	for _,aspect in {"echo_binder","void_knot"} do
		for n=1,Config.TeamSize do
			local m=Match.new({{{heroId="void_binder",aspect=aspect}},
				{{heroId="ash_hunter"},{heroId="iron_warden"},{heroId="pale_wanderer"}}})
			local binder,target=m.byTeam[1][1],m.byTeam[2][1]
			local u=binder.def.ult
			binder.target=target
			for _,unit in m.units do unit.nextAttackAt=math.huge end
			local sent=m:CastUlt(binder)
			for i=n+1,Config.TeamSize do m.byTeam[2][i].alive=false end
			m:Tick(u.sceneTime)
			local edge=u.sceneTime+u.duration+(n-1)*u.extraBind
			check("оковы учитывают выживших при попадании "..aspect.." / "..n,sent and target.hp<target.maxHp
				and target:HasStatus("Disarmed",edge-.001) and not target:HasStatus("Disarmed",edge))
		end
	end
end

do
	for _,entry in {{"storm_duelist","storm_blade"},{"storm_duelist","lightning_core"},
		{"soul_reaper","harvest"},{"soul_reaper","grave_chain"},{"undead_king","frost_throne"}} do
		for n=1,Config.TeamSize do
			local m=Match.new({{{heroId=entry[1],aspect=entry[2]}},
				{{heroId="ash_hunter"},{heroId="iron_warden"},{heroId="pale_wanderer"}}})
			local caster=m.byTeam[1][1]
			local u=caster.def.ult
			for i,unit in m.units do
				unit.nextAttackAt=math.huge
				unit.armor,unit.magicResist,unit.spiritualResist=0,0,0
				if i>n+1 then unit.alive=false end
			end
			local cast=m:CastUlt(caster)
			m:Tick(u.sceneTime)
			local budget=u.amount*(n+(Config.TeamSize-n)*(u.concentration or 0))
			local ok=cast and budget<=u.amount*Config.TeamSize+.001
			for _,enemy in m.byTeam[2] do
				if enemy.alive then
					ok=ok and near(enemy.maxHp-enemy.hp,budget/n+enemy.maxHp*u.pctMax,.01)
				end
			end
			check("волна на "..n.." целей, доля здоровья без умножения / "..entry[2],ok)
		end
	end
end

-- На последней границе кадра рана ещё не существовала в течение этого кадра.
do
	local function elapsed(step)
		local m=Match.new({{{heroId="lotus_healer"},{heroId="iron_warden"}},{{heroId="ash_hunter"}}})
		local healer,ward,enemy=table.unpack(m.units)
		for _,u in m.units do u.nextAttackAt=math.huge end
		ward.bonus.HpRegen=5
		m:Schedule(3,function(now)
			DamageService.Apply({source=enemy,target=ward,now=now,amount=100,damageType="Pure",tag="skill"})
		end)
		for _=1,3/step do m:Tick(step) end
		local after=ward.maxHp-ward.hp
		m:Tick(.5)
		return after,ward.maxHp-ward.hp,healer.stats.healing,ward.maxHp*healer.def.innate.auraHpPerSecond*.5
	end
	for _,step in {3,1,.25} do
		local after,remaining,credited,expected=elapsed(step)
		check("не лечить задним числом / "..step,near(after,100))
		check("полсекунды ауры и личной регенерации / "..step,near(100-remaining,expected+2.5) and near(credited,expected))
	end
end

print(("[CombatCore] tests: %d/%d passed"):format(passed, total))
