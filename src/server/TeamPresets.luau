local P = require(game:GetService("ReplicatedStorage").Shared.ProgressionConfig)
local Progression = require(script.Parent.Progression)
local TeamPresets = {}

-- Клиент указывает только действие и ячейку. Владение героями проверяется заново
-- при каждом применении. Устаревший состав не возвращает обменянного героя.
function TeamPresets.Change(profile, action, slot)
	if typeof(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > P.TeamPresetCount then
		return false, "invalid"
	end
	local key = tostring(slot)
	local presets = profile.teamPresets or {}
	if action == "save" then
		local ok, reason = Progression.ValidateTeam(profile, profile.team)
		if not ok then return false, reason end
		if #profile.team == 0 then return false, "empty_team" end
		presets[key] = table.clone(profile.team)
		profile.teamPresets = presets
		return true
	elseif action == "apply" then
		local team = presets[key]
		if typeof(team) ~= "table" or #team == 0 then return false, "empty_preset" end
		return Progression.SetTeam(profile, team)
	end
	return false, "invalid"
end

return TeamPresets
