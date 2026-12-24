-- Studio Play / Server. Используется только временное хранилище ProfileStore.Mock.
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsServer())
local http = game:GetService("HttpService")
local srv = game.ServerScriptService.Combat
local shared = game.ReplicatedStorage.Shared
local Vendor = require(srv.ProfileStoreVendor)
local Migration = require(srv.ProfileMigration)
local Progression = require(srv.Progression)
local Presets = require(srv.TeamPresets)
local Unit = require(srv.Unit)
local Shop = require(srv.ItemService)
local Receipt = require(srv.ReceiptService)
local Items = require(shared.ItemData)
local Aspects = require(shared.AspectData)
local Tree = require(shared.ResonanceData)
local P = require(shared.ProgressionConfig)
local config = require(shared.ProfilePersistenceConfig)
local report = {profiles = 0, sessions = 0, endSaves = 0, lockChecks = 0, teams = 0,
	stars = 0, purchases = 0, receiptReplays = 0, resets = 0, heroes = {}, storage = "ProfileStore.Mock"}
local name = "CC_Rejoin_" .. http:GenerateGUID(false)
local function handle()
	return Vendor.New(name, Progression.NewProfile()).Mock
end
local function open(key)
	local session = assert(handle():StartSessionAsync(key))
	assert(session:IsActive())
	Migration.reconcile(session.Data, Progression.NewProfile())
	report.sessions += 1
	return session, session.Data
end
local function close(session)
	-- Mock копирует таблицу без сериализации. Дополнительно пропускаем данные через JSON.
	session.Data = http:JSONDecode(http:JSONEncode(session.Data))
	local saved = false
	local signal = session.OnAfterSave:Connect(function() saved = true end)
	session:EndSession()
	local deadline = os.clock() + config.LoadTimeout
	while not saved and os.clock() < deadline do task.wait() end
	signal:Disconnect()
	assert(saved and not session:IsActive(), "нет подтверждения записи")
	report.endSaves += 1
end
local ids = {}
for id in require(shared.HeroData) do table.insert(ids, id) end
table.sort(ids)
local plans = {
	{"SpiritBanner", "LifePearl", "SpiritBanner"},
	{"ThornedPlate", "SpiritBanner", "LifePearl"},
	{"LifePearl", "ThornedPlate", "LifePearl"},
}
local function run(key, roster)
	local first, p = open(key)
	local ok, err = pcall(function() return handle():StartSessionAsync(key) end)
	assert(not ok and string.find(tostring(err), "already loaded", 1, true))
	report.lockChecks += 1
	assert(Progression.ChooseStarters(p, roster))
	p.level = P.SlotLevels[#P.SlotLevels]
	local expected = {}
	for slot = P.TeamPresetCount, 1, -1 do
		local team = {}
		for i = 1, #roster do team[i] = roster[(slot + i - 2) % #roster + 1] end
		assert(Progression.SetTeam(p, team))
		assert(Presets.Change(p, "save", slot))
		expected[slot] = table.concat(team, ",")
	end
	local aspects = {}
	for i, id in roster do
		assert(Progression.SetItemBuild(p, id, plans[i]))
		local stats = p.heroes[id].stats
		local list = Aspects.List(id)
		local selected = list[#list]
		for _, goals in {Tree.GetGoals(id), selected.data.requirements or {}} do
			for _, g in goals do stats[g.stat] = math.max(stats[g.stat] or 0, g.need) end
		end
		aspects[id] = selected.id
		assert(Progression.SetHeroAspect(p, id, selected.id))
		assert(Progression.ChooseNode(p, id, #Tree.GetTree(id), 2))
		assert(Progression.ChooseNode(p, id, 1, 1))
		for rank, cost in P.Stars do
			p.coins += cost.coins
			p.essence += cost.essence
			assert(Progression.Ascend(p, id, rank, false))
			assert(p.coins == 0 and p.essence == 0)
		end
	end
	close(first)
	first.Data.coins = -1
	table.clear(first.Data.heroes)
	local second, restored = open(key)
	assert(restored.coins == 0 and restored.essence == 0 and table.concat(restored.team, ",") == expected[1])
	for slot = 1, P.TeamPresetCount do
		assert(Presets.Change(restored, "apply", slot))
		assert(table.concat(restored.team, ",") == expected[slot])
		report.teams += 1
	end
	local owner = {}
	local units = {}
	for _, id in restored.team do
		local aspect = Progression.GetHeroAspect(restored, id)
		assert(aspect == aspects[id])
		local unit = Unit.new(id, 1, {owner = owner, aspect = aspect})
		local nodes = Progression.BuildNodes(restored, id)
		assert(#nodes == 3 and nodes[3].starCount == #P.Stars)
		assert(not Progression.ChooseNode(restored, id, #Tree.GetTree(id), 1))
		unit:SetResonance(nodes)
		table.insert(units, unit)
	end
	local builds = Progression.MatchBuilds(restored, units, owner)
	for _, unit in units do
		local id = unit.heroId
		local plan = builds[id].itemBuild
		local target = plans[table.find(roster, id)]
		assert(table.concat(plan, ",") == table.concat(target, ","))
		for _, item in target do
			local pending = Items.PendingBuild(plan, unit.inventory)
			assert(pending[1] == item)
			unit.gold = Items.Quote(item, unit.inventory)
			assert(Shop.Buy(unit, pending[1]))
			assert(unit.gold == 0)
			report.purchases += 1
		end
		assert(#Items.PendingBuild(plan, unit.inventory) == 0)
		restored.coins += Tree.ResetCost
		assert(Progression.ResetResonance(restored, id))
		assert(Progression.SetItemBuild(restored, id, {}))
	end
	-- Локальная тестовая квитанция. Продаж и вызовов MarketplaceService здесь нет.
	local receipt = {PurchaseId = "qa-" .. key, ProductId = 42}
	local products = {[receipt.ProductId] = {essence = P.RosterChangeEssence}}
	local granted = Enum.ProductPurchaseDecision.PurchaseGranted
	assert(Receipt.Process(second, receipt, products) == granted)
	assert(second.LastSavedData.essence == P.RosterChangeEssence)
	close(second)
	local third, final = open(key)
	assert(final.essence == P.RosterChangeEssence)
	assert(Receipt.Process(third, receipt, products) == granted)
	assert(final.essence == P.RosterChangeEssence)
	report.receiptReplays += 1
	assert(final.coins == 0 and table.concat(final.team, ",") == expected[P.TeamPresetCount])
	for _, id in roster do
		local nodes = Progression.BuildNodes(final, id)
		assert(#nodes == 1 and nodes[1].starCount == #P.Stars)
		assert(#final.heroes[id].itemBuild == 0 and next(final.heroes[id].chosen) == nil)
		assert(Progression.GetHeroAspect(final, id) == aspects[id])
		report.stars += nodes[1].starCount
		report.resets += 1
		report.heroes[id] = aspects[id]
	end
	close(third)
	report.profiles += 1
end
assert(#ids % P.StartRosterSize == 0)
for start = 1, #ids, P.StartRosterSize do
	run(tostring(start), {table.unpack(ids, start, start + P.StartRosterSize - 1)})
end
return http:JSONEncode(report)
