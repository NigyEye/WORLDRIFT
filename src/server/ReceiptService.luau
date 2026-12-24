local ShopData = require(script.Parent.ShopData)
local Mine = require(script.Parent.MineService)
local ReceiptService = {}
local saving = setmetatable({}, {__mode = "k"})
local pending = Enum.ProductPurchaseDecision.NotProcessedYet
local granted = Enum.ProductPurchaseDecision.PurchaseGranted

local function recordedProduct(data, purchaseId)
	local receipts = data and data.purchaseReceipts
	return receipts and receipts[purchaseId]
end

function ReceiptService.Process(session, receipt, products)
	local purchaseId, productId = receipt.PurchaseId, receipt.ProductId
	if not session or not session:IsActive() or type(purchaseId) ~= "string" or purchaseId == ""
		or type(productId) ~= "number" or productId <= 0 or productId % 1 ~= 0 then
		return pending
	end
	if recordedProduct(session.LastSavedData, purchaseId) == productId then
		return granted
	end

	local data = session.Data
	local previousProduct = recordedProduct(data, purchaseId)
	if previousProduct ~= nil and previousProduct ~= productId then
		return pending
	end
	if previousProduct == nil then
		local product = products[productId]
		if not product then return pending end
		data.purchaseReceipts = data.purchaseReceipts or {}
		if product.mineReset==true then
			if not data.armory then return pending end
			Mine.grantToken(data.armory)
		elseif product.crystals and product.crystals>0 then
			data.crystals = (data.crystals or 0)+product.crystals
		elseif product.essence and product.essence>0 then
			data.essence += product.essence
		else
			return pending
		end
		data.purchaseReceipts[purchaseId] = productId
	end

	local inFlight = saving[session]
	if not inFlight then
		inFlight = {}
		saving[session] = inFlight
	end
	if inFlight[purchaseId] then return pending end
	inFlight[purchaseId] = true
	local ok, failure = pcall(session.Save, session)
	if not ok then
		warn("[Shop] Receipt save could not start:", failure)
	else
		local deadline = os.clock() + ShopData.ReceiptSaveTimeout
		while session:IsActive() and recordedProduct(session.LastSavedData, purchaseId) ~= productId
			and os.clock() < deadline do
			task.wait(ShopData.ReceiptPollInterval)
		end
	end
	inFlight[purchaseId] = nil
	if recordedProduct(session.LastSavedData, purchaseId) == productId then
		return granted
	end
	return pending
end

return ReceiptService

