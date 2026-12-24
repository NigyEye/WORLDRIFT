local B = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")).Block
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local C = UiKit.Colors

local PracticeGuide = {}

local steps = {
	{ id = "target", title = "Выбери цель", text = "Выбери противника в верхнем ряду. Твои герои переключат на него обычные атаки." },
	{ id = "skill", title = "Примени навык", text = "Нажми Q или E, либо кнопку навыка на карточке своего героя. Навык расходует ману." },
	{ id = "parry", title = "Стойка и блок", text = ("Удары заряжают стойку. Полная стойка сама отражает удар. После %d блоков защита пропадает на %g с."):format(B.Charges,B.BreakTime) },
	{ id = "item", title = "Купи снаряжение", text = "Открой магазин через B, выбери недорогой компонент и купи его за золото боя." },
	{ id = "done", title = "Основы освоены", text = "Доведи бой до конца. Ультимейты твоих героев доступны на Z, X и C." },
}

local touchInstructions = {
	target = "Коснись карточки врага в верхнем ряду. Твои герои переключат на него обычные атаки.",
	skill = "Выбери героя в нижнем ряду и коснись «Навык 1» или «Навык 2».",
	item = "Открой «Магазин» внизу, выбери недорогой компонент и купи его за золото боя.",
	done = "Доведи бой до конца. У каждого героя своя кнопка «Ульт» внизу.",
}

function PracticeGuide.mount(gui, mobileData)
	local position = mobileData and UDim2.new(.5, 0, 0, mobileData.GuideTop) or UDim2.new(0, 16, 1, -185)
	local anchor = mobileData and Vector2.new(.5, 0) or Vector2.new(0, 1)
	local panel = UiKit.panel(gui, UDim2.fromOffset(458, 128), position, false, 3)
	panel.Name = "PracticeGuide"
	panel.AnchorPoint = anchor
	require(script.Parent.Ledger).attach(panel,true)
	panel.ZIndex = 15
	panel.Visible = false
	UiKit.corner(panel, 14)
	local function resize()
		local width = gui.AbsoluteSize.X
		if width > 32 then
			panel.Size = UDim2.fromOffset(math.min(mobileData and mobileData.GuideWidth or 312, width - 32), 128)
		end
	end
	local resizeConnection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()

	local title = UiKit.label(panel,"",UDim2.new(1,-115,0,39),UDim2.fromOffset(15,10),15,C.Petal)
	title.Name = "GuideTitle"
	local detail = UiKit.label(panel,"",UDim2.new(1,-30,0,48),UDim2.fromOffset(15,46),13,C.Text)
	local timing = UiKit.label(panel,"",UDim2.new(1,-30,0,30),UDim2.fromOffset(15,94),12,C.Muted)
	timing.Name = "ParryHint"
	local reopen
	local enabled, collapsed, suspended = false, mobileData ~= nil, false
	local function updateVisibility()
		local visible = enabled and not suspended
		panel.Visible = visible and not collapsed
		reopen.Visible = visible and collapsed
	end
	local hide = UiKit.button(panel,"СВЕРНУТЬ",UDim2.fromOffset(84,30),UDim2.new(1,-94,0,8),function()
		collapsed = true
		updateVisibility()
	end,"quiet")
	hide.Name = "CollapseGuide"
	hide.TextSize = 11
	reopen = UiKit.button(gui,"ПОДСКАЗКА",UDim2.fromOffset(148,36),position,function()
		collapsed = false
		updateVisibility()
	end,"quiet")
	reopen.Name = "ReopenGuide"
	reopen.Parent.AnchorPoint = anchor
	reopen.ZIndex = panel.ZIndex + 2
	reopen.Visible = false

	local index = 1
	local observed = {}
	local canAct = true
	local function draw()
		local step = steps[index]
		if canAct then
			title.Text = index == #steps and step.title or ("%d/%d  %s"):format(index,#steps-1,step.title)
			detail.Text = (mobileData and touchInstructions[step.id]) or step.text
		else
			title.Text = "Твои герои выбыли"
			detail.Text = "Досмотри бой. Следующую тренировку можно начать в лобби."
		end
		timing.Text = ""
		panel:SetAttribute("Step",canAct and step.id or "spectating")
	end
	panel.Destroying:Once(function() resizeConnection:Disconnect() end)
	return {
		start=function()
			enabled = true
			collapsed, suspended = mobileData ~= nil, false
			index = 1
			canAct = true
			table.clear(observed)
			updateVisibility()
			draw()
		end,
		stop=function()
			enabled = false
			suspended = false
			updateVisibility()
		end,
		setSuspended=function(value)
			suspended = value
			updateVisibility()
		end,
		update=function(value, ownerId)
			if not enabled then return end
			local wasActive = canAct
			canAct = false
			for _, unit in value.units do
				if unit.ownerId ~= ownerId or not unit.alive then continue end
				canAct = true
				if steps[index].id == "parry" then
					timing.Text = (unit.guardBreakIn or 0) > 0 and ("Стойка разбита · %.1f с"):format(unit.guardBreakIn)
						or ("Стойка %d%%  ·  Заряды %d/%d"):format(unit.guardFocus or 0, unit.guardCharges or 0, B.Charges)
				end
				break
			end
			if canAct ~= wasActive then draw() end
		end,
		record=function(id)
			if not enabled or not canAct then return end
			-- Первое парирование после подсказки даёт время заметить её.
			if id=="parry" and steps[index].id~="parry" then return end
			observed[id]=true
			while index<#steps and observed[steps[index].id] do index+=1 end
			draw()
		end,
	}
end

return PracticeGuide
