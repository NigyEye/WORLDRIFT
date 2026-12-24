-- Native Instances + actual HeroVisual source; mesh attachment is isolated so
-- no imported meshes, images or published animation IDs are requested.
return function(source, factory)
	assert(type(factory) == "function", "prebuilt factory required")
	local models, calls, expected = {}, 0, nil
	local mesh = { pose = function() end }
	function mesh.attach(model, hero)
		assert(hero == "ash_hunter")
		assert(model:GetAttribute("AttackType") == expected,
			"type must be available before imported mesh attachment starts")
		calls += 1
	end
	local env = setmetatable({
		script = { Parent = { HeroMesh = "HeroMesh" } },
		require = function(token) assert(token == "HeroMesh"); return mesh end,
	}, { __index = getfenv() })
	local ok, result = xpcall(function()
		local visual = factory(env, source)
		for _, attackType in { "Physical", "Magical", "Spiritual" } do
			expected = attackType
			local model = visual.create("ash_hunter", attackType, CFrame.identity, 1, false)
			table.insert(models, model)
			assert(model.PrimaryPart and model:GetAttribute("HeroId") == "ash_hunter")
			assert(model:GetAttribute("AttackType") == attackType)
		end
		assert(calls == 3, "each type must reach the attachment entry point exactly once")
		return "HeroVisual: attack type preserved for all three schools before mesh attachment passed"
	end, debug.traceback)
	for _, model in models do model:Destroy() end
	assert(ok, result)
	return result
end
