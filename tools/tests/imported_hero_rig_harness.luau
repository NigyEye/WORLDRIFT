-- Native Studio Server Play harness: source, prebuilt factory(env, source), actual
-- Shared.HeroAnimationBindings. Tests configuration/fallback only, not animation
-- loading, mesh deformation, asset access or visual quality. No eval is required.
return function(source, factory, bindings)
	assert(type(factory) == "function" and type(bindings) == "table")
	local library = Instance.new("Folder")
	library.Name = "ImportedHeroRigs"
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "ImportedRigHarnessPreview"
	local ok, result = xpcall(function()
		local warnings, played, cancelled = {}, {}, {}
		local registrationAttempts = 0
		local dependencies = {
			HeroAnimationBindings = bindings,
			HeroMotion = {
				sample = function() return nil end,
				play = function(model, action, duration, context)
					table.insert(played, { model = model, action = action, duration = duration, context = context })
				end,
				cancel = function(model, sequence) table.insert(cancelled, { model = model, sequence = sequence }) end,
			},
			ArcherPose = {}, ArcherFlight = {}, StormArmorEffects = {},
		}
		local services = {
			ReplicatedStorage = { FindFirstChild = function(_, name) return name == "ImportedHeroRigs" and library or nil end },
			RunService = { IsStudio = function() return true end },
			AnimationClipProvider = { RegisterAnimationClip = function()
				registrationAttempts += 1
				error("Asset registration is forbidden in this harness")
			end },
		}
		local env = setmetatable({
			game = { GetService = function(_, name) return assert(services[name], name) end },
			script = { Parent = setmetatable({}, { __index = function(_, name) return name end }) },
			require = function(token) return assert(dependencies[token], "unexpected dependency: " .. tostring(token)) end,
			warn = function(...) table.insert(warnings, { ... }) end,
		}, { __index = getfenv() })
		local imported = factory(env, source)
		local function part(parent, name, size, cf)
			local value = Instance.new("Part")
			value.Name, value.Size, value.CFrame = name, size, cf
			value.Anchored, value.CanCollide = true, false
			value.Parent = parent
			return value
		end
		local function model(name, parent)
			local value = Instance.new("Model")
			value.Name, value.Parent = name, parent
			local root = part(value, "Body", Vector3.new(2, 4, 1), CFrame.identity)
			value.PrimaryPart = root
			return value, root
		end
		local function fallback(name)
			local value, body = model(name, viewport)
			value:SetAttribute("AttackType", "Physical")
			body.Transparency = .15
			value:PivotTo(CFrame.new(12, 8, 3))
			return value, body
		end
		local incomplete, incompletePart = model("fixture_incomplete", library)
		local incompleteBone = Instance.new("Bone")
		incompleteBone.Name, incompleteBone.Parent = "Hips", incompletePart
		local rejected, rejectedBody = fallback("RejectedFallback")
		assert(imported.attach(rejected, incomplete.Name) == false)
		assert(rejected:GetAttribute("ImportedAnimationConfigured") == false)
		assert(rejected:FindFirstChild("ImportedHeroRig") == nil and math.abs(rejectedBody.Transparency - .15) < 1e-6
			and rejectedBody.LocalTransparencyModifier == 0, "incomplete Bone must not clone or hide working fallback")
		assert(imported.attach(rejected, incomplete.Name) == false and #warnings == 1,
			"same template/type configuration warning should appear only once")
		local complete = incomplete:Clone()
		complete.Name, complete.Parent = "fixture_complete", library
		for _, action in bindings.RequiredCombatActions do
			local clip = action .. "_PhysicalFixture"
			complete:SetAttribute(action .. "Clip_Physical", clip)
			complete:SetAttribute(clip .. "AnimationId", "rbxassetid://123456")
		end
		-- No Idle mapping/ID/sequence: attach must not call LoadAnimation at all.
		local accepted, acceptedBody = fallback("AcceptedFallback")
		assert(imported.attach(accepted, complete.Name) == true)
		assert(accepted:GetAttribute("ImportedAnimationConfigured") == true)
		local rig = assert(accepted:FindFirstChild("ImportedHeroRig"))
		assert(rig ~= complete and rig.PrimaryPart and rig:FindFirstChildWhichIsA("Bone", true))
		assert(acceptedBody.Transparency == 1 and complete.PrimaryPart.Transparency == 0,
			"accepted preview must hide fallback while leaving source template unchanged")
		local controller = assert(rig:FindFirstChildOfClass("AnimationController"))
		assert(controller:FindFirstChildOfClass("Animator"))
		assert(math.abs(select(2, rig:GetBoundingBox()).Y - 6.3) < 1e-4,
			"native scaling must normalize Bone fixture height")
		for _, item in rig:GetDescendants() do
			assert(not item:IsA("Animation"), "attach without Idle must not construct a loadable animation")
		end
		local classic, classicBody = model("fixture_classic", library)
		classic:SetAttribute("ClassicR15", true)
		local arm = part(classic, "RightArm", Vector3.new(1, 3, 1), CFrame.new(1.5, .5, 0))
		local motor = Instance.new("Motor6D")
		motor.Name, motor.Part0, motor.Part1 = "RightShoulder", classicBody, arm
		motor.C0, motor.Parent = CFrame.new(1.5, .5, 0), classicBody
		local classicFallback = fallback("ClassicFallback")
		assert(imported.attach(classicFallback, classic.Name), "classic R15 must retain procedural fallback without IDs")
		assert(classicFallback:FindFirstChild("ImportedHeroRig"))
		local context = { sequence = 99 }
		assert(imported.playAction(classicFallback, "Attack", .8, context))
		assert(#played == 1 and played[1].model == classicFallback and played[1].action == "Attack"
			and played[1].duration == .8 and played[1].context == context,
			"missing classic track must call HeroMotion.play with unchanged context")
		assert(imported.cancelAction(classicFallback, 99) and #cancelled == 1 and cancelled[1].sequence == 99)
		assert(imported.pose(classicFallback, 1), "native classic pose must remain usable")
		assert(registrationAttempts == 0 and #warnings == 1, "no registration/loading failure should occur")
		assert(library.Parent == nil and viewport.Parent == nil)
		return "ImportedHeroRig: incomplete Bone preserves fallback; configured Bone attaches without loads; classic R15 procedural attack/cancel preserved"
	end, debug.traceback)
	viewport:Destroy()
	library:Destroy()
	assert(ok, result)
	return result
end
