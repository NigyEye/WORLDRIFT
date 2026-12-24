-- Studio-only lifecycle test with mocked players; does not test physical falling.
return function(source, factory)
	local function signal()
		local entries = {}
		return {
			Connect = function(_, callback)
				local connection = { Connected = true }
				function connection:Disconnect() self.Connected = false end
				table.insert(entries, { callback, connection })
				return connection
			end,
			Fire = function(_, ...)
				for _, entry in entries do if entry[2].Connected then entry[1](...) end end
			end,
			Count = function()
				local count = 0
				for _, entry in entries do if entry[2].Connected then count += 1 end end
				return count
			end,
		}
	end
	local base, spawn = Instance.new("Part"), Instance.new("SpawnLocation")
	local world = {
		FindFirstChild = function(_, name) return name == "Baseplate" and base or nil end,
		FindFirstChildOfClass = function(_, name) return name == "SpawnLocation" and spawn or nil end,
	}
	local players = { PlayerAdded = signal(), PlayerRemoving = signal() }
	local player = { Parent = players, CharacterAdded = signal() }
	function players:GetPlayers() return { player } end
	local clock, onTick, waits = 0, nil, 0
	local warnings = {}
	local function character(onWait)
		local value = { pivots = 0, Parent = nil, hasHumanoid = true, hasTorso = true,
			torsoConnected = true, hasHead = true, headConnected = true, inWorkspace = true }
		local root = { Anchored = true }
		local torso, head, decoration = {}, {}, {}
		function torso:IsA(class) return class == "BasePart" end
		local humanoid = { RequiresNeck = false, AutoRotate = false }
		value.humanoid = humanoid
		function root:IsA(class) return class == "BasePart" end
		function root:IsDescendantOf(model) return model == value or (model == world and value.inWorkspace) end
		function root:GetConnectedParts()
			assert(value.inWorkspace, "connected parts must not be queried outside Workspace")
			local parts = { decoration }
			if value.torsoConnected then table.insert(parts, torso) end
			if value.headConnected then table.insert(parts, head) end
			return parts
		end
		function value:WaitForChild(name)
			assert(name == "HumanoidRootPart")
			if onWait then onWait() end
			return root
		end
		function value:FindFirstChild(name)
			if name == "Torso" and self.hasTorso then return torso end
			if name == "Head" and self.hasHead then return head end
			return nil
		end
		function value:FindFirstChildOfClass(class)
			assert(class == "Humanoid")
			return self.hasHumanoid and humanoid or nil
		end
		function value:PivotTo(pose) self.pivots += 1; self.pose = pose end
		return value, root
	end
	local initial, initialRoot = character()
	player.Character = initial
	local services = { Workspace = world, Players = players }
	local env = setmetatable({
		game = { GetService = function(_, name) return assert(services[name]) end },
		task = {
			spawn = function(callback, ...) callback(...) end,
			wait = function(duration)
				assert(duration > 0, "initialization polling must yield")
				clock += duration
				waits += 1
				assert(waits < 5000, "initialization loop must be bounded")
				if onTick then onTick() end
				return duration
			end,
		},
		os = { clock = function() return clock end },
		warn = function(message) table.insert(warnings, message) end,
	}, { __index = getfenv() })
	if factory then
		factory(env, source)
	else
		local compiled = assert(loadstring(source))
		setfenv(compiled, env)
		compiled()
	end
	assert(initial.pivots == 1 and initialRoot.Anchored == false,
		"existing player's assembled unparented character must reach safe spawn")
	assert(base.Anchored and base.CanCollide and spawn.Anchored and spawn.CanCollide)
	players.PlayerAdded:Fire(player)
	assert(player.CharacterAdded.Count() == 1 and initial.pivots == 1, "duplicate player event must not rebind")
	local replacement = character()
	local stale = character(function() player.Character = replacement end)
	player.Character = stale
	player.CharacterAdded:Fire(stale)
	assert(stale.pivots == 0, "root arriving after reset must not teleport obsolete character")
	player.CharacterAdded:Fire(replacement)
	assert(replacement.pivots == 1, "current replacement must receive safe spawn")
	local newcomer = { Parent = players, CharacterAdded = signal() }
	local newcomerCharacter = character()
	newcomer.Character = newcomerCharacter
	players.PlayerAdded:Fire(newcomer)
	assert(newcomer.CharacterAdded.Count() == 1 and newcomerCharacter.pivots == 1,
		"new player must receive subscription and initial placement")
	local noRoot = character()
	function noRoot:WaitForChild() return nil end
	newcomer.Character = noRoot
	newcomer.CharacterAdded:Fire(noRoot)
	assert(noRoot.pivots == 0, "missing root must time out without a teleport")
	local leavingCharacter = character(function() newcomer.Parent = nil end)
	newcomer.Character = leavingCharacter
	newcomer.CharacterAdded:Fire(leavingCharacter)
	assert(leavingCharacter.pivots == 0, "player leaving while root loads must not be repositioned")
	-- Every case runs with a virtual monotonic clock, no real delays.
	local function delayedCase(configure, finish)
		local model, root = character()
		configure(model, root)
		player.Character = model
		local started, initialWaits = clock, waits
		onTick = function()
			assert(root.Anchored, "incomplete rig must stay anchored while waiting")
			finish(model, root, clock - started)
		end
		player.CharacterAdded:Fire(model)
		onTick = nil
		assert(waits > initialWaits, "incomplete rig must actually yield")
		return model, root, clock - started
	end
	local delayedParent, delayedParentRoot = delayedCase(function(model)
		model.inWorkspace = false
	end, function(model, _, elapsed)
		if elapsed >= .6 then model.inWorkspace = true end
	end)
	assert(delayedParent.pivots == 1 and not delayedParentRoot.Anchored,
		"root must wait for Workspace before querying its assembly")
	local delayedHumanoid, delayedHumanoidRoot = delayedCase(function(model)
		model.hasHumanoid = false
	end, function(model, _, elapsed)
		if elapsed >= 0.6 then model.hasHumanoid = true end
	end)
	assert(delayedHumanoid.pivots == 1 and not delayedHumanoidRoot.Anchored)
	assert(delayedHumanoid.humanoid.AutoRotate)
	local delayedTorso, delayedTorsoRoot = delayedCase(function(model)
		model.hasTorso, model.torsoConnected = false, false
	end, function(model, _, elapsed)
		if elapsed >= 0.3 then model.hasTorso = true end
		if elapsed >= 0.6 then model.torsoConnected = true end
	end)
	assert(delayedTorso.pivots == 1 and not delayedTorsoRoot.Anchored)
	local delayedNeck = delayedCase(function(model)
		model.humanoid.RequiresNeck = true
		model.headConnected = false
	end, function(model, _, elapsed)
		if elapsed >= 0.6 then model.headConnected = true end
	end)
	assert(delayedNeck.pivots == 1, "RequiresNeck needs connected head")
	for _, anchored in { false, true } do
		local beforeWarnings = #warnings
		local timeout, timeoutRoot, elapsed = delayedCase(function(model, root)
			root.Anchored = anchored
			model.torsoConnected = false
		end, function() end)
		assert(timeout.pivots == 0 and timeoutRoot.Anchored == anchored,
			"decoration-only rig must time out and restore original anchor")
		assert(elapsed >= 10 and elapsed < 10.1, "assembly deadline must be bounded")
		assert(#warnings == beforeWarnings + 1 and string.find(warnings[#warnings], "10 seconds", 1, true))
	end
	local nextCharacter = character()
	local warningCount = #warnings
	local staleDuringAssembly, staleRoot = delayedCase(function(model, root)
		model.hasHumanoid, root.Anchored = false, false
	end, function(_, _, elapsed)
		if elapsed >= 0.1 then player.Character = nextCharacter end
	end)
	assert(staleDuringAssembly.pivots == 0 and not staleRoot.Anchored)
	assert(nextCharacter.pivots == 0, "cancelled worker must not position replacement")
	local leftDuringAssembly, leftRoot = delayedCase(function(model)
		model.hasHumanoid = false
	end, function(_, _, elapsed)
		if elapsed >= 0.1 then player.Parent = nil end
	end)
	assert(leftDuringAssembly.pivots == 0 and leftRoot.Anchored)
	assert(#warnings == warningCount, "cancellation must not masquerade as timeout")
	player.Parent = players
	players.PlayerRemoving:Fire(newcomer)
	assert(newcomer.CharacterAdded.Count() == 0)
	players.PlayerRemoving:Fire(player)
	assert(player.CharacterAdded.Count() == 0, "departed player subscription must disconnect")
	player.Parent = nil
	player.CharacterAdded:Fire(replacement)
	assert(replacement.pivots == 1)
	base:Destroy()
	spawn:Destroy()
	return "WorldSetup lifecycle: subscriptions, delayed Humanoid/torso/neck, decoration-only timeout, anchor restoration and cancellation passed"
end
