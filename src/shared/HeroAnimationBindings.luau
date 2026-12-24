-- Resolves authored clip bindings without loading, registering or playing assets.
local Bindings = {}
Bindings.RequiredCombatActions = table.freeze({ "Attack", "Skill1", "Skill2", "Cutscene" })

local function nonblank(value)
	return typeof(value) == "string" and value:find("%S") ~= nil
end

function Bindings.resolve(template, action, attackType)
	if typeof(template) ~= "Instance" or not nonblank(action) then
		return nil, "template Instance and nonblank action required"
	end
	if attackType ~= nil and attackType ~= "" and not nonblank(attackType) then
		return nil, "invalid attack type"
	end
	local attributes = {}
	if nonblank(attackType) then table.insert(attributes, action .. "Clip_" .. attackType) end
	table.insert(attributes, action .. "Clip")
	for _, attribute in attributes do
		local value = template:GetAttribute(attribute)
		if value ~= nil then
			if not nonblank(value) then return nil, "invalid clip binding: " .. attribute end
			return value
		end
	end
	return action
end

local function publishedId(value)
	if typeof(value) == "number" then
		if value > 0 and value <= 9007199254740991 and value % 1 == 0 then
			return "rbxassetid://" .. string.format("%.0f", value)
		end
	elseif typeof(value) == "string" then
		local digits = value:match("^rbxassetid://(%d+)$")
		if digits and digits:find("[1-9]") then return "rbxassetid://" .. digits end
	end
	return nil
end

-- A descriptor proves only that a valid source is configured, not asset access,
-- successful loading, bone compatibility, timing or artistic readiness.
function Bindings.lookup(template, action, attackType, isStudio)
	local clip, mappingError = Bindings.resolve(template, action, attackType)
	if not clip then return nil, mappingError end
	local attribute = clip .. "AnimationId"
	local configured = template:GetAttribute(attribute)
	local id = publishedId(configured)
	if id then return { clip = clip, kind = "Published", animationId = id } end
	if configured ~= nil then return nil, "invalid animation ID: " .. attribute end
	if isStudio == true then
		local clips = template:FindFirstChild("Clips")
		local sequence = clips and clips:FindFirstChild(clip)
		if sequence and sequence:IsA("KeyframeSequence") then
			return { clip = clip, kind = "Studio", sequence = sequence }
		end
	end
	return nil, "missing animation source: " .. clip
end

-- Call before hiding a working fallback rig. Policy (required actions/types) is
-- supplied by the caller; this helper never invents aspect/ultimate mappings.
function Bindings.validate(template, actions, attackType, isStudio)
	local failures = {}
	for _, action in actions do
		local source, reason = Bindings.lookup(template, action, attackType, isStudio)
		if not source then
			local clip = Bindings.resolve(template, action, attackType)
			table.insert(failures, { action = action, clip = clip, reason = reason })
		end
	end
	return #failures == 0, failures
end

local function within(value, limit)
	return typeof(value) == "number" and value > 0 and value < limit
end

-- Each point pairs elapsed battle time with authored clip time. Clips with no
-- compatible contact point keep the original proportional playback.
function Bindings.timeline(template, clip, length, duration, context)
	local points = {{0, 0}}
	local impact = template:GetAttribute(clip .. "ImpactTime")
	if context and within(context.impactIn, duration) and within(impact, length) then
		local release = template:GetAttribute(clip .. "ReleaseTime")
		if within(context.releaseIn, context.impactIn) and within(release, impact) then
			table.insert(points, {context.releaseIn, release})
		end
		table.insert(points, {context.impactIn, impact})
	end
	table.insert(points, {duration, length})
	return points
end

function Bindings.sampleTimeline(points, elapsed)
	for i = 2, #points do
		local start, finish = points[i - 1], points[i]
		if elapsed < finish[1] then
			local speed = (finish[2] - start[2]) / (finish[1] - start[1])
			return start[2] + speed * math.max(0, elapsed - start[1]), speed, i
		end
	end
	return points[#points][2], 0, #points + 1
end

return Bindings
