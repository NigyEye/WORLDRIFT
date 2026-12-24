-- Studio harness; factory(env, source) loads a prebuilt ModuleScript without eval.
-- Uses coroutine suspension to exercise arena replication races, not rendering.
return function(source, factory)
	local bindings, arenas, warnings = {}, {}, {}
	local world = { CurrentCamera = nil }
	local waitResult
	function world:FindFirstChild(name) return arenas[name] end
	function world:WaitForChild(name, timeout)
		assert(timeout == 8)
		coroutine.yield(name)
		return waitResult
	end
	local run = {}
	function run:BindToRenderStep(name, priority, callback)
		assert(not bindings[name], "previous battle binding leaked")
		assert(priority > Enum.RenderPriority.Camera.Value)
		bindings[name] = callback
	end
	function run:UnbindFromRenderStep(name) bindings[name] = nil end
	local attributes = { InMatch = true, MatchArenaId = 1 }
	local player = { GetAttribute = function(_, name) return attributes[name] end }
	local config = {
		CameraOffset = Vector3.new(0, 30, 67), CameraLookAt = Vector3.new(0, 7, 0),
		CameraVerticalFov = 43, CameraReferenceAspect = 1.4, CameraMaxFov = 75,
	}
	local services = { Workspace = world, RunService = run, ReplicatedStorage = {Shared = {Config = config}} }
	local env = setmetatable({
		game = { GetService = function(_, name) return services[name] end },
		require = function(value) return {BattlePresentation = value} end,
		warn = function(message) table.insert(warnings, message) end,
	}, { __index = getfenv() })
	local module
	if factory then
		module = factory(env, source)
	else
		local compiled = assert(loadstring(source))
		setfenv(compiled, env)
		module = compiled()
	end
	local function camera()
		return { CameraType = Enum.CameraType.Custom, CFrame = CFrame.identity, FieldOfView = 70, ViewportSize = Vector2.new(900, 600) }
	end
	local function arena(id, x)
		local value = { Parent = world, GetAttribute = function(_, name) return name == "OriginX" and x or nil end }
		arenas["CombatArena_" .. id] = value
		return value
	end
	local function callback()
		local count, value = 0, nil
		for _, entry in bindings do count += 1; value = entry end
		assert(count == 1, "exactly one battle binding expected")
		return value
	end
	local cinematicActive = false
	local controller = module.new(player, {
		isPlaying = function() return cinematicActive end,
		stop = function(restore) assert(restore == false); cinematicActive = false end,
	})
	local firstArena = arena(1, 200)
	assert(controller:start(), "start can precede CurrentCamera")
	local oldCallback = callback()
	world.CurrentCamera = camera()
	oldCallback()
	local firstCamera = world.CurrentCamera
	local firstPose = firstCamera.CFrame
	assert(firstCamera.CameraType == Enum.CameraType.Scriptable and math.abs(firstCamera.FieldOfView - config.CameraVerticalFov) < .001)
	firstCamera.ViewportSize = Vector2.new(550, 600)
	oldCallback()
	assert(firstCamera.FieldOfView > config.CameraVerticalFov and firstCamera.FieldOfView < config.CameraMaxFov)
	world.CurrentCamera = camera()
	oldCallback()
	assert(world.CurrentCamera.CFrame == firstPose, "replacement camera needs battle pose")
	world.CurrentCamera.CameraType = Enum.CameraType.Custom
	oldCallback()
	assert(world.CurrentCamera.CameraType == Enum.CameraType.Scriptable, "respawn reset must recover")
	cinematicActive = true
	local cinematicPose = CFrame.new(5, 6, 7)
	world.CurrentCamera.CFrame, world.CurrentCamera.FieldOfView = cinematicPose, 32
	oldCallback()
	assert(world.CurrentCamera.CFrame == cinematicPose and world.CurrentCamera.FieldOfView == 32,
		"base battle camera must yield throughout ultimate and exit transition")
	cinematicActive = false
	oldCallback()
	assert(world.CurrentCamera.CFrame == firstPose and math.abs(world.CurrentCamera.FieldOfView - config.CameraVerticalFov) < .001,
		"base battle camera must resume after cinematic release")
	attributes.MatchArenaId = 2
	arena(2, 600)
	assert(controller:start())
	local secondCallback, secondPose = callback(), world.CurrentCamera.CFrame
	assert(secondPose ~= firstPose)
	oldCallback()
	assert(callback() == secondCallback and world.CurrentCamera.CFrame == secondPose,
		"obsolete callback must not remove or overwrite newer battle view")
	firstArena.Parent = nil
	controller:stop()
	local lobbyPose = CFrame.new(0, 428, 55)
	world.CurrentCamera.CFrame = lobbyPose
	secondCallback()
	assert(next(bindings) == nil and world.CurrentCamera.CFrame == lobbyPose)
	-- Exit during a real yielded wait. The late result must not steal lobby view.
	attributes.MatchArenaId = 3
	local pending = coroutine.create(function() return controller:start() end)
	local ok, waitingFor = coroutine.resume(pending)
	assert(ok and waitingFor == "CombatArena_3" and coroutine.status(pending) == "suspended")
	attributes.InMatch = false
	controller:stop()
	waitResult = arena(3, 900)
	local resumed, started = coroutine.resume(pending)
	assert(resumed and started == false and coroutine.status(pending) == "dead")
	assert(next(bindings) == nil and world.CurrentCamera.CFrame == lobbyPose)
	-- A newer start overtakes an old arena wait, even while still in a match.
	attributes.InMatch, attributes.MatchArenaId = true, 4
	local overtaken = coroutine.create(function() return controller:start() end)
	assert(coroutine.resume(overtaken))
	attributes.MatchArenaId = 2
	assert(controller:start())
	local newerCallback, newerPose = callback(), world.CurrentCamera.CFrame
	waitResult = arena(4, 1200)
	local resumedOld, startedOld = coroutine.resume(overtaken)
	assert(resumedOld and startedOld == false)
	assert(callback() == newerCallback and world.CurrentCamera.CFrame == newerPose)
	-- Disappearing arena must release ownership; a missing ID must not freeze it.
	arenas.CombatArena_2.Parent = nil
	newerCallback()
	assert(next(bindings) == nil and world.CurrentCamera.CameraType == Enum.CameraType.Custom)
	attributes.MatchArenaId = nil
	cinematicActive = true
	assert(controller:start() == false and next(bindings) == nil and not cinematicActive,
		"fallback must release cinematic owner before restoring character camera")
	attributes.MatchArenaId = 5
	local timedOut = coroutine.create(function() return controller:start() end)
	assert(coroutine.resume(timedOut))
	waitResult = nil
	local timeoutOk, timeoutStarted = coroutine.resume(timedOut)
	assert(timeoutOk and timeoutStarted == false and #warnings == 1)
	attributes.MatchArenaId = 6
	local destroying = coroutine.create(function() return controller:start() end)
	assert(coroutine.resume(destroying))
	controller:destroy()
	controller:destroy()
	waitResult = arena(6, 1800)
	local destroyOk, destroyStarted = coroutine.resume(destroying)
	assert(destroyOk and destroyStarted == false and coroutine.status(destroying) == "dead")
	assert(next(bindings) == nil and not pcall(function() controller:start() end))
	return "Battle camera lifecycle: camera replacement/reset, mode exit, overtaken replication, missing arena/ID and cleanup passed"
end
