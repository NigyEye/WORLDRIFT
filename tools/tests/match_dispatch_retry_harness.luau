-- Run in Studio Edit with the current MatchDispatch and MatchQueueConfig sources.
return function(source, configSource)
	local config = assert(loadstring(configSource))()
	local function scenario(behavior, deadline)
		local now, calls, notifications = 0, {}, 0
		local players = {PlayerRemoving = {Connect = function() end}}
		local player = {Parent = players}
		local failed, job
		local teleport = {TeleportInitFailed = {Connect = function(_, callback) failed = callback end}}
		function teleport:TeleportAsync(placeId, group, options)
			table.insert(calls, now)
			behavior(#calls, function(result)
				failed(group[1], result, "", placeId, options)
			end, player)
		end
		local services = {Players = players, HttpService = {}, TeleportService = teleport,
			ReplicatedStorage = {Shared = {MatchQueueConfig = "queueConfig", Config = "config"}}}
		local chunk = assert(loadstring(source))
		setfenv(chunk, setmetatable({
			game = {GetService = function(_, name) return services[name] end, PlaceId = 42},
			script = {Parent = {CrossServerQueue = "queue"}},
			require = function(name)
				if name == "queueConfig" then return config end
				if name == "config" then return {TeamSize = 3} end
				return {live = function() return {} end}
			end,
			os = {clock = function() return now end, time = function() return math.floor(now) end},
			task = {spawn = function(fn) job = coroutine.create(fn) end, wait = coroutine.yield},
		}, {__index = getfenv()}))
		local dispatch = chunk().new({departedSearch = function() notifications += 1 end})
		dispatch:_send(player, "reserved", {token = "fixture"}, deadline)
		local function step()
			local ok, waitFor = coroutine.resume(job)
			assert(ok, waitFor)
			now += waitFor or 0
		end
		return {
			step = step, calls = calls,
			done = function() return coroutine.status(job) == "dead" end,
			notifications = function() return notifications end,
			fail = function(result)
				failed(player, result, "", 42, dispatch.pending[player].options)
			end,
		}
	end

	local function finish(run)
		for _ = 1, 150 do
			if run.done() then return end
			run.step()
		end
		error("retry did not finish")
	end

	local delayed = scenario(function(attempt, _, player)
		if attempt == 2 then player.Parent = nil end
	end, 50)
	for _ = 1, 8 do delayed.step() end
	assert(#delayed.calls == 1, "an in-flight attempt consumed the retry budget")
	delayed.fail(Enum.TeleportResult.Failure)
	finish(delayed)
	assert(#delayed.calls == 2 and delayed.notifications() == 0)

	local flooded = scenario(function(attempt, fail, player)
		if attempt == 1 then fail(Enum.TeleportResult.Flooded) else player.Parent = nil end
	end, 50)
	finish(flooded)
	assert(#flooded.calls == 2 and flooded.calls[2] == config.TeleportFloodRetry)

	local exception = scenario(function() error("transport unavailable") end, 50)
	finish(exception)
	assert(#exception.calls == config.TeleportAttempts and exception.notifications() == 1)

	local permanent = scenario(function(_, fail) fail(Enum.TeleportResult.Unauthorized) end, 50)
	finish(permanent)
	assert(#permanent.calls == 1 and permanent.notifications() == 1)

	local expired = scenario(function() end, 12)
	finish(expired)
	assert(#expired.calls == 1 and expired.notifications() == 1)

	return {passed = 5, total = 5}
end
