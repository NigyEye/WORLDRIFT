-- Run in Studio with the actual LobbyScene source and a prebuilt module factory,
-- matching hero_preview_input_harness. This tests ownership, not rendered art.
return function(source, factory)
	local bindings = {}
	local run = {}
	function run:BindToRenderStep(name, priority, callback)
		assert(not bindings[name], "old camera binding leaked")
		bindings[name] = { priority = priority, callback = callback }
	end
	function run:UnbindFromRenderStep(name) bindings[name] = nil end
	local world = { CurrentCamera = nil }
	local time = 0
	local services = { Workspace = world, RunService = run, Lighting = {}, ReplicatedStorage = {} }
	local env = setmetatable({
		game = { GetService = function(_, name) return assert(services[name]) end },
		os = { clock = function() return time end },
	}, { __index = getfenv() })
	local scene
	if factory then
		scene = factory(env, source)
	else
		local compiled = assert(loadstring(source))
		setfenv(compiled, env)
		scene = compiled()
	end
	local function binding()
		local count, value = 0, nil
		for _, entry in bindings do count += 1; value = entry end
		assert(count == 1, "exactly one lobby camera must own rendering")
		assert(value.priority > Enum.RenderPriority.Camera.Value, "must run after default camera")
		return value.callback
	end
	local function camera()
		return { CameraType = Enum.CameraType.Custom, CFrame = CFrame.identity, FieldOfView = 70 }
	end
	-- Startup with no CurrentCamera must defer until one is supplied.
	local firstStop = scene.startCamera()
	local oldCallback = binding()
	oldCallback()
	local first = camera()
	world.CurrentCamera = first
	oldCallback()
	assert(first.CameraType == Enum.CameraType.Scriptable and first.FieldOfView == 48)
	assert(first.CFrame ~= CFrame.identity, "first available camera must receive lobby pose")
	local oldPose = first.CFrame
	-- Replacement and default controller resets happen during real respawns.
	local second = camera()
	world.CurrentCamera = second
	time = 1
	oldCallback()
	assert(second.CameraType == Enum.CameraType.Scriptable and second.CFrame ~= CFrame.identity)
	assert(first.CFrame == oldPose, "must stop writing to replaced camera")
	second.CameraType = Enum.CameraType.Custom
	time = 2
	oldCallback()
	assert(second.CameraType == Enum.CameraType.Scriptable, "must recover default camera reset")
	local secondStop = scene.startCamera()
	local currentCallback = binding()
	local currentPose = second.CFrame
	time = 3
	oldCallback()
	assert(second.CFrame == currentPose, "queued obsolete callback must be inert")
	firstStop()
	assert(binding() == currentCallback, "obsolete stop must not remove newer ownership")
	currentCallback()
	assert(second.CFrame ~= currentPose, "new owner must continue animating")
	secondStop()
	secondStop()
	assert(next(bindings) == nil, "stop must be idempotent and release render ownership")
	second.CameraType = Enum.CameraType.Custom
	local battlePose = CFrame.new(12, 30, 80)
	second.CFrame = battlePose
	currentCallback()
	assert(second.CFrame == battlePose and second.CameraType == Enum.CameraType.Custom,
		"stopped lobby callback must leave battle/character camera untouched")
	return "Lobby camera lifecycle: deferred camera, replacement, reset, restart, stale callbacks and release passed"
end
