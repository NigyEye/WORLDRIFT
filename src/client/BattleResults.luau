local Tween = game:GetService("TweenService")
local Config = require(game.ReplicatedStorage.Shared.Config)
local language = require(script.Parent:WaitForChild("WorldLanguage"))
local tr = language.text
local C = Color3.fromRGB
local returnCaptions = {
	idle = "ВЕРНУТЬСЯ В ЛОББИ",
	pending = "ВОЗВРАЩАЕМСЯ В ЛОББИ…",
	retry = "НЕ УДАЛОСЬ · ПОВТОРИТЬ",
}
local pink, gold, white = C(222,159,153), C(249,202,128), C(225,237,245)
local Kit = require(script.Parent.UiKit)
local Ledger = require(script.Parent.Ledger)
local reduced = game:GetService("GuiService")
local function box(parent,name,w,h,x,y,tint,z,radius,kind)
	local b=Instance.new(kind or "Frame")
	b.Name=name
	b.Size=UDim2.fromOffset(w,h)
	b.Position=UDim2.fromOffset(x,y)
	b.BackgroundColor3=tint
	b.BorderSizePixel=0
	b.ZIndex=z
	b.Parent=parent
	if radius then Instance.new("UICorner",b).CornerRadius=UDim.new(0,radius) end
	return b
end
local function text(parent,name,caption,y,size,tint)
	local t=box(parent,name,0,size+10,0,y,white,parent.ZIndex+1,nil,"TextLabel")
	t.Size=UDim2.new(1,0,0,size+10)
	t.BackgroundTransparency=1
	t.Text=caption
	t.TextColor3=tint
	t.Font=Enum.Font.GothamBold
	t.TextSize=size
	return t
end
return function(gui)
	local shade=box(gui,"CombatResults",0,0,0,0,C(13,10,26),25)
	shade.Size=UDim2.fromScale(1,1)
	shade.Visible=false
	shade.Active=true
	local space = (Config.TeamSize+1)*25
	local cardWidth, cardHeight, margin = 418, 308+space, 32
	local returnWidth, returnMinHeight = 366, 44
	local barTop = 292+space
	local card=box(shade,"Card",cardWidth,cardHeight,0,0,white,26,22)
	card.AnchorPoint=Vector2.new(.5,.5)
	card.Position=UDim2.fromScale(.5,.5)
	Ledger.attach(card,true)
	local scale=Instance.new("UIScale",card)
	for _,x in {59,239} do
		box(card,"Filigree",120,1,x,38,pink,27).BackgroundTransparency=.62
	end
	local crest=Ledger.seal(card,"Laurel",60,UDim2.fromOffset(179,35))
	local broken=Ledger.seal(card,"Guard",58,UDim2.fromOffset(180,35))
	local title=text(card,"ResultTitle","",60,32,white)
	local reason=text(card,"ResultDetails","",102,13,C(222,198,222))
	local function row(index,name,taken,dealt,tint)
		local line=box(card,"DamageRow"..index,366,24,26,128+index*25,C(24,18,38),27,6)
		line.BackgroundTransparency=1
		if index%2==1 then Ledger.attach(line,false) end
		local function cell(label,value,x,width,color)
			local t=text(line,label,value,0,13,color)
			t.Position=UDim2.fromOffset(x,0)
			t.Size=UDim2.fromOffset(width,24)
			t.TextTruncate=Enum.TextTruncate.AtEnd
			t.TextXAlignment=x==6 and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right
			return t
		end
		return {cell("Hero",name,6,186,tint),cell("Taken",taken,193,78,pink),cell("Dealt",dealt,275,85,gold)}
	end
	-- The generic "Получено" translation refers to a claimed reward.
	local taken = if language.english then tr("battle.results.damageTaken") else "Получено"
	row(0,tr("УРОН  ·  ХП"),taken,tr("Нанесено"),white)
	local rows={}
	for i=1,Config.TeamSize do rows[i]=row(i,"","","",white) end
	local function reward(x,name,caption,tint)
		local tile=box(card,name,177,67,x,136+space,C(29,23,44),27,13)
		Ledger.attach(tile,false)
		text(tile,"Label",tr(caption),5,12,C(199,213,218))
		return text(tile,"Amount","",25,23,tint)
	end
	local xp=reward(26,"ОПЫТ","ОПЫТ",pink)
	local coins=reward(215,"МОНЕТЫ","МОНЕТЫ АККАУНТА",gold)
	local bonus=text(card,"Bonus","",207+space,13,gold)
	local button=Kit.button(card,tr(returnCaptions.idle),UDim2.fromOffset(returnWidth,returnMinHeight),UDim2.fromOffset(26,240+space),function() end,"quiet")
	button.Name="ReturnToLobby"
	button:SetAttribute("LiquidBaseColor",C(28,85,101))
	button:SetAttribute("ImmediateActivation",true)
	button.TextColor3=white
	button.TextSize=14
	button.Visible=false
	local function setReturnState(state)
		button.Text = tr(returnCaptions[state] or returnCaptions.idle)
	end
	local bar=box(card,"TimeLeft",342,3,38,barTop,pink,27,2)
	local function fit()
		local viewport = gui.AbsoluteSize
		if viewport.X <= 0 or viewport.Y <= 0 then return end
		local widthScale = (viewport.X-margin)/cardWidth
		local fitted = 1
		if widthScale < 1 or viewport.Y-margin < cardHeight then
			-- Reserve the return target before scaling the rest of the card.
			-- One extra logical pixel absorbs rounding the button height up.
			local heightScale = (viewport.Y-margin-returnMinHeight)/(cardHeight-returnMinHeight+1)
			fitted = math.clamp(math.min(widthScale,heightScale),.1,1)
		end
		scale.Scale = fitted
		local buttonHeight = math.ceil(returnMinHeight/scale.Scale)
		local extra = buttonHeight-returnMinHeight
		card.Size = UDim2.fromOffset(cardWidth,cardHeight+extra)
		button.Size = UDim2.fromOffset(returnWidth,buttonHeight)
		bar.Position = UDim2.fromOffset(38,barTop+extra)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local countdown
	local confirmedReward, rewardState
	local function delta(amount)
		return if amount>0 then "+"..amount else tostring(amount)
	end
	local function drawReward()
		if confirmedReward then
			xp.Text,coins.Text=delta(confirmedReward.xp),delta(confirmedReward.coins)
			bonus.Text=confirmedReward.capsule and tr("+ Капсула портала") or ""
		else
			xp.Text,coins.Text="—","—"
			bonus.Text=rewardState=="pending" and tr("Награда ещё не подтверждена")
				or rewardState=="none" and tr("Без награды за матч") or ""
		end
	end
	local function reset()
		shade.Visible=false
		button.Visible=false
		setReturnState("idle")
		confirmedReward,rewardState=nil,nil
		drawReward()
		if countdown then countdown:Cancel() end
	end
	reset()
	local function show(event,arenaId)
		for i,cells in rows do
			local hero=event.heroes and event.heroes[i]
			cells[1].Text=hero and hero.name and tr(hero.name) or ""
			cells[1].TextColor3=hero and hero.owned and C(145,234,228) or white
			cells[2].Text=hero and tostring(hero.taken) or ""
			cells[3].Text=hero and tostring(hero.dealt) or ""
		end
		local draw=event.winner==nil
		local won=not draw and event.winner==event.playerTeam
		crest.Visible=won
		broken.Visible=not won
		title.Text=tr(draw and "НИЧЬЯ" or won and "ПОБЕДА" or "ПОРАЖЕНИЕ")
		title.TextColor3=draw and white or won and gold or pink
		local elapsed=math.floor(event.elapsed or 0)
		local cause=event.reason=="disconnect" and "Игрок покинул матч" or event.reason=="idle" and "Бездействие" or "Время боя"
		reason.Text=("%s   ·   %02d:%02d"):format(tr(cause),math.floor(elapsed/60),elapsed%60)
		-- An explicit finish reason skips production rewards. A normal result
		-- waits for MatchReward; the separate event may also arrive first.
		rewardState=event.reason and "none" or "pending"
		drawReward()
		local arena=arenaId and workspace:FindFirstChild("CombatArena_"..arenaId)
		if arena then
			for _,v in arena:GetDescendants() do
				if v.Name=="UnitNameplate" and v:IsA("BillboardGui") then v.Enabled=false end
			end
		end
		shade.BackgroundTransparency=1
		shade.Visible=true
		setReturnState("idle")
		button.Visible=true
		card.Position=UDim2.new(.5,0,.5,reduced.ReducedMotionEnabled and 0 or 18)
		local ease=TweenInfo.new(.24,Enum.EasingStyle.Quart,Enum.EasingDirection.Out)
		Tween:Create(shade,ease,{BackgroundTransparency=.42}):Play()
		Tween:Create(card,ease,{Position=UDim2.fromScale(.5,.5)}):Play()
		bar.Size=UDim2.fromOffset(342,3)
		countdown=Tween:Create(bar,TweenInfo.new(Config.ResultsSeconds,Enum.EasingStyle.Linear),{Size=UDim2.fromOffset(0,3)})
		countdown:Play()
	end
	local function grant(r)
		confirmedReward=r
		drawReward()
	end
	return {button=button,show=show,reset=reset,grant=grant,setReturnState=setReturnState}
end
