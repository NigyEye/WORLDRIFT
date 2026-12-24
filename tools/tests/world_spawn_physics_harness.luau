-- Integration probe ONLY for the empty, marked LifecycleQA place. Uses actual
-- server physics and procedural R6 parts, never an account avatar or asset IDs.
return function(factory)
	local Players = game:GetService("Players")
	local marker = game:GetService("ServerStorage"):FindFirstChild("UnitTest")
	assert(game.PlaceId == 0 and marker and marker:GetAttribute("IsolatedLifecycleQA") == true,
		"refusing physics probe outside explicitly marked isolated QA place")
	local players = Players:GetPlayers()
	assert(#players == 1 and not Players.CharacterAutoLoads and players[1].Character == nil)
	assert(not workspace:FindFirstChild("Baseplate"), "expected empty physics workspace")
	local player = players[1]
	local function dummy(y, assemblingModel, assemblingRoot)
		local model = assemblingModel or Instance.new("Model"); model.Name = "LifecyclePhysicsDummy"
		local function part(name, size, offset, collide)
			local p = Instance.new("Part"); p.Name = name; p.Size = size
			p.CFrame = CFrame.new(0, y, 0) * CFrame.new(offset)
			p.Anchored = false; p.CanCollide = collide; p.Parent = model; return p
		end
		local root = assemblingRoot or part("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero, false)
		local torso = part("Torso", Vector3.new(2, 2, 1), Vector3.zero, true)
		local head = part("Head", Vector3.new(2, 1, 1), Vector3.new(0, 1.5, 0), true)
		local leftArm = part("Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), false)
		local rightArm = part("Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), false)
		local leftLeg = part("Left Leg", Vector3.new(1, 2, 1), Vector3.new(-.5, -2, 0), true)
		local rightLeg = part("Right Leg", Vector3.new(1, 2, 1), Vector3.new(.5, -2, 0), true)
		local function joint(name, a, b, c0, c1)
			local m = Instance.new("Motor6D"); m.Name = name; m.Part0 = a; m.Part1 = b
			m.C0 = c0; m.C1 = c1; m.Parent = a
		end
		joint("RootJoint", root, torso, CFrame.identity, CFrame.identity)
		joint("Neck", torso, head, CFrame.new(0, 1, 0), CFrame.new(0, -.5, 0))
		joint("Left Shoulder", torso, leftArm, CFrame.new(-1, .5, 0), CFrame.new(.5, .5, 0))
		joint("Right Shoulder", torso, rightArm, CFrame.new(1, .5, 0), CFrame.new(-.5, .5, 0))
		joint("Left Hip", torso, leftLeg, CFrame.new(-.5, -1, 0), CFrame.new(0, 1, 0))
		joint("Right Hip", torso, rightLeg, CFrame.new(.5, -1, 0), CFrame.new(0, 1, 0))
		local humanoid = Instance.new("Humanoid"); humanoid.RigType = Enum.HumanoidRigType.R6
		humanoid.RequiresNeck = false; humanoid.BreakJointsOnDeath = false; humanoid.Parent = model
		model.PrimaryPart = root; model.Parent = workspace
		root.AssemblyLinearVelocity = Vector3.new(0, -30, 0)
		return model, root, humanoid
	end
	local results, currentModel = {}, nil
	local ok, err = xpcall(function()
		local first, root, humanoid = dummy(80); currentModel = first; player.Character = first
		factory({ game = game, task = task, Instance = Instance, Vector3 = Vector3,
			CFrame = CFrame, Enum = Enum, pcall = pcall, warn = warn, os = os })
		local function observe(label, model, body, human)
			local deadline = os.clock() + 2
			while body.Anchored and os.clock() < deadline do task.wait(.05) end
			assert(not body.Anchored, "ready character must be movable, not permanently anchored")
			body:SetNetworkOwner(nil)
			local deaths = 0
			local deathConnection = human.Died:Connect(function() deaths += 1 end)
			local minY, maxY, stableMin, stableMax = math.huge, -math.huge, math.huge, -math.huge
			for i = 1, 40 do
				task.wait(.1)
				assert(player.Character == model and body:IsDescendantOf(workspace), "character identity/root changed")
				assert(human.Health > 0, "procedural character died")
				minY = math.min(minY, body.Position.Y); maxY = math.max(maxY, body.Position.Y)
				if i > 10 then stableMin = math.min(stableMin, body.Position.Y); stableMax = math.max(stableMax, body.Position.Y) end
			end
			deathConnection:Disconnect()
			assert(deaths == 0 and minY > 0 and stableMax - stableMin < .5, "spawn did not remain above floor")
			table.insert(results, { phase = label, samples = 40, min_root_y = minY, max_root_y = maxY,
				stable_y_span = stableMax - stableMin, final_health = human.Health, deaths = deaths,
				final_vertical_velocity = body.AssemblyLinearVelocity.Y })
		end
		observe("existing_character_before_WorldSetup", first, root, humanoid)
		player.Character = nil; first:Destroy(); currentModel = nil
		local second, secondRoot, secondHumanoid = dummy(100); currentModel = second; player.Character = second
		observe("CharacterAdded_after_WorldSetup", second, secondRoot, secondHumanoid)
  player.Character = nil; second:Destroy(); currentModel = nil
  local partial = Instance.new("Model"); partial.Name = "DelayedRigPhysicsDummy"
  local partialRoot = Instance.new("Part"); partialRoot.Name = "HumanoidRootPart"
  partialRoot.Size = Vector3.new(2, 2, 1); partialRoot.CanCollide = false
  partialRoot.Anchored = true; partialRoot.CFrame = CFrame.new(0, 80, 0)
  partialRoot.Parent = partial; partial.PrimaryPart = partialRoot; partial.Parent = workspace
  currentModel = partial; player.Character = partial
  task.wait(.65)
  assert(partialRoot.Anchored and partialRoot.Position.Y > 0,
   "incomplete noncollidable root must stay safe while the body is assembling")
  local assembled, assembledRoot, assembledHuman = dummy(partialRoot.Position.Y, partial, partialRoot)
  observe("delayed_body_after_root", assembled, assembledRoot, assembledHuman)
	end, debug.traceback)
	if player.Character == currentModel then player.Character = nil end
	if currentModel then currentModel:Destroy() end
	assert(ok, err)
	return { passed = true, phases = results, character_autoload = Players.CharacterAutoLoads,
		baseplate_collidable = workspace.Baseplate.CanCollide, baseplate_anchored = workspace.Baseplate.Anchored,
		floor_size = { workspace.Baseplate.Size.X, workspace.Baseplate.Size.Y, workspace.Baseplate.Size.Z },
		external_avatar_appearance_used = false,
		scope = "Actual server physics on procedural R6 fixtures and actual WorldSetup body; no custom account avatar, full game, client UI, match or art verification." }
end
