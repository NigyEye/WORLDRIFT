-- No client or saved profile attribute can grant VIP access. Ownership is
-- queried outside armory transactions on join, after a purchase and on transient failure.
local Players=game:GetService("Players")
local Market=game:GetService("MarketplaceService")
local Shop=require(script.Parent.ShopData)
local Access={}
local checked=setmetatable({},{__mode="k"})
local pending=setmetatable({},{__mode="k"})

local retryAt=setmetatable({},{__mode="k"})
local delays={5,20}
local function lookup(player,attempt)
	if not Shop.MinePassId or player.Parent~=Players then return end
	retryAt[player]=nil
	local request={}
	pending[player]=request
	local ok,owns=pcall(Market.UserOwnsGamePassAsync,Market,player.UserId,Shop.MinePassId)
	if pending[player]~=request or player.Parent~=Players then return end
	pending[player]=nil
	-- A transient API failure cannot grant access. A successful prior check
	-- in the same server remains valid if a second lookup times out.
	if ok and type(owns)=="boolean" then
		checked[player]=owns
		player:SetAttribute("MinePassOwned",owns)
	elseif checked[player]~=true then
		-- An earlier negative answer is stale after a purchase. Hide the
		-- prompt until the server can check ownership again.
		checked[player]=nil
		local delay=delays[attempt]
		if delay then
			pending[player]=request
			task.delay(delay,function()
				if pending[player]==request then lookup(player,attempt+1) end
			end)
		else
			retryAt[player]=os.clock()+60
		end
	end
end

function Access.check(player)
	lookup(player,1)
end

function Access.forPlayer(player)
	if player:GetAttribute("TemporaryStudioProfile") then return {vip=false} end
	-- Coalesce refresh traffic. A long outage permits just one read per
	-- minute, independent of how often the client requests its profile.
	if retryAt[player] and os.clock()>=retryAt[player] then
		retryAt[player]=nil
		task.spawn(lookup,player,#delays+1)
	end
	return {vip=checked[player]==true,
		passId=if checked[player]~=nil then Shop.MinePassId else nil,
		productId=Shop.MineResetId}
end

if Shop.MinePassId then
	Players.PlayerAdded:Connect(Access.check)
	for _,player in Players:GetPlayers() do task.spawn(Access.check,player) end
	Market.PromptGamePassPurchaseFinished:Connect(function(player,id,purchased)
		if id==Shop.MinePassId and purchased then Access.check(player) end
	end)
end
return Access
