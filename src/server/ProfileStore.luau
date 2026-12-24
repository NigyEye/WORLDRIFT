local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.ProfilePersistenceConfig)
local Progression = require(script.Parent.Progression)
local Vendor = require(script.Parent.ProfileStoreVendor)
local Migration = require(script.Parent.ProfileMigration)

local ProfileStore = {}
local template = Progression.NewProfile()
local store = Vendor.New(Config.Store, template)
local useMock = RunService:IsStudio() and script:GetAttribute("UseLiveTestData") ~= true
local profiles, loading, queued = {}, {}, {}
local shuttingDown = false
local legacyStore
local beforeRelease

function ProfileStore.SetBeforeRelease(callback)
	beforeRelease = callback
end

local function liveReady(cancelled)
	while Vendor.DataStoreState == "NotReady" and not cancelled() do task.wait() end
	if cancelled() or Vendor.DataStoreState ~= "Access" then return false end
	if not legacyStore then
		local ok, handle = pcall(DataStoreService.GetDataStore, DataStoreService, Config.LegacyStore)
		if not ok then return false end
		legacyStore = handle
	end
	return true
end

function ProfileStore.Get(player)
	local profile = profiles[player]
	return profile and profile:IsActive() and profile.Data or nil
end

function ProfileStore.WaitForReceiptSession(player)
	if useMock then return nil end
	local deadline = os.clock() + Config.LoadTimeout
	repeat
		local profile = profiles[player]
		if profile and profile:IsActive() then return profile end
		if shuttingDown or player.Parent ~= Players then return nil end
		task.wait(Config.RetrySeconds)
	until os.clock() >= deadline
	return nil
end

function ProfileStore.Load(player)
	if loading[player] or shuttingDown or player.Parent ~= Players then return nil end
	if profiles[player] then return ProfileStore.Get(player) end
	loading[player] = true
	local deadline = os.clock() + Config.LoadTimeout
	local function cancelled()
		return player.Parent ~= Players or shuttingDown or os.clock() >= deadline
	end
	local profile
	local active, reason = pcall(function()
		if not useMock and not liveReady(cancelled) then return "storage_unavailable" end
		local handle = useMock and store.Mock or store
		local key = Config.KeyPrefix .. player.UserId
		profile = handle:StartSessionAsync(key, { Cancel = cancelled })
		if not profile then return "session_unavailable" end
		if not useMock then
			local lastFailure
			while profile:IsActive() and not cancelled() do
				local imported, failure = Migration.importLegacy(profile.Data, legacyStore, key, template, os.time())
				if imported then break end
				lastFailure = failure
				task.wait(Config.RetrySeconds)
			end
			if not profile.Data._legacyImported then return lastFailure or "legacy_unavailable" end
		end
		if cancelled() or not profile:IsActive() then return "session_cancelled" end
		Migration.reconcile(profile.Data, template)
		profile:AddUserId(player.UserId)
		profile.OnSessionEnd:Connect(function()
			if profiles[player] ~= profile then return end
			profiles[player], queued[player] = nil, nil
			if player.Parent == Players and not shuttingDown then
				player:Kick("Профиль открыт другой сессией. Перезайди, чтобы продолжить безопасно.")
			end
		end)
		profiles[player] = profile
		player:SetAttribute("TemporaryStudioProfile", useMock)
		return nil
	end)
	loading[player] = nil
	if active and reason == nil and profiles[player] == profile then return ProfileStore.Get(player) end
	if profile and profile:IsActive() then profile:EndSession() end
	if player.Parent == Players and not shuttingDown then
		warn("[ProfileStore] load refused:", player.UserId, reason)
		player:Kick("Не удалось безопасно загрузить профиль. Попробуй войти позже.")
	end
	return nil
end

function ProfileStore.SaveSoon(player)
	local profile = profiles[player]
	if not profile or queued[player] then return end
	queued[player] = true
	task.delay(Config.SaveDelay, function()
		if profiles[player] ~= profile then return end
		queued[player] = nil
		if profile:IsActive() then profile:Save() end
	end)
end

function ProfileStore.Release(player)
	local profile = profiles[player]
	if beforeRelease then
		local ok, failure = pcall(beforeRelease, player)
		if not ok then warn("[ProfileStore] before release:", failure) end
	end
	profiles[player], queued[player] = nil, nil
	if profile and profile:IsActive() then profile:EndSession() end
end

Players.PlayerAdded:Connect(ProfileStore.Load)
Players.PlayerRemoving:Connect(ProfileStore.Release)
for _, player in Players:GetPlayers() do task.spawn(ProfileStore.Load, player) end
game:BindToClose(function()
	shuttingDown = true
end)

return ProfileStore
