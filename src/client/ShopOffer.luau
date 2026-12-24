local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local C = UiKit.Colors
local player = Players.LocalPlayer

local ShopOffer = {}
local pendingProduct

MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId)
	if player.UserId == userId and pendingProduct == productId then pendingProduct = nil end
end)

function ShopOffer.render(root, profile, backToProfile, isPass, switchOffer)
	local offer = profile.shop or {}
	local ledger=require(script.Parent:WaitForChild("Ledger"))
	local narrow=workspace.CurrentCamera.ViewportSize.X<ledger.ink.ThinView
	local left=narrow and 14 or 147
	local balance = UiKit.label(root, (tr("Баланс: %s эссенции")):format(UiKit.formatNumber(profile.essence or 0)),
		UDim2.new(1, narrow and 0 or -304,0,40),UDim2.new(),15,C.Muted)
	balance.TextTruncate = Enum.TextTruncate.AtEnd
	balance.Name = "ShopBalance"
	local back = UiKit.button(root, tr("В ПРОФИЛЬ"), UDim2.new(narrow and .5 or 0,narrow and -4 or 144,0,42),
		UDim2.new(narrow and .5 or 1,narrow and 3 or -144,0,narrow and 29 or 0), backToProfile, "quiet")
	back.Name = "ShopBackButton"

	local card = UiKit.panel(root, UDim2.new(1,0,0,narrow and 232 or 178),UDim2.fromOffset(0,narrow and 78 or 54))
	card.Name = "EssenceOffer"
	ledger.attach(card,false,false,ledger.ink.CardTones[isPass and 1 or 2])
	ledger.seal(card,isPass and "Laurel" or "Essence",narrow and 59 or 118,narrow and UDim2.new(1,-72,0,35) or UDim2.new(0,15,.5,0))
	local amount = offer.essence
	local title = isPass and tr("Основатель") or (amount and (tr("%s эссенции")):format(UiKit.formatNumber(amount)) or tr("Эссенция"))
	local heading = UiKit.label(card, title,
		UDim2.new(1,narrow and -89 or -left-15,0,36),UDim2.fromOffset(left,17),narrow and 18 or 22,isPass and C.Gold or ledger.style.Mist)
	heading.Name = "OfferTitle"
	local description = UiKit.label(card, isPass and tr("Знак «Основатель» и ковка звёзд за монеты без эссенции.") or tr("Хватит на замену одного героя в ростере."),
		UDim2.new(1,-left-16,0,narrow and 48 or 37),UDim2.fromOffset(left,narrow and 65 or 47),14,C.Text)
	description.TextWrapped = true
	local closed = isPass and tr("Продажи гейм-пасса пока закрыты.") or tr("Продажи закрыты. Эссенцию можно получить за квесты и промокоды.")
	local status = UiKit.label(card, closed,
		UDim2.new(1,-left-16,0,narrow and 62 or 41),UDim2.fromOffset(left,narrow and 116 or 85),14,C.Muted)
	status.Name = "OfferStatus"
	status.TextWrapped = true
	local switch = UiKit.button(root, isPass and tr("ЭССЕНЦИЯ") or tr("ГЕЙМ-ПАСС"),
		UDim2.new(narrow and .5 or 0,narrow and -3 or 136,0,42),UDim2.new(narrow and 0 or 1,narrow and 0 or -292,0,narrow and 29 or 0), switchOffer, "quiet")
	switch.Name = "ShopOfferSwitch"
	if isPass and player:GetAttribute("FounderPassOwned") == true then
		status.Text = tr("Знак активен в профиле.")
		return
	end
	if isPass and RunService:IsStudio() then return end
	local productId = isPass and offer.founderPassId or (not isPass and offer.productId)
	if not productId then return end

	status.Text = tr("Загружаем цену Roblox…")
	task.spawn(function()
		local infoType = isPass and Enum.InfoType.GamePass or Enum.InfoType.Product
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, productId, infoType)
		if not card:IsDescendantOf(player.PlayerGui) then return end
		local price = ok and info and info.IsForSale and info.PriceInRobux
		if type(price) ~= "number" or price <= 0 then
			status.Text = tr("Цена недоступна. Откройте магазин позже.")
			return
		end
		status.Text = isPass and tr("Знак появится в профиле после подтверждения Roblox.")
			or tr("Эссенция появится в профиле после подтверждения Roblox.")
		local buy = UiKit.button(card, (tr("КУПИТЬ ЗА %s ROBUX")):format(UiKit.formatNumber(price)),
			UDim2.new(1,-left-18,0,42),UDim2.fromOffset(left,narrow and 180 or 127), function()
				if pendingProduct or player:GetAttribute("InMatch") then return end
				pendingProduct = productId
				local prompt = isPass and MarketplaceService.PromptGamePassPurchase or MarketplaceService.PromptProductPurchase
				local opened = pcall(prompt, MarketplaceService, player, productId)
				if isPass then pendingProduct = nil end
				if not opened then
					pendingProduct = nil
					if status.Parent then status.Text = tr("Окно покупки не открылось. Попробуйте ещё раз.") end
				end
			end, "primary")
		buy.Name = "BuyEssenceButton"
		buy.TextSize = 13
		buy.TextWrapped = true
	end)
end

return ShopOffer
