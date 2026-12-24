local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.ProfilePersistenceConfig)
local Session = require(script.Parent.ProfileSession)
local ResonanceData = require(ReplicatedStorage.Shared.ResonanceData)
local ProgressionConfig = require(ReplicatedStorage.Shared.ProgressionConfig)

local Metal=require(script.Parent.MetallurgyService)
local ProfileMigration = {}

local function freeze(record, now)
	if record ~= nil and type(record) ~= "table" then return nil end
	local source = record or {}
	local lock = source._session
	if type(lock) == "table" then
		if lock.token == Config.LegacyMigrationToken then return source end
		if type(lock.expiresAt) ~= "number" or lock.expiresAt > now then return nil end
	end
	local frozen = Session.Clone(source)
	frozen._session = {
		token = Config.LegacyMigrationToken,
		expiresAt = Config.LegacyFreezeUntil,
	}
	return frozen
end

local function fillMissing(target, defaults)
	for key, defaultValue in defaults do
		if type(target[key]) ~= type(defaultValue) then
			target[key] = Session.Clone(defaultValue)
		elseif type(defaultValue) == "table" then
			fillMissing(target[key], defaultValue)
		end
	end
end

local function reconcileMastery(state)
	local rank = state.starCount
	-- The old boolean confirms only the first star, not a higher invalid rank.
	if type(rank) ~= "number" or rank % 1 ~= 0 or rank < 0 or rank > #ProgressionConfig.Stars then
		rank = state.firstStar == true and 1 or 0
	end
	state.starCount = rank
	state.firstStar = rank > 0 or nil
	local wins = state.starWins
	if type(wins) ~= "number" or wins % 1 ~= 0 or wins < 0 then state.starWins = 0 end
end

function ProfileMigration.reconcile(data, defaults)
	fillMissing(data, defaults)
	if data.armory and defaults.armory then Metal.reconcile(data.armory) end
	for heroId, state in data.heroes or {} do
		-- У ранних профилей могли отсутствовать счётчики и выборы ярусов.
		if type(state) ~= "table" then
			state = {}
			data.heroes[heroId] = state
		end
		if type(state.stats) ~= "table" then state.stats = {} end
		if type(state.stats.wins) ~= "number" then state.stats.wins = 0 end
		reconcileMastery(state)
		local old = type(state.chosen) == "table" and state.chosen or {}
		local chosen = {}
		for tier, options in ipairs(ResonanceData.GetTree(heroId)) do
			local key = tostring(tier)
			local value = old[key]
			if not options[value] then value = old[tier] end
			if options[value] then chosen[key] = value end
		end
		state.chosen = chosen
	end
end

function ProfileMigration.importLegacy(data, store, key, defaults, now)
	if data._legacyImported == true then return true end
	local ok, frozen = pcall(function()
		return store:UpdateAsync(key, function(record)
			return freeze(record, now)
		end)
	end)
	if not ok then return false, "legacy_unavailable" end
	if not Session.Owns(frozen, Config.LegacyMigrationToken) then return false, "legacy_locked" end
	local snapshot = Session.Clone(frozen)
	snapshot._session = nil
	ProfileMigration.reconcile(snapshot, defaults)
	for field, value in snapshot do data[field] = value end
	data._legacyImported = true
	return true
end

return ProfileMigration
