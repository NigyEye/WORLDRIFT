-- Isolated harness for the real ProfileStore module. No DataStore or player
-- service is contacted: pass the module source as a string and call the runner.
-- In Studio Edit command bar:
--   local source = ... -- paste/read ProfileStore.luau source
--   require(harnessModule)(source)
return function(source)
	assert(type(source) == "string" and #source > 0, "ProfileStore source string required")
	local passed, total = 0, 0
	local function check(name, condition)
		total += 1
		if condition then passed += 1 else warn("FAIL: " .. name) end
	end

	local delayed = {}
	local taskMock = {
		spawn = function() end, -- suppress autosave/lock-renew infinite loops
		wait = function() end,
		delay = function(seconds, callback) table.insert(delayed, { seconds = seconds, callback = callback }) end,
	}
	local function runDelayed()
		local queue = delayed
		delayed = {}
		for _, item in queue do item.callback() end
	end
	local datastore = { data = {}, calls = 0, failCalls = 0, afterTransform = nil }
	function datastore:UpdateAsync(key, transform)
		self.calls += 1
		if self.failCalls > 0 then
			self.failCalls -= 1
			error("mock transient DataStore failure")
		end
		local current = self.data[key]
		local nextValue = transform(current)
		if self.afterTransform then
			local hook = self.afterTransform
			self.afterTransform = nil
			hook(key, current, nextValue)
		end
		if nextValue ~= nil then self.data[key] = nextValue end
		return nextValue
	end
	local dataStoreService = { GetDataStore = function() return datastore end }
	local signal = { Connect = function() return { Disconnect = function() end } end }
	local playersService = { PlayerAdded = signal, PlayerRemoving = signal, GetPlayers = function() return {} end }
	local runService = { IsStudio = function() return true end }
	local gameMock = {
		JobId = "profile-store-harness",
		GetService = function(_, name)
			if name == "DataStoreService" then return dataStoreService end
			if name == "Players" then return playersService end
			if name == "RunService" then return runService end
			error("unexpected service: " .. name)
		end,
		BindToClose = function() end,
	}
	local progression = {
		NewProfile = function()
			return { level = 1, coins = 0, xp = 0, roster = {}, team = {}, heroes = {}, heroTypes = {}, heroAspects = {}, portal = { capsules = 0 }, quests = {}, mmr = 1000 }
		end,
	}
	local environment = {
		game = gameMock, task = taskMock, warn = warn, print = print,
		tostring = tostring, type = type, typeof = typeof, pairs = pairs,
		ipairs = ipairs, math = math, os = os, table = table,
		pcall = pcall, assert = assert, error = error,
		script = { Parent = { Progression = {} } },
		require = function() return progression end,
	}
	local chunk, compileError = loadstring(source, "ProfileStoreHarness")
	assert(chunk, compileError)
	setfenv(chunk, environment)
	local ProfileStore = chunk()
	local player = { UserId = 9001, Parent = playersService, SetAttribute = function() end, Kick = function() end }
	local profile = ProfileStore.Load(player)
	check("profile acquired", profile ~= nil and ProfileStore.Get(player) == profile)
	local loadsBeforeRepeat = datastore.calls
	check("repeat Load reuses profile", ProfileStore.Load(player) == profile and datastore.calls == loadsBeforeRepeat)
	datastore.calls = 0 -- exclude the session-lock acquisition write

	-- Reward/quest/rating mutations made in the same finish callback get one save.
	ProfileStore.SaveSoon(player)
	ProfileStore.SaveSoon(player)
	check("SaveSoon coalesces", #delayed == 1 and delayed[1].seconds == 1)
	profile.coins, profile.xp, profile.mmr = 240, 80, 1024
	profile.quests.weeklyWins = 1
	runDelayed()
	local persisted = datastore.data["u_9001"]
	check("post-match state persisted", datastore.calls == 1 and persisted.coins == 240 and persisted.xp == 80 and persisted.mmr == 1024 and persisted.quests.weeklyWins == 1)

	-- A delayed task must not write after Release removed the in-memory profile.
	ProfileStore.SaveSoon(player)
	local writesBeforeRelease = datastore.calls
	ProfileStore.Release(player)
	local writesAfterRelease = datastore.calls
	runDelayed()
	check("queued save ignores released profile", writesAfterRelease == writesBeforeRelease + 2 and datastore.calls == writesAfterRelease)

	-- Retry transient failures; the third attempt succeeds with the latest state.
	local retryPlayer = { UserId = 9002, Parent = playersService, SetAttribute = function() end, Kick = function() end }
	local retryProfile = ProfileStore.Load(retryPlayer)
	datastore.calls = 0
	retryProfile.coins = 77
	datastore.failCalls = 2
	check("transient failures retry", ProfileStore.Save(retryPlayer) and datastore.calls == 3 and datastore.data["u_9002"].coins == 77)

	-- A session-token mismatch must refuse the write and preserve foreign data.
	local foreignPlayer = { UserId = 9003, Parent = playersService, SetAttribute = function() end, Kick = function() end }
	local foreignProfile = ProfileStore.Load(foreignPlayer)
	local foreignKey = "u_9003"
	datastore.data[foreignKey]._session.token = "another-server"
	datastore.calls = 0
	foreignProfile.coins = 999
	check("foreign session ownership refused", not ProfileStore.Save(foreignPlayer) and datastore.calls == 1 and datastore.data[foreignKey].coins == nil and datastore.data[foreignKey]._session.token == "another-server")

	-- The transform can run, then the request can fail before committing. A
	-- competing live session on retry must not inherit a stale acquired flag.
	local racePlayer = { UserId = 9004, Parent = playersService, SetAttribute = function() end, Kick = function(self, message) self.kicked = message end }
	local raceKey = "u_9004"
	datastore.afterTransform = function(key, _, proposed)
		if key == raceKey and proposed then
			datastore.data[key] = { _session = { token = "competing-server", expiresAt = os.time() + 600 } }
			error("mock commit failed after transform")
		end
	end
	local raceProfile = ProfileStore.Load(racePlayer)
	check("transform failure does not grant competing lock", raceProfile == nil and ProfileStore.Get(racePlayer) == nil and racePlayer.kicked ~= nil and datastore.data[raceKey]._session.token == "competing-server")

	print(string.format("[ProfileStoreHarness] %d/%d", passed, total))
	return passed, total
end
