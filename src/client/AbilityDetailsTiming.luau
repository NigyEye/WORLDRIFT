-- Read-only presentation of the same timing used by SkillService/CutsceneService.
local AbilityDetailsTiming = {}

function AbilityDetailsTiming.describe(skill, config)
	local result = {}
	if skill.sceneTime ~= nil then
		result.impact = skill.sceneTime
	else
		result.impact = config.SkillTiming.ImpactByKind[skill.kind]
		if result.impact == nil then result.impact = config.SkillTiming.DefaultImpact end
	end
	if skill.kind == "HealOverTime" then
		local duration = skill.duration or 4
		result.ticks = math.max(1, math.floor(duration / (skill.tickInterval or 1)))
		result.interval = duration / result.ticks
		result.healPerTick = (skill.maxHp or .1) / result.ticks
		result.firstHeal = result.impact + result.interval
	end
	return result
end

return AbilityDetailsTiming
