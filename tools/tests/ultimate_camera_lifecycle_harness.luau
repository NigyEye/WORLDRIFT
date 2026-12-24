-- Studio-only logic test. Supply the actual source and a prebuilt module factory;
-- effects and frame signals are mocked, with native CFrame/Vector3/Enum math.
-- Does not render, load assets or exercise actual camera-controller ordering.
return function(actualSource, factory)
	assert(type(factory) == "function", "prebuilt module factory required; no runtime eval")
	local entries = {}
	local frames = {}
	function frames:Connect(callback)
		local connection = { Connected = true }
		function connection:Disconnect() self.Connected = false end
		table.insert(entries, { callback = callback, connection = connection })
		return connection
	end
	local function step(dt)
		local snapshot = table.clone(entries)
		for _, entry in snapshot do
			if entry.connection.Connected then entry.callback(dt) end
		end
	end
	local function connectionCount()
		local count = 0
		for _, entry in entries do if entry.connection.Connected then count += 1 end end
		return count
	end
	local started, cleaned = 0, 0
	local effects, naturalCleanup = {}, {}
	function effects.play(hero, arena, fighter, duration, age, target, impactOnly, sequence, onCleanup)
		assert(hero and arena and fighter and duration > 0)
		started += 1
		local released = false
		local function cleanup()
			assert(not released, "effect cleanup called twice")
			released = true
			cleaned += 1
			onCleanup()
		end
		naturalCleanup[hero] = cleanup
		return cleanup
	end
	local function camera(pose, fov)
		return { CFrame = pose, FieldOfView = fov, CameraType = Enum.CameraType.Custom }
	end
	local home = CFrame.new(12, 30, 80)
	local first = camera(home, 56)
	local world = { CurrentCamera = first }
	local services = { GuiService = { ReducedMotionEnabled = false }, Workspace = world, RunService = { RenderStepped = frames },
		ReplicatedStorage = {Shared = {Config = "Config"}} }
	local env = setmetatable({
		game = { GetService = function(_, name) return assert(services[name], name) end },
		script = { Parent = { WaitForChild = function(_, name) return name end } },
		require = function(token)
			if token == "UltimateShotData" then return require(game.StarterPlayer.StarterPlayerScripts.UltimateShotData) end
			if token == "Config" then return {AshfallVisual = {ReleaseFraction = .6}} end
			assert(token == "UltimateEffects", "unexpected module dependency")
			return effects
		end,
	}, { __index = getfenv() })
	local cinematic = factory(env, actualSource)
	local arena = { Parent = world }
	local fighter = { Parent = arena, PrimaryPart = { CFrame = CFrame.new(200, 3, 0) } }
	assert(not cinematic.isPlaying() and connectionCount() == 0)
	cinematic.play("mahoraga", arena, fighter, 1)
	assert(cinematic.isPlaying() and first.CameraType == Enum.CameraType.Scriptable)
	assert(started == 1 and cleaned == 0 and connectionCount() == 1)
	step(.4)
	assert(first.CFrame ~= home and first.FieldOfView < 56, "shot must move and zoom")
	step(.7)
	assert(cinematic.isPlaying(), "ownership must include the exit transition")
	step(.6)
	assert(not cinematic.isPlaying() and connectionCount() == 0)
	assert(first.CFrame == home and first.FieldOfView == 56, "completed exit must restore home")
	assert(cleaned == 0, "return to arena leaves effect lifetime intact")
	naturalCleanup.mahoraga()
	assert(cleaned == started)

	services.GuiService.ReducedMotionEnabled = true
	assert(cinematic.play("undead_king", arena, fighter, 1))
	step(.4)
	assert(first.CFrame == home and not cinematic.isPlaying() and connectionCount() == 0)
	naturalCleanup.undead_king()
	assert(cleaned == started)
	services.GuiService.ReducedMotionEnabled = false

	-- A second ultimate plays its effects while the first shot keeps the camera.
	assert(cinematic.play("lotus_healer", arena, fighter, 1))
	step(.3)
	local closePose = first.CFrame
	assert(closePose ~= home)
	local other = { Parent = arena, PrimaryPart = { CFrame = CFrame.new(800, 3, 0) } }
	assert(not cinematic.play("storm_duelist", arena, other, 1))
	assert(started == 4 and cleaned == 2 and connectionCount() == 1)
	step(.4)
	assert(first.CFrame ~= closePose)
	assert(first.CFrame.Position.X < 300, "second caster must not steal the shot")
	cinematic.stop(true)
	assert(first.CFrame == home and first.FieldOfView == 56)
	assert(not cinematic.isPlaying() and connectionCount() == 0 and cleaned == started)
	cinematic.stop(true)
	assert(cleaned == started, "stop must be idempotent")

	-- stop(false) releases ownership without imposing a stale home on its successor.
	cinematic.play("lotus_healer", arena, fighter, 1)
	step(.4)
	local interruptedPose, interruptedFov = first.CFrame, first.FieldOfView
	cinematic.stop(false)
	assert(first.CFrame == interruptedPose and first.FieldOfView == interruptedFov)
	assert(not cinematic.isPlaying() and connectionCount() == 0 and cleaned == started)

	-- Replacing CurrentCamera cancels the old shot and leaves the new camera alone.
	cinematic.play("void_binder", arena, fighter, 1)
	step(.2)
	local replacementHome = CFrame.new(-15, 428, 55)
	local replacement = camera(replacementHome, 48)
	world.CurrentCamera = replacement
	step(.1)
	assert(not cinematic.isPlaying() and connectionCount() == 0 and cleaned == started)
	assert(replacement.CFrame == replacementHome and replacement.FieldOfView == 48
		and replacement.CameraType == Enum.CameraType.Custom, "old shot must not write new camera")
	step(2)
	assert(replacement.CFrame == replacementHome and cleaned == started)

	-- Despawning the actor/arena also cleans effects and disconnects the handler.
	cinematic.play("soul_reaper", arena, fighter, 1)
	fighter.PrimaryPart = nil
	step(.1)
	assert(not cinematic.isPlaying() and connectionCount() == 0 and cleaned == started)
	fighter.PrimaryPart = { CFrame = CFrame.identity }
	cinematic.play("iron_warden", arena, fighter, 1)
	arena.Parent = nil
	step(.1)
	assert(not cinematic.isPlaying() and connectionCount() == 0 and cleaned == started)
	return "Ultimate camera lifecycle: ownership, movement, exit, overlap, stop, replacement and actor cleanup passed"
end
