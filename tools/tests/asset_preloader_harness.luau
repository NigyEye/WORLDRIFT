-- Pass the actual AssetPreloader module. No services, network or real waiting.
return function(loader)
	local count = 0
	local function check(condition, message)
		assert(condition, message)
		count = count + 1
	end
	local S = { Success = "success", Failure = "failure", TimedOut = "timeout", Loading = "loading" }
	local function run(assets, behavior, onWait)
		local now, pending, captured = 0, nil, nil
		local options = {
			statuses = S, timeout = 0.2,
			clock = function() return now end,
			spawn = function(callback) pending = callback end,
			wait = function(seconds)
				now = now + seconds
				if pending then local callback = pending; pending = nil; callback() end
				if onWait then onWait() end
			end,
		}
		local provider = { PreloadAsync = function(_, requests, callback)
			captured = callback
			behavior(requests, callback)
		end }
		return loader.run(provider, assets, options), function(...) captured(...) end
	end
	check(loader.key("https://assetdelivery.roblox.com/v1/asset/?id=00123&x=1") == "rbxassetid://123", "delivery alias")
	check(loader.key("http://www.roblox.com/asset/?id=123") == "rbxassetid://123", "legacy alias")
	check(loader.key("https://example.com/image?id=123") ~= "rbxassetid://123", "foreign id is not alias")
	check(loader.key(nil) == nil, "malformed callback is ignored")
	local result, late = run({"rbxassetid://123", "http://www.roblox.com/asset/?id=123", "rbxassetid://456"}, function(requests, callback)
		check(#requests == 2, "deduplicate aliases")
		callback("rbxassetid://123", S.Loading)
		callback("https://assetdelivery.roblox.com/v1/asset/?id=123", S.Success)
		callback("rbxassetid://123", S.Failure)
		callback("rbxassetid://999", S.Success)
		callback(nil, S.Failure)
		callback("rbxassetid://456", S.Failure)
	end)
	check(result.settled == 2 and result.succeeded == 1 and result.failed == 1, "terminal unique counts")
	check(result.successes["rbxassetid://123"] and not result.successes["rbxassetid://456"], "failure never becomes success")
	late("rbxassetid://456", S.Success)
	check(result.succeeded == 1 and result.failed == 1, "late callbacks cannot mutate snapshot")
	result = run({"rbxassetid://123"}, function() end)
	check(result.unresolved == 1 and result.failed == 0 and not result.deadlineExceeded, "returned without callback is unresolved")
	result = run({"rbxassetid://123"}, function(_, callback) callback("rbxassetid://123", S.TimedOut) end)
	check(result.timedOut == 1 and result.failed == 0, "provider timeout distinct from failure")
	result = run({"rbxassetid://123"}, function() error("mock provider error") end)
	check(result.error and result.unresolved == 1 and result.succeeded == 0, "provider error not success")
	result = run({}, function() error("must not call empty provider") end)
	check(result.total == 0 and result.settled == 0 and not result.error, "empty list")
	-- Keep PreloadAsync suspended while the fake clock reaches the deadline.
	local savedCallback, thread
	local now = 0
	result = loader.run({ PreloadAsync = function(_, _, callback)
		savedCallback = callback
		coroutine.yield()
	end }, {"rbxassetid://123"}, {
		statuses = S, timeout = 0.2, clock = function() return now end,
		spawn = function(callback) thread = coroutine.create(callback); assert(coroutine.resume(thread)) end,
		wait = function(seconds) now = now + seconds end,
	})
	check(result.deadlineExceeded and result.unresolved == 1 and result.settled == 0, "deadline does not invent completed work")
	savedCallback("rbxassetid://123", S.Success)
	assert(coroutine.resume(thread))
	check(result.succeeded == 0 and result.unresolved == 1 and result.outcomes["rbxassetid://123"] == "DeadlineExceeded", "late completion frozen after deadline")
	return ("AssetPreloader: %d/%d checks passed"):format(count, count)
end
