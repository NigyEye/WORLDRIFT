local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local presentation = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")).BattlePresentation

local BattleCamera = {}
local nextId = 0

local function hideOtherArenas(ownArena)
	local cleanups = {}

	local function watch(candidate)
		if candidate == ownArena or not candidate:IsA("Model")
			or typeof(candidate:GetAttribute("ArenaId")) ~= "number" or cleanups[candidate] then return end
		local original = {}
		local function hide(object)
			if original[object] then return end
			if object:IsA("BasePart") or object:IsA("Decal") then
				original[object] = {"LocalTransparencyModifier", object.LocalTransparencyModifier}
				object.LocalTransparencyModifier = 1
			elseif object:IsA("Light") or object:IsA("Highlight") or object:IsA("LayerCollector")
				or object:IsA("Beam") or object:IsA("Trail") or object:IsA("ParticleEmitter") then
				original[object] = {"Enabled", object.Enabled}
				object.Enabled = false
				if object:IsA("ParticleEmitter") or object:IsA("Trail") then object:Clear() end
			end
		end
		local function restore(object)
			local value = original[object]
			if not value then return end
			object[value[1]] = value[2]
			original[object] = nil
		end
		local added = candidate.DescendantAdded:Connect(hide)
		local removing = candidate.DescendantRemoving:Connect(restore)
		for _, object in candidate:GetDescendants() do hide(object) end
		cleanups[candidate] = function()
			added:Disconnect()
			removing:Disconnect()
			for object in original do restore(object) end
		end
	end

	local function release(candidate)
		local cleanup = cleanups[candidate]
		if cleanup then
			cleanups[candidate] = nil
			cleanup()
		end
	end

	local added = Workspace.ChildAdded:Connect(watch)
	local removing = Workspace.ChildRemoved:Connect(release)
	for _, candidate in Workspace:GetChildren() do watch(candidate) end
	return function()
		added:Disconnect()
		removing:Disconnect()
		for candidate in cleanups do release(candidate) end
	end
end

function BattleCamera.new(player, cinematicCamera, buildBackdrop)
	assert(cinematicCamera and type(cinematicCamera.isPlaying) == "function"
		and type(cinematicCamera.stop) == "function", "cinematic camera ownership required")
	nextId += 1
	local binding = "CombatCoreBattleCamera_" .. nextId
	local revision = 0
	local bound = false
	local destroyed = false
	local backdrop
	local restoreRubble
	local spawnFloor
	local spawnFloorTransparency
	local restoreOtherArenas
	local controller = {}

	function controller:stop()
		revision += 1 -- Invalidates starts still waiting for arena replication.
		if bound then
			RunService:UnbindFromRenderStep(binding)
			bound = false
		end
		if restoreOtherArenas then
			restoreOtherArenas()
			restoreOtherArenas = nil
		end
		if backdrop then
			if restoreRubble then restoreRubble(); restoreRubble = nil end
			backdrop:Destroy()
			backdrop = nil
		end
		if spawnFloor then
			spawnFloor.LocalTransparencyModifier = spawnFloorTransparency
			spawnFloor = nil
			spawnFloorTransparency = nil
		end
	end

	function controller:start()
		assert(not destroyed, "battle camera is destroyed")
		self:stop()
		local request = revision
		local arenaId = player:GetAttribute("MatchArenaId")
		local function current()
			return not destroyed and revision == request
				and player:GetAttribute("InMatch") == true
				and player:GetAttribute("MatchArenaId") == arenaId
		end
		local function restoreCharacterCamera()
			-- With no usable arena there is no valid cinematic target either.
			-- Release that owner before handing the camera to the avatar.
			cinematicCamera.stop(false)
			local camera = Workspace.CurrentCamera
			if camera then camera.CameraType = Enum.CameraType.Custom end
		end
		if not current() then return false end
		if arenaId == nil then restoreCharacterCamera(); return false end
		local name = "CombatArena_" .. tostring(arenaId)
		local arena = Workspace:FindFirstChild(name) or Workspace:WaitForChild(name, 8)
		-- The player may already be back in the lobby or in another match.
		if not current() then return false end
		if not arena or arena.Parent ~= Workspace then
			warn("[BattleCamera] arena did not replicate; restoring character camera")
			restoreCharacterCamera()
			return false
		end
		restoreOtherArenas = hideOtherArenas(arena)
		local centerX = arena:GetAttribute("OriginX") or 0
		local origin = Vector3.new(centerX, 0, 0)
		local pose = CFrame.lookAt(origin + presentation.CameraOffset, origin + presentation.CameraLookAt)
		if buildBackdrop then
			task.spawn(function()
				local built, restore = buildBackdrop(arena, Vector3.new(centerX, 0, 0), function()
					return current() and arena.Parent == Workspace
				end)
				if not current() or not built then return end
				backdrop = built
				restoreRubble = restore
				local floor = Workspace:FindFirstChild("Baseplate")
				if floor and floor:IsA("BasePart") then
					spawnFloor = floor
					spawnFloorTransparency = floor.LocalTransparencyModifier
					floor.LocalTransparencyModifier = 1
				end
			end)
		end
		local function update()
			if not current() then
				-- A queued old callback must never release a newer controller start.
				-- Лобби вызовет stop после того, как волна скроет декорации.
				if revision == request and player:GetAttribute("InMatch") == true then self:stop() end
				return
			end
			if arena.Parent ~= Workspace then
				self:stop()
				restoreCharacterCamera()
				return
			end
			-- UltimateCamera owns the close shot until its exit transition ends.
			if cinematicCamera.isPlaying() then return end
			local camera = Workspace.CurrentCamera
			if not camera then return end
			camera.CameraType = Enum.CameraType.Scriptable
			local viewport = camera.ViewportSize
			local aspect = viewport.Y > 0 and viewport.X / viewport.Y or presentation.CameraReferenceAspect
			local factor = math.max(1, presentation.CameraReferenceAspect / math.max(.01, aspect))
			local fov = math.deg(2 * math.atan(math.tan(math.rad(presentation.CameraVerticalFov / 2)) * factor))
			camera.FieldOfView = math.min(presentation.CameraMaxFov, fov)
			camera.CFrame = pose
		end
		RunService:BindToRenderStep(binding, Enum.RenderPriority.Camera.Value + 1, update)
		bound = true
		update()
		return true
	end

	function controller:destroy()
		self:stop()
		destroyed = true
	end

	return controller
end

return BattleCamera
