-- Предметы боя. Все ПАССИВНЫЕ (никаких активаций).
-- stats: числа суммируются. flags: булевы свойства.
-- У готовых предметов stats уже включают статы компонентов (компоненты при сборке исчезают).
local ItemData = {}

ItemData.Slots = 4 -- слотов на героя (компоненты тоже занимают слот)

ItemData.Items = {
	-- Компоненты
	Blade = { name = "Клинок", cost = 170, stats = { AttackDamage = 10 } },
	Crystal = { name = "Кристалл", cost = 160, stats = { Arcanum = 4 } },
	BloodVial = { name = "Склянка крови", cost = 120, stats = { Lifesteal = 0.04 } },
	Bandage = { name = "Бинт", cost = 110, stats = { HpRegen = 1.5 } },
	Plate = { name = "Пластина", cost = 140, stats = { Armor = 4 } },
	Gem = { name = "Камень духа", cost = 130, stats = { SpiritualResist = 0.08 } },
	Gloves = { name = "Перчатки", cost = 160, stats = { AttackSpeed = 0.12 } },
	Charm = { name = "Амулет", cost = 110, stats = { BlockWindow = 0.02 } },

	-- Готовые (керри)
	VampireFang = {
		name = "Клык вампира",
		recipe = { "Blade", "BloodVial" },
		stats = { AttackDamage = 14, Lifesteal = 0.10 },
	},
	EtherBlade = {
		name = "Эфирный клинок",
		recipe = { "Crystal", "Blade" },
		stats = { Arcanum = 8, AttackDamage = 8, PercentHpMax = 0.02 },
	},
	Splitter = {
		name = "Рассекатель",
		recipe = { "Blade", "Gloves" },
		stats = { AttackDamage = 10, AttackSpeed = 0.20, PercentHpCurrent = 0.02 },
	},

	-- Готовые (против особых героев / инициатор)
	SealBreaker = {
		name = "Разрыв печати", -- аналог нуллифайера: удары срывают адаптацию и игнорируют отражение
		recipe = { "Blade", "Gem" },
		stats = { AttackDamage = 12, SpiritualResist = 0.10 },
		flags = { StripAdaptation = true, BreakReflect = true },
	},
	CounterSeal = {
		name = "Печать контры", -- позволяет контратаковать неконтрируемые удары
		recipe = { "Plate", "Charm" },
		stats = { Armor = 6, BlockWindow = 0.04 },
		flags = { CanCounterUncounterable = true },
	},
	AstralCloak = {
		name = "Астральный покров", -- первый удар по владельцу уходит в астрал (см. Config.Astral)
		recipe = { "Crystal", "Gem" },
		stats = { Arcanum = 6, SpiritualResist = 0.06 },
		flags = { AstralOnHit = true },
	},
	ThornedPlate = {
		name = "Шипастая броня",
		recipe = { "Plate", "Plate" },
		stats = { Armor = 10, Reflect = 0.05 },
	},

	-- Готовые (саппорт)
	LifePearl = {
		name = "Жемчуг жизни",
		recipe = { "Bandage", "Bandage" },
		stats = { HpRegen = 3, AuraHpRegen = 2.5 }, -- AuraHpRegen: реген ХП всей команде
	},
	SpiritBanner = {
		name = "Знамя духа",
		recipe = { "Gem", "Bandage" },
		stats = { SpiritualResist = 0.12, HpRegen = 1.5, AuraHpRegen = 1.5 },
	},
}

-- Автосборка бесплатна, поэтому готовый предмет стоит ровно столько же,
-- сколько его компоненты. Повторы в рецепте оплачиваются по отдельности.
for _, item in ItemData.Items do
	if item.recipe then
		local total = 0
		for _, component in item.recipe do
			total += ItemData.Items[component].cost
		end
		item.cost = total
	end
end

-- Returns the price and the exact component instances that pay part of it.
-- Reserving indices keeps a duplicate requirement from using one item twice.
function ItemData.Quote(itemId, inventory)
	local def = ItemData.Items[itemId]
	if not def then return nil end
	local price, used = def.cost, {}
	for _, component in def.recipe or {} do
		for index, owned in inventory do
			if owned == component and not used[index] then
				used[index] = true
				price -= ItemData.Items[component].cost
				break
			end
		end
	end
	return price, used
end

-- Планируем конечные предметы: купленные по отдельности компоненты могут
-- автоматически объединяться. Одна копия в рюкзаке закрывает один слот.
function ItemData.PendingBuild(build, inventory)
	local counts, pending = {}, {}
	for _, id in inventory do counts[id] = (counts[id] or 0) + 1 end
	for _, id in build do
		if not ItemData.Items[id] or not ItemData.Items[id].recipe then continue end
		if (counts[id] or 0) > 0 then
			counts[id] -= 1
		else
			table.insert(pending, id)
		end
	end
	return pending
end

return ItemData
