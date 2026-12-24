local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProgressionConfig = require(ReplicatedStorage.Shared.ProgressionConfig)

-- Replace zero with the developer product ID from the Creator Dashboard.
local rosterSwapProductId = 0
local founderPassId = 0
local products = {}
if rosterSwapProductId > 0 then
	products[rosterSwapProductId] = {essence = ProgressionConfig.RosterChangeEssence}
end

local packIds = {0, 0, 0}
local packs = {}
for i, crystals in ipairs(require(ReplicatedStorage.Shared.ArmoryData).CrystalPacks) do
	local id = packIds[i]
	if id and id > 0 then
		assert(not products[id], "Product ids must be unique")
		products[id] = {crystals=crystals}
		table.insert(packs,{id=id,crystals=crystals})
	end
end

-- No prompts from unpublished places or Studio. An ID collision with an
-- existing entitlement must never change what a receipt grants.
local Mine=require(ReplicatedStorage.Shared.MineData)
local live=game.GameId~=0 and not game:GetService("RunService"):IsStudio()
local passId=if live and Mine.validId(Mine.PassId) and Mine.PassId~=founderPassId then Mine.PassId else nil
local resetId=if live and Mine.validId(Mine.ResetProductId) and not products[Mine.ResetProductId]
	and Mine.ResetProductId~=passId and Mine.ResetProductId~=founderPassId then Mine.ResetProductId else nil
if resetId then products[resetId]={mineReset=true} end

return {
	MinePassId=passId,
	MineResetId=resetId,
	Packs = packs,
	Products = products,
	RosterSwapProductId = rosterSwapProductId > 0 and rosterSwapProductId or nil,
	RosterSwapEssence = ProgressionConfig.RosterChangeEssence,
	FounderPassId = founderPassId > 0 and founderPassId or nil,
	ReceiptSaveTimeout = 12,
	ReceiptPollInterval = 0.2,
}

