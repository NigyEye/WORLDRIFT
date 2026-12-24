local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.MatchQueueConfig)

local Rules = {}

-- Callers provide entries in join order. Ties keep that ordering.
function Rules.bestAfter(list, index, used, now, eligiblePair)
	local first = list[index]
	local best, bestDiff
	for candidateIndex = index + 1, #list do
		local candidate = list[candidateIndex]
		if not used[candidate] and candidate.size == first.size
			and (not eligiblePair or eligiblePair(first, candidate)) then
			local waited = math.max(now - first.joinedAt, now - candidate.joinedAt, 0)
			local gap = math.abs(first.mmr - candidate.mmr)
			if gap <= Config.BaseTolerance + Config.TolerancePerSecond * waited and (not bestDiff or gap < bestDiff) then
				best, bestDiff = candidate, gap
			end
		end
	end
	return best
end

return Rules
