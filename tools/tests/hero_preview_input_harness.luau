-- Studio Play-server harness: pass source and a prebuilt ModuleScript factory.
-- Uses real Instances/camera math and mock input/render signals. No eval needed
-- when the factory is supplied; standalone runners may opt into loadstring.
return function(source, factory)
	local function signal()
		local callbacks = {}
		return {
			Connect = function(_, callback)
				local connection = { Connected = true }
				function connection:Disconnect() self.Connected = false end
				table.insert(callbacks, { callback, connection })
				return connection
			end,
			Fire = function(_, ...)
				for _, entry in callbacks do
					if entry[2].Connected then entry[1](...) end
				end
			end,
			Count = function()
				local count = 0
				for _, entry in callbacks do if entry[2].Connected then count += 1 end end
				return count
			end,
		}
	end
	-- Replace only view input signals so we can replay touches deterministically.
	local began, changed = signal(), signal()
	local input = { InputChanged = signal(), InputEnded = signal(), WindowFocusReleased = signal() }
	local run = { RenderStepped = signal() }
	local visual = {
		create = function()
			local model = Instance.new("Model")
			local part = Instance.new("Part")
			part.Size = Vector3.new(2, 5, 2)
			part.Parent = model
			return model
		end,
		poseAdaptive = function() end,
	}
	local services = { RunService = run, UserInputService = input, ReplicatedStorage = game:GetService("ReplicatedStorage") }
	-- The source's module dependency is mocked, so no Shared assets are needed.
	local env = setmetatable({ MOCK_VISUAL = visual, game = { GetService = function(_, name) return services[name] end } }, { __index = getfenv() })
	env.Instance = Instance
	env.MOCK_BEGAN, env.MOCK_CHANGED = began, changed
	local transformed = source:gsub('local HeroVisual = require[^\n]+', 'local HeroVisual = MOCK_VISUAL')
		:gsub('view.InputBegan:Connect', 'MOCK_BEGAN:Connect'):gsub('view.InputChanged:Connect', 'MOCK_CHANGED:Connect')
	local preview
	if factory then
		preview = factory(env, transformed)
	else
		local compiled = assert(loadstring(transformed))
		setfenv(compiled, env)
		preview = compiled()
	end
	local parent = Instance.new("Frame")
	local root = Instance.new("ScreenGui")
	parent.Parent = root
	local view = preview.mount(parent, "test", "Physical", UDim2.fromOffset(300, 400), UDim2.new())
	local function touch(x) return { UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(x, 0, 0) } end
	local function camera() run.RenderStepped:Fire(0); return view.CurrentCamera.CFrame end
	local a, b = touch(100), touch(200)
	local initial = camera()
	began:Fire(a)
	a.Position = Vector3.new(120, 0, 0)
	input.InputChanged:Fire(a)
	assert(camera() ~= initial, "owner touch must rotate")
	began:Fire(b)
	local before = camera()
	b.Position = Vector3.new(260, 0, 0)
	input.InputChanged:Fire(b)
	assert(camera() == before, "second touch must not steal drag")
	input.WindowFocusReleased:Fire()
	before = camera()
	a.Position = Vector3.new(170, 0, 0)
	input.InputChanged:Fire(a)
	assert(camera() == before, "focus loss must release drag")
	view:Destroy()
	assert(run.RenderStepped.Count() == 0 and input.InputChanged.Count() == 0
		and input.InputEnded.Count() == 0 and input.WindowFocusReleased.Count() == 0, "global connections must disconnect")
	root:Destroy()
	return "HeroPreview input: owner rotation, second touch, focus loss, cleanup passed"
end

