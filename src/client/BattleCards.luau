-- Портреты строятся один раз из головы и её украшений, без копии аниматора.
local RS = game:GetService("ReplicatedStorage")
local HealthData = require(RS.Shared.HeroHealthData)
local D = HealthData.Cards
local G = HealthData.Guard
local B = require(RS.Shared.Config).Block
local Cards = {}
local C = Color3.fromRGB
local theme = {
	width = D.Width, portraitMin = D.PortraitMin, portrait = D.Portrait,
	ally = C(122,225,222), target = C(255,195,102),
	casting = C(37,111,113), skill = C(46,68,87), faded = C(192,190,214),
	hp = C(103,173,186), mana = C(84,186,255),
}
Cards.theme = theme

local function portrait(view, heroId, ally)
	local library = RS:FindFirstChild("ImportedHeroRigs") or RS:WaitForChild("ImportedHeroRigs",15)
	local rig = library and (library:FindFirstChild(heroId) or library:WaitForChild(heroId,15))
	if not rig or not view.Parent then return end
	local head = rig:FindFirstChild("Head")
	if not head then return end
	for _,part in rig:GetChildren() do
		if not part:IsA("BasePart") then continue end
		local weld = part:FindFirstChildOfClass("Weld") or part:FindFirstChildOfClass("WeldConstraint")
		if part ~= head and not (weld and weld.Part0 == head) then continue end
		local copy = part:Clone()
		copy:ClearAllChildren()
		copy.Anchored = true
		copy.CFrame = head.CFrame:ToObjectSpace(part.CFrame)
		copy.Parent = view
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(Vector3.new(ally and .91 or -.91,.38,-3.53),Vector3.new(0,.1,0))
	camera.Parent = view
	view.CurrentCamera = camera
end

Cards.renderHead=portrait

function Cards.mount(e, heroId)
	local view = Instance.new("ViewportFrame")
	view.Name = "Portrait"
	view.BackgroundColor3 = e.ally and C(30,48,62) or C(54,44,48)
	view.BorderSizePixel = 0
	view.Size = UDim2.fromOffset(theme.portrait,theme.portrait)
	view.Position = UDim2.fromOffset(8,6)
	view.Ambient = C(186,174,197)
	view.LightColor = C(255,239,222)
	view.LightDirection = Vector3.new(.45,-.66,1)
	view.Active = false
	view.Parent = e.frame
	Instance.new("UICorner",view).CornerRadius = UDim.new(0,10)
	e.portrait = view
	e.name.TextSize = 14
	e.name.Name = "HeroName"
	e.info.TextSize = 11
	e.info.TextColor3 = C(255,216,139)
	e.info.TextXAlignment = Enum.TextXAlignment.Right
	e.info.Position = UDim2.new(1,-94,0,52)
	e.info.Size = UDim2.fromOffset(85,16)
	e.status.Position = UDim2.fromOffset(9,52)
	e.status.Size = UDim2.new(1,-105,0,16)
	e.status.TextSize = 11
	task.defer(portrait,view,heroId,e.ally)
end

function Cards.layout(e,width)
	local show = width >= theme.portraitMin
	e.portrait.Visible = show
	local x = show and theme.portrait+18 or 9
	e.name.Position = UDim2.fromOffset(x,4)
	e.name.Size = UDim2.new(1,-x-9-(e.slot and 0 or G.MobileWidth),0,19)
	e.name.TextScaled = true
	if not e.name:FindFirstChildOfClass("UITextSizeConstraint") then Instance.new("UITextSizeConstraint",e.name).MaxTextSize = 14 end
	for i,bar in {e.hp,e.mana} do
		local value = i==1 and e.hpValue or e.manaValue
		local y = i==1 and D.LifeY or D.ManaY
		local h = i==1 and D.LifeHeight or D.ManaHeight
		local digits = width < D.PortraitMin and D.CompactDigits or D.ValueWidth
		bar.Parent.Position = UDim2.fromOffset(x,y)
		bar.Parent.Size = UDim2.new(1,-x-digits-15,0,h)
		value.TextSize = 11
		value.Size = UDim2.fromOffset(digits,14)
		value.Position = UDim2.new(1,-9,0,y+h/2)
		value.TextColor3 = i==1 and C(255,204,217) or C(175,223,255)
	end
end

-- Плашка стойки не принимает ввод. Три ромба хранят заряды, тонкая
-- шкала под ними показывает, как близко следующее парирование.
function Cards.mountGuard(e, small)
	local wrap = Instance.new("Frame")
	wrap.Name = "Stance"
	wrap.BackgroundTransparency = 1
	wrap.Parent = e.frame
	local size = (small or not e.slot) and G.SmallPip or G.PipSize
	local loose = (size + G.Gap)*B.Charges
	if small or not e.slot then
		wrap.AnchorPoint = Vector2.new(1,0)
		wrap.Position = UDim2.new(1,-5,0,small and 36 or 6)
		wrap.Size = UDim2.fromOffset(G.MobileWidth,13)
		if small then e.status.Size = UDim2.new(1,-G.MobileWidth-12,0,12)
		end
	else
		wrap.Position = UDim2.fromOffset(10,D.UltY)
		wrap.Size = UDim2.new(.5,-16,0,D.UltHeight)
	end
	local compact = small or not e.slot
	local caption = Instance.new("TextLabel")
	caption.Name = "State"
	caption.BackgroundTransparency = 1
	caption.Font = Enum.Font.GothamBold
	caption.TextSize = compact and 10 or 11
	caption.Text = ""
	caption.TextXAlignment = compact and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
	caption.Position = UDim2.fromOffset(0,0)
	caption.Size = UDim2.new(1,compact and 0 or -loose,1,-3)
	caption.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = caption.TextSize
	limit.Parent = caption
	caption.Parent = wrap
	local track = Instance.new("Frame")
	track.Name = "Focus"
	track.BorderSizePixel = 0
	track.BackgroundColor3 = G.Empty
	track.Size = UDim2.new(1,0,0,compact and 1 or 2)
	track.Position = UDim2.new(0,0,1,-2)
	track.Parent = wrap
	local light = track:Clone()
	light.Name = "Glow"
	light.Position = UDim2.fromOffset(0,0)
	light.Parent = track
	local pips = {}
	for i = 1,B.Charges do
		local pip = Instance.new("Frame")
		pip.Name = "Gem"..i
		pip.AnchorPoint = Vector2.new(.5,.5)
		pip.Size = UDim2.fromOffset(size,size)
		pip.Position = UDim2.new(1,-(B.Charges-i+.5)*(size+G.Gap),.5,-2)
		pip.BorderSizePixel = 0
		pip.Rotation = 45
		pip.BackgroundColor3 = G.Empty
		local bevel = Instance.new("UIGradient")
		bevel.Color = ColorSequence.new(Color3.new(1,1,1),C(96,170,193))
		bevel.Rotation = 45
		bevel.Parent = pip
		pip.Parent = wrap
		pips[i] = pip
	end
	e.guard = {wrap=wrap, light=light, pips=pips, caption=caption, compact=compact}
end

function Cards.stance(e,u)
	local guard=e.guard
	if not guard then return end
	guard.wrap.Visible = u.alive
	if not u.alive then return end
	local remaining = u.guardBreakIn or 0
	local charges = u.guardCharges or B.Charges
	local breaking = remaining > 0
	local color = breaking and G.Broken or charges == 1 and G.Strain or G.Sky
	for i,pip in guard.pips do
		pip.Visible = not (breaking and guard.compact)
		pip.BackgroundColor3 = i <= charges and color or G.Empty
	end
	local t = breaking and 1 - remaining / B.BreakTime or (u.guardFocus or 0) / 100
	guard.light.Size = UDim2.fromScale(math.clamp(t,0,1),1)
	guard.light.BackgroundColor3 = color
	guard.caption.TextColor3 = color
	guard.caption.Text = breaking and ((guard.compact and "%d с" or "Пробит · %d с"):format(math.ceil(remaining)))
		or (guard.compact and "" or "Стойка")
end

-- A living fighter can have a fraction of one point after mitigation.
-- Never turn that fraction into zero or round it up to a spendable point.
function Cards.resource(value, maximum)
	if value > 0 and value < 1 then return ("<1/%d"):format(maximum) end
	return ("%d/%d"):format(value, maximum)
end

function Cards.shieldLabel(value)
	if value > 0 and value < 1 then return "Щит <1" end
	return ("Щит %d"):format(value)
end

function Cards.update(e,u,selected,targeted)
	local accent = targeted and theme.target or selected and theme.ally or theme.faded
	e.name.TextColor3 = accent
	e.portrait.ImageTransparency = u.alive and 0 or .68
	e.info.Text = u.alive and ("Золото  %d"):format(u.gold) or ""
	local state = e.status.Text
	local role = targeted and "ЦЕЛЬ" or selected and "ВЫБРАН" or u.ownerId==0 and "БОТ" or ""
	if u.shield>0 then state = Cards.shieldLabel(u.shield) .. (state~="" and " · "..state or "") end
	if state=="" then state = role end
	e.status.Text = u.alive and state or "ВЫБЫЛ"
	e.status.TextColor3 = state==role and accent or theme.target
	if e.frame.Size.X.Offset < D.PortraitMin and u.alive then
		e.hpValue.Text = Cards.resource(u.hp,u.maxHp)
		e.manaValue.Text = Cards.resource(u.mana,u.maxMana)
	end
end
return Cards
