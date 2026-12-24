-- Боевой HUD и клиентское представление матча.
-- Управление: клик по рамке врага = цель для всех ваших героев
--             стойка и парирование вычисляются сервером при попадании
--             Z / X / C = ульт (кастсцена) героя 1 / 2 / 3
--             B = магазин предметов, клик по рамке своего героя выбирает, кому покупать
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HeroData = require(Shared:WaitForChild("HeroData"))
local presentation = require(Shared:WaitForChild("Config")).BattlePresentation
local HeroVisual = require(Shared:WaitForChild("HeroVisual"))
local AspectData = require(Shared:WaitForChild("AspectData"))
local UltimateCamera = require(script.Parent:WaitForChild("UltimateCamera"))
local StrikeEffects = require(script.Parent:WaitForChild("StrikeEffects"))
local UltimateEffects = require(script.Parent:WaitForChild("UltimateEffects"))
local ItemShop = require(script.Parent:WaitForChild("ItemShop"))
local PracticeGuide = require(script.Parent:WaitForChild("PracticeGuide"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Health = require(script.Parent:WaitForChild("HeroHealth"))
local HealthData = require(Shared:WaitForChild("HeroHealthData"))
local Cards = require(script.Parent:WaitForChild("BattleCards"))
local MobileData = require(script.Parent:WaitForChild("MobileCombatData"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local touch = UserInputService.TouchEnabled
if touch then GuiService.TouchControlsEnabled = false end
local gui = Instance.new("ScreenGui")
gui.Name = "CombatHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
if touch then gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets end
gui.Enabled = player:GetAttribute("InMatch") == true -- боевой HUD виден только в матче
local playerGui = player:WaitForChild("PlayerGui")
local lobbyOrientation = playerGui.ScreenOrientation
if touch and gui.Enabled then playerGui.ScreenOrientation = Enum.ScreenOrientation.Sensor end
gui.Parent = playerGui

local loadingGui = Instance.new("ScreenGui")
loadingGui.Name = "CombatLoading"
loadingGui.DisplayOrder = 90
loadingGui.ResetOnSpawn = false
loadingGui.IgnoreGuiInset = true
loadingGui.Enabled = gui.Enabled
loadingGui.Parent = gui.Parent
local loadingCard = Instance.new("Frame")
loadingCard.Name = "ArenaStatus"
loadingCard.AnchorPoint = Vector2.new(.5, .5)
loadingCard.Position = UDim2.fromScale(.5, .5)
loadingCard.Size = UDim2.new(.88, 0, 0, 112)
loadingCard.BackgroundColor3 = Color3.fromRGB(39, 27, 49)
loadingCard.BorderSizePixel = 0
loadingCard.Parent = loadingGui
local limit = Instance.new("UISizeConstraint", loadingCard)
limit.MaxSize = Vector2.new(420, 112)
loadingCard.BackgroundTransparency = 1
local loadingTitle = UiKit.label(loadingCard, "Подготовка арены", UDim2.new(1, -28, 0, 30),
	UDim2.fromOffset(14, 21), 22, Color3.fromRGB(213, 218, 228))
loadingTitle.TextXAlignment = Enum.TextXAlignment.Center
local loadingStatus = UiKit.label(loadingCard, "Загружаем бойцов…", UDim2.new(1, -28, 0, 24),
	UDim2.fromOffset(14, 61), 15, Color3.fromRGB(159, 181, 198))
loadingStatus.Name = "LoadingStatus"
loadingStatus.TextXAlignment = Enum.TextXAlignment.Center

local Motion = require(script.Parent:WaitForChild("SakuraMotion"))
local beginTide = Motion.mount(loadingGui,loadingCard,loadingTitle)
local releaseTide = gui.Enabled and beginTide(true)
local CardData = HealthData.Cards
local ULT_KEYS = { Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C }
local STATUS_LABELS = {
	{"Stunned", "Оглушение"},
	{"Disarmed", "Разоружение"},
	{"Untargetable", "Вне прицела"},
	{"ChargedAttack", "Усиленный удар"},
}

local function counterTime(unit)
	if not unit.replyUntil then return nil end
	local left = unit.replyUntil - Workspace:GetServerTimeNow()
	if left <= 0 then return nil end
	return ("%.1f с"):format(math.ceil(left*10)/10):gsub("%.", ",")
end

local function combatActionState(button, label, unit, remaining, manaCost, started, casting, needsParry)
	if not button then return end
	local reason
	if not unit.alive then
		reason = "Выбыл"
	elseif not started then
		reason = button:GetAttribute("TouchAction") and "Старт" or "Ожидание"
	elseif casting then
		reason = "Применяется"
	elseif remaining > 0 then
		reason = math.ceil(remaining) .. " с"
	elseif table.find(unit.statuses, "Stunned") then
		reason = "Оглушён"
	elseif manaCost and unit.mana < manaCost then
		reason = button:GetAttribute("TouchAction") and "Нет MP" or "Нет маны"
	end
	button.Interactable = reason == nil and not needsParry
	button.TextTransparency = button.Interactable and 0 or .24
	if button:GetAttribute("TouchAction") then
		button.Text = reason and (label .. "\n" .. reason) or label
	elseif reason and button.TextWrapped then
		local hotkey = label:match("^[QE] · ") or ""
		button.Text = (button.AbsoluteSize.X >= 108 and utf8.len(label) <= 20) and (label .. "\n" .. reason) or hotkey .. reason
	elseif reason and button.AbsoluteSize.X < 127 then
		button.Text = (label:match("^%a · ") or "") .. reason
	else
		button.Text = reason and (label .. " · " .. reason) or label
	end
end

local snapshot
local myUnits = {} -- по порядку слотов
local selectedId
local frames = {} -- unitId -> { frame, hp, mana, name, status, ult, guard }
local shop
local updateDock
local Dock = require(script.Parent:WaitForChild("BattleDock"))
local guide
local orbitModels = {}
local presentedArena
player:GetAttributeChangedSignal("InMatch"):Connect(function()
	gui.Enabled = player:GetAttribute("InMatch") == true
	if touch then
		playerGui.ScreenOrientation = gui.Enabled and Enum.ScreenOrientation.Sensor or lobbyOrientation
	end
	releaseTide = beginTide(gui.Enabled)
	if not gui.Enabled then
		UltimateCamera.stop(false)
		presentedArena = nil
		snapshot = nil
		table.clear(orbitModels)
		Health.reset()
		loadingStatus.Text = "Загружаем бойцов…"
	end
end)

local touchPanel, touchSlots, touchSkills
local touchButtons = {}
local touchLimit
local function narrowControls()
	return gui.AbsoluteSize.X < MobileData.NarrowControlsWidth
end

local function touchControl(index)
	if narrowControls() then
		local columns = MobileData.NarrowColumns
		local row, column = math.floor(index / columns), index % columns
		return UDim2.new(1 / columns, -MobileData.ControlGap, 0, MobileData.ControlsHeight),
			UDim2.new(column / columns, MobileData.ControlGap / 2, 0, row * (MobileData.ControlsHeight + MobileData.ControlGap))
	end
	local fraction = 1 / MobileData.ControlCount
	return UDim2.new(fraction,-MobileData.ControlGap,1,0), UDim2.new(index*fraction, MobileData.ControlGap / 2, 0, 0)
end

local function touchHeight()
	local rows = narrowControls() and MobileData.NarrowRows or 1
	return rows * MobileData.ControlsHeight + (rows - 1) * MobileData.ControlGap
end

local function styled(frame)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame
	frame.BackgroundColor3 = Color3.fromRGB(19, 30, 43)
	frame.BackgroundTransparency = 0.3
	frame.BorderSizePixel = 0
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(
		Color3.fromRGB(211, 239, 251),
		Color3.fromRGB(147, 173, 197)
	)
	gradient.Rotation = 90
	gradient.Parent = frame
end

local function touchAction(label, size, pos)
	local button = Instance.new("TextButton")
	button:SetAttribute("TouchAction",true)
	button.Text = label
	button.Size, button.Position = size, pos
	button.Font = Enum.Font.GothamBold
	button.TextWrapped = true
	button.TextColor3 = MobileData.ActionInk
	styled(button)
	button.BackgroundTransparency = MobileData.ActionTransparency
	button.Parent = touchPanel
	return button
end

local function fitTouchControls()
	local height = touchHeight()
	touchPanel.Size = UDim2.new(MobileData.ControlsFraction, 0, 0, height)
	touchLimit.MaxSize = Vector2.new(MobileData.ControlsWidth, height)
	local columns = narrowControls() and MobileData.NarrowColumns or MobileData.ControlCount
	local width = math.min(gui.AbsoluteSize.X * MobileData.ControlsFraction, MobileData.ControlsWidth) / columns - MobileData.ControlGap
	for index, button in touchButtons do
		button.Size, button.Position = touchControl(index)
		button.TextSize = width < MobileData.CompactWidth and MobileData.CompactText or MobileData.ActionText
	end
end
if touch then
	touchPanel = Instance.new("Frame")
	touchPanel.Name = "TouchCombatActions"
	touchPanel.BackgroundTransparency = 1
	touchPanel.AnchorPoint = Vector2.new(.5, 1)
	touchPanel.Position = UDim2.new(.5, 0, 1, -MobileData.ControlsBottom)
	touchPanel.Size = UDim2.new(MobileData.ControlsFraction, 0, 0, MobileData.ControlsHeight)
	touchPanel.Visible = false
	touchPanel.Parent = gui
	touchLimit = Instance.new("UISizeConstraint")
	touchLimit.Parent = touchPanel
	touchSlots = {}
	for slot in ULT_KEYS do
		local size, pos = touchControl(slot - 1)
		local ult = touchAction("УЛЬТ " .. slot, size, pos)
		ult.Activated:Connect(function()
			local unit = myUnits[slot]
			if unit and touchPanel.Visible and gui.Enabled then Remotes.CastUlt:FireServer(unit.id) end
		end)
		ult.Name = "TouchUlt" .. slot
		touchSlots[slot] = {ult = ult}
		touchButtons[slot - 1] = ult
	end
	touchSkills = {}
	for index = 1, 2 do
		local size, pos = touchControl(#ULT_KEYS + index - 1)
		local button = touchAction("НАВЫК " .. index, size, pos)
		button.Name = "TouchSkill" .. index
		button.Activated:Connect(function()
			if selectedId and touchPanel.Visible and gui.Enabled then Remotes.CastSkill:FireServer(selectedId,index) end
		end)
		touchSkills[index] = button
		touchButtons[#ULT_KEYS + index - 1] = button
	end
	fitTouchControls()
end

RunService.RenderStepped:Connect(function()
	if not gui.Enabled then return end
	Health.locate(presentedArena~=nil and not loadingGui.Enabled and not UltimateCamera.isPlaying())
	local t = os.clock()
	for _, model in orbitModels do
		if model.Parent then HeroVisual.poseAdaptive(model,t,model:GetAttribute("AdaptationCharge")) end
	end
end)



local function bar(parent, name, y, color)
	local valueWidth = touch and 50 or 92
	local back = Instance.new("Frame")
	back.Name = name .. "Track"
	back.Size = UDim2.new(1, -valueWidth - 16, 0, 12)
	back.Position = UDim2.new(0, 6, 0, y)
	back.BackgroundColor3 = Color3.fromRGB(40, 36, 50)
	back.BackgroundTransparency = 0.12
	back.BorderSizePixel = 0
	back.Parent = parent
	local backCorner = Instance.new("UICorner")
	backCorner.CornerRadius = UDim.new(1, 0)
	backCorner.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.new(1,1,1)
	fill.BorderSizePixel = 0
	fill.Parent = back
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill
	local fillGradient = Instance.new("UIGradient")
	fillGradient.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.24), color)
	fillGradient.Rotation = 90
	fillGradient.Parent = fill

	local value = Instance.new("TextLabel")
	value.Name = name .. "Value"
	value.BackgroundTransparency = 1
	value.AnchorPoint = Vector2.new(1, 0.5)
	value.Size = UDim2.fromOffset(valueWidth, touch and 11 or 14)
	value.Font = Enum.Font.GothamBold
	value.TextSize = touch and 9 or 12
	value.TextColor3 = Color3.fromRGB(250, 242, 255)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.TextTruncate = Enum.TextTruncate.AtEnd
	value.Text = ""
	value.Parent = parent
	return fill, value
end

local function positionBar(fill, value, y, height, valueWidth)
	local track = fill.Parent
	track.Position = UDim2.fromOffset(6, y)
	track.Size = UDim2.new(1, -valueWidth - 16, 0, height)
	value.Position = UDim2.new(1, -6, 0, y + height / 2)
end

local function label(parent, text, y, size, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, -12, 0, size + 2)
	l.Position = UDim2.new(0, 6, 0, y)
	l.Text = text
	l.TextSize = size
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

local function refreshShopUnit()
	local selected
	for _, unit in snapshot and snapshot.units or {} do
		if unit.id == selectedId and unit.ownerId == player.UserId and unit.alive then
			selected = unit
			break
		end
	end
	if shop then shop.setUnit(selected) end
	if updateDock then updateDock(snapshot and snapshot.started and selected or nil) end
	if not touchSkills then return end
	local entry = selected and frames[selected.id]
	for index, button in touchSkills do
		local skill = entry and entry.skills[index]
		local remaining = selected and selected.skillsIn and selected.skillsIn[index] or 0
		local casting = selected and selected.pendingSkill and selected.pendingSkill.index == index
		local lacksMana = skill and selected.mana < (skill.manaCost or 0)
		button.Visible = skill ~= nil
		button.Interactable = skill ~= nil and snapshot.started and selected.alive and not casting
			and remaining <= 0.1 and not lacksMana and not table.find(selected.statuses, "Stunned")
		button.TextTransparency = button.Interactable and 0 or .35
		button.Text = casting and ("Навык %d\nКаст"):format(index) or (remaining > 0.1 and ("Навык %d\n%d с"):format(index,math.ceil(remaining))
			or (lacksMana and ("Навык %d\nНет MP"):format(index) or ("Навык %d"):format(index)))
		if skill and skill.kind == "ParryStrike" and button.Interactable then
			local time = counterTime(selected)
			button.Text = time and ("Ответ\n" .. time) or "После\nблока"
			button.Interactable = time ~= nil
			button.TextTransparency = button.Interactable and 0 or .35
		end
	end
end

local function fitTouchCard(entry)
	local available = gui.AbsoluteSize.X - 2 * (MobileData.CardInset + MobileData.CardGap)
	local width = math.floor(math.clamp(available / 3, 1, MobileData.CardMaxWidth))
	local centerOffset = (entry.row - (entry.teamCount + 1) / 2) * (width + MobileData.CardGap)
	local bottom = MobileData.ControlsBottom + touchHeight() + MobileData.CardGap
	entry.frame.AnchorPoint = Vector2.new(.5, entry.ally and 1 or 0)
	entry.frame.Position = UDim2.new(.5, centerOffset, entry.ally and 1 or 0, entry.ally and -bottom or MobileData.Top)
	entry.frame.Size = UDim2.fromOffset(width, MobileData.CardHeight)
end

local function fitDesktopCard(entry)
	local width = math.floor(math.clamp((gui.AbsoluteSize.X - 44) / 3, 1, Cards.theme.width))
	local centerOffset = (entry.row - (entry.teamCount + 1) / 2) * (width + CardData.Gap)
	entry.frame.AnchorPoint = Vector2.new(.5, entry.ally and 1 or 0)
	entry.frame.Position = UDim2.new(.5, centerOffset, entry.ally and 1 or 0, entry.ally and -CardData.Bottom or CardData.Top)
	entry.frame.Size = UDim2.fromOffset(width, entry.frame.Size.Y.Offset)
	Cards.layout(entry,width)
end

local function livingSelectedFighter(units)
	local firstLiving
	for _, unit in units do
		if unit.ownerId == player.UserId and unit.alive then
			if unit.id == selectedId then return unit end
			firstLiving = firstLiving or unit
		end
	end
	return firstLiving
end

local function requestSquadTarget(enemyId)
	local current = snapshot
	local arenaId = player:GetAttribute("MatchArenaId")
	if not gui.Enabled or not current or not arenaId or current.arenaId ~= arenaId
		or presentedArena ~= arenaId then return end
	-- Presentation may yield after a snapshot arrives. Recheck the sender
	-- and target against that snapshot rather than the previous card state.
	local sender = livingSelectedFighter(current.units)
	if not sender then return end
	for _, enemy in current.units do
		if enemy.id == enemyId and enemy.alive and enemy.team ~= sender.team then
			Remotes.SetTarget:FireServer(sender.id, enemy.id)
			return
		end
	end
end

local function buildUnitFrame(unit, isAlly, row, slot, teamCount)
	local isMine = unit.ownerId == player.UserId
	local frame = Instance.new("TextButton")
	frame.Visible = presentedArena ~= nil
	frame.Name = "UnitCard_" .. unit.id
	frame.Text = ""
	frame.AutoButtonColor = false
	local height = (touch and MobileData.CardHeight) or (isMine and CardData.OwnHeight or CardData.Height)
	frame.Size = UDim2.fromOffset(1, height)
	styled(frame)
	local mark=Instance.new("Frame")
	mark.Name="FocusMark"
	mark.Size=UDim2.fromScale(.012,.43)
	mark.Position=UDim2.fromScale(0,.285)
	mark.BorderSizePixel=0
	mark.Visible=false
	mark.Parent=frame
	frame.Parent = gui

	local def = AspectData.Apply(HeroData[unit.heroId], AspectData.Get(unit.heroId, unit.aspectId))
	local displayName = def.name
	local hp, hpValue = bar(frame, "Health", 26, Cards.theme.hp)
	local mana, manaValue = bar(frame, "Mana", 42, Cards.theme.mana)
	local shield = Instance.new("Frame")
	shield.Name = "Shield"
	shield.BackgroundColor3 = Color3.fromRGB(255, 210, 131)
	shield.BorderSizePixel = 0
	shield.Visible = false
	shield.ZIndex=5
	shield.Parent = hp.Parent
	Health.decorate(hp,unit.heroId)
	local shieldCorner = Instance.new("UICorner")
	shieldCorner.CornerRadius = UDim.new(1, 0)
	shieldCorner.Parent = shield
	positionBar(hp, hpValue, touch and 18 or CardData.LifeY, touch and MobileData.BarHeight or CardData.LifeHeight, touch and 50 or 92)
	positionBar(mana, manaValue, touch and 29 or CardData.ManaY, touch and MobileData.BarHeight or CardData.ManaHeight, touch and 50 or 92)
	local entry = {
		frame = frame,
		name = label(frame, displayName, 6, touch and 13 or 15),
		displayName = displayName,
		hp = hp,
		hpValue = hpValue,
		mana = mana,
		manaValue = manaValue,
		shield = shield,
		status = label(frame, "", 62, 12, Color3.fromRGB(230, 200, 120)),
		info = label(frame, "", 78, 12, Color3.fromRGB(235, 216, 231)),
		skillButtons = {},
		skills = def.skills,
		ult = def.ult,
		slot = slot,
		teamColor = isAlly and Color3.fromRGB(255, 155, 207) or Color3.fromRGB(123, 202, 255),
		row = row,
		teamCount = teamCount,
		ally = isAlly,
		alive = unit.alive,
	}
	entry.status.Name = "Status"
	entry.name.TextTruncate = Enum.TextTruncate.AtEnd
	entry.status.TextTruncate = Enum.TextTruncate.AtEnd
	entry.info.TextTruncate = Enum.TextTruncate.AtEnd
	if touch then
		entry.status.Position = UDim2.fromOffset(6, 36)
		entry.name.Position = UDim2.fromOffset(6,1)
		entry.name.TextScaled = true
		Instance.new("UITextSizeConstraint",entry.name).MaxTextSize = 12
		entry.status.TextSize = 9
		entry.info.Visible = false
		fitTouchCard(entry)
	else
		Cards.mount(entry,unit.heroId)
		fitDesktopCard(entry)
	end
	Cards.mountGuard(entry, touch)
	if slot and not touch then
		local function actionButton(name, text, column, y, height, wrap)
			local skillButton = Instance.new("TextButton")
			skillButton.Name = name
			skillButton.Size = UDim2.new(0.5, -11, 0, height)
			skillButton.Position = UDim2.new((column - 1) * 0.5, column == 1 and 8 or 3, 0, y)
			skillButton.Text = text
			skillButton.TextTruncate = Enum.TextTruncate.AtEnd
			skillButton.TextWrapped = wrap
			skillButton.Interactable = false
			skillButton.TextSize = 11
			if wrap then
				skillButton.TextScaled = true
				Instance.new("UITextSizeConstraint",skillButton).MaxTextSize = 12
			end
			skillButton.Font = Enum.Font.GothamBold
			skillButton.TextColor3 = Color3.fromRGB(255, 234, 246)
			skillButton.BackgroundColor3 = wrap and Color3.fromRGB(87, 58, 84) or Color3.fromRGB(56, 49, 70)
			skillButton.BackgroundTransparency = 0.34
			skillButton.BorderSizePixel = 0
			skillButton.AutoButtonColor = true
			skillButton.ZIndex = frame.ZIndex + 1
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 5)
			corner.Parent = skillButton
			skillButton.Parent = frame
			Dock.decorate(skillButton)
			return skillButton
		end
		for skillIndex, skill in (def.skills or {}) do
			local skillButton = actionButton("Skill" .. skillIndex, skill.name, skillIndex, CardData.SkillY, CardData.SkillHeight, true)
			skillButton.Activated:Connect(function()
				selectedId = unit.id
				refreshShopUnit()
				Remotes.CastSkill:FireServer(unit.id, skillIndex)
			end)
			entry.skillButtons[skillIndex] = skillButton
		end
		if def.ult then
			entry.ultimate = actionButton("Ultimate", "Ульт", 2, CardData.UltY, CardData.UltHeight, false)
			entry.ultimate.Activated:Connect(function() Remotes.CastUlt:FireServer(unit.id) end)
		end
	end
	frames[unit.id] = entry

	frame.Activated:Connect(function()
		if frames[unit.id] ~= entry or not frame.Visible or not entry.alive then return end
		if isMine then
			selectedId = unit.id
			refreshShopUnit()
		elseif not isAlly then
			requestSquadTarget(unit.id)
		end
	end)
end

local banner = Instance.new("TextLabel")
banner.Name = "CombatBanner"
banner.BackgroundTransparency = 1
banner.Size = UDim2.new(.54, 0, 0, 60)
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 40)
banner.Font = Enum.Font.GothamBlack
banner.TextSize = 36
banner.TextColor3 = Color3.fromRGB(230, 200, 120)
banner.TextStrokeTransparency = 0.3
banner.Text = ""
banner.TextScaled = true
banner.Parent = gui
local bannerLimit = Instance.new("UITextSizeConstraint")
bannerLimit.MaxTextSize = 36
bannerLimit.Parent = banner
local results = require(script.Parent:WaitForChild("BattleResults"))(gui)
local idleNotice = label(gui, "", 87, 16, Color3.fromRGB(255, 207, 151))
idleNotice.Name = "CombatIdleNotice"
idleNotice.Size = UDim2.new(0.7, 0, 0, 40)
idleNotice.AnchorPoint = Vector2.new(0.5, 0)
idleNotice.Position = UDim2.new(0.5, 0, 0, touch and 90 or 222)
idleNotice.TextXAlignment = Enum.TextXAlignment.Center
idleNotice.TextStrokeTransparency = 0.3
idleNotice.TextWrapped = true
idleNotice.Visible = false
local returnButton = results.button
local returnRequest
returnButton.Activated:Connect(function()
	if returnRequest or not returnButton.Visible or player:GetAttribute("InMatch") ~= true then return end
	local arenaId = presentedArena
	if typeof(arenaId) ~= "number" or player:GetAttribute("MatchArenaId") ~= arenaId then return end
	local remote = Remotes:FindFirstChild("ReturnFromResults")
	if not remote then
		results.setReturnState("retry")
		return
	end
	local request = {}
	returnRequest = request
	returnButton.Interactable = false
	results.setReturnState("pending")
	local called, accepted = pcall(remote.InvokeServer, remote, arenaId)
	if returnRequest ~= request or player:GetAttribute("InMatch") ~= true
		or player:GetAttribute("MatchArenaId") ~= arenaId then return end
	-- A successful return finishes when InMatch changes. The request names
	-- the displayed arena so delayed delivery cannot return a later match.
	if not called or accepted ~= true then
		returnRequest = nil
		returnButton.Interactable = true
		results.setReturnState("retry")
	end
end)
player:GetAttributeChangedSignal("InMatch"):Connect(function()
	returnRequest = nil
	results.reset()
	results.setReturnState("idle")
	returnButton.Interactable = true
	idleNotice.Visible = false
	if touchPanel then touchPanel.Visible = false end
end)
local cutsceneSequence = 0
local ultimateGuideSequence = 0
local bannerFade

local function showBanner(text, cinematic)
	if bannerFade then
		bannerFade:Cancel()
		bannerFade = nil
	end
	banner.TextTransparency = 0
	banner.TextStrokeTransparency = .3
	banner.Position = UDim2.new(.5, 0, 0, cinematic and 10 or touch and 151 or 164)
	banner.Size = UDim2.new(.54, 0, 0, cinematic and 32 or 60)
	bannerLimit.MaxTextSize = cinematic and 24 or 36
	banner.Text = text
end

local function clearUnits()
	for _, e in frames do
		e.frame:Destroy()
	end
	table.clear(frames)
	table.clear(myUnits)
	selectedId = nil
end

local function rebuild(units)
	clearUnits()
	local allyRow, enemyRow = 0, 0
	local myTeam
	for _, u in units do
		if u.ownerId == player.UserId then
			myTeam = u.team
		end
	end
	local allyCount = 0
	for _, u in units do
		if u.team == myTeam then allyCount += 1 end
	end
	for _, u in units do
		if u.team == myTeam then
			local slot
			if u.ownerId == player.UserId then
				table.insert(myUnits, u)
				slot = #myUnits
			end
			allyRow += 1
			buildUnitFrame(u, true, allyRow, slot, allyCount)
		else
			enemyRow += 1
			buildUnitFrame(u, false, enemyRow, nil, #units - allyCount)
		end
	end
	if touchPanel then
		for slot, buttons in touchSlots do
			buttons.ult.Visible = myUnits[slot] ~= nil
		end
		touchPanel.Visible = presentedArena ~= nil and #myUnits > 0 and not returnButton.Visible
	end
end

local fitCard = touch and fitTouchCard or fitDesktopCard
local function fitCombatHud()
	if touch then
		fitTouchControls()

	end
	for _, entry in frames do fitCard(entry) end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitCombatHud)

local function showMatchStart(arenaId)
	if not gui.Enabled or not arenaId or arenaId ~= player:GetAttribute("MatchArenaId") or presentedArena == arenaId then return end
	presentedArena = arenaId
	for _,entry in frames do entry.frame.Visible=true end
	if touchPanel then touchPanel.Visible=#myUnits>0 end
	if guide and player:GetAttribute("GuidedPractice") then guide.start() end
	if releaseTide then releaseTide() releaseTide = nil end
	cutsceneSequence += 1
	local sequence = cutsceneSequence
	results.reset()
	showBanner("БОЙ!", false)
	task.delay(1.5, function()
		if cutsceneSequence == sequence then banner.Text = "" end
	end)
end
Remotes.MatchStarted.OnClientEvent:Connect(showMatchStart)

Remotes.MatchReward.OnClientEvent:Connect(function(data)
	local arenaId = player:GetAttribute("MatchArenaId")
	if arenaId == nil or player:GetAttribute("InMatch") ~= true or data.arenaId ~= arenaId then return end
	-- The reward may arrive before the result panel opens, but not for a
	-- different match. Old notices must not replace the new result.
	results.grant(data.reward)
end)

Remotes.Snapshot.OnClientEvent:Connect(function(snap, builds)
	if returnButton.Visible then return end
	local arenaId = player:GetAttribute("MatchArenaId")
	if not gui.Enabled or snap.arenaId ~= arenaId then return end
	if shop and builds then shop.setPlans(builds) end
	if not snapshot or #snap.units ~= #snapshot.units or next(frames) == nil then
		rebuild(snap.units)
	end
	snapshot = snap
	table.clear(orbitModels)
	local arena = arenaId and Workspace:FindFirstChild("CombatArena_" .. arenaId)
	local readyModels = 0
	if arena then
		for _, unit in snap.units do
			if unit.heroId then
				local model = arena:FindFirstChild("Fighter_" .. unit.id)
				if model then
					HeroVisual.attachMesh(model,unit.heroId)
					table.insert(orbitModels,model)
					if loadingGui.Enabled and model:GetAttribute("MeshSize") then readyModels += 1 end
					if unit.heroId == "storm_duelist" then
						require(script.Parent.StormEffects).syncCharge(arena,model,unit.alive and table.find(unit.statuses,"ChargedAttack") ~= nil)
					elseif unit.heroId == "iron_warden" then
						require(script.Parent.WardenSigils).syncMarch(arena,model,unit.alive and table.find(unit.statuses,"ChargedAttack") ~= nil)
					elseif unit.heroId == "mahoraga" then
						UltimateEffects.syncGuardianSeal(model, unit.alive and model:GetAttribute("AdaptationFullEndsAt") or nil)
					end
				end
			end
		end
	end
	Health.measure(orbitModels)
	local compactHealth=gui.AbsoluteSize.Y<HealthData.SmallHeight or gui.AbsoluteSize.X<HealthData.CompactBelow
	for _,model in orbitModels do
		Health.overhead(model,model:GetAttribute("HeroId"),compactHealth)
	end
	if snap.started then
		showMatchStart(arenaId)
	elseif loadingGui.Enabled then
		loadingStatus.Text = ("Модели бойцов %d / %d"):format(readyModels, #snap.units)
	end
	if guide and snap.started and snap.serverTime then guide.update(snap, player.UserId) end
	local selected = livingSelectedFighter(snap.units)
	selectedId = selected and selected.id
	local targetId = selected and selected.targetId
	refreshShopUnit()
	for _, u in snap.units do
		local e = frames[u.id]
		if e then
			e.alive = u.alive
			local health = math.clamp(u.hp / math.max(1, u.maxHp), 0, 1)
			local shield = math.clamp(u.shield / math.max(1, u.maxHp), 0, 1)
			e.hp.Size = UDim2.fromScale(u.alive and health or 0, 1)
			e.mana.Size = UDim2.fromScale(u.alive and math.clamp(u.mana / math.max(1, u.maxMana), 0, 1) or 0, 1)
			e.shield.Visible = u.alive and shield > 0
			e.shield.Position = UDim2.fromScale(0, 0)
			e.shield.Size = UDim2.new(shield, 0, 0, touch and 2 or 3)
			e.hpValue.Text = u.alive and ((touch and "" or "ХП  ") .. Cards.resource(u.hp, u.maxHp)) or "ВЫБЫЛ"
			e.manaValue.Text = u.alive and ((touch and "" or "Мана  ") .. Cards.resource(u.mana, u.maxMana)) or "—"
			local hits = u.ashMarkHits or 0
			local mark = hits > 0 and string.rep("◆", hits) .. string.rep("◇", (u.ashMarkMax or hits) - hits) or ""
			local statuses = {}
			if mark ~= "" then table.insert(statuses, "Метка " .. mark) end
			for _, status in STATUS_LABELS do
				if table.find(u.statuses, status[1]) then table.insert(statuses, status[2]) end
			end
			e.status.Text = u.alive and table.concat(statuses, " · ") or ""
			if e.slot then
				local controls = touchSlots and touchSlots[e.slot]
				local ultLabel = touch and ("Ульт " .. e.slot) or (ULT_KEYS[e.slot].Name .. " · Ульт")
				local active = snap.started and not returnButton.Visible
				if e.ult then
					combatActionState(controls and controls.ult or e.ultimate, ultLabel, u, u.ultIn, e.ult.manaCost, active)
				end
			end
			local targeted = not e.ally and u.alive and u.id == targetId
			local isSelected = u.ownerId == player.UserId and u.id == selectedId
			e.name.Text = (touch and targeted and "ЦЕЛЬ · " or "") .. (touch and mark ~= "" and mark .. " " or "") .. e.displayName
			local role = targeted and "Цель  ·  " or isSelected and "Выбран  ·  " or u.ownerId == 0 and "Бот  ·  " or ""
			e.info.Text = u.alive and (role .. (u.shield > 0 and Cards.shieldLabel(u.shield) .. "  ·  " or "") .. ("Золото %d"):format(u.gold)) or ""
			if not touch then Cards.update(e,u,isSelected,targeted) end
			Cards.stance(e,u)
			local skin = HealthData.Skins[u.heroId]
			if skin then
				e.hpValue.TextColor3 = u.alive and health<=HealthData.LowHealth and HealthData.HitColor:Lerp(Color3.new(1,1,1),.37) or skin.light
			end
			for skillIndex, skillButton in e.skillButtons do
				local skill = e.skills[skillIndex]
				local remaining = u.skillsIn and u.skillsIn[skillIndex] or 0
				local key = isSelected and (skillIndex == 1 and "Q · " or "E · ") or ""
				local casting = u.pendingSkill and u.pendingSkill.index == skillIndex
				local reply = skill.kind == "ParryStrike"
				local time = reply and counterTime(u)
				local label = reply and (time and ("Ответ · " .. time) or "После блока") or skill.name
				combatActionState(skillButton, key .. label, u, remaining, skill.manaCost,
					snap.started and not returnButton.Visible, casting, reply and not time)
				skillButton:SetAttribute("Casting", casting == true)
				skillButton.BackgroundTransparency = casting and .1 or skillButton.Interactable and .18 or .6
				skillButton.BackgroundColor3 = (casting or reply and skillButton.Interactable) and Cards.theme.casting or Cards.theme.skill
			end
			e.frame.BackgroundTransparency = u.alive and 0.15 or 0.7
			-- подсветка выбранного героя
			local mark=e.frame.FocusMark
			mark.Visible=u.alive and (isSelected or targeted) or false
			mark.BackgroundColor3=targeted and Cards.theme.target or Cards.theme.ally
			-- Цвет контура совпадает с карточкой, защита отмечается только при контакте.
			local actor = arena and arena:FindFirstChild("Fighter_" .. u.id)
			local outline = actor and actor:FindFirstChild("TeamAura")
			if outline and (e.aura ~= outline or e.auraActive ~= mark.Visible) then
				e.aura, e.auraActive = outline, mark.Visible
				outline.OutlineTransparency = mark.Visible and presentation.TeamOutlineTransparency or 1
				if mark.Visible then outline.OutlineColor = mark.BackgroundColor3 end
			end

		end
	end
	for _, u in snap.units do
		if u.ownerId == player.UserId then
			for _, mine in myUnits do
				if mine.id == u.id then
					mine.ultIn = u.ultIn
				end
			end
		end
	end
end)

local function stormHits(arena,fighter,event,kind)
	if not fighter or not fighter.PrimaryPart then return end
	local storm=require(script.Parent.StormEffects)
	local age=Workspace:GetServerTimeNow()-event.serverTime
	for i,id in event.recipients do
		local target=arena:FindFirstChild("Fighter_"..id)
		if target and target.PrimaryPart then
			storm.impact(arena,fighter.PrimaryPart,target.PrimaryPart,kind,age,i)
		end
	end
end

local function animateFighter(event)
	local action = event.type
	local actorId
	if action == "AttackWindup" then
		actorId = event.attacker
		action = "Attack"
	elseif action == "Attack" then
		actorId = event.attacker
	elseif action == "AttackRelease" or action == "AttackCancelled" then
		actorId = event.attacker
	elseif action == "SkillRelease" or action == "SkillCancelled" or action == "SkillImpact" or action == "TempestImpact" then
		actorId = event.caster
	elseif action == "SkillCast" then
		actorId = event.caster
		action = "Skill" .. tostring(event.index)
	elseif action == "BlockPressed" then
		actorId = event.unit
	elseif action == "Cutscene" then
		actorId = event.caster
	else
		return
	end
	local arenaId = player:GetAttribute("MatchArenaId")
	local arena = arenaId and Workspace:FindFirstChild("CombatArena_" .. arenaId)
	local fighter = arena and arena:FindFirstChild("Fighter_" .. tostring(actorId))
	if not fighter then return end
	local heroId = fighter:GetAttribute("HeroId")
	if event.type=="Attack" and event.blocked and event.serverTime and fighter.PrimaryPart then
		local defender = arena:FindFirstChild("Fighter_" .. tostring(event.target))
		if defender then
			local age = Workspace:GetServerTimeNow()-event.serverTime
			if event.guardPose and age < HealthData.Guard.FlashMaxAge then
				HeroVisual.playAction(defender,"BlockPressed",HealthData.Guard.PoseLength,{serverTime=event.serverTime})
			end
			Health.parry(defender,event.guardBroken)
			if event.clash then Health.parry(fighter,event.returnBroken) end
		end
		if defender and defender:GetAttribute("HeroId") == "mahoraga" then
			UltimateEffects.guardianWard(arena,defender,math.max(0,Workspace:GetServerTimeNow()-event.serverTime),fighter.PrimaryPart)
		end
	end
	if event.type=="AttackRelease" or event.type=="AttackCancelled" or event.type=="Attack" then
		StrikeEffects.handle(arena,fighter,event)
	end
	if heroId=="storm_duelist" and event.recipients then
		stormHits(arena,fighter,event,action=="TempestImpact" and "Tempest" or event.kind)
		return
	end
	local isLotus = heroId == "lotus_healer"
	if heroId == "mahoraga" and (action == "AttackRelease" or (action == "Attack" and event.timeline)) then
		local target = arena:FindFirstChild("Fighter_" .. tostring(event.target))
		local root = target and target.PrimaryPart
		HeroVisual.poseAdaptive(fighter, os.clock(), fighter:GetAttribute("AdaptationCharge") or 0)
		if action == "AttackRelease" and root then
			UltimateEffects.guardianAttackRelease(arena, fighter, root, event)
		elseif action == "Attack" then
			UltimateEffects.guardianAttackImpact(arena, fighter, root, event)
		end
		return
	end
	local guardianCounter = heroId == "mahoraga" and event.kind == "ParryStrike"
	if guardianCounter and (action == "SkillRelease" or action == "SkillImpact") then
		if action == "SkillImpact" and event.recipients and (event.shieldGain or 0) > 0 then
			local ally = arena:FindFirstChild("Fighter_" .. tostring(event.recipients[1]))
			if ally then
				UltimateEffects.guardianWard(arena, ally, math.max(0,Workspace:GetServerTimeNow()-event.serverTime), nil, fighter)
			end
		end
		local target = arena:FindFirstChild("Fighter_" .. tostring(event.target))
		if target then
			if action == "SkillRelease" then
				UltimateEffects.guardianCounterRelease(arena, fighter, target.PrimaryPart, event)
			else
				UltimateEffects.guardianCounterImpact(arena, fighter, target.PrimaryPart, event)
			end
		end
		return
	end
	if action == "SkillImpact" then
		if isLotus and event.kind == "ShieldTeam" and event.petals and (event.damage or 0)>0 then
			local enemy = arena:FindFirstChild("Fighter_" .. tostring(event.target))
			if enemy and enemy.PrimaryPart then UltimateEffects.lotusImpact(arena, enemy.PrimaryPart) end
			return
		end
		if event.kind == "AdaptiveShield" and event.shieldGain and event.shieldGain > 0 then
			UltimateEffects.guardianWard(arena,fighter,math.max(0,Workspace:GetServerTimeNow()-event.serverTime))
			return
		end
		if heroId == "iron_warden" and event.kind == "DisarmStrike" and event.disarmFor then
			local target = arena:FindFirstChild("Fighter_" .. tostring(event.target))
			if target then
				require(script.Parent.WardenSigils).play(arena,target.PrimaryPart,"IronSeal",
					Workspace:GetServerTimeNow()-event.serverTime,event.disarmFor)
			end
			return
		end
		if heroId == "undead_king" then
			local target = arena:FindFirstChild("Fighter_" .. tostring(event.target))
			if target and target.PrimaryPart and fighter.PrimaryPart and not event.blocked and not event.astral then
				local frost = require(script.Parent.FrostTribute)
				local age = Workspace:GetServerTimeNow() - event.serverTime
				if event.kind == "DrainStrike" and (event.damage or 0) > 0 then
					frost.tribute(arena, fighter.PrimaryPart, target.PrimaryPart, age)
				elseif event.kind == "DisarmStrike" and event.disarmFor then
					frost.bind(arena, target.PrimaryPart, event.disarmFor, age)
				end
			end
			return
		end
		if heroId == "pale_wanderer" and (event.kind == "DrainStrike" or event.kind == "ManaBurn") then
			local target = arena:FindFirstChild("Fighter_" .. tostring(event.target))
			if target then UltimateEffects.wandererImpact(arena, fighter, target.PrimaryPart, event.kind, event) end
		end
		if heroId == "void_binder" and (event.kind == "DisarmStrike" or event.kind == "ManaBurn") then
			local target = arena:FindFirstChild("Fighter_" .. tostring(event.target))
			if target then UltimateEffects.voidImpact(arena, fighter.PrimaryPart, target.PrimaryPart, event.kind, event) end
		end
		return
	end
	if action == "Attack" and event.timeline then
		if heroId == "soul_reaper" and not GuiService.ReducedMotionEnabled
			and not (event.blocked or event.countered or event.astral or event.clash) then
			local target = arena:FindFirstChild("Fighter_" .. tostring(event.target))
			if target and target.PrimaryPart then UltimateEffects.reaperEcho(arena, target.PrimaryPart, event) end
		end
		if isLotus then
			UltimateEffects.endLotusFlight(fighter, event.sequence)
			local target = arena:FindFirstChild("Fighter_" .. tostring(event.target))
			if target and target.PrimaryPart and not (event.blocked or event.countered or event.astral or event.clash) then
				UltimateEffects.lotusImpact(arena, target.PrimaryPart)
			end
		end
		if heroId == "pale_wanderer" and (event.healed or 0) > 0 then
			local target = arena:FindFirstChild("Fighter_" .. tostring(event.target))
			if target then UltimateEffects.wandererImpact(arena, fighter, target.PrimaryPart, "Attack", event) end
		end
		if heroId == "void_binder" and (event.manaBurned or 0) > 0 then
			local target = arena:FindFirstChild("Fighter_" .. tostring(event.target))
			if target then UltimateEffects.voidImpact(arena, fighter.PrimaryPart, target.PrimaryPart, "ManaBurn", event) end
		end
		return
	end
	if action=="AttackCancelled" or action=="SkillCancelled" then
		HeroVisual.cancelAction(fighter,event.sequence)
		if isLotus and action=="AttackCancelled" then UltimateEffects.endLotusFlight(fighter, event.sequence) end
		if isLotus and action=="SkillCancelled" then UltimateEffects.cancelLotusCast(fighter, event.sequence) end
		if action == "SkillCancelled" and fighter:GetAttribute("HeroId") == "soul_reaper" then
			UltimateEffects.cancelReaperSkill(fighter, event.sequence)
		end
		if heroId == "mahoraga" then
			if action == "AttackCancelled" then
				UltimateEffects.endGuardianAttackFlight(fighter, event.sequence)
			else
				UltimateEffects.endGuardianFlight(fighter, event.sequence)
			end
		end
	elseif action=="AttackRelease" or (action=="SkillRelease" and event.projectile) then
		local target=arena:FindFirstChild("Fighter_"..tostring(event.target))
		if target and target.PrimaryPart then
			if isLotus and action == "AttackRelease" then
				HeroVisual.poseAdaptive(fighter, os.clock(), 0)
				UltimateEffects.lotusFlight(arena, fighter, target.PrimaryPart, event)
				return
			end
			if action=="SkillRelease" and event.kind=="DamageAll" then event.arcHeight=6 end
			HeroVisual.releaseAction(fighter,target.PrimaryPart,event,arena)
		end
	elseif action~="SkillRelease" then
		HeroVisual.playAction(fighter,action,event.duration,event)
		if event.type == "SkillCast" and fighter:GetAttribute("HeroId") == "soul_reaper" and event.impactIn and event.serverTime then
			local target = arena:FindFirstChild("Fighter_" .. tostring(event.target))
			if target and target.PrimaryPart then
				UltimateEffects.reaperSkill(arena, fighter, target.PrimaryPart, event.kind, event.impactIn,
					Workspace:GetServerTimeNow() - event.serverTime, event.sequence)
			end
		end
		if isLotus and (action == "Skill1" or action == "Skill2") and event.impactIn and event.serverTime then
			UltimateEffects.lotusCast(arena, fighter, event.kind, event.impactIn,
				Workspace:GetServerTimeNow() - event.serverTime, event.sequence)
		end
	end
end

Remotes.MatchEvent.OnClientEvent:Connect(function(event)
	if event.type == "MatchEnded" and (typeof(event.arenaId) ~= "number"
		or player:GetAttribute("InMatch") ~= true or event.arenaId ~= player:GetAttribute("MatchArenaId")) then
		-- An old result must not close or replace the current battle UI.
		return
	end
	if event.type == "FighterHit" then
		if not gui.Enabled or GuiService.ReducedMotionEnabled then return end
		local arenaId = player:GetAttribute("MatchArenaId")
		local arena = arenaId and Workspace:FindFirstChild("CombatArena_" .. arenaId)
		if not arena then return end
		local target = arena:FindFirstChild("Fighter_" .. event.target)
		local source = arena:FindFirstChild("Fighter_" .. event.source)
		if target and source and source.PrimaryPart then
			HeroVisual.reactToHit(target, source.PrimaryPart.Position, event.healthFraction,
				math.max(0, Workspace:GetServerTimeNow() - event.serverTime))
		end
		return
	end
	animateFighter(event)
	if guide and snapshot and player:GetAttribute("GuidedPractice") then
		local step, unitId
		if event.type == "TargetSelected" then step, unitId = "target", event.unit
		elseif event.type == "SkillCast" and not event.automatic then step, unitId = "skill", event.caster
		elseif event.type == "Attack" and event.blocked then step, unitId = "parry", event.target end
		if step then
			for _, unit in snapshot.units do
				if unit.id == unitId and unit.ownerId == player.UserId then guide.record(step); break end
			end
		end
	end
	local winter = event.type == "WinterWard" or event.type == "WinterShatter"
	local iron = event.type == "IronWard" or event.type == "IronVerdict"
	if iron or winter or event.type == "HealingPulse" or event.type == "LotusWard" or event.type == "VoidWard" then
		local arenaId = player:GetAttribute("MatchArenaId")
		local arena = arenaId and Workspace:FindFirstChild("CombatArena_" .. tostring(arenaId))
		if arena then
			local age = math.max(0, Workspace:GetServerTimeNow() - event.serverTime)
			for _, unitId in event.recipients do
				local fighter = arena:FindFirstChild("Fighter_" .. tostring(unitId))
				if fighter then
					if iron then
						require(script.Parent.WardenSigils).play(arena,fighter.PrimaryPart,event.type,age,event.disarmFor)
					elseif winter then
						require(script.Parent.FrostTribute).crown(arena, fighter.PrimaryPart, event.type, nil, age)
					elseif event.type == "VoidWard" then
						UltimateEffects.voidImpact(arena, fighter.PrimaryPart, fighter.PrimaryPart, event.type, event)
					else
						UltimateEffects.lotusPulse(arena, fighter.PrimaryPart, event.kind or event.type, age)
					end
				end
			end
		end
	elseif event.type == "DisarmApplied" then
		local arenaId = player:GetAttribute("MatchArenaId")
		local arena = arenaId and Workspace:FindFirstChild("CombatArena_" .. tostring(arenaId))
		local caster = arena and arena:FindFirstChild("Fighter_" .. tostring(event.caster))
		local victim = arena and arena:FindFirstChild("Fighter_" .. tostring(event.target))
		if caster and victim then
			local heroId = caster:GetAttribute("HeroId")
			if heroId == "pale_wanderer" or heroId == "void_binder" then
				UltimateEffects.play(heroId, arena, caster, require(script.Parent.UltimateShotData).DisarmFlash, Workspace:GetServerTimeNow() - event.serverTime,
					victim.PrimaryPart, true)
			end
		end
	elseif event.type == "IdleWarning" then
		idleNotice.Text = ("Действуй в бою. До поражения за бездействие %d с."):format(event.remaining)
		idleNotice.Visible = true
	elseif event.type == "IdleResumed" then
		idleNotice.Visible = false
	elseif event.type == "Cutscene" then
		-- Brief hero close-up, then return to the full arena view.
		local duration = math.max(1, event.duration or 2.5)
		local arenaId = player:GetAttribute("MatchArenaId")
		local arena = arenaId and Workspace:FindFirstChild("CombatArena_" .. tostring(arenaId))
		local fighter = arena and arena:FindFirstChild("Fighter_" .. tostring(event.caster))
		local heroId = fighter and fighter:GetAttribute("HeroId")
		local def = heroId and HeroData[heroId]
		local age = event.serverTime and math.max(0, Workspace:GetServerTimeNow() - event.serverTime) or 0
		if not def then return end
		local target = event.target and arena:FindFirstChild("Fighter_" .. tostring(event.target))
		if not UltimateCamera.play(heroId, arena, fighter, duration, age, target and target.PrimaryPart) then return end
		cutsceneSequence += 1
		local sequence = cutsceneSequence
		if guide then
			ultimateGuideSequence += 1
			local guideSequence = ultimateGuideSequence
			guide.setSuspended(true)
			task.delay(math.max(0, duration - age), function()
				if ultimateGuideSequence == guideSequence then guide.setSuspended(false) end
			end)
		end
		local titleRemaining = math.max(0, math.min(.72, duration * .6) - age)
		showBanner(titleRemaining > 0 and (def and def.ult.name or "Ультимейт") or "", true)
		if titleRemaining > 0 then
			local fadeTime = math.min(.24, titleRemaining)
			task.delay(titleRemaining - fadeTime, function()
				if cutsceneSequence ~= sequence then return end
				bannerFade = TweenService:Create(banner, TweenInfo.new(fadeTime), {
					TextTransparency = 1, TextStrokeTransparency = 1,
				})
				bannerFade:Play()
			end)
			task.delay(titleRemaining, function()
				if cutsceneSequence == sequence then banner.Text = "" end
			end)
		end
	elseif event.type == "MatchEnded" then
		presentedArena = event.arenaId
		if releaseTide then releaseTide() releaseTide = nil end
		ultimateGuideSequence += 1
		idleNotice.Visible = false
		UltimateCamera.stop(player:GetAttribute("InMatch") == true)
		if guide then guide.stop() end
		cutsceneSequence += 1
		if not player:GetAttribute("InMatch") then return end
		for _, entry in frames do entry.frame.Visible = false end
		if touchPanel then touchPanel.Visible = false end
		if shop then shop.panel.Visible = false end
		if updateDock then updateDock(nil) end
		banner.Text = ""
		Health.reset()
		results.show(event,presentedArena)
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not gui.Enabled or loadingGui.Enabled or returnButton.Visible then
		return
	end
	if input.KeyCode == Enum.KeyCode.B then
		if gui.Enabled and not returnButton.Visible then shop.toggle() end
		return
	end
	if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.E then
		local skillIndex = input.KeyCode == Enum.KeyCode.Q and 1 or 2
		if selectedId then Remotes.CastSkill:FireServer(selectedId, skillIndex) end
	end
	for slot, key in ULT_KEYS do
		if input.KeyCode == key and myUnits[slot] then
			Remotes.CastUlt:FireServer(myUnits[slot].id)
		end
	end
end)

shop = ItemShop.mount(gui,function(unitId,itemId,version)
	Remotes.BuyItem:FireServer(unitId,itemId,version)
end,touch and MobileData or nil)
guide = PracticeGuide.mount(gui, touch and MobileData or nil)
updateDock = Dock.mount(gui,touch,shop,Remotes)
if touch then
	local shopSize, shopPos = touchControl(MobileData.ControlCount - 1)
	local shopButton = touchAction("Магазин", shopSize, shopPos)
	shopButton.Activated:Connect(function()
		if not returnButton.Visible then shop.toggle() end
	end)
	shopButton.Name = "CombatShopButton"
	touchButtons[MobileData.ControlCount - 1] = shopButton
end
fitCombatHud()
Remotes:WaitForChild("ItemPurchaseResult").OnClientEvent:Connect(function(unitId,itemId,ok,result)
	shop.report(unitId,itemId,ok,result)
	if ok then guide.record("item") end
end)
player:GetAttributeChangedSignal("InMatch"):Connect(function()
	ultimateGuideSequence += 1
	if not player:GetAttribute("InMatch") then
		cutsceneSequence += 1
		showBanner("", false)
	end
	shop.panel.Visible = false
	updateDock(nil)
	guide.stop()
end)
