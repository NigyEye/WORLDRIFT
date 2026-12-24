-- Future Studio harness: pass the actual Shared.HeroAnimationBindings module.
-- Uses real Instances; no registration, HTTP, asset loading or playback.
return function(bindings)
	local template = Instance.new("Model")
	local ok, result = xpcall(function()
		local clips = Instance.new("Folder")
		clips.Name, clips.Parent = "Clips", template
		local function sequence(name)
			local value = Instance.new("KeyframeSequence")
			value.Name, value.Parent = name, clips
			return value
		end
		assert(bindings.resolve(template, "Attack", "Physical") == "Attack")
		template:SetAttribute("AttackClip", "GenericAttack")
		template:SetAttribute("AttackClip_Physical", "AttackPhysical")
		assert(bindings.resolve(template, "Attack", "Physical") == "AttackPhysical")
		assert(bindings.resolve(template, "Attack", "Magical") == "GenericAttack")
		assert(bindings.resolve(template, "Attack") == "GenericAttack")
		template:SetAttribute("AttackClip_Physical", false)
		assert(bindings.resolve(template, "Attack", "Physical") == nil,
			"malformed explicit aspect mapping must not silently use generic")
		template:SetAttribute("AttackClip_Physical", "AttackPhysical")
		template:SetAttribute("AttackPhysicalAnimationId", 123456)
		local published = assert(bindings.lookup(template, "Attack", "Physical", false))
		assert(published.clip == "AttackPhysical" and published.kind == "Published"
			and published.animationId == "rbxassetid://123456" and published.sequence == nil)
		for _, invalid in { 0, -1, 1.5, "rbxassetid://0", "123456", "https://example.com/123", "rbxassetid://12x" } do
			template:SetAttribute("AttackPhysicalAnimationId", invalid)
			assert(bindings.lookup(template, "Attack", "Physical", false) == nil)
		end
		local physical = sequence("AttackPhysical")
		assert(bindings.lookup(template, "Attack", "Physical", true) == nil,
			"invalid published ID must remain visible as an error, even with Studio clip")
		template:SetAttribute("AttackPhysicalAnimationId", nil)
		assert(bindings.lookup(template, "Attack", "Physical", false) == nil,
			"unpublished Studio clip must never pass release readiness")
		local studio = assert(bindings.lookup(template, "Attack", "Physical", true))
		assert(studio.kind == "Studio" and studio.sequence == physical and studio.animationId == nil)
		template:SetAttribute("AttackPhysicalAnimationId", "rbxassetid://654321")
		assert(bindings.lookup(template, "Attack", "Physical", true).kind == "Published")
		local ready, missing = bindings.validate(template, bindings.RequiredCombatActions, "Physical", false)
		assert(not ready and #missing == 3 and missing[1].action == "Skill1"
			and missing[2].action == "Skill2" and missing[3].action == "Cutscene")
		for _, action in { "Skill1", "Skill2", "Cutscene" } do
			template:SetAttribute(action .. "AnimationId", "rbxassetid://777")
		end
		assert(bindings.validate(template, bindings.RequiredCombatActions, "Physical", false))
		assert(not bindings.validate(template, bindings.RequiredCombatActions, "Spiritual", false),
			"helper must not invent a physical-to-spiritual aspect assignment")
		local wrongClass = Instance.new("Folder")
		wrongClass.Name, wrongClass.Parent = "WrongClip", clips
		template:SetAttribute("IdleClip", "WrongClip")
		assert(bindings.lookup(template, "Idle", nil, true) == nil)
		assert(#template:GetChildren() == 1 and #clips:GetChildren() == 2,
			"lookup must not create Animation instances or register/load assets")
		return "Hero animation bindings: precedence, aspect isolation, invalid IDs, Studio/release and required actions passed"
	end, debug.traceback)
	template:Destroy()
	assert(ok, result)
	return result
end
