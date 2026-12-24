-- Лобби: сцена с лунным деревом, главное меню, экраны героев, резонанса, портала и квестов,
-- выбор стартовых героев и очередь на бой. Боевой HUD (Client.client) включается, когда InMatch = true.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ContentProvider = game:GetService("ContentProvider")
local player = Players.LocalPlayer

-- В лобби бой не ведётся: скрываем штатную красную полоску здоровья Roblox.
task.spawn(function()
	for _ = 1, 8 do
		local ok = pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false)
		if ok then break end
		task.wait(0.5)
	end
end)

-- Показываем каркас сразу: если require одного из игровых модулей сломан,
-- игрок всё равно увидит понятную ошибку, а не пустой экран.
local gui = Instance.new("ScreenGui")
gui.Name = "Lobby"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.Enabled = true
gui.Parent = player:WaitForChild("PlayerGui")

local bootGui = Instance.new("ScreenGui")
bootGui.Name = "LobbyLoading"
bootGui.DisplayOrder = 100
bootGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
bootGui.AutoLocalize = false
gui.AutoLocalize = false
bootGui.IgnoreGuiInset = true
bootGui.ResetOnSpawn = false
bootGui.Parent = gui.Parent
local bootShade = Instance.new("Frame")
bootShade.Size = UDim2.fromScale(1, 1)
bootShade.BackgroundColor3 = Color3.fromRGB(21, 15, 31)
bootShade.BorderSizePixel = 0
bootShade.Active = true
bootShade.Parent = bootGui
local Language = require(script.Parent:WaitForChild("WorldLanguage"))
local tr = Language.text
local boot = require(script.Parent:WaitForChild("RiftLoading")).mount(bootShade)
bootGui.Enabled = player:GetAttribute("InMatch") ~= true


local function loadModule(moduleScript, name)
 local ok, result = pcall(require, moduleScript)
 if not ok then
  warn(("[Lobby] не удалось загрузить %s: %s"):format(name, tostring(result)))
  boot.fail(tr("Не загрузился модуль %s. Подробности в Output."):format(name))
  return nil
 end
 return result
end

local UiKit = loadModule(script.Parent:WaitForChild("UiKit"), "UiKit")
local LobbyScene = loadModule(script.Parent:WaitForChild("LobbyScene"), "LobbyScene")
local BattleCamera = loadModule(script.Parent:WaitForChild("BattleCamera"), "BattleCamera")
local ArenaBackdrop = loadModule(script.Parent:WaitForChild("ArenaBackdrop"), "ArenaBackdrop")
local UltimateCamera = loadModule(script.Parent:WaitForChild("UltimateCamera"), "UltimateCamera")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HeroData = loadModule(Shared:WaitForChild("HeroData"), "HeroData")
local Config = loadModule(Shared:WaitForChild("Config"), "Config")
local Hall=require(script.Parent:WaitForChild("HeroHall"))
local HallButtons=require(script.Parent:WaitForChild("HallButtons"))
local HeroPreview = loadModule(script.Parent:WaitForChild("HeroPreview"), "HeroPreview")
local AbilityPreview = loadModule(script.Parent:WaitForChild("AbilityPreview"), "AbilityPreview")
local AbilityDetailsTiming = loadModule(script.Parent:WaitForChild("AbilityDetailsTiming"), "AbilityDetailsTiming")
local AspectData = loadModule(Shared:WaitForChild("AspectData"), "AspectData")
local ProgressionConfig = loadModule(Shared:WaitForChild("ProgressionConfig"), "ProgressionConfig")
local ResonanceData = loadModule(Shared:WaitForChild("ResonanceData"), "ResonanceData")
if not (UiKit and LobbyScene and BattleCamera and UltimateCamera and HeroData and Config and AspectData and ProgressionConfig and ResonanceData) then
 return
end

local C = UiKit.Colors
local GuiService = game:GetService("GuiService")
do
	local installed,reason = pcall(UiKit.installFocus,gui.Parent)
	if not installed then warn("[Lobby] navigation indicator:",reason) end
	boot.done("Interface",installed)
end
local Remotes

local GAME_TITLE = Language.title
local UPDATE_TITLE = tr("ОБНОВЛЕНИЕ 0 · РЕЛИЗ")
local UPDATE_NAME = tr("«Раскол миров»")
local UPDATE_LINES = {
	tr("9 героев из разных вселенных"),
	tr("Дерево резонанса и портал миров"),
	tr("Прокачайте 3 героев до максимума"),
}

local ATTR_NAMES = { Might = tr("Мощь"), Arcanum = tr("Арканум"), Essence = tr("Сущность"), Fortitude = tr("Стойкость"), Agility = tr("Проворство") }
local ATTR_ORDER = { "Might", "Arcanum", "Essence", "Fortitude", "Agility" }
local TYPE_NAMES = { Physical = tr("Физический"), Magical = tr("Магический"), Spiritual = tr("Духовный"), Pure = tr("Чистый") }
local PERIOD_NAMES = { daily = tr("Ежедневные"), weekly = tr("Еженедельные"), monthly = tr("Ежемесячные"), event = tr("Событие") }
local PERIOD_ORDER = { "daily", "weekly", "monthly", "event" }

local heroIds = {}
for id in HeroData do
	table.insert(heroIds, id)
end
table.sort(heroIds)

local function ultText(ult, attackType)
	if ult.kind == "DisarmSingle" then
		if ult.extraBind then
			return (tr("Удар по одной цели и разоружение на %g–%g с")):format(ult.duration, Config.DisarmDuration(ult, Config.TeamSize))
		end
		return (tr("Один враг не может бить %g с")):format(ult.duration)
	elseif ult.kind == "DisarmAll" then
		return (tr("Все враги не могут бить %g с")):format(ult.duration)
	elseif ult.kind == "DamageAll" then
		return (tr("Урон всем врагам (%s)")):format(TYPE_NAMES[ult.damageType] or "")
	elseif ult.kind == "HealAll" then
		return (tr("Лечит всю команду на %.0f%% макс. ХП")):format(ult.pctMaxHp * 100)
	elseif ult.id == "wheel_closes" then
		local protection = attackType == "Spiritual" and tr("магическому и духовному урону") or tr("физическому, магическому и духовному урону")
		return (tr("Даёт иммунитет к %s на %g с")):format(protection, Config.Adaptation.UltFullDuration)
	end
	return tr("Особая способность")
end

local function skinName(id)
	return tr(ProgressionConfig.Portal.SkinNames[id]) or (id:gsub("^skin_", ""):gsub("_", " "))
end

local function invoke(name, ...)
	Remotes = Remotes or ReplicatedStorage:FindFirstChild("Remotes")
	if not Remotes then return nil end
	local remote = Remotes:WaitForChild(name, 10)
	if not remote then
		return nil
	end
	local result = table.pack(pcall(remote.InvokeServer, remote, ...))
	if not result[1] then
		return nil
	end
	return table.unpack(result, 2, result.n)
end

local function isWeekend()
	local wday = os.date("!*t").wday
	return wday == 1 or wday == 7
end

-- Сцена -----------------------------------------------------------------------

-- Only explicit successes enable optional remote visuals. The other resources
-- (local geometry/EditableImage) are constructed by the scene/UI themselves.
local AssetPreloader = loadModule(script.Parent:WaitForChild("AssetPreloader"), "AssetPreloader")
if not AssetPreloader then return end
local localSkyReady = LobbyScene.prepareLocalSky(function(count,total)
	boot.update("Sky",count,total)
end)
local preloadAssets = {}
if not localSkyReady then
	for _, id in LobbyScene.SkyboxAssets do table.insert(preloadAssets, id) end
end
for _, id in UiKit.prepareLiquidAssets() do table.insert(preloadAssets, id) end
local preload = AssetPreloader.run(ContentProvider, preloadAssets, {
	clock = os.clock, wait = task.wait, spawn = task.spawn,
	statuses = Enum.AssetFetchStatus, timeout = Config.LobbyPreload.Assets,
	progress = function(state)
		if not localSkyReady then boot.update("Sky",state.settled,state.total) end
	end,
})
UiKit.configureLiquidAssets(preload.successes)
local customSky = not localSkyReady
if customSky then
	for _, id in LobbyScene.SkyboxAssets do
		if not preload.successes[AssetPreloader.key(id)] then customSky = false; break end
	end
end
if (not localSkyReady and not customSky) or preload.failed > 0 or preload.timedOut > 0 or preload.unresolved > 0 or preload.error then
	warn(("[Lobby] Asset preload: %d/%d settled, %d ready, %d failed, %d provider timeouts, %d unresolved; deadline %s; custom sky %s"):format(
		preload.settled, preload.total, preload.succeeded, preload.failed, preload.timedOut,
		preload.unresolved, tostring(preload.deadlineExceeded), tostring(customSky)))
	for id, outcome in preload.outcomes do
		if outcome ~= "Success" then warn("[Lobby] asset", id, outcome) end
	end
	if preload.error then warn("[Lobby] preload API error:", preload.error) end
end
boot.done("Sky",localSkyReady or customSky)
local stopLobbyCamera
-- Let the renderer consume completed geometry from the right point of view while
-- the loading layer is still up. A large object can be visible without a loaded mesh.
do
	local cameraOk, result=pcall(LobbyScene.startCamera)
	if cameraOk then stopLobbyCamera=result else warn("[Lobby] camera setup failed:",result) end
end
local sceneOk, scene, waitForScenery = pcall(LobbyScene.build, customSky, boot)
if not sceneOk then warn("[Lobby] scene build failed:", scene) end

local function setLocalCharacterHidden(hidden)
	local character = player.Character
	if not character then return end
	for _, object in character:GetDescendants() do
		if object:IsA("BasePart") then
			object.LocalTransparencyModifier = hidden and 1 or 0
		end
	end
end

local battleCamera = BattleCamera.new(player, UltimateCamera, ArenaBackdrop and ArenaBackdrop.build)
local function showBattleArena()
	if stopLobbyCamera then
		stopLobbyCamera()
		stopLobbyCamera = nil
	end
	battleCamera:start()
end

script.Destroying:Connect(function()
	battleCamera:destroy()
	UltimateCamera.stop(false)
	if stopLobbyCamera then stopLobbyCamera() end
end)

-- Каркас ------------------------------------------------------------------------

local profile
local currentScreen
local screenTransitionId = 0
local selectedHero
local heroListOffset = Vector2.zero
local selectedResonanceHero
local selectedQuestTab = "daily"
local starterPick = {}
local savingStarters = false
local promoDraft = ""

-- Мягко отделяем открытое меню от ночной сцены, не размывая сам интерфейс.
local menuBlur = Lighting:FindFirstChild("LobbyMenuBlur") or Instance.new("BlurEffect")
menuBlur.Name = "LobbyMenuBlur"
menuBlur.Size = 0
menuBlur.Parent = Lighting
local function setMenuBlur(enabled)
	TweenService:Create(menuBlur, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = enabled and 5 or 0,
	}):Play()
end

local openScreen
local refresh
local navigate

-- Компактная кнопка профиля вместо постоянной верхней плашки.
local profileButton = UiKit.button(gui, tr("ПРОФИЛЬ"), UDim2.fromOffset(148, 42), UDim2.new(1, -176, 0, 22), function()
	if not profile then return end
	navigate("profile", tr("Профиль игрока"))
end, "primary")
profileButton.Name = "ProfileButton"
profileButton:SetAttribute("ImmediateActivation", true)
profileButton.TextSize = 13

local function updateTopBar()
	if profileButton then
		profileButton.Text = profile and (tr("УР. %d  ·  ПРОФИЛЬ")):format(profile.level or 1) or tr("ПРОФИЛЬ")
	end
end
-- Название
local title = UiKit.label(gui, GAME_TITLE, UDim2.fromOffset(350, 56), UDim2.fromOffset(28, 72), 42, C.Moon)
title.Font = Enum.Font.GothamBlack
title.TextStrokeTransparency = 0.5
title.TextStrokeColor3 = C.Crimson
require(script.Parent:WaitForChild("RiftWordmark")).mount(title, false)

-- Меню слева
local menu = Instance.new("Frame")
menu.Name = "LobbyMenu"
menu.BackgroundTransparency = 1
menu.Size = UDim2.fromOffset(290, 380)
menu.Position = UDim2.fromOffset(28, 150)
menu.Parent = gui

local playButton
local queuePill
local queueIdleColor, queueSearchColor, queueFoundColor
local teamLabel
local compact = Config.CompactLobby
local compactLayout = false
local function usesCompactLayout(viewport)
	return viewport.X < compact.WidthThreshold or viewport.Y < compact.HeightThreshold
end

local notices = require(script.Parent:WaitForChild("RiverNotices"))
local banner = notices.create(gui,UPDATE_TITLE,UPDATE_NAME,UPDATE_LINES)
local weekendBanner
if isWeekend() then
	weekendBanner=notices.create(gui,tr("ВЫХОДНЫЕ"),nil,{tr("Опыт ×1.5 по выходным")})
end

-- Keep dialogs inside the viewport, below the Roblox controls. The desktop
-- layout keeps its original proportions when the Studio pane is narrower.
local Motion = require(script.Parent:WaitForChild("SakuraMotion"))
local function fitDialog(panel, width, height, preferredShift, responsiveSize)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function position(extraY)
		local viewport = gui.AbsoluteSize
		local fittedSize = responsiveSize and responsiveSize(viewport)
		local dialogWidth = fittedSize and fittedSize.X or width * scale.Scale
		local room = math.max(0, (viewport.X - dialogWidth) / 2 - 16)
		local shift = usesCompactLayout(viewport) and 0 or math.min(preferredShift, room)
		return UDim2.new(0.5, currentScreen=="resonance" and 0 or shift, 0.5, 19 + (extraY or 0))
	end
	local function resize()
		local viewport = gui.AbsoluteSize
		if viewport.X <= 32 or viewport.Y <= 86 then return end
		local fittedSize = responsiveSize and responsiveSize(viewport)
		scale.Scale = fittedSize and 1 or math.min(1, (viewport.X - 32) / width, (viewport.Y - 86) / height)
		if responsiveSize then
			panel.Size = fittedSize and UDim2.fromOffset(fittedSize.X, fittedSize.Y) or UDim2.fromOffset(width, height)
		end
		panel.Position = position()
	end
	local connection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	panel.Destroying:Once(function() connection:Disconnect() end)
	resize()
	if panel.Name ~= "Content" then task.defer(function() if panel.Parent and panel.Visible then Motion.window(panel) end end) end
	return position, resize
end

local function compactHeroSize(viewport)
	if usesCompactLayout(viewport) then
		local settings = compact.Heroes
		return Vector2.new(math.min(settings.MaxWidth, viewport.X - compact.Margin * 2), viewport.Y - settings.VerticalReserve)
	end
end

local function compactContentSize(viewport)
	if currentScreen == "shop" or currentScreen == "pass" then
		return compactHeroSize(viewport) or Vector2.new(math.min(590, viewport.X - 32), 344)
	end
	if currentScreen == "heroes" or currentScreen == "resonance" or currentScreen == "profile" or currentScreen == "portal" then
		return compactHeroSize(viewport)
	end
	if currentScreen == "quests" and usesCompactLayout(viewport) then
		local settings = compact.Quests
		return Vector2.new(math.min(settings.MaxWidth, viewport.X - compact.Margin * 2), viewport.Y - settings.VerticalReserve)
	end
end

-- Окно экранов
local Ledger = require(script.Parent:WaitForChild("Ledger"))
local content = UiKit.panel(gui, UDim2.fromOffset(800, 560), UDim2.fromScale(0.5, 0.5))
content.Name = "LobbyContent"
local ledgerSurface = Ledger.attach(content, true)
ledgerSurface.Visible = false
content.BackgroundColor3 = Color3.fromRGB(31, 25, 43)
content.BackgroundTransparency = 1
content.AnchorPoint = Vector2.new(0.5, 0.5)
local contentPosition, resizeContent = fitDialog(content, 800, 560, 150, compactContentSize)
content.Visible = false
local function updateBannerVisibility()
	local place=workspace:GetAttribute("ChamberSettled")
	local choosing = (place~=nil and place~="World") or (currentScreen=="resonance" and content.Visible) or gui:FindFirstChild("StarPanel")~=nil or gui:FindFirstChild("HallControls")~=nil
	banner.Visible = not content.Visible and not choosing and not compactLayout
	if weekendBanner then weekendBanner.Visible = banner.Visible end
	-- Dialog and menu share the screen only when their bounds have room.
	local dialogLeft = content.AbsolutePosition.X
	menu.Visible = not choosing and (not content.Visible or (not compactLayout and dialogLeft >= menu.AbsolutePosition.X + menu.AbsoluteSize.X + 16))
	title.Visible = not choosing and (not content.Visible or (not compactLayout and dialogLeft >= title.AbsolutePosition.X + title.AbsoluteSize.X + 16))
	profileButton.Visible = not choosing
end
workspace:GetAttributeChangedSignal("ChamberSettled"):Connect(updateBannerVisibility)
content:GetPropertyChangedSignal("Visible"):Connect(updateBannerVisibility)
content:GetPropertyChangedSignal("AbsolutePosition"):Connect(updateBannerVisibility)
local contentTitle = UiKit.label(content, "", UDim2.new(1, -120, 0, 30), UDim2.fromOffset(28, 22), 26, C.Gold)
local body = Instance.new("Frame")
body.BackgroundTransparency = 1
body.Size = UDim2.new(1, -56, 1, -84)
body.Position = UDim2.fromOffset(28, 62)
body.Parent = content
local closeButton = UiKit.button(content, "", UDim2.fromOffset(40, 34), UDim2.new(1, -62, 0, 18), function()
	local selected=GuiService.SelectedObject
	local origin=selected and selected:IsDescendantOf(content) and menu:FindFirstChild("Menu_"..tostring(currentScreen),true)
	content.Visible = false
	currentScreen = nil
	setMenuBlur(false)
	if origin and menu.Visible and origin.Selectable then GuiService.SelectedObject=origin end
end)
closeButton.Name = "ClosePetal"
local function fitCloseButton()
	local compactQuest = usesCompactLayout(gui.AbsoluteSize) and compactContentSize(gui.AbsoluteSize) ~= nil
	local holder = closeButton.Parent
	holder.Size = compactQuest and UDim2.fromOffset(compact.Quests.ActionHeight, compact.Quests.ActionHeight) or UDim2.fromOffset(40, 34)
	holder.Position = compactQuest and UDim2.new(1, -60, 0, 13) or UDim2.new(1, -62, 0, 18)
end
-- The water button already supplies a silhouette and hover. Keep the
-- close mark legible without stacking a second petal on top.
for _,angle in {-45,45} do
	local arm=UiKit.frame(closeButton,UDim2.fromOffset(17,2),UDim2.fromScale(.5,.5),Ledger.ink.Wax)
	arm.Name="CrossArm"
	arm.AnchorPoint=Vector2.one*.5
	arm.Rotation=angle
	arm.ZIndex=closeButton.ZIndex+2
	UiKit.corner(arm,1)
end

local function makeList(parent, size, pos)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = size
	scroll.Position = pos
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = scroll
	return scroll
end

local function ownsHero(id)
	return profile and table.find(profile.roster, id) ~= nil
end

local function inTeam(id)
	return profile and table.find(profile.team, id) ~= nil
end

local renderers = {}
local starHero
local starPanel
local function clearStarPanel()
	if not starPanel then return end
	starPanel:Destroy()
	starPanel=nil
	content.BackgroundTransparency = 1
	contentTitle.Visible=true
	closeButton.Parent.Visible=true
	updateBannerVisibility()
end
local function clearHall()
	local hall=gui:FindFirstChild("HallControls")
	if hall then
		hall:Destroy()
		contentTitle.Visible=true
		closeButton.Parent.Visible=true
		content.BackgroundTransparency = 1
		updateBannerVisibility()
	end
end
local function exitChambers()
	workspace:SetAttribute("CrownOpen",false)
	body.Visible=true
	contentTitle.Visible=true
	closeButton.Parent.Visible=true
	clearHall()
	workspace:SetAttribute("HallInspect",false)
	clearStarPanel()
	starHero = nil
	workspace:SetAttribute("StarChamberOpen",false)
	workspace:SetAttribute("HeroHollowOpen",false)
end
content:GetPropertyChangedSignal("Visible"):Connect(function()
	if not content.Visible then exitChambers() end
end)
gui.Destroying:Once(exitChambers)

refresh = function()
	local data = invoke("GetProfile")
	if data then
		profile = data
	end
	updateTopBar()
	if teamLabel and profile then
		local names = {}
		for _, id in profile.team do
			if HeroData[id] then
				table.insert(names, tr(HeroData[id].name))
			end
		end
		teamLabel.Text = #names > 0 and (tr("Команда: ") .. table.concat(names, ", ")) or tr("Выберите команду в разделе «Герои»")
	end
end

openScreen = function(name, heading, restoreStar)
	if currentScreen == name and content.Visible then
		screenTransitionId += 1
		content.Visible = false
		currentScreen = nil
		setMenuBlur(false)
		return
	end
	screenTransitionId += 1
	local transitionId = screenTransitionId
	if name=="resonance" then
		content:SetAttribute("ReturnToHeroes",currentScreen=="heroes")
		content:SetAttribute("ReturnToStar",starHero)
	end
	exitChambers()
	if name=="heroes" and restoreStar then
		selectedHero=restoreStar
		starHero=restoreStar
		workspace:SetAttribute("StarChamberOpen",true)
	end
	currentScreen = name
	ledgerSurface.Visible = Ledger.style.Screens[name] == true
	local crown=name=="resonance" and workspace:FindFirstChild("HeroHall",true)~=nil
	workspace:SetAttribute("HeroHollowOpen",name=="heroes" or crown)
	workspace:SetAttribute("CrownOpen",crown)
	resizeContent()
	fitCloseButton()
	content.Visible = true
	content.BackgroundTransparency = 1
	content.Position = contentPosition(12)
	local tweenProps = {
		BackgroundTransparency = 1,
		Position = contentPosition(),
	}
	if not compactContentSize(gui.AbsoluteSize) then
		content.Size = UDim2.fromOffset(768, 538)
		tweenProps.Size = UDim2.fromOffset(800, 560)
	end
	local openTween = TweenService:Create(content, TweenInfo.new(0.48, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), tweenProps)
	if crown then
		body.Visible=false
		contentTitle.Visible=false
		closeButton.Parent.Visible=false
		content.Size=tweenProps.Size or content.Size
		content.Position=contentPosition()
		task.spawn(function()
			local deadline=os.clock()+require(script.Parent:WaitForChild("HeartwoodData")).Timeout
			while transitionId==screenTransitionId and content.Visible and not workspace:GetAttribute("InsideCrown") and os.clock()<deadline do task.wait() end
			if transitionId~=screenTransitionId or not content.Visible then return end
			contentTitle.Visible=false
			closeButton.Parent.Visible=false
			body.Visible=true
			content.BackgroundTransparency = 1
			setMenuBlur(false)
		end)
	elseif name~="heroes" or not workspace:FindFirstChild("HeroHall",true) then
		openTween:Play()
		Motion.window(content)
	end
	setMenuBlur(not crown)
	contentTitle.Text = heading
	local selected=GuiService.SelectedObject
	local fromMenu=selected and selected:IsDescendantOf(menu)
	UiKit.clearChildren(body)
	renderers[name](fromMenu and selected.Name or nil)
	task.delay(0.5, function()
		if transitionId == screenTransitionId and currentScreen == name then
			content.Position = contentPosition()
		end
	end)
end

local function rerender()
	if currentScreen then
		local selected=GuiService.SelectedObject
		local focus=selected and selected:IsDescendantOf(body) and selected.Name
		if currentScreen=="resonance" and selected and selected:FindFirstAncestor("ResonanceDiagram") then focus=selected.Name end
		local hall=gui:FindFirstChild("HallControls")
		if currentScreen=="heroes" and hall then
			focus=selected and selected:IsDescendantOf(hall) and selected.Name or hall:GetAttribute("PendingFocus")
		end
		UiKit.clearChildren(body)
		renderers[currentScreen](focus or nil)
	end
end

-- Show the cached view without waiting for a network round-trip. A late profile
-- response may refresh the current view, but must never reopen a closed dialog
-- or replace a newer navigation choice.
navigate = function(name, heading)
	openScreen(name, heading)
	if not content.Visible then return end
	local transitionId = screenTransitionId
	task.spawn(function()
		refresh()
		if screenTransitionId == transitionId and currentScreen == name and content.Visible and not workspace:GetAttribute("ArmoryTravel") and not workspace:GetAttribute("ArmoryOpen") then
			rerender()
		end
	end)
end

local function after(ok, reason, okText)
	local messages = {
		not_enough_essence = tr("Не хватает эссенции"),
		not_enough_coins = tr("Не хватает монет"),
		tier_locked = tr("Ярус ещё закрыт"),
		tree_empty = tr("В дереве пока нет выбранных узлов"),
		already_chosen = tr("На этом ярусе уже выбран узел"),
		too_many_heroes = tr("Нет свободного слота команды"),
		not_complete = tr("Квест ещё не выполнен"),
		already_claimed = tr("Награда уже получена"),
		no_capsules = tr("Нет капсул"),
	}
	if ok then
		if okText then
			UiKit.toast(gui, okText, C.Good)
		end
	else
		UiKit.toast(gui, messages[reason] or tr("Не получилось"), C.Bad)
	end
	refresh()
	rerender()
end

-- Экран: герои ----------------------------------------------------------------------

local function showAbilityDetails(skill, hero, heroId, panel, returnTo)
	local focused=GuiService.SelectedObject
	if not panel then returnTo=focused end
	local activeTab
	local narrow=gui.AbsoluteSize.X<Ledger.ink.ThinView
	local mobile = compactHeroSize(gui.AbsoluteSize) ~= nil
	if panel then
		-- Сохраняем оболочку, положение и возврат в выбранный аспект.
		if not panel.Parent then return end
		for _, child in panel:GetChildren() do
			if child:IsA("GuiObject") then child:Destroy() end
		end
	else
		local old = gui:FindFirstChild("AbilityDetails")
		if old then old:Destroy() end
		panel = UiKit.panel(gui, UDim2.fromOffset(748, 424), UDim2.fromScale(0.5, 0.5))
		panel.Name = "AbilityDetails"
		local picker = gui:FindFirstChild("AspectPicker")
		if picker then
			picker.Visible = false
			panel.Destroying:Once(function()
				if picker.Parent then picker.Visible = true end
			end)
		end
		panel.AnchorPoint = Vector2.new(0.5, 0.5)
		fitDialog(panel, 748, 424, 0, mobile and compactHeroSize or nil)
		panel.ZIndex = 300
		panel.Active = true
		panel.BackgroundTransparency = .035
		UiKit.corner(panel, 16)
	end
	local height = compact.Heroes.TargetHeight
	local heading = UiKit.label(panel, tr(skill.name) or skill.id:gsub("_", " "),
		UDim2.new(1,narrow and -40 or -232,0,height),UDim2.fromOffset(20,8),20,C.Petal)
	heading.Name = "AbilityTitle"
	heading.TextYAlignment = Enum.TextYAlignment.Center
	heading.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 20
	limit.MinTextSize = 12
	limit.Parent = heading
	for i, entry in {hero.skills[1], hero.skills[2], hero.ult} do
		local selected = entry == skill
		local button = UiKit.button(panel, i == 3 and tr("УЛЬТ") or "Q" .. i,
			narrow and UDim2.new(1/3,-17,0,height) or UDim2.fromOffset(i == 3 and 66 or 52,height),
			narrow and UDim2.new((i-1)/3,8,0,48) or UDim2.new(1,-204+(i-1)*60,0,8), function()
				if not selected then showAbilityDetails(entry,hero,heroId,panel,returnTo) end
			end, selected and "primary" or "quiet")
		button.Name = "PreviewTab" .. i
		if selected then activeTab=button end
		button.TextSize = 13
		button:SetAttribute("SelectedAbility", selected)
		button:SetAttribute("ImmediateActivation", true)
	end
	local infoWidth = AbilityPreview and 379 or 702
	local description = tr(skill.description) or ultText(skill, hero.attackType)
	local lines = { (tr("Мана: %s   ·   Перезарядка: %s с")):format(skill.manaCost or 0, skill.cooldown or 0) }
	if skill.multiplier then
		local a = hero.attributes
		local attack = Config.AttackDamage(a.Might or 0, a.Arcanum or 0, a.Essence or 0, hero.attackType)
		if skill.shards then
			table.insert(lines, (tr("Урон каждому до защиты при 1 / 2 / 3 целях · %.1f / %.1f / %.1f")):format(
				attack * Config.SkillMultiplier(skill,1),attack * Config.SkillMultiplier(skill,2),attack * Config.SkillMultiplier(skill,3)))
		else
			table.insert(lines, (tr("Урон до защиты: %.1f (×%.2f атаки)")):format(attack * skill.multiplier, skill.multiplier))
		end
	end
	if skill.sparePetal then
		table.insert(lines, (tr("Каждый свободный лепесток · ×%.2f атаки")):format(skill.sparePetal))
	end
	if (skill.concentration or 0) > 0 then
		table.insert(lines, (tr("Урон каждому до защиты при 1 / 2 / 3 целях · %.1f / %.1f / %.1f")):format(
			Config.VolleyAmount(skill,1), Config.VolleyAmount(skill,2), Config.VolleyAmount(skill,3)))
	elseif skill.amount then
		table.insert(lines, (tr("Базовый урон до защиты: %s")):format(skill.amount))
	end
	if skill.multiplier or skill.amount then
		table.insert(lines, tr("Тип урона: ") .. (TYPE_NAMES[skill.damageType or hero.attackType] or "—"))
	end
	if skill.pctMax then table.insert(lines, (tr("Дополнительно: %.1f%% максимального ХП цели")):format(skill.pctMax * 100)) end
	if skill.pctMana then table.insert(lines, (tr("Сжигает %.1f%% текущей маны цели и добавляет её к урону")):format(skill.pctMana * 100)) end
	if skill.pctMana or skill.pctMax then
		table.insert(lines, (tr("Предел дополнительного урона: %.0f%% макс. ХП цели")):format(Config.PercentHpDamageCap * 100))
	end
	if skill.maxHp or skill.pctMaxHp then
		local effect = (skill.kind == "HealOverTime" or skill.kind == "HealAll" or skill.kind == "HealTeam") and tr("Лечение") or tr("Щит")
		table.insert(lines, (tr("%s: %.1f%% максимального ХП получателя")):format(effect, (skill.maxHp or skill.pctMaxHp) * 100))
	end
	if skill.extraBind then
		table.insert(lines, (tr("Разоружение при 1 / 2 / 3 живых врагах · %g / %g / %g с")):format(
			Config.DisarmDuration(skill, 1), Config.DisarmDuration(skill, 2), Config.DisarmDuration(skill, 3)))
	elseif skill.duration then
		table.insert(lines, (tr("Длительность: %s с")):format(skill.duration))
	end
	if skill.allyWard then
		table.insert(lines, (tr("Щит раненому союзнику · %.1f%% макс. ХП")):format(skill.allyWard * 100))
	end
	if AbilityDetailsTiming then
		local timing = AbilityDetailsTiming.describe(skill, Config)
		if skill.sceneTime then
			table.insert(lines, (tr("Эффект через %s с после начала катсцены")):format(timing.impact))
		elseif timing.impact == 0 then
			table.insert(lines, tr("Применяется мгновенно"))
		else
			table.insert(lines, (tr("Применение через %s с после нажатия")):format(timing.impact))
		end
		if timing.ticks then
			table.insert(lines, (tr("Импульсов: %d · %.1f%% макс. ХП каждый")):format(timing.ticks, timing.healPerTick * 100))
			table.insert(lines, (tr("Интервал лечения: %s с")):format(timing.interval))
			table.insert(lines, (tr("Первое лечение через %s с после нажатия")):format(timing.firstHeal))
		end
	end
	if skill.parryWindow then table.insert(lines, (tr("Окно ответа по парированной цели: %s с")):format(skill.parryWindow)) end
	if skill.kind == "Astral" then
		table.insert(lines, (tr("Астрал: %s с, расход %.2f%% макс. ХП в секунду")):format(Config.Astral.Duration, Config.Astral.DrainPerSecond * 100))
	end
	if skill.markHits then
		table.insert(lines, (tr("Метка: %d попаданий героя, ×%.2f урона, до %s с")):format(skill.markHits, skill.markMultiplier, skill.markDuration))
	end
	if skill.nextAttackMultiplier then table.insert(lines, (tr("Следующая атака: %.2f × обычный урон")):format(skill.nextAttackMultiplier)) end
	if skill.heal then table.insert(lines, (tr("Лечение: %.0f%% нанесённого урона")):format(skill.heal * 100)) end
	if (skill.perStack or 0) > 0 then table.insert(lines, (tr("За заряд · +%.2f%% ХП к щиту. После %d зарядов прибавка снижается.")):format(skill.perStack * 100,Config.Adaptation.ShieldKnee)) end
	local adaptation = heroId == "mahoraga" and Config.Adaptation.Aspects[hero.combatAspect]
	if skill.kind == "ParryStrike" and adaptation and adaptation.DamagePerStack then
		table.insert(lines, (tr("Урон за заряд адаптации: +%g%%, максимум +%g%%")):format(
			adaptation.DamagePerStack * 100, adaptation.DamageCap * 100))
	end
	local statsSize = mobile and UDim2.new(AbilityPreview and .55 or 1, -32, 1, -120) or UDim2.fromOffset(infoWidth,340)
	local previewHeight=math.floor(math.clamp(gui.AbsoluteSize.Y*.248,112,202))
	local statsY=narrow and (AbilityPreview and previewHeight+136 or 97) or mobile and 56 or 60
	if narrow then statsSize=UDim2.new(1,-40,1,-statsY-65) end
	local stats = makeList(panel,statsSize,UDim2.fromOffset(20,statsY))
	stats.Name = "AbilityStats"
	local layout = stats:FindFirstChildOfClass("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0,mobile and 6 or 14)
	table.insert(lines, 1, description)
	table.insert(lines, tr("Расчёт для выбранного аспекта без предметов и резонанса. В бою у героя нет уровней."))
	for index, line in lines do
		local note = index == #lines
		local fontSize = note and 12 or (not mobile and index == 1) and 16 or 14
		local tint = note and C.Muted or index == 2 and C.Petal or C.Text
		local row = UiKit.label(stats, line, UDim2.new(1,-9,0,0), UDim2.new(), fontSize, tint)
		row.AutomaticSize = Enum.AutomaticSize.Y
		row.LayoutOrder = index
	end
	if AbilityPreview then
		local view = Instance.new("ViewportFrame")
		view.Name = "AbilityDemonstration"
		view.Size = narrow and UDim2.new(1,-24,0,previewHeight) or mobile and UDim2.new(.45,-20,1,-152) or UDim2.fromOffset(306,244)
		view.Position = narrow and UDim2.fromOffset(12,94) or mobile and UDim2.new(.55,0,0,56) or UDim2.fromOffset(418,58)
		view.BackgroundColor3 = Color3.fromRGB(49, 36, 61)
		view.BorderSizePixel = 0
		view.ZIndex = panel.ZIndex + 1
		view.Parent = panel
		UiKit.corner(view, 12)
		local label = UiKit.label(panel, "", narrow and UDim2.new(1,-30,0,23) or mobile and UDim2.new(.45,-20,0,24) or UDim2.fromOffset(306,37),
			narrow and UDim2.fromOffset(15,96+previewHeight) or mobile and UDim2.new(.55,0,1,-92) or UDim2.fromOffset(418,311),
			13, C.Petal, Enum.TextXAlignment.Center)
		label.Name = "AbilityPhase"
		local track = Instance.new("Frame")
		track.Name = "AbilityTimeline"
		track.Size = narrow and UDim2.new(1,-40,0,4) or mobile and UDim2.new(.45,-20,0,4) or UDim2.fromOffset(306, 4)
		track.Position = narrow and UDim2.fromOffset(20,122+previewHeight) or mobile and UDim2.new(.55,0,1,-66) or UDim2.fromOffset(418, 351)
		track.BackgroundColor3 = Color3.fromRGB(72, 52, 84)
		track.BorderSizePixel = 0
		track.ZIndex = panel.ZIndex + 1
		track.Parent = panel
		UiKit.corner(track, 2)
		local progress = Instance.new("Frame")
		progress.Name = "Progress"
		progress.BackgroundColor3 = C.Petal
		progress.BorderSizePixel = 0
		progress.ZIndex = track.ZIndex + 1
		progress.Parent = track
		UiKit.corner(progress, 2)
		local replay = AbilityPreview.mount(view, label, heroId, hero, skill, progress)
		local replayButton = UiKit.button(panel, tr("ПОВТОРИТЬ"), narrow and UDim2.new(.5,-25,0,height) or UDim2.fromOffset(137,mobile and compact.Heroes.TargetHeight or 36),
			mobile and UDim2.new(0,20,1,-56) or UDim2.fromOffset(418,372), replay)
		replayButton.Name = "ReplayAbility"
	end
	local close = UiKit.button(panel, tr("ЗАКРЫТЬ"), narrow and UDim2.new(.5,-25,0,height) or UDim2.fromOffset(150,mobile and compact.Heroes.TargetHeight or 36),
		narrow and UDim2.new(.5,5,1,-56) or UDim2.new(1,-170,1,mobile and -56 or -52), function()
			local current=GuiService.SelectedObject
			local restore=current and current:IsDescendantOf(panel)
			panel:Destroy()
			if restore and returnTo then
				task.defer(function()
					if returnTo:IsDescendantOf(gui) and returnTo.Selectable then GuiService.SelectedObject=returnTo end
				end)
			end
		end)
	close.Name = "CloseAbility"
	panel.SelectionGroup=true
	if activeTab then close.NextSelectionUp=activeTab end
	require(script.Parent:WaitForChild("HeroFrost")).apply(panel,heroId)
	for _, object in panel:GetDescendants() do
		if object:IsA("GuiObject") then object.ZIndex += 300 end
	end
	if focused and panel.Parent then GuiService.SelectedObject=activeTab or close end
end

local function showStar(heroId, def, aspectId, state, burst)
	local founder=player:GetAttribute("FounderPassOwned")
	local hasPassOffer=profile.shop and profile.shop.founderPassId ~= nil
	local earned=state.starCount or (state.firstStar and 1 or 0)
	local stars=ProgressionConfig.Stars
	local nextRank=stars[earned+1]
	local level=nextRank or stars[#stars]
	local rewards=ProgressionConfig.StarAccents[heroId]
	local tint=rewards[math.min(earned+1,#stars)].color:Lerp(Color3.new(1,1,1),.3)
	clearStarPanel()
	setMenuBlur(false)
	content.BackgroundTransparency = 1
	contentTitle.Visible=false
	closeButton.Parent.Visible=false
	menu.Visible=false
	title.Visible=false
	local Tablet=require(script.Parent:WaitForChild("RuneTablet"))
	starPanel=Tablet.panel(gui)
	starPanel.AnchorPoint=Vector2.new(1,.5)
	starPanel.Name="StarPanel"
	local pane=starPanel
	local function reveal()
		pane.Visible=workspace:GetAttribute("ChamberSettled")=="Star" or not workspace:FindFirstChild("StarChasm",true)
	end
	local watch=workspace:GetAttributeChangedSignal("ChamberSettled"):Connect(reveal)
	pane.Destroying:Once(function() watch:Disconnect() end)
	reveal()
	updateBannerVisibility()
	local chamber=workspace:FindFirstChild("StarChasm",true)
	local anchor=chamber and chamber:FindFirstChild("FootAnchor")
	if anchor then
		HeroPreview.stand(starPanel,anchor,heroId,def.attackType,earned,burst)
	else
		HeroPreview.mount(body,heroId,def.attackType,UDim2.new(.45,0,1,0),UDim2.new(),earned,burst)
	end
	local info=makeList(starPanel,UDim2.new(1,-38,1,-88),UDim2.fromOffset(22,20))
	local function line(text,size,height,color)
		local label=UiKit.label(info,text,UDim2.new(1,-10,0,height),UDim2.new(),size,color)
		label.TextWrapped=true
		return label
	end
	info:FindFirstChildOfClass("UIListLayout").SortOrder=Enum.SortOrder.LayoutOrder
	line((tr("ВОЗНЕСЕНИЕ    /    %d из %d")):format(earned,#stars),14,30,tint).LayoutOrder=1
	line(tr(def.name),19,32,C.Text).LayoutOrder=2
	line((tr("%d монет   ·   %d эссенции")):format(profile.coins,profile.essence),13,22,C.Text).LayoutOrder=3
	local updatePrices=Tablet.inscribe(info,earned,rewards,stars,founder,hasPassOffer)
	local ownership=player:GetAttributeChangedSignal("FounderPassOwned"):Connect(function()
		founder=player:GetAttribute("FounderPassOwned")
		updatePrices(founder)
	end)
	pane.Destroying:Once(function() ownership:Disconnect() end)
	local function action(name,caption,order,callback)
		local button=Tablet.button(starPanel,caption,UDim2.new(1,-10,0,45),nil,callback)
		button.LayoutOrder=order
		button.Name=name
	end
	local busy=false
	if nextRank then
		action("ClaimStar",tr("ВЫКОВАТЬ ЗВЕЗДУ"),8,function()
			if busy then return end
			if profile.coins<level.coins or (not hasPassOffer and profile.essence<level.essence) then
				UiKit.toast(gui,tr("Монеты дают за бои, эссенцию — за квесты и дубликаты."),C.Text)
				return
			end
			busy=true
			local ok,count,coins,essence=invoke("AscendHero",heroId,earned+1,founder)
			busy=false
			if ok then
				state.firstStar=true
				state.starCount=count
				profile.coins,profile.essence=coins,essence
				if starHero==heroId and info.Parent then
					UiKit.clearChildren(body)
					showStar(heroId,def,aspectId,state,true)
				end
				refresh()
			elseif info.Parent then
				local messages={
					pass_unavailable=tr("Не удалось проверить пропуск. Попробуйте ещё раз."),
					price_changed=tr("Условия ковки изменились. Проверьте новую цену."),
					not_enough_essence=tr("Эссенцию дают за квесты и дубликаты."),
					busy=tr("Дождитесь окончания операции."),
				}
				UiKit.toast(gui,messages[count] or tr("Ковка недоступна. Проверьте баланс."),C.Bad)
			end
		end)
	end
	local back=Tablet.button(starPanel,tr("НАЗАД  ·  К ГЕРОЮ"),UDim2.new(1,-44,0,43),UDim2.new(0,22,1,-59),function()
		clearStarPanel()
		setMenuBlur(false)
		starHero=nil
		workspace:SetAttribute("StarChamberOpen",false)
		rerender()
	end,"primary")
	back.Name="LeaveStar"
	Tablet.arrange(starPanel,info,back)
end

renderers.heroes = function(focus)
	if not profile then clearHall() return end
	local mobile = compactHeroSize(gui.AbsoluteSize) ~= nil
	local layout = compact.Heroes
	local target, gap = layout.TargetHeight, layout.ColumnGap
	local previewShare = HeroPreview and layout.PreviewFraction or 0
	local detailShare = layout.ListFraction + previewShare
	selectedHero = selectedHero or profile.roster[1] or heroIds[1]
	local aspectId = (profile.heroAspects or {})[selectedHero] or AspectData.GetDefault(selectedHero)
	local aspect = AspectData.Get(selectedHero, aspectId)
	local def = AspectData.Apply(HeroData[selectedHero], aspect)
	local state = profile.heroes and profile.heroes[selectedHero]
	if starHero==selectedHero and state and HeroPreview then
		clearHall()
		showStar(selectedHero,def,aspectId,state,false)
		return
	end
	local room=scene and typeof(scene)=="Instance" and scene:FindFirstChild("HeroHall")
	local journal, stands
	local function starterControls(detail,actionY)
		local first = require(script.Parent.FirstRoster)
		return first.mount(gui,stands,detail,actionY,selectedHero,starterPick,function(id)
			if savingStarters then return end
			local index = table.find(starterPick,id)
			if index then
				table.remove(starterPick,index)
			elseif #starterPick < ProgressionConfig.StartRosterSize then
				table.insert(starterPick,id)
			end
			rerender()
		end,function()
			if savingStarters or #starterPick ~= ProgressionConfig.StartRosterSize then return end
			savingStarters = true
			local chosen = table.clone(starterPick)
			local ok,reason = invoke("ChooseStarters",chosen)
			refresh()
			savingStarters = false
			if not profile or #profile.roster==0 then
				UiKit.toast(gui,ok and tr("Обновите список героев") or tr("Не удалось сохранить выбор"),C.Bad)
			else
				table.clear(starterPick)
				selectedHero=profile.roster[1]
				UiKit.toast(gui,tr("В бой вступает ")..tr(HeroData[selectedHero].name),C.Good)
			end
			if currentScreen=="heroes" and content.Visible then rerender() end
		end)
	end
	if room then
		content.BackgroundTransparency = 1
		contentTitle.Visible=false
		closeButton.Parent.Visible=false
		setMenuBlur(false)
		local layer,drawer=Hall.mount(gui,room,heroIds,selectedHero,profile,function(id)
			if savingStarters then return end
			selectedHero=id
			rerender()
		end,function()
			local selected=GuiService.SelectedObject
			local returnFocus=selected and selected:IsDescendantOf(stands)
			openScreen("heroes",tr("Герои и команда"))
			if returnFocus then GuiService.SelectedObject=menu:FindFirstChild("Menu_heroes",true) end
		end,#profile.roster==0 and starterPick or nil)
		stands=layer
		journal=drawer
		require(script.Parent:WaitForChild("Armory")).mount(gui,layer,drawer,selectedHero,profile,invoke,refresh)
		if #profile.roster==0 then starterControls(nil,0) end
		updateBannerVisibility()
		if not drawer.Visible then
			if focus then Hall.restoreFocus(stands,focus) end
			return
		end
	else
	clearHall()
	local leave=UiKit.button(body,tr("НАЗАД"),UDim2.fromOffset(99,34),UDim2.new(1,-144,0,-44),function()
		openScreen("heroes",tr("Герои и команда"))
	end,"quiet")
	leave.Name="LeaveHeroes"
	local listSize = mobile and UDim2.new(layout.ListFraction, -gap, 1, 0) or UDim2.new(0, 210, 1, -242)
	local list = makeList(body, listSize, UDim2.new())
	list.Name = "HeroRosterScroll"
	list:FindFirstChildOfClass("UIListLayout").SortOrder = Enum.SortOrder.LayoutOrder
	for index, id in heroIds do
		local mark = inTeam(id) and "★  " or (ownsHero(id) and "✓  " or "·  ")
		local b = UiKit.button(list, mark .. tr(HeroData[id].name), UDim2.new(1, -8, 0, id == selectedHero and 48 or mobile and target or 42), nil, function()
			heroListOffset = list.CanvasPosition
			selectedHero = id
			rerender()
		end, "quiet")
		b.Name = "RosterHero_" .. id
		b.Parent.LayoutOrder = index
		b.Parent.Name = "RosterHeroHolder_" .. id
		b.TextWrapped = mobile
		b.TextSize = id == selectedHero and 15 or 13
		b.BackgroundColor3 = id == selectedHero and Color3.fromRGB(132, 82, 112) or Color3.fromRGB(63, 48, 69)
		b.BackgroundTransparency = id == selectedHero and 0.24 or 0.48
		local selectedStroke = b:FindFirstChildOfClass("UIStroke")
		if selectedStroke then
			selectedStroke.Color = id == selectedHero and C.Petal or Color3.fromRGB(148, 112, 145)
			selectedStroke.Transparency = id == selectedHero and 0.28 or 0.82
			selectedStroke.Thickness = id == selectedHero and 1.8 or 1
		end
	end
	task.defer(function()
		if list.Parent then list.CanvasPosition = heroListOffset end
	end)
	if HeroPreview then
		local portraitSize = mobile and UDim2.new(previewShare, -gap, 1, -target - gap) or UDim2.fromOffset(210, 207)
		local portraitPosition = mobile and UDim2.fromScale(layout.ListFraction, 0) or UDim2.new(0, 0, 1, -229)
		local portrait = HeroPreview.mount(body, selectedHero, def.attackType, portraitSize, portraitPosition, state and (state.starCount or (state.firstStar and 1 or 0)))
		local inspect
		local expanded = false
		local inspectSize = mobile and UDim2.new(previewShare, -gap, 0, target) or UDim2.fromOffset(150, 30)
		local inspectPosition = mobile and UDim2.new(layout.ListFraction, 0, 1, -target) or UDim2.new(0, 30, 1, -32)
		inspect = UiKit.button(body, tr("РАССМОТРЕТЬ"), inspectSize, inspectPosition, function()
			expanded = not expanded
			for _, child in body:GetChildren() do
				if child:IsA("GuiObject") and child ~= portrait and child ~= inspect.Parent then
					child.Visible = not expanded
				end
			end
			portrait.Size = expanded and UDim2.new(1, 0, 1, -(mobile and target + gap or 40)) or portraitSize
			portrait.Position = expanded and UDim2.new() or portraitPosition
			inspect.Parent.Size = expanded and UDim2.fromOffset(150, mobile and target or 30) or inspectSize
			inspect.Parent.Position = expanded and UDim2.new(.5, -75, 1, -(mobile and target or 32)) or inspectPosition
			inspect.Text = expanded and tr("К ГЕРОЯМ") or tr("РАССМОТРЕТЬ")
		end, "quiet")
		inspect.Name = "InspectHero"
		inspect.Parent.Name = "InspectHeroHolder"
		inspect.TextSize = 12
		inspect.Parent.ZIndex = portrait.ZIndex + 2
	end

	end
	local detail = Instance.new("ScrollingFrame")
	detail.Name = "HeroDetailsScroll"
	detail.BackgroundTransparency = 1
	detail.BorderSizePixel = 0
	detail.ScrollBarThickness = 0
	detail.ScrollingDirection = Enum.ScrollingDirection.Y
	detail.Size = mobile and UDim2.fromScale(1 - detailShare, 1) or UDim2.new(1, -226, 1, 0)
	detail.Position = mobile and UDim2.fromScale(detailShare, 0) or UDim2.fromOffset(226, 0)
	if journal then
		detail.Size=UDim2.new(1,-30,1,-78)
		detail.Position=UDim2.fromOffset(17,17)
		detail.ScrollBarImageColor3=Color3.fromRGB(209,152,91)
	end
	detail.Parent = journal or body
	local makeAction=journal and HallButtons.water or UiKit.button
	local heroHeading = UiKit.label(detail, tr(def.name), UDim2.new(1, mobile and -136 or 0, 0, mobile and target or 34), UDim2.new(), 25, C.Text)
	heroHeading.TextScaled = true
	local headingSize = Instance.new("UITextSizeConstraint")
	headingSize.MinTextSize = 16
	headingSize.MaxTextSize = 25
	headingSize.Parent = heroHeading
	local roleLabel = UiKit.label(detail, ("%s  ·  %s  ·  %s"):format(tr(def.role), TYPE_NAMES[def.attackType] or "", aspect and tr(aspect.name) or ""), UDim2.new(1, -6, 0, mobile and 36 or 22), UDim2.fromOffset(0, mobile and 47 or 36), 13, C.Muted)
	roleLabel.TextWrapped = mobile
	if not mobile then roleLabel.TextTruncate = Enum.TextTruncate.AtEnd end

	-- Aspect selection owns the damage type; the legacy type picker could show
	-- a choice which the server then replaced with the default aspect.
	local aspectButton = makeAction(detail, tr("АСПЕКТЫ"), UDim2.fromOffset(120, mobile and target or 24),
		UDim2.new(1, -128, 0, mobile and 0 or 64), function()
		local reviewedHero = selectedHero
		local existing = gui:FindFirstChild("AspectPicker")
		if existing then existing:Destroy() end
		local narrow=gui.AbsoluteSize.X<Ledger.ink.ThinView
		local panel=UiKit.panel(gui,UDim2.fromOffset(656,492),UDim2.fromScale(.5,.5))
		panel.Name="AspectPicker"
		panel.AnchorPoint=Vector2.one*.5
		fitDialog(panel,656,492,0,mobile and compactHeroSize or nil)
		panel.ZIndex=100
		panel.Active=true
		local titleText=UiKit.label(panel,tr("Аспекты · ")..tr(def.name),UDim2.new(1,-40,0,36),UDim2.fromOffset(20,14),20,C.Petal)
		titleText.TextScaled=true
		local cap=Instance.new("UITextSizeConstraint",titleText)
		cap.MaxTextSize=21
		local entries=makeList(panel,UDim2.new(1,-40,1,-120),UDim2.fromOffset(20,54))
		entries.Name="AspectList"
		entries:FindFirstChildOfClass("UIListLayout").SortOrder=Enum.SortOrder.LayoutOrder
		local state=(profile.heroes or {})[reviewedHero] or {}
		local stats=state.stats or {}
		for i,entry in AspectData.List(reviewedHero) do
			local unlocked=AspectData.IsUnlocked(reviewedHero,entry.id,stats)
			local variant=AspectData.Apply(HeroData[reviewedHero],entry.data)
			local selected=entry.id==aspectId
			local card=UiKit.frame(entries,UDim2.new(1,-6,0,0),nil,C.InkLight,1)
			card.Name="Aspect_"..entry.id
			card.LayoutOrder=i
			card.AutomaticSize=Enum.AutomaticSize.Y
			local text=tr(entry.data.name)..(selected and tr(" · ВЫБРАН") or unlocked and "" or tr(" · ЗАКРЫТ"))
			local b=UiKit.button(card,text,UDim2.new(1,0,0,target),UDim2.new(),function()
				if not ownsHero(reviewedHero) then UiKit.toast(gui,tr("Сначала выберите героя в ростер"),C.Bad) return end
				if selected then return end
				if not unlocked then UiKit.toast(gui,tr("Выполните цели этого аспекта"),C.Muted) return end
				local ok,reason=invoke("SetHeroAspect",reviewedHero,entry.id)
				if ok then panel:Destroy() refresh() rerender()
				else UiKit.toast(gui,reason=="aspect_locked" and tr("Аспект ещё закрыт") or tr("Не удалось сохранить аспект"),C.Bad) end
			end,selected and "primary" or "quiet")
			b.Name="ChooseAspect_"..entry.id
			b:SetAttribute("SelectedAbility",selected)
			b.TextSize=narrow and 13 or 15
			b.TextWrapped=true
			local copy=UiKit.frame(card,UDim2.new(1,-24,0,0),UDim2.fromOffset(12,target+4),C.Ink,1)
			copy.AutomaticSize=Enum.AutomaticSize.Y
			local stack=Instance.new("UIListLayout",copy)
			stack.SortOrder=Enum.SortOrder.LayoutOrder
			stack.Padding=UDim.new(0,6)
			local description=UiKit.label(copy,tr(entry.data.description),UDim2.new(1,0,0,0),nil,14,C.Text)
			description.AutomaticSize=Enum.AutomaticSize.Y
			local strip=UiKit.frame(copy,UDim2.new(1,0,0,narrow and target*3+12 or target),nil,nil,1)
			strip.LayoutOrder=1
			for index,skill in {variant.skills[1],variant.skills[2],variant.ult} do
				local prefix=index==3 and tr("УЛЬТ") or "Q"..index
				local title=prefix.."  ·  "..tr(skill.name or skill.id)
				local pos=narrow and UDim2.fromOffset(0,(index-1)*(target+5)) or UDim2.fromScale((index-1)/3,0)
				local size=narrow and UDim2.new(1,0,0,target) or UDim2.new(1/3,-5,0,target)
				local control=UiKit.button(strip,title,size,pos,function() showAbilityDetails(skill,variant,reviewedHero) end,"quiet")
				control.Name=index==3 and "AspectUltimate" or "AspectSkill"..index
				control.TextSize=12
				control.TextWrapped=true
			end
			for k,goal in entry.data.requirements or {} do
				local current=math.clamp(tonumber(stats[goal.stat]) or 0,0,goal.need)
				local caption=UiKit.label(copy,("%s  ·  %s / %s"):format(tr(goal.text),UiKit.formatNumber(current),UiKit.formatNumber(goal.need)),
					UDim2.new(1,0,0,0),nil,13,current==goal.need and C.Good or C.Muted)
				caption.LayoutOrder=2*k
				caption.AutomaticSize=Enum.AutomaticSize.Y
				local gauge=Ledger.progress(copy,UDim2.new(1,-6,0,3),UDim2.new(),current/math.max(1,goal.need),Ledger.style.Progress)
				gauge.LayoutOrder=2*k+1
			end
			local last=UiKit.frame(copy,UDim2.new(1,0,0,4),nil,nil,1)
			last.LayoutOrder=99
		end
		local close = UiKit.button(panel, tr("ЗАКРЫТЬ"), UDim2.fromOffset(150,mobile and target or 32),
			UDim2.new(1,-170,1,mobile and -56 or -48), function() panel:Destroy() end)
		close.Name = "CloseAspects"
		require(script.Parent:WaitForChild("HeroFrost")).apply(panel,reviewedHero)
		for _, object in panel:GetDescendants() do if object:IsA("GuiObject") then object.ZIndex += 100 end end
	end)
	aspectButton.Name = "OpenAspects"
	aspectButton.TextSize = 11
	local y = mobile and 86 or 70
	UiKit.label(detail, tr("СПОСОБНОСТИ"), UDim2.fromOffset(180, 20), UDim2.fromOffset(0, y), 12, C.Petal)
	for i, skill in (def.skills or {}) do
		local card = UiKit.panel(detail, UDim2.new(1, -12, 0, mobile and 76 or 54), UDim2.fromOffset(2, y + 24 + (i - 1) * (mobile and 84 or 62)))
		if journal then
			card.BackgroundColor3=Color3.fromRGB(65,40,36)
		end
		card.Name = "HeroSkill_" .. i
		UiKit.label(card, ("Q%d · %s"):format(i, tr(skill.name)), UDim2.new(1, -24, 0, mobile and 34 or 20), UDim2.fromOffset(12, 7), 14, C.Gold)
		local summary = UiKit.label(card, tr(skill.description), UDim2.new(1, -24, 0, mobile and 38 or 22), UDim2.fromOffset(12, mobile and 34 or 26), 12, C.Text)
		summary.TextWrapped = mobile
		if not mobile then summary.TextTruncate = Enum.TextTruncate.AtEnd end
		local hit = Instance.new("TextButton")
		hit.Name = "AbilityDetailsButton"
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = card.ZIndex + 5
		hit.Parent = card
		hit.Activated:Connect(function() showAbilityDetails(skill, def, selectedHero) end)
	end
	local ultY = y + 30 + #(def.skills or {}) * (mobile and 84 or 62)
	UiKit.label(detail, tr("УЛЬТИМЕЙТ"), UDim2.fromOffset(160, 20), UDim2.fromOffset(0, ultY), 12, C.Petal)
	local ultLabel = UiKit.label(detail, ("Z · %s — %s"):format(tr(def.ult.name) or def.ult.id, ultText(def.ult, def.attackType)), UDim2.new(1, -8, 0, mobile and 54 or 42), UDim2.fromOffset(0, ultY + 22), 13, C.Gold)
	local ultHit = Instance.new("TextButton")
	ultHit.Name = "UltimateDetailsButton"
	ultHit.Text = ""
	ultHit.BackgroundTransparency = 1
	ultHit.Size = UDim2.fromScale(1, 1)
	ultHit.ZIndex = ultLabel.ZIndex + 1
	ultHit.Parent = ultLabel
	ultHit.Activated:Connect(function() showAbilityDetails(def.ult, def, selectedHero) end)
	if def.reflect then
		UiKit.label(detail, (tr("Врождённая: отражает %.0f%% входящего урона")):format(def.reflect * 100), UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, ultY + (mobile and 80 or 68)), 12, C.Muted)
	end

	local actionY = ultY + (def.reflect and 100 or 72) + (mobile and 12 or 0)
	if #profile.roster == 0 then
		if not stands then actionY=starterControls(detail,actionY) end
	elseif ownsHero(selectedHero) then
		local teamY = actionY
		UiKit.label(detail, (tr("КОМАНДА  %d/%d")):format(#profile.team, profile.slots), UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, teamY), 12, C.Muted)
		if inTeam(selectedHero) then
			makeAction(detail, tr("Убрать из команды"), UDim2.new(mobile and 1 or 0, mobile and -8 or 210, 0, mobile and target or 36), UDim2.fromOffset(0, teamY + 24), function()
				local team = table.clone(profile.team)
				table.remove(team, table.find(team, selectedHero))
				local ok, reason = invoke("SetTeam", team)
				after(ok, reason)
			end)
		else
			makeAction(detail, tr("В команду"), UDim2.new(mobile and 1 or 0, mobile and -8 or 210, 0, mobile and target or 36), UDim2.fromOffset(0, teamY + 24), function()
				local team = table.clone(profile.team)
				table.insert(team, selectedHero)
				local ok, reason = invoke("SetTeam", team)
				after(ok, reason)
			end, "primary")
		end
		local treeButton = makeAction(detail, tr("ОТКРЫТЬ ДЕРЕВО РЕЗОНАНСА"), UDim2.new(mobile and 1 or 0, mobile and -8 or 270, 0, mobile and target or 38),
			UDim2.fromOffset(0, teamY + (mobile and 76 or 70)), function()
			selectedResonanceHero = selectedHero
			openScreen("resonance", tr("Дерево резонанса · ") .. tr(def.name))
		end, "primary")
		treeButton.Name = "OpenResonance"
		treeButton.TextSize = 12
		treeButton.TextWrapped = mobile
		actionY = teamY + (mobile and 130 or 116)
		if state and HeroPreview then
			local star=makeAction(detail,tr("ВОЗНЕСЕНИЕ  ·  ")..(state.starCount or (state.firstStar and 1 or 0)).." ★",UDim2.new(mobile and 1 or 0,mobile and -8 or 270,0,mobile and target or 38),
				UDim2.fromOffset(0,actionY),function()
					starHero=selectedHero
					workspace:SetAttribute("StarChamberOpen",true)
					rerender()
				end,"quiet")
			star.Name="OpenAscension"
			star.TextSize=13
			actionY+=mobile and target+12 or 48
		end
		local buildUI = require(script.Parent.ItemBuildData)
		local build = makeAction(detail,tr("СБОРКА ПРЕДМЕТОВ"),UDim2.new(1,-buildUI.RowGap,0,buildUI.Target),
			UDim2.fromOffset(0,actionY),function()
				local editor = require(script.Parent.ItemBuildEditor)
				editor.open(gui,detail,selectedHero,tr(def.name),state and state.itemBuild or {},function(heroId, draft)
					local ok = invoke("SetItemBuild",heroId,draft)
					if ok then
						if profile.heroes[heroId] then profile.heroes[heroId].itemBuild = draft end
						UiKit.toast(gui,tr("Сборка сохранена"),C.Good)
					end
					return ok
				end)
			end,"quiet")
		build.Name = "OpenItemBuild"
		build.TextSize = buildUI.Label
		actionY += buildUI.Target + buildUI.Gap
	else
		local swapTop = actionY
		UiKit.label(detail, (tr("Смена героя: %d эссенции")):format(ProgressionConfig.RosterChangeEssence), UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, swapTop), 12, C.Muted)
		for i, ownedId in profile.roster do
			local swap = makeAction(detail, tr("Заменить ") .. tr(HeroData[ownedId].name), UDim2.new(1, -8, 0, mobile and target or 28),
				UDim2.fromOffset(0, swapTop + 20 + (i - 1) * (mobile and target + 6 or 30)), function()
				local ok, reason = invoke("SwapHero", ownedId, selectedHero)
				after(ok, reason, tr("Герой заменён"))
			end)
			swap.TextSize = 12
			swap.TextWrapped = mobile
		end
		actionY = swapTop + 26 + #profile.roster * (mobile and target + 6 or 30)
	end
	detail.CanvasSize = UDim2.fromOffset(0, actionY)
	if journal then
		if #profile.roster > 0 then
			require(script.Parent:WaitForChild("TeamPresetsUI")).mount(journal,detail,profile,invoke,after)
		end
		require(script.Parent:WaitForChild("HeroFrost")).apply(journal,selectedHero)
		if focus then Hall.restoreFocus(stands,focus) end
	end
end

-- Экран: резонанс --------------------------------------------------------------------

renderers.resonance = function(focus)
	if not profile or #profile.roster==0 then return end
	if not selectedResonanceHero or not ownsHero(selectedResonanceHero) then
		selectedResonanceHero=profile.roster[1]
	end
	contentTitle.Visible=false
	closeButton.Parent.Visible=false
	local heroId=selectedResonanceHero
	local state=(profile.heroes or {})[heroId] or {}
	local stats=type(state.stats)=="table" and state.stats or {}
	local aspectId=(profile.heroAspects or {})[heroId]
	if not AspectData.IsUnlocked(heroId,aspectId,stats) then aspectId=AspectData.GetDefault(heroId) end
	local aspect=AspectData.Get(heroId,aspectId)
	local owner=Instance.new("Folder")
	owner.Name="ResonanceSession"
	owner.Parent=body
	local function back()
		if currentScreen~="resonance" then return end
		if content:GetAttribute("ReturnToHeroes") then
			openScreen("heroes",tr("Герои и команда"),content:GetAttribute("ReturnToStar"))
		else
			screenTransitionId+=1
			content.Visible=false
			currentScreen=nil
			setMenuBlur(false)
		end
	end
	local function command(remote,message,...)
		if currentScreen~="resonance" or not owner.Parent then return end
		local ok,reason=invoke(remote,heroId,...)
		if owner.Parent and currentScreen=="resonance" then after(ok,reason,message)
		else refresh() end
	end
	-- GetTree returns the same stateless names/goals available in Shared.
	-- No round trip or fresh rig is needed for looking at another sign.
	require(script.Parent:WaitForChild("TalentDrift"))(gui,owner,body,content,{
		id=heroId,roster=profile.roster,focus=focus,
		aspect=aspect and tr(aspect.name) or tr("РЕЗОНАНС"),
		tree=ResonanceData.GetTree(heroId,aspectId),
		goals=ResonanceData.GetGoals(heroId,aspectId),
		choices=type(state.chosen)=="table" and state.chosen or {},
		open=tonumber(state.unlockedTiers) or 0,stats=stats,coins=profile.coins or 0,
		switch=function(nextId)
			if not owner.Parent or currentScreen~="resonance" then return end
			selectedResonanceHero=nextId
			rerender()
		end,
		choose=function(tier,option) command("ChooseNode",tr("Узел выбран"),tier,option) end,
		reset=function() command("ResetTree",tr("Дерево сброшено")) end,
		back=back,
	})
end

-- Экран: профиль и валюты ---------------------------------------------------------------
local function accountCanvas(name, mobile, height)
	if not mobile then return body end
	local scroll = makeList(body, UDim2.fromScale(1,1), UDim2.new())
	scroll.Name = name .. "Scroll"
	return UiKit.frame(scroll, UDim2.new(1,-8,0,height), nil, C.Ink, 1)
end

renderers.profile = function()
	if not profile then return end
	local mobile = compactContentSize(gui.AbsoluteSize) ~= nil
	local layout = compact.Account
	local narrow=gui.AbsoluteSize.X<Ledger.ink.ThinView
	local root = accountCanvas("Profile", mobile, narrow and 448 or layout.ProfileCanvasHeight)
	local info = root
	if mobile and not narrow then info = UiKit.frame(root, UDim2.new(.5,-layout.ColumnGap,1,0), nil, C.Ink, 1) end
	local heroCount = #profile.roster
	local name = UiKit.label(info, player.DisplayName .. "  ·  @" .. player.Name, UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 4), mobile and 16 or 22, C.Text)
	if mobile then name.TextTruncate = Enum.TextTruncate.AtEnd end
	local teamText = (tr("Уровень %d  ·  команда %d/%d")):format(profile.level or 1, #profile.team, profile.slots or 1)
	if player:GetAttribute("FounderPassOwned") == true then teamText ..= tr("  ·  Основатель") end
	local profileSummary = UiKit.label(info, teamText, UDim2.new(1, 0, 0, 24),
		UDim2.fromOffset(0, 42), mobile and 13 or 15, C.Muted)
	profileSummary.Name = "ProfileSummary"
	local xp = math.max(0, tonumber(profile.xp) or 0)
	local need = math.max(1, tonumber(profile.xpToNext) or 1)
	Ledger.progress(info,UDim2.new(1,-8,0,4),UDim2.fromOffset(3,mobile and 70 or 79),xp/need,C.Moon)
	UiKit.label(info, (tr("Опыт аккаунта  %s / %s")):format(UiKit.formatNumber(xp), UiKit.formatNumber(need)), UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, mobile and 82 or 94), 13, C.Muted)
	local entries = {
		{tr("МОНЕТЫ"), UiKit.formatNumber(profile.coins or 0), C.Gold},
		{tr("ЭССЕНЦИЯ"), UiKit.formatNumber(profile.essence or 0), Color3.fromRGB(105,231,244)},
		{tr("КАПСУЛЫ ПОРТАЛА"), tostring(profile.capsules or 0), C.Petal},
		{tr("ГЕРОИ"), tostring(heroCount), C.Moon},
	}
	local cards = root
	if narrow then
		cards=UiKit.frame(root,UDim2.new(1,0,0,196),UDim2.fromOffset(0,246),C.Ink,1)
	elseif mobile then
		cards=UiKit.frame(root, UDim2.fromScale(.5,1), UDim2.fromScale(.5,0), C.Ink, 1)
	end
	local seals={"Doubloon","Essence","Vessel","Visor"}
	local sources={tr("Квесты и бои"),tr("Квесты и промокоды"),tr("Награды за квесты"),tr("Открыты в древе")}
	for i, entry in entries do
		local col, row = (i-1)%2, math.floor((i-1)/2)
		local card = UiKit.panel(cards, UDim2.new(0.48, 0, 0, 82), UDim2.new(col*0.52, 0, 0, (mobile and 4 or 132) + row*(mobile and 94 or 98)))
		card.Name = "ProfileCounter_" .. i
		Ledger.attach(card,false,false,Ledger.ink.CardTones[i])
		local icon=mobile and Ledger.ink.SmallSeal or Ledger.ink.BigSeal
		local left=mobile and 8 or icon+25
		Ledger.seal(card,seals[i],icon,mobile and UDim2.new(1,-icon-6,.64,0) or UDim2.new(0,12,.5,0))
		UiKit.label(card,entry[1],UDim2.new(1,-left-6,0,mobile and 29 or 17),UDim2.fromOffset(left,mobile and 8 or 9),mobile and 10 or 12,C.Muted)
		local value=UiKit.label(card,entry[2],UDim2.new(1,-left-(mobile and icon+6 or 6),0,29),UDim2.fromOffset(left,mobile and 39 or 25),mobile and 19 or 25,entry[3])
		value.TextTruncate=Enum.TextTruncate.AtEnd
		if not mobile then UiKit.label(card,sources[i],UDim2.new(1,-left-6,0,16),UDim2.fromOffset(left,55),12,Ledger.style.Mist) end
		value.Name = "Value"
	end
	UiKit.label(info, tr("Промокод"), UDim2.new(1,0,0,24), UDim2.fromOffset(0,mobile and 112 or 329), 15, C.Text)
	local input = Instance.new("TextBox")
	input.Name = "PromoCodeInput"
	local actionWidth = mobile and 114 or 150
	local actionHeight = mobile and layout.ActionHeight or 42
	local promoY = mobile and 140 or 358
	input.Size = UDim2.new(1,-actionWidth-layout.ColumnGap,0,actionHeight)
	input.Position = UDim2.fromOffset(0,promoY)
	input.BackgroundColor3 = C.Ink
	input.BackgroundTransparency = 0.18
	input.BorderSizePixel = 0
	input.PlaceholderText = tr("Введите код")
	input.PlaceholderColor3 = C.Muted
	input.Text = promoDraft
	input.TextColor3 = C.Text
	input.TextSize = 16
	input.Font = Enum.Font.GothamMedium
	input.TextXAlignment = Enum.TextXAlignment.Left
	input.ClearTextOnFocus = false
	input.Parent = info
	input:GetPropertyChangedSignal("Text"):Connect(function() promoDraft = input.Text end)
	UiKit.corner(input, 10)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0,12), UDim.new(0,12)
	padding.Parent = input
	local sending = false
	local function submit()
		if sending or not input:IsDescendantOf(gui) then return end
		sending = true
		local ok, result = invoke("RedeemPromo", input.Text)
		sending = false
		if ok then
			promoDraft = ""
			refresh()
			if currentScreen == "profile" then rerender() end
			UiKit.toast(gui, (tr("Промокод активирован. Эссенция +%d")):format(result.essence), C.Good)
		elseif input:IsDescendantOf(gui) then
			local messages = {
				redeemed = tr("Этот промокод уже использован"),
				expired = tr("Срок действия промокода истёк"),
				unknown = tr("Промокод не найден"),
				invalid = tr("Проверьте символы в промокоде"),
			}
			UiKit.toast(gui, messages[result] or tr("Попробуйте ещё раз"), C.Bad)
		end
	end
	local redeem = UiKit.button(info, tr("АКТИВИРОВАТЬ"), UDim2.fromOffset(actionWidth,actionHeight), UDim2.new(1,-actionWidth,0,promoY), submit, "primary")
	redeem.Name = "RedeemPromoButton"
	redeem.TextSize = 13
	input.FocusLost:Connect(function(enterPressed)
		if enterPressed then submit() end
	end)
	local shop = UiKit.button(info, tr("МАГАЗИН ЭССЕНЦИИ"), UDim2.fromOffset(mobile and 170 or 202, actionHeight),
		UDim2.fromOffset(0, promoY + actionHeight + 10), function()
			input:ReleaseFocus()
			openScreen("shop", tr("Магазин"))
		end, "quiet")
	shop.Name = "OpenShopButton"
	shop.TextSize = 13
end

local function renderShop()
	if not profile then return end
	local mobile = usesCompactLayout(gui.AbsoluteSize)
	local root = accountCanvas("Shop",mobile,gui.AbsoluteSize.X<Ledger.ink.ThinView and 317 or compact.Account.ShopCanvasHeight)
	local isPass = currentScreen == "pass"
	require(script.Parent:WaitForChild("ShopOffer")).render(root, profile, function()
		navigate("profile", tr("Профиль"))
	end, isPass, function()
		openScreen(isPass and "shop" or "pass", tr("Магазин"))
	end)
end
renderers.shop = renderShop
renderers.pass = renderShop
-- Экран: портал -------------------------------------------------------------------------

renderers.portal = function()
	if not profile then
		return
	end
	local mobile = compactContentSize(gui.AbsoluteSize) ~= nil
	local layout = compact.Account
	local root = accountCanvas("Portal", mobile, layout.PortalCanvasHeight)
	local left, right = root, root
	if mobile then
		left = UiKit.frame(root, UDim2.new(.43,-layout.ColumnGap,1,0), nil, C.Ink, 1)
		right = UiKit.frame(root, UDim2.fromScale(.57,1), UDim2.fromScale(.43,0), C.Ink, 1)
	end
	local gallery=require(script.Parent:WaitForChild("RelicGallery"))
	local tones=require(script.Parent:WaitForChild("RelicLightData")).Tiers
	local pulse=gallery.gate(left,content,mobile,layout.PortalGate)
	local center=Enum.TextXAlignment.Center
	local count=UiKit.label(left,"",mobile and UDim2.new(1,0,0,23) or UDim2.fromOffset(286,28),
		UDim2.fromOffset(0,mobile and layout.PortalGate+4 or 264),mobile and 14 or 21,C.Text,center)
	count.Name="PortalCapsules"
	local resultLabel=UiKit.label(left,"",mobile and UDim2.new(1,0,0,66) or UDim2.fromOffset(302,70),
		UDim2.fromOffset(0,mobile and layout.PortalGate+81 or 371),mobile and 13 or 16,C.Text,center)
	resultLabel.Name="PortalResult"
	local P=ProgressionConfig.Portal
	local total=0
	local rows={}
	for _,r in P.Rarities do total+=r.weight end
	if not mobile then
		right=UiKit.frame(root,UDim2.fromOffset(376,410),UDim2.fromOffset(346,20),C.Ink,1)
	end
	UiKit.label(right,tr("Шансы портала"),UDim2.new(1,0,0,26),UDim2.fromOffset(0,mobile and 3 or 11),mobile and 16 or 22,C.Text)
	for i,r in P.Rarities do
		local y=(mobile and 32 or 62)+(i-1)*(mobile and 28 or 52)
		local tone=tones[i] or C.Text
		local row=UiKit.label(right,tr(r.name),UDim2.new(1,mobile and -49 or -90,0,mobile and 18 or 25),
			UDim2.fromOffset(0,y),mobile and 13 or 17,tone)
		row.Name="PortalGrade_"..r.id
		local chance=UiKit.label(right,"",UDim2.new(.38,0,0,mobile and 17 or 26),UDim2.new(.62,0,0,y),
			mobile and 13 or 18,C.Text,Enum.TextXAlignment.Right)
		chance.Name="PortalOdds_"..r.id
		local meter=UiKit.bar(right,UDim2.new(1,0,0,mobile and 2 or 3),UDim2.fromOffset(0,y+(mobile and 18 or 27)),tone)
		local gradient=Instance.new("UIGradient")
		gradient.Color=ColorSequence.new(tone:Lerp(C.Ink,.51),Color3.new(1,1,1))
		gradient.Parent=meter.frame:FindFirstChildWhichIsA("Frame")
		rows[i]={chance,meter}
	end
	local pity=UiKit.label(right,"",UDim2.new(1,0,0,mobile and 83 or 67),UDim2.fromOffset(0,mobile and 148 or 292),mobile and 13 or 16,C.Muted)
	pity.Name="PortalPity"
	local skins=UiKit.label(right,"",UDim2.new(1,0,0,28),UDim2.fromOffset(0,mobile and 235 or 385),mobile and 13 or 16,C.Moon)
	skins.Name="PortalSkinCount"
	local function updateCounters()
		count.Text = tr("Капсулы: ") .. profile.capsules
		local progress = profile.portalPity or {}
		local forced=ProgressionConfig.portalGuarantee(progress)
		for i,entry in P.Rarities do
			local ratio=if forced then (if entry.id==forced then 1 else 0) else entry.weight/total
			rows[i][1].Text=("%.1f%%"):format(100*ratio)
			rows[i][2].set(ratio)
		end
		pity.Text = (tr("Гарантия: эпический %d/%d, легендарный %d/%d.\nКапсула за бой: %.0f%%.")):format(
			progress.sinceEpic or 0, P.PityEpic, progress.sinceLegendary or 0, P.PityLegendary, P.DropChance * 100)
		skins.Text = tr("Твоих скинов: ") .. #profile.skins
	end
	updateCounters()

	local opening = false
	local open = UiKit.button(left, tr("Открыть портал"), mobile and UDim2.new(1,0,0,layout.ActionHeight) or UDim2.fromOffset(240,46),
		mobile and UDim2.fromOffset(0,layout.PortalGate+28) or UDim2.fromOffset(23,308), function()
			if opening then return end
			opening = true
			local ok, result = invoke("OpenCapsule")
			if ok then
				refresh()
				if resultLabel:IsDescendantOf(gui) then
					updateCounters()
					local rarity = result.rarity
					for i, entry in P.Rarities do
						if entry.id == rarity then
							pulse(i)
							resultLabel.TextColor3=tones[i] or C.Text
							rarity = tr(entry.name)
							break
						end
					end
					resultLabel.Text = ("%s: %s%s"):format(rarity, skinName(result.skin),
						result.duplicate and (tr(" (+%d эссенции)")):format(P.DuplicateEssence) or "")
				end
			else
				after(false, result)
			end
			opening = false
		end, "primary")
	open.Name = "OpenPortal"
end

-- Экран: квесты -------------------------------------------------------------------------

renderers.quests = function(focus)
	local mobile = compactContentSize(gui.AbsoluteSize) ~= nil
	local settings = compact.Quests
	local shortNames = {daily = tr("День"), weekly = tr("Неделя"), monthly = tr("Месяц"), event = tr("Событие")}
	local listTop = mobile and settings.TabHeight + settings.TabGap or 50
	local narrow=gui.AbsoluteSize.X<Ledger.ink.ThinView
	local x = 0
	local previousTab
	for i, period in PERIOD_ORDER do
		local segment = 1 / #PERIOD_ORDER
		local size = mobile and UDim2.new(segment, -settings.TabGap, 0, settings.TabHeight) or UDim2.fromOffset(176, 34)
		local position = mobile and UDim2.fromScale((i - 1) * segment, 0) or UDim2.fromOffset(x, 0)
		local b = UiKit.button(body, mobile and shortNames[period] or PERIOD_NAMES[period], size, position, function()
			selectedQuestTab = period
			rerender()
		end, period == selectedQuestTab and "primary" or nil)
		b.Name = "QuestTab_" .. period
		if selectedQuestTab==period then
			local signal=UiKit.frame(b, UDim2.fromOffset(5,5), UDim2.new(.5,-2,1,-7),Ledger.style.Progress)
			signal.Rotation=45
			signal.ZIndex=b.ZIndex+1
		end
		if previousTab then
			b.NextSelectionLeft=previousTab
			previousTab.NextSelectionRight=b
		end
		previousTab=b
		b.NextSelectionUp=closeButton
		if selectedQuestTab==period then closeButton.NextSelectionDown=b end
		if b.Name==focus or (focus=="Menu_quests" and selectedQuestTab==period) then
			GuiService.SelectedObject=b
		end
		b.Parent.Name = "QuestTabHolder_" .. period
		b.TextSize = mobile and settings.DetailSize or 14
		x += 184
	end

	local list = makeList(body, UDim2.new(1,0,1,-listTop), UDim2.fromOffset(0,listTop))
	list.Name = "QuestList"
	list:FindFirstChildOfClass("UIListLayout").SortOrder = Enum.SortOrder.LayoutOrder
	local quests = invoke("GetQuests") or {}
	if not list.Parent or currentScreen ~= "quests" then return end
	local total,claimed=0,0
	for index, q in quests do
		if q.period == selectedQuestTab then
			total+=1
			if q.claimed then claimed+=1 end
			local row = UiKit.frame(list, UDim2.new(1,-4,0,mobile and settings.MinCardHeight or Ledger.ink.WideRow),nil,C.InkLight,.2)
			row.Name = q.id
			row.LayoutOrder = index
			Ledger.attach(row, false, q.progress >= q.target and not q.claimed)
			local edge=narrow and 8 or mobile and 54 or 86
			if not narrow then
				Ledger.seal(row,q.id,mobile and Ledger.ink.SmallSeal or Ledger.ink.BigSeal,UDim2.new(0,mobile and 8 or 12,.5,0))
			end
			local actionWidth = mobile and settings.ActionWidth or 140
			local actionHeight = mobile and settings.ActionHeight or 40
			local labels = row
			if mobile then
				row.AutomaticSize = Enum.AutomaticSize.Y
				labels = UiKit.frame(row, UDim2.new(1, -actionWidth-edge-24,0,0),UDim2.fromOffset(edge,0),C.Ink,1)
				labels.AutomaticSize = Enum.AutomaticSize.Y
				local padding = Instance.new("UIPadding")
				padding.PaddingTop = UDim.new(0, settings.CardPadding)
				padding.PaddingBottom = padding.PaddingTop
				padding.Parent = labels
				local stack = Instance.new("UIListLayout")
				stack.SortOrder = Enum.SortOrder.LayoutOrder
				stack.Padding = UDim.new(0, settings.CardGap)
				stack.Parent = labels
			end
			local heading = UiKit.label(labels, tr(q.text), UDim2.new(1,mobile and 0 or -edge-174,0,mobile and 0 or 22),
				UDim2.fromOffset(edge,12),mobile and settings.TitleSize or 16,C.Text)
			heading.Name = "Objective"
			if not mobile then
				heading.TextScaled=true
				heading.TextWrapped=false
				local titleCap=Instance.new("UITextSizeConstraint",heading)
				titleCap.MaxTextSize=16
			end
			local bar=Ledger.progress(labels,UDim2.new(1,mobile and 0 or -edge-191,0,4),
				UDim2.fromOffset(edge,40),q.progress/math.max(q.target,1),q.progress>=q.target and C.Good or Ledger.style.Progress)

			local rewards = {}
			if q.reward.coins then
				table.insert(rewards, q.reward.coins .. tr(" монет"))
			end
			if q.reward.essence then
				table.insert(rewards, q.reward.essence .. tr(" эссенции"))
			end
			if q.reward.xp then
				table.insert(rewards, q.reward.xp .. tr(" опыта"))
			end
			if q.reward.capsules then
				table.insert(rewards, q.reward.capsules .. tr(" капсул"))
			end
			local details = UiKit.label(
				labels,
				("%s / %s  ·  %s"):format(UiKit.formatNumber(q.progress), UiKit.formatNumber(q.target), table.concat(rewards, ", ")),
				UDim2.new(1,mobile and 0 or -edge-180,0,mobile and 0 or 19),
				UDim2.fromOffset(edge,53),
				mobile and settings.DetailSize or 14,
				Ledger.style.Mist
			)
			details.Name = "ProgressAndReward"
			if mobile then
				heading.LayoutOrder = 1
				bar.LayoutOrder = 2
				details.LayoutOrder = 3
				heading.AutomaticSize = Enum.AutomaticSize.Y
				details.AutomaticSize = Enum.AutomaticSize.Y
			end

			local done = q.progress >= q.target
			local text = q.claimed and tr("Получено") or (done and tr("Забрать") or tr("В процессе"))
			local actionY = mobile and UDim.new(0, (settings.MinCardHeight - actionHeight) / 2) or UDim.new(0.5, -actionHeight / 2)
			if not done or q.claimed then
				local state=UiKit.label(row,text,UDim2.fromOffset(actionWidth,actionHeight),UDim2.new(UDim.new(1,-actionWidth-8),actionY),
					mobile and 12 or 14,q.claimed and C.Good or Ledger.style.Mist,Enum.TextXAlignment.Center)
				state.Name="QuestStatus"
				state.TextYAlignment=Enum.TextYAlignment.Center
				continue
			end
			local b = UiKit.button(row, text, UDim2.fromOffset(actionWidth, actionHeight), UDim2.new(UDim.new(1, -actionWidth - 12), actionY), function()
				if done and not q.claimed then
					local ok, reason = invoke("ClaimQuest", q.id)
					after(ok, reason, tr("Награда получена"))
				end
			end,"primary")
			b.Name="Claim_"..q.id
			b.TextSize = 15
		end
	end
	local periods={
		daily=tr("Каждый день в 00:00 UTC"),weekly=tr("По понедельникам в 00:00 UTC"),
		monthly=tr("1-го числа в 00:00 UTC"),event=tr("До конца события"),
	}
	local summary=UiKit.frame(list,UDim2.new(1,-12,0,narrow and 52 or 32),nil,nil,1)
	summary.Name="PeriodSummary"
	summary.LayoutOrder=#quests+1
	UiKit.label(summary,(tr("Получено наград  %d / %d")):format(claimed,total),
		UDim2.new(narrow and 1 or .49,-6,0,20),UDim2.fromOffset(10,6),13,Ledger.style.Mist)
	UiKit.label(summary,periods[selectedQuestTab],UDim2.new(narrow and 1 or .51,-10,0,20),
		UDim2.new(narrow and 0 or .49,narrow and 10 or 0,0,narrow and 27 or 6),13,C.Muted,
		narrow and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right)
end

-- Главное меню и очередь ------------------------------------------------------------------

local function formatTime(seconds)
	return ("%d:%02d"):format(math.floor(seconds / 60), math.floor(seconds % 60))
end

local queueState = {status = "left", startedAt = 0}
local applyQueueStatus
local function requestQueue(leaveOnly)
	local status = queueState.status
	if queueState.request or status == "found" or player:GetAttribute("InMatch") == true then return end
	local leaving = status == "queued"
	if leaveOnly and not leaving then return end
	local ticket = {}
	queueState.request = ticket
	task.delay(12, function()
		if queueState.request ~= ticket then return end
		queueState.request = nil
		if player:GetAttribute("InMatch") ~= true then
			UiKit.toast(gui, tr("Ответ от очереди задерживается. Попробуй ещё раз."), C.Bad)
		end
	end)
	local ok, reason = invoke(leaving and "LeaveQueue" or "JoinQueue")
	-- The status event may have settled this request (including starting a match)
	-- before InvokeServer resumed. A successful reply alone is not a new state.
	if queueState.request ~= ticket then return end
	if ok then
		-- An idempotent leave can confirm there was no queue to emit "left" for.
		if leaving and reason == "not_queued" and player:GetAttribute("InMatch") ~= true then
			applyQueueStatus("left")
		end
		return
	end
	queueState.request = nil
	if player:GetAttribute("InMatch") == true then return end
	local message = leaving and tr("Не удалось отменить поиск. Попробуй ещё раз.")
		or (reason == "busy" and tr("Вы уже в очереди или в бою") or tr("Нельзя встать в очередь"))
	UiKit.toast(gui, message, C.Bad)
end

playButton = UiKit.button(menu, tr("ИГРАТЬ"), UDim2.new(1, 0, 0, 66), UDim2.new(), function()
	if not profile or #profile.roster == 0 then
		UiKit.toast(gui, tr("Сначала соберите команду в разделе «Герои»"), C.Muted)
		return
	end
	requestQueue(false)
end, "action")
playButton.TextSize = 26
UiKit.setButtonMood(playButton,Color3.fromRGB(96,40,67))

local practiceButton = UiKit.button(menu, tr("ТРЕНИРОВКА 3×3"), UDim2.new(1,0,0,29), UDim2.fromOffset(0,72), function()
	if not profile or #profile.roster == 0 then
		UiKit.toast(gui, tr("Сначала соберите команду в разделе «Герои»"), C.Muted)
		return
	end
	local ok, reason = invoke("StartPractice")
	if not ok then
		UiKit.toast(gui, reason == "busy" and tr("Сначала выйдите из очереди") or tr("Не удалось начать тренировку"), C.Bad)
	end
end, "quiet")
practiceButton.TextSize = 12
practiceButton:SetAttribute("DayTheme","Surf")
UiKit.setButtonMood(practiceButton,Color3.fromRGB(24,40,55))

-- Поиск и найденный матч занимают одну капсулу по центру снизу.
queuePill = UiKit.button(gui, tr("ПОИСК СОПЕРНИКА · 00:00"), UDim2.fromOffset(330, 48), UDim2.new(0.5, -165, 1, -82), function()
	requestQueue(true)
end, "action")
queuePill.Name = "QueueStatusCapsule"
queuePill.TextSize = 14
queuePill.ZIndex = 80
queuePill.Visible = false
queuePill.Interactable = false
queueIdleColor = Color3.fromRGB(183,61,103)
queueSearchColor = Color3.fromRGB(184, 71, 93)
queueFoundColor = Color3.fromRGB(63, 163, 112)

applyQueueStatus = function(status, detail)
	if status == "queued" then
		if queueState.status ~= "left" or player:GetAttribute("InMatch") == true then return end
		queueState.status, queueState.request = status, nil
		queueState.startedAt = os.clock()
		playButton.Text = tr("ОТМЕНИТЬ ПОИСК")
		playButton.Interactable = true
		queuePill.Visible = true
		queuePill.Interactable = true
		queuePill.Text = tr("ПОИСК СОПЕРНИКА · 00:00 · ОТМЕНА")
		UiKit.setButtonMood(queuePill, queueSearchColor)
		UiKit.setButtonMood(playButton, queueSearchColor)
	elseif status == "left" then
		queueState.status, queueState.request = status, nil
		playButton.Text = tr("ИГРАТЬ")
		playButton.Interactable = true
		queuePill.Visible = false
		queuePill.Interactable = false
		UiKit.setButtonMood(playButton, queueIdleColor)
		if detail == "teleport_failed" then
			UiKit.toast(gui, tr("Не удалось подключиться к матчу. Повтори поиск."), C.Bad)
		end
	elseif status == "found" then
		local practice = detail == true
		queueState.status, queueState.request = status, nil
		playButton.Text = tr("ИГРАТЬ")
		playButton.Interactable = false
		queuePill.Text = practice and tr("ТРЕНИРОВКА 3×3") or tr("СОПЕРНИК НАЙДЕН")
		queuePill.Visible = true
		queuePill.Interactable = false
		UiKit.setButtonMood(queuePill, queueFoundColor)
		UiKit.setButtonMood(playButton, queueIdleColor)
		UiKit.toast(gui, practice and tr("Начинается тренировка 3×3") or tr("Соперник найден!"), C.Good)
	end
end

local menuItems = {
	{ tr("ГЕРОИ"), "heroes", tr("Герои и команда") },
	{ tr("РЕЗОНАНС"), "resonance", tr("Дерево резонанса") },
	{ tr("ПОРТАЛ"), "portal", tr("Портал миров") },
	{ tr("КВЕСТЫ"), "quests", tr("Квесты") },
}
local menuHolders = {playButton.Parent, practiceButton.Parent}
for i, item in menuItems do
	local button = UiKit.button(menu, item[1], UDim2.new(1, 0, 0, 52), UDim2.fromOffset(0, 108 + (i - 1) * 62), function()
		if not profile then return end
		if #profile.roster==0 then
			if item[2]=="heroes" then table.clear(starterPick) end
			if item[2]=="resonance" then
				UiKit.toast(gui,tr("Сначала выберите героев в разделе «Герои»"),C.Muted,"heroes")
				return
			end
		end
		navigate(item[2], item[3])
	end, "primary")
	button.Name = "Menu_" .. item[2]
	local tones={Color3.fromRGB(46,45,54),Color3.fromRGB(39,46,74),Color3.fromRGB(55,39,76),Color3.fromRGB(62,46,44)}
	UiKit.setButtonMood(button,tones[i])
	button:SetAttribute("MenuSymbol",item[2])
	button.Parent.Name = "MenuButton_" .. item[2]
	button:SetAttribute("ImmediateActivation", true)
	table.insert(menuHolders, button.Parent)
end

do
	local lettering = require(script.Parent:WaitForChild("MenuLettering"))
	for i,holder in menuHolders do
		local control=holder:FindFirstChildOfClass("TextButton")
		control:SetAttribute("FlowChannel",i)
		lettering(control,i>2)
	end
end

teamLabel = UiKit.label(menu, "", UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 108 + #menuItems * 62 + 4), 14, C.Muted)

local desktopLayout = {}
for _, object in {title, menu, teamLabel, profileButton.Parent, queuePill.Parent} do
	desktopLayout[object] = {object.Size, object.Position}
end
for _, holder in menuHolders do
	desktopLayout[holder] = {holder.Size, holder.Position}
end
local desktopTitleText = title.TextSize
local desktopPlayText = playButton.TextSize

local lastNarrow
local function fitLobby()
	local viewport = gui.AbsoluteSize
	if viewport.X <= 0 or viewport.Y <= 0 then return end
	local nextCompact = usesCompactLayout(viewport) or viewport.X < desktopLayout[menu][1].X.Offset + banner.Size.X.Offset + 92
	local narrow=viewport.X<Ledger.ink.ThinView
	if (compactLayout ~= nextCompact or lastNarrow~=narrow) and currentScreen and currentScreen~="resonance" and content.Visible then
		fitCloseButton()
		local screen = currentScreen
		task.defer(function()
			if currentScreen == screen and content.Visible then rerender() end
		end)
	end
	lastNarrow=narrow
	compactLayout = nextCompact
	if compactLayout then
		local margin, gap, row = compact.Margin, compact.Gap, compact.RowHeight
		local width = math.floor(math.min(compact.MaxMenuWidth, viewport.X - margin * 2))
		local centered = viewport.X <= compact.WidthThreshold
		local left = centered and math.floor((viewport.X - width) / 2) or margin
		local twoColumns = #menuHolders / 2
		local rowsHeight = twoColumns * (row + gap)
		title.Position = UDim2.fromOffset(left, compact.TitleTop)
		title.Size = UDim2.fromOffset(width, compact.TitleHeight)
		title.TextSize = compact.TitleTextSize
		menu.Position = UDim2.fromOffset(left, compact.MenuTop)
		menu.Size = UDim2.fromOffset(width, rowsHeight + compact.TeamHeight)
		teamLabel.Position = UDim2.fromOffset(0, rowsHeight)
		teamLabel.Size = UDim2.new(1, 0, 0, compact.TeamHeight)
		local colWidth = math.floor((width - gap) / 2)
		for i, holder in menuHolders do
			local col = (i - 1) % 2
			local rowIndex = math.floor((i - 1) / 2)
			holder.Position = UDim2.fromOffset(col * (colWidth + gap), rowIndex * (row + gap))
			holder.Size = UDim2.fromOffset(colWidth, row)
		end
		playButton.TextSize = compact.PlayTextSize
		profileButton.Parent.Position = UDim2.new(1, -compact.ProfileWidth - margin, 0, gap)
		profileButton.Parent.Size = UDim2.fromOffset(compact.ProfileWidth, row)
		local queueWidth = math.min(compact.QueueWidth, viewport.X - margin * 2)
		local queueLeft = math.floor((viewport.X - queueWidth) / 2)
		if not centered and viewport.Y - compact.QueueHeight - margin < compact.MenuTop + rowsHeight + compact.TeamHeight then
			queueLeft = viewport.X - margin - queueWidth
		end
		queuePill.Parent.Position = UDim2.new(0, queueLeft, 1, -compact.QueueHeight - margin)
		queuePill.Parent.Size = UDim2.fromOffset(queueWidth, compact.QueueHeight)
		updateBannerVisibility()
		return
	end

	for object, bounds in desktopLayout do
		object.Size, object.Position = bounds[1], bounds[2]
	end
	title.TextSize = desktopTitleText
	playButton.TextSize = desktopPlayText
	local cardWidth = banner.Size.X.Offset
	local menuBottom = menu.Position.Y.Offset + teamLabel.Position.Y.Offset + teamLabel.Size.Y.Offset
	local cardTop = viewport.Y - banner.Size.Y.Offset - 26
	local rightX = viewport.X - cardWidth - 28
	local menuRight = menu.Position.X.Offset + menu.Size.X.Offset
	local useRight = cardTop < menuBottom + 32 and rightX >= menuRight + 36
	local lift = useRight and weekendBanner and weekendBanner.Size.Y.Offset+8 or 0
	banner.Position = UDim2.new(0, useRight and rightX or 28, 1, -banner.Size.Y.Offset-26-lift)
	updateBannerVisibility()
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitLobby)
fitLobby()

task.spawn(function()
	Remotes = Remotes or ReplicatedStorage:WaitForChild("Remotes", 30)
	local queueStatus = Remotes and Remotes:WaitForChild("QueueStatus", 10)
	if not queueStatus then return end
	queueStatus.OnClientEvent:Connect(applyQueueStatus)
end)

task.spawn(function()
	while true do
		task.wait(0.5)
		if queueState.status == "queued" then
			local timer = formatTime(os.clock() - queueState.startedAt)
			queuePill.Text = (tr("ПОИСК СОПЕРНИКА · %s · ОТМЕНА")):format(timer)
		end
	end
end)

-- Лобби скрывается на время боя ---------------------------------------------------------------

local transitionVersion = 0
local function syncMatchMode()
	transitionVersion += 1
	local version = transitionVersion
	local inMatch = player:GetAttribute("InMatch") == true
	task.wait(Motion.delay())
	if version ~= transitionVersion then return end
	if not inMatch then applyQueueStatus("left") end
	gui.Enabled = not inMatch
	if bootGui.Parent then bootGui.Enabled = not inMatch end
	if inMatch then
		LobbyScene.setActive(false)
		setMenuBlur(false)
		setLocalCharacterHidden(true)
		showBattleArena()
	else
		battleCamera:stop()
		UltimateCamera.stop(false)
		LobbyScene.setActive(true)
		setLocalCharacterHidden(false)
		if sceneOk then
			stopLobbyCamera = LobbyScene.startCamera()
		end
		refresh()
		rerender()
		content.Visible = false
		setMenuBlur(false)
		currentScreen = nil
	end
end
player:GetAttributeChangedSignal("InMatch"):Connect(syncMatchMode)

player:GetAttributeChangedSignal("ShopReceiptRevision"):Connect(function()
	local transitionId = screenTransitionId
	refresh()
	if transitionId == screenTransitionId and content.Visible and (currentScreen == "profile" or currentScreen == "shop") then
		rerender()
	end
end)

player:GetAttributeChangedSignal("FounderPassOwned"):Connect(function()
	if content.Visible and (currentScreen == "profile" or currentScreen == "pass") then rerender() end
end)

player:GetAttributeChangedSignal("MatchArenaId"):Connect(function()
	if not gui.Enabled and player:GetAttribute("InMatch") == true then showBattleArena() end
end)
if player:GetAttribute("InMatch") == true then task.spawn(syncMatchMode) end

-- Старт всегда в лобби.
task.spawn(function()
	for _ = 1, 40 do
		refresh()
		if profile then
			break
		end
		task.wait(0.5)
	end
	if not boot.card.Parent then return end
	if not profile then
		boot.fail(tr("Не удалось получить профиль. Перезайди позже."))
		warn("[Lobby] profile did not load before startup timeout")
		return
	end
	if not sceneOk or (not stopLobbyCamera and player:GetAttribute("InMatch") ~= true) or not waitForScenery then
		boot.fail(tr("Не удалось открыть лобби. Перезайди в игру."))
		return
	end
	boot.done("Profile")
	waitForScenery()
	local settled, closed = false, false
	local seen, loaded, failed = {}, 0, 0
	local requests = AssetPreloader.sceneInstances(scene, gui)
	local lastProgress = os.clock()
	local deadline = lastProgress + Config.LobbyPreload.SceneLimit
	task.spawn(function()
		local ok, err = pcall(ContentProvider.PreloadAsync, ContentProvider, requests, function(id, status)
			if closed or seen[id] then return end
			seen[id] = true
			lastProgress = os.clock()
			if status == Enum.AssetFetchStatus.Success then
				loaded += 1
				boot.update("Materials",loaded)
			else
				failed += 1
				warn("[Lobby] scene asset:", id, status)
			end
		end)
		if not ok then
			failed += 1
			warn("[Lobby] texture preload:", err)
		end
		settled = true
	end)
	while not settled and os.clock() < deadline and os.clock() - lastProgress < Config.LobbyPreload.SceneIdle do
		task.wait()
	end
	closed = true
	if not settled then warn("[Lobby] texture preload timed out", loaded, "ready") end
	boot.done("Materials",settled and failed==0)
	-- The renderer can already show this scene while unrelated game systems
	-- fetch more assets. Observe consecutive valid viewport frames, independently
	-- of the global request queue, after our own preloads have settled.
	local render = game:GetService("RunService").RenderStepped
	local frames,limit=0,os.clock()+Config.LobbyPreload.FirstFrameLimit
	repeat
		render:Wait()
		local view=Workspace.CurrentCamera
		if view and view.ViewportSize.Y>1 and view.ViewportSize.X>1 and scene.Parent
			and (player:GetAttribute("InMatch")==true or view.CameraType==Enum.CameraType.Scriptable) then
			frames+=1
		else
			frames=0
		end
	until frames>=Config.LobbyPreload.FirstFrameSamples or os.clock()>=limit
	local visible=frames>=Config.LobbyPreload.FirstFrameSamples
	if not visible then
		-- A minimized editor can report 1×1. Keep the actual view pending
		-- until rendering resumes without hiding a playable scene.
		while frames==0 and boot.card.Parent and scene.Parent do
			render:Wait()
			local camera=Workspace.CurrentCamera
			if camera and camera.ViewportSize.X>1 and camera.ViewportSize.Y>1 then frames+=1 end
		end
	end
	boot.done("View",visible)
	scene:SetAttribute("FirstFrameReady",frames>0)
	if boot.reveal(scene) then
		scene:SetAttribute("LobbyReadyAt",time())
		bootGui:Destroy()
	end
end)
