local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local shared = game:GetService("ReplicatedStorage").Shared
local heroes = require(shared:WaitForChild("HeroData"))
local config = require(shared:WaitForChild("ProgressionConfig"))
local kit = require(script.Parent:WaitForChild("UiKit"))
local buttons = require(script.Parent:WaitForChild("HallButtons"))
local D = require(script.Parent:WaitForChild("TeamPresetsData"))
local C = kit.Colors
local ledger=require(script.Parent:WaitForChild("Ledger"))
local faces=require(script.Parent:WaitForChild("BattleCards")).renderHead
local TeamPresetsUI = {}

local function names(ids)
	local list = {}
	for _, id in ids do
		table.insert(list, heroes[id] and tr(heroes[id].name) or tr("Недоступен"))
	end
	return table.concat(list, "  ·  ")
end

function TeamPresetsUI.mount(journal, detail, profile, invoke, after)
	local close = journal:FindFirstChild("CloseJournal",true)
	close.Parent.Size = D.CloseSize
	close.Parent.Position = D.ClosePosition
	close.TextSize = D.Small
	local page = Instance.new("ScrollingFrame")
	page.Name = "SavedTeams"
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.Size, page.Position = detail.Size, detail.Position
	page.ScrollBarThickness = detail.ScrollBarThickness
	page.ScrollingDirection = Enum.ScrollingDirection.Y
	page.Visible = false
	page.Parent = journal
	local busy, pending = false, nil
	local toggle
	local function cancel()
		if pending then
			pending.button.Text = pending.caption
			pending = nil
		end
	end
	local function show(visible)
		cancel()
		detail.Visible = not visible
		page.Visible = visible
		toggle.Text = visible and tr("К ГЕРОЮ") or tr("СОСТАВЫ")
	end
	toggle = buttons.water(journal,tr("СОСТАВЫ"),D.CloseSize,D.PagePosition,function()
		show(not page.Visible)
	end)
	toggle.Name = "OpenTeamPresets"
	toggle.TextSize = D.Small
	close.Activated:Connect(function() show(false) end)
	local function change(action, slot)
		if busy then return end
		cancel()
		busy = true
		local ok, reason = invoke("TeamPreset",action,slot)
		if journal.Parent then
			after(ok, reason, action == "save" and tr("Состав сохранён") or tr("Команда выбрана"))
		end
		busy = false
	end
	local hasTeam = #profile.team > 0
	kit.label(page,tr("Текущая команда"),UDim2.new(1,-D.Width,0,D.TitleHeight),UDim2.new(),D.Title,C.Gold)
	kit.label(page,hasTeam and names(profile.team) or tr("Добавьте героя в команду, чтобы сохранить состав."),
		UDim2.new(1,-D.Width,0,D.NamesHeight),UDim2.fromOffset(0,D.TitleHeight),D.Caption,C.Text)
	local y = D.TitleHeight + D.NamesHeight
	local rowHeight = D.TitleHeight + D.NamesHeight + D.ActionHeight + D.Inset * 2
	for slot = 1,config.TeamPresetCount do
		local saved = (profile.teamPresets or {})[tostring(slot)] or {}
		local occupied = #saved > 0
		local available = #saved <= profile.slots
		for _,id in saved do
			if not table.find(profile.roster,id) then available = false end
		end
		local row = kit.frame(page,UDim2.new(1,-D.Width,0,rowHeight),UDim2.fromOffset(0,y),C.Ink,1)
		row.Name = "TeamPreset"..slot
		row:SetAttribute("Saved",occupied)
		ledger.attach(row,false,false,occupied and D.Stored or D.Empty)
		for i,id in saved do
			local view=Instance.new("ViewportFrame")
			view.Name="Hero_"..id
			view.Size=UDim2.fromOffset(D.Portrait,D.Portrait)
			view.Position=UDim2.new(1,-D.Inset-(D.Portrait+D.PortraitGap)*(#saved-i+1),0,1)
			view.BackgroundTransparency=1
			view.LightDirection=Vector3.new(.45,-.66,1)
			view.Ambient=C.Muted
			view.Parent=row
			task.defer(faces,view,id,true)
		end
		local heading = tr("Состав ")..slot
		if not available then heading ..= tr("  ·  Недоступен") end
		kit.label(row,heading,UDim2.new(1,-D.Inset*2-#saved*(D.Portrait+D.PortraitGap),0,D.TitleHeight),
			UDim2.fromOffset(D.Inset,D.Inset),available and D.Caption or D.Small,occupied and C.Gold or C.Muted)
		kit.label(row,occupied and names(saved) or tr("Свободная ячейка"),UDim2.new(1,-D.Inset*2,0,D.NamesHeight),
			UDim2.fromOffset(D.Inset,D.Inset+D.TitleHeight),D.Body,C.Text)
		local canApply = occupied and available
		local size = UDim2.new(.5,-D.Inset-D.Gap/2,0,D.ActionHeight)
		local wide = UDim2.new(1,-D.Inset*2,0,D.ActionHeight)
		local top = rowHeight - D.Inset - D.ActionHeight
		if hasTeam then
			local caption = occupied and tr("Заменить") or tr("Сохранить")
			local save
			save = buttons.water(row,caption,canApply and size or wide,UDim2.fromOffset(D.Inset,top),function()
				if busy then return end
				if not occupied or (pending and pending.button == save) then
					change("save",slot)
					return
				end
				cancel()
				local ticket = {button=save,caption=caption}
				pending = ticket
				save.Text = tr("Подтвердить")
				task.delay(D.ConfirmSeconds,function()
					if pending == ticket and save.Parent then cancel() end
				end)
			end,"quiet")
			save.Name = "SaveTeam"..slot
			save.TextSize = D.Small
		end
		if canApply then
			local pos = hasTeam and UDim2.new(.5,D.Gap/2,0,top) or UDim2.fromOffset(D.Inset,top)
			local apply = buttons.water(row,tr("Выбрать"),hasTeam and size or wide,pos,function()
				change("apply",slot)
			end)
			apply.Name = "ApplyTeam"..slot
			apply.TextSize = D.Small
		end
		y += rowHeight + D.Gap
	end
	page.CanvasSize = UDim2.fromOffset(0,y)
end

return TeamPresetsUI
