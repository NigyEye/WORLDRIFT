local Data = require(script.Parent.PromoData)

local PromoService = {}

function PromoService.Redeem(profile, input, now)
	if type(input) ~= "string" or #input > Data.MaxCodeLength then return false, "invalid" end
	local code = input:match("^%s*([%w%-]+)%s*$")
	if not code then return false, "invalid" end
	local reward = Data.Codes[code:upper()]
	if not reward then return false, "unknown" end
	if reward.expiresAt and now >= reward.expiresAt then return false, "expired" end
	profile.redeemedPromos = profile.redeemedPromos or {}
	if profile.redeemedPromos[reward.id] then return false, "redeemed" end
	local essence = reward.essence or 0
	-- No yield between recording the redemption and crediting the reward.
	profile.redeemedPromos[reward.id] = true
	profile.essence += essence
	return true, {essence = essence}
end

return PromoService
