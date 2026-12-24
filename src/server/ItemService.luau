-- Покупка предметов за золото боя + автосборка рецептов (как в Dota).
-- Можно купить компоненты (соберутся сами) или готовый предмет сразу:
-- уже имеющиеся компоненты вычитаются из цены.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ItemData = require(ReplicatedStorage.Shared.ItemData)

local ItemService = {}
local Items = ItemData.Items
local recipeIds = {}
for id, def in Items do
	if def.recipe then table.insert(recipeIds, id) end
end
table.sort(recipeIds)

local function removeOne(list, id)
	for i, v in list do
		if v == id then
			table.remove(list, i)
			return true
		end
	end
	return false
end

local function assemble(inventory)
	local inv = inventory
	local changed = true
	while changed do
		changed = false
		for _, id in recipeIds do
			local copy = table.clone(inv)
			local ok = true
			for _, component in Items[id].recipe do
				if not removeOne(copy, component) then
					ok = false
					break
				end
			end
			if ok then
				table.insert(copy, id)
				inv = copy
				changed = true
				break
			end
		end
	end
	return inv
end

-- Возвращает true, цена | false, причина
function ItemService.Buy(unit, itemId)
	local price, used = ItemData.Quote(itemId, unit.inventory)
	if not price then
		return false, "unknown_item"
	end

	if unit.gold < price then
		return false, "not_enough_gold"
	end
	local inv = {}
	for index, owned in unit.inventory do
		if not used[index] then table.insert(inv, owned) end
	end

	table.insert(inv, itemId)
	inv = assemble(inv)
	if #inv > ItemData.Slots then
		return false, "inventory_full"
	end

	unit.gold -= price
	unit.inventory = inv
	unit.inventoryVersion += 1
	unit:RebuildBonuses()
	return true, price
end

return ItemService
