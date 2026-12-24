local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProfileStore = require(script.Parent.ProfileStore)
local ReceiptService = require(script.Parent.ReceiptService)
local ShopData = require(script.Parent.ShopData)

local founder = require(script.Parent.FounderPass).live
if founder.id then
	Players.PlayerAdded:Connect(founder.check)
	for _, player in Players:GetPlayers() do task.spawn(founder.check, player) end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, purchased)
		if id == founder.id and purchased then founder.check(player) end
	end)
end

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local session = player and ProfileStore.WaitForReceiptSession(player)
	local decision = ReceiptService.Process(session, receipt, ShopData.Products)
	if decision == Enum.ProductPurchaseDecision.PurchaseGranted and player.Parent == Players then
		player:SetAttribute("ShopReceiptRevision", (player:GetAttribute("ShopReceiptRevision") or 0) + 1)
	end
	return decision
end
