local GuiService=game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local LiquidSkin = require(script.Parent:WaitForChild("LiquidSkin"))
local LiquidPointerData = require(script.Parent:WaitForChild("LiquidPointerData"))

local Motifs = require(script.Parent:WaitForChild("LiquidMotifs"))
local UiKit = {}

UiKit.Colors = {
	Gold = Color3.fromRGB(238, 194, 213),
	Crimson = Color3.fromRGB(158, 91, 126),
	CrimsonBright = Color3.fromRGB(203, 130, 165),
	Ink = Color3.fromRGB(23, 18, 34),
	InkLight = Color3.fromRGB(66, 45, 72),
	Moon = Color3.fromRGB(200, 214, 255),
	Petal = Color3.fromRGB(255, 174, 211),
	Text = Color3.fromRGB(235, 230, 245),
	Muted = Color3.fromRGB(150, 145, 170),
	Good = Color3.fromRGB(110, 200, 140),
	Bad = Color3.fromRGB(220, 90, 90),
}
local C = UiKit.Colors
-- ScreenGui uses Global ZIndex ordering. A transparent intermediary Frame does
-- not lift its children above an ancestor panel, so inspect the full chain.
local function abovePanel(parent, offset)
	local layer = 0
	local node = parent
	while node do
		if node:IsA("GuiObject") then layer = math.max(layer, node.ZIndex) end
		if node:IsA("LayerCollector") then break end
		node = node.Parent
	end
	return layer + offset
end
local LIQUID_BODY_FRAMES = {
	Wide = {
		"rbxassetid://132711587890885", "rbxassetid://88925541748556",
		"rbxassetid://133403445779604", "rbxassetid://89229211878998",
		"rbxassetid://103630633634186", "rbxassetid://103314938786922",
		"rbxassetid://92605893810394", "rbxassetid://139804270455318",
		"rbxassetid://77912441857549", "rbxassetid://131024114481355",
		"rbxassetid://97342634106549", "rbxassetid://105236184117371",
		"rbxassetid://99260369262486", "rbxassetid://116397589391962",
		"rbxassetid://80083427014364", "rbxassetid://133837419596979",
		"rbxassetid://79634276855652", "rbxassetid://73745900389791",
		"rbxassetid://138288850815154", "rbxassetid://125975520936141",
		"rbxassetid://125730938237156", "rbxassetid://133572730631627",
		"rbxassetid://113771900100542", "rbxassetid://127337546667759",
		"rbxassetid://113535181269289", "rbxassetid://76151709282838",
		"rbxassetid://94810352378661", "rbxassetid://121640360028233",
		"rbxassetid://102800719547436", "rbxassetid://126656546137188",
		"rbxassetid://110620582098702", "rbxassetid://110184848632409",
	},
	Card = {
		"rbxassetid://76443397722948", "rbxassetid://117413344590696",
		"rbxassetid://125905542482752", "rbxassetid://70991480137216",
		"rbxassetid://129863393605751", "rbxassetid://123398181733199",
		"rbxassetid://122405398508417", "rbxassetid://103465662810733",
		"rbxassetid://89583752293764", "rbxassetid://104842894571969",
		"rbxassetid://87446256900679", "rbxassetid://135374057927297",
		"rbxassetid://109377918400465", "rbxassetid://83224249964894",
		"rbxassetid://105989624081578", "rbxassetid://121849039027433",
		"rbxassetid://134203974952333", "rbxassetid://133783201306590",
		"rbxassetid://83864058998027", "rbxassetid://79050763078688",
		"rbxassetid://110644950364576", "rbxassetid://113212430224636",
		"rbxassetid://121324300520031", "rbxassetid://138903605305354",
		"rbxassetid://107027479325751", "rbxassetid://73670065345458",
		"rbxassetid://133896465847129", "rbxassetid://129771893478301",
		"rbxassetid://123675611960848", "rbxassetid://122809746939374",
		"rbxassetid://82346522105643", "rbxassetid://136552620541358",
	},
	Square = {
		"rbxassetid://113300421902082", "rbxassetid://103456462308395",
		"rbxassetid://74708290662575", "rbxassetid://90548834836261",
		"rbxassetid://76033744005869", "rbxassetid://129474664935340",
		"rbxassetid://87405932140404", "rbxassetid://130640843905183",
		"rbxassetid://92542396961623", "rbxassetid://117700379276597",
		"rbxassetid://120071421330578", "rbxassetid://81376184985241",
		"rbxassetid://71938761648794", "rbxassetid://123758243247603",
		"rbxassetid://111251847470104", "rbxassetid://133635063420768",
		"rbxassetid://87989828581435", "rbxassetid://71154832613046",
		"rbxassetid://85357679785659", "rbxassetid://86481624097928",
		"rbxassetid://98858166170867", "rbxassetid://121806317260601",
		"rbxassetid://78534990956810", "rbxassetid://95026804639805",
		"rbxassetid://85711124520455", "rbxassetid://125434786558376",
		"rbxassetid://117004546671744", "rbxassetid://98591990143132",
		"rbxassetid://137670950021403", "rbxassetid://72783605628380",
		"rbxassetid://77218291401498", "rbxassetid://139635672161880",
	},
}
local BUTTON_ANIMATION_FPS = 8

local animatedButtons = {}
local animationLoopRunning = false
local loadedFrames = {}
local localTextures = {}

function UiKit.prepareLiquidAssets()
	localTextures = LiquidSkin.prepare()
	local fallback = {}
	for name, frames in LIQUID_BODY_FRAMES do
		if not localTextures[name] then
			for _, id in frames do table.insert(fallback,id) end
		end
	end
	return fallback
end

function UiKit.configureLiquidAssets(successes)
	-- An incomplete sequence makes the edge jump. Hold one valid silhouette
	-- until the whole sequence can be used, or draw a glass surface in code.
	for name, sequence in LIQUID_BODY_FRAMES do
		local first, count = nil, 0
		for _, id in sequence do
			if successes[id] then first = first or id; count += 1 end
		end
		loadedFrames[name] = count == #sequence and sequence or (first and {first} or {})
	end
end

local function buttonVisible(button)
	local node=button
	while node do
		if node:IsA("GuiObject") and not node.Visible then return false end
		if node:IsA("ScreenGui") then return node.Enabled end
		node=node.Parent
	end
	return false
end

local function startButtonAnimationLoop()
	if animationLoopRunning then return end
	animationLoopRunning = true
	task.spawn(function()
		while #animatedButtons > 0 do
			local now = os.clock()
			local active={}
			local pointer, guiInset = LiquidSkin.pointerPosition()
			local motifTick = Motifs.begin(now,pointer,guiInset)
			local nearest, nearestInset, nearestDistance
			if pointer then
				for _, entry in animatedButtons do
					local button = entry.button
					local gui = button:FindFirstAncestorWhichIsA("ScreenGui")
					local size = button.AbsoluteSize
					if not entry.notice and not button:GetAttribute("FixedHover") and not button:GetAttribute("HeroSurface")
						and gui and button.Interactable and size.X > 0 and size.Y > 0 and buttonVisible(button) then
						local offset = pointer - guiInset - button.AbsolutePosition
						local distance = Vector2.new(math.max(0, -offset.X, offset.X - size.X),
							math.max(0, -offset.Y, offset.Y - size.Y)).Magnitude
						if distance < LiquidPointerData.Reach and (not nearestDistance or distance < nearestDistance
							or (distance == nearestDistance and button.ZIndex > nearest.button.ZIndex)) then
							nearest, nearestInset, nearestDistance = entry, guiInset, distance
						end
					end
				end
			end
			LiquidSkin.beginPointer(nearest and nearest.button,nearestInset,now)
			for index = #animatedButtons, 1, -1 do
				local entry = animatedButtons[index]
				if not entry.button.Parent or not entry.edge.Parent then
					table.remove(animatedButtons, index)
					continue
				end
				if entry.notice then
					if not buttonVisible(entry.button) then
						entry.started=nil
						continue
					end
					entry.started=entry.started or now
					entry.notice(now-entry.started,GuiService.ReducedMotionEnabled)
				end
				if entry.button:GetAttribute("HeroSurface") then continue end
				if not buttonVisible(entry.button) then continue end
				if entry.float then
					local phase=now*LiquidPointerData.TextSpeed+entry.phase
					local still=GuiService.ReducedMotionEnabled
					if entry.button:GetAttribute("WaveLetters") then
						if entry.float.PaddingTop.Offset~=0 then
							entry.float.PaddingTop=UDim.new()
							entry.float.PaddingBottom=UDim.new()
						end
					else
					local lift=still and 0 or math.round(math.sin(phase)*LiquidPointerData.TextBob*(entry.quiet and LiquidPointerData.QuietScale or 1))
					entry.float.PaddingTop=UDim.new(0,lift)
					entry.float.PaddingBottom=UDim.new(0,-lift)
					entry.tide.Offset=Vector2.new(0,still and 0 or .095*math.sin(phase*1.53))
					entry.tide.Rotation=still and 90 or 90+math.sin(phase)*6
					end
				end
				local size = entry.button.AbsoluteSize
				local ratio = size.Y > 0 and size.X / size.Y or 4
				local style = entry.style or (ratio > 5.2 and localTextures.Slot and "Slot" or ratio > 2.4 and "Wide" or ratio > 1.25 and "Card" or "Square")
				local variant=entry.phase%3+1
				local variants=localTextures[style]
				local texture=variants and variants[variant]
				if texture then
					texture=LiquidSkin.choose(entry.button,entry.body,variants,texture,active)
				end
				local frames = loadedFrames[style]
				local source = entry.button:GetAttribute("LiquidBaseColor") or entry.button.BackgroundColor3
				local color = source:Lerp(LiquidPointerData.Depth,LiquidPointerData.DepthMix)
				local impulse=entry.button:GetAttribute("WaterImpulse")
				if impulse then
					local age=now-impulse
					if age<.35 then color=color:Lerp(LiquidPointerData.Flash,.16*(1-age/.35)^2)
					else entry.button:SetAttribute("WaterImpulse",nil) end
				end
				local frame = not texture and frames and #frames > 0 and math.floor(now * BUTTON_ANIMATION_FPS + entry.phase) % #frames or nil
				if entry.texture ~= texture or entry.frames ~= frames or entry.frame ~= frame then
					entry.texture, entry.frames, entry.frame = texture, frames, frame
					if texture then
						LiquidSkin.fit(entry.edge,texture)
						entry.edge.ImageContent=texture.content
						entry.edge.ImageRectOffset=texture.offset
						entry.edge.ImageRectSize=texture.size
					else
						LiquidSkin.fit(entry.edge,nil)
						entry.edge.ImageRectOffset=Vector2.zero
						entry.edge.ImageRectSize=Vector2.zero
						entry.edge.Image = frame and frames[frame + 1] or ""
					end
					entry.edge.Visible = texture ~= nil or frame ~= nil
				end
				color = Motifs.draw(entry,size,motifTick,color)
				entry.edge.ImageColor3 = texture and LiquidSkin.tint(color) or color
				entry.body.BackgroundColor3 = color
				entry.body.BackgroundTransparency = (texture or frame) and 1 or (entry.button:GetAttribute("LiquidHover") and .14 or .3)
			end
			LiquidSkin.setActiveKeys(active)
			task.wait(1 / LiquidPointerData.HitTestHz)
		end
		LiquidSkin.setActiveKeys({})
		animationLoopRunning = false
		if #animatedButtons > 0 then startButtonAnimationLoop() end
	end)
end


function UiKit.liquidNotice(card,edge,style,update)
	table.insert(animatedButtons,{button=card,body=card,edge=edge,phase=1,style=style,notice=update})
	startButtonAnimationLoop()
end

function UiKit.setButtonMood(button, color)
	if not button then return end
	button:SetAttribute("LiquidBaseColor", color)
	TweenService:Create(button, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
		BackgroundColor3 = color,
		TextColor3 = color == C.Good and Color3.fromRGB(230, 255, 238) or C.Text,
	}):Play()
	local body = button.Parent and button.Parent:FindFirstChild("LiquidBody")
	local edge = body and body:FindFirstChild("OnePieceLiquidBody")
	if edge then
		local ink=color:Lerp(LiquidPointerData.Depth,LiquidPointerData.DepthMix)
		body.BackgroundColor3=ink
		edge.ImageColor3=LiquidSkin.tint(ink)
		edge.ImageTransparency=.025
	end
end

function UiKit.corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 4)
	c.Parent = parent
	return c
end

function UiKit.stroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color or C.Gold
	s.Thickness = thickness or 1.5
	s.Parent = parent
	return s
end

function UiKit.frame(parent, size, pos, color, transparency)
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos or UDim2.new()
	f.BackgroundColor3 = color or C.Ink
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

function UiKit.label(parent, text, size, pos, textSize, color, align)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos or UDim2.new()
	l.Text = text
	l.TextSize = textSize or 16
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = color or C.Text
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.TextWrapped = true
	l.TextStrokeColor3 = C.Ink
	l.TextStrokeTransparency = 0.76
	l.ZIndex = abovePanel(parent, 1)
	l.Parent = parent
	return l
end

-- Одна метка системного фокуса для меню и боевого интерфейса.
function UiKit.installFocus(playerGui)
	local root = Instance.new("Frame")
	root.Name = "TideFocus"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1,1)
	root.Selectable = false
	root.Active = false
	local function mark(size, position, color, angle)
		local part = Instance.new("Frame")
		part.Size,part.Position = size,position
		part.AnchorPoint = Vector2.new(.5,.5)
		part.BackgroundColor3,part.Rotation = color,angle
		part.BorderSizePixel = 0
		part.Parent = root
		return part
	end
	local light = LiquidPointerData.FlowLight or C.Text
	local mist = LiquidPointerData.FlowTint or light
	local bar = mark(UDim2.new(.82,0,0,2),UDim2.fromScale(.5,.91),light,0)
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.36,.03),
		NumberSequenceKeypoint.new(.64,.03),NumberSequenceKeypoint.new(1,1),
	})
	fade.Color = ColorSequence.new(mist,light)
	fade.Parent = bar
	for _,x in {0,1} do
		mark(UDim2.fromOffset(9,9),UDim2.fromScale(x,.5),UiKit.Colors.Ink,45)
		mark(UDim2.fromOffset(6,6),UDim2.fromScale(x,.5),mist,45)
	end
	mark(UDim2.fromOffset(6,6),UDim2.fromScale(.5,.91),light,45)
	-- Стандартная метка Roblox не отрисовывает дочерние фигуры. Рисуем их
	-- поверх того же экрана вне UIListLayout и двигаем вслед за выбранной кнопкой.
	local empty = Instance.new("Frame")
	empty.BackgroundTransparency = 1
	empty.Name = "FocusMask"
	playerGui.SelectionImageObject = empty
	local template = root:Clone()
	local listeners = {}
	local function follow()
		for _, listener in listeners do listener:Disconnect() end
		table.clear(listeners)
		if root.Parent then root.Parent = nil end
		local target = GuiService.SelectedObject
		if not target or not target:IsDescendantOf(playerGui) then return end
		local screen = target:FindFirstAncestorWhichIsA("ScreenGui")
		if not screen then return end
		local function place()
			local pos = target.AbsolutePosition - screen.AbsolutePosition
			local size = target.AbsoluteSize
			root.Position = UDim2.fromOffset(pos.X,pos.Y)
			root.Size = UDim2.fromOffset(size.X,size.Y)
			root.Visible = buttonVisible(target)
		end
		root.ZIndex = target.ZIndex + 2
		for _, part in root:GetChildren() do part.ZIndex = root.ZIndex end
		root.Parent = screen
		table.insert(listeners,screen.Destroying:Once(function()
			root=template:Clone()
		end))
		place()
		local ancestor = target.Parent
		while ancestor and ancestor:IsA("GuiObject") do
			table.insert(listeners,ancestor:GetPropertyChangedSignal("Visible"):Connect(place))
			ancestor = ancestor.Parent
		end
		for _, prop in {"AbsolutePosition","AbsoluteSize","Visible"} do
			table.insert(listeners,target:GetPropertyChangedSignal(prop):Connect(place))
		end
		table.insert(listeners,screen:GetPropertyChangedSignal("AbsolutePosition"):Connect(place))
	end
	-- При смене устройства касание забирает управление до вызова Activated.
	game:GetService("UserInputService").InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then return end
		local target = GuiService.SelectedObject
		if target and target:IsDescendantOf(playerGui) then GuiService.SelectedObject = nil end
	end)
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(follow)
	follow()
end

-- Glass button whose entire silhouette moves as one continuous water-like body.
function UiKit.button(parent, text, size, pos, onClick, style)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos or UDim2.new()
	b.Text = text
	b.TextSize = 15
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = C.Text
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	-- Leave one layer for the moving glass face below the hit target/text,
	-- while keeping both above the enclosing modal background.
	b.ZIndex = abovePanel(parent, 2)
	local isAction = style == "action"
	local isPrimary = style == "primary" or isAction
	local isQuiet = style == "quiet"
	local base = isPrimary and Color3.fromRGB(126, 75, 106) or Color3.fromRGB(103, 66, 99)
	if isAction then base = Color3.fromRGB(145, 83, 116) end
	b.BackgroundColor3 = base
	b:SetAttribute("LiquidBaseColor", base)
	-- The image below is the only button face. Keep the Roblox button itself fully
	-- transparent so it cannot add a second smooth rectangle over the liquid shape.
	b.BackgroundTransparency = 1
	-- Keep the button and its liquid outline on one hue, with no gradient bands.
	-- Keep the selection stroke available to the picker, but nearly invisible in
	-- idle state so it cannot read as a second outline around the moving skin.
	local faceStroke = UiKit.stroke(b, base, 1)
	faceStroke.Transparency = 1

	-- The holder keeps the background lip and clickable face together inside
	-- UIListLayout containers as one layout item.
	local holder = Instance.new("Frame")
	holder.Name = "LiquidButton"
	holder.Size = size
	holder.Position = pos or UDim2.new()
	holder.AnchorPoint = b.AnchorPoint
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.ZIndex = b.ZIndex
	holder.Parent = parent
	b.Size = UDim2.fromScale(1, 1)
	b.Position = UDim2.new()

	-- One moving silhouette is the whole button body, not an outline placed beside it.
	local liquidLip = Instance.new("Frame")
	liquidLip.Name = "LiquidBody"
	liquidLip.BackgroundColor3 = base:Lerp(LiquidPointerData.Depth,LiquidPointerData.DepthMix)
	liquidLip.BackgroundTransparency = 1
	liquidLip.BorderSizePixel = 0
	liquidLip.Size = UDim2.fromScale(1, 1)
	liquidLip.Position = UDim2.new()
	liquidLip.AnchorPoint = b.AnchorPoint
	liquidLip.ClipsDescendants = false
	liquidLip.ZIndex = math.max(0, b.ZIndex - 1)
	liquidLip.Parent = holder
	local edge = Instance.new("ImageLabel")
	edge.Name = "OnePieceLiquidBody"
	edge.BackgroundTransparency = 1
	edge.BorderSizePixel = 0
	edge.Size = UDim2.fromScale(1, 1)
	edge.Position = UDim2.new()
	edge.Image = ""
	edge.Visible = false
	edge.ImageColor3 = base:Lerp(LiquidPointerData.Depth,LiquidPointerData.DepthMix)
	edge.ImageTransparency = 0.08
	-- Keep the contour as one unsliced shape: nine-slicing makes straight seams
	-- and turns a flowing crest into a double rectangular outline.
	edge.ScaleType = Enum.ScaleType.Stretch
	edge.ZIndex = liquidLip.ZIndex
	edge.Active = false
	edge.Parent = liquidLip
	local sheen=Instance.new("UIGradient",edge)
	sheen.Rotation=90
	sheen.Color=ColorSequence.new(Color3.new(1,1,1),Color3.fromRGB(193,183,224))
	UiKit.corner(liquidLip, 11)
	-- Some screens set BackgroundTransparency/BackgroundColor3 after creating a
	-- button. Treat that value as the glass-body opacity request, then immediately
	-- restore the hit target to transparent so the animated image remains one piece.
	b:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		local requested = b.BackgroundTransparency
		if requested < 0.999 then
			edge.ImageTransparency = math.clamp(requested * 0.45, 0.02, 0.7)
			b.BackgroundTransparency = 1
		end
	end)
	faceStroke:GetPropertyChangedSignal("Transparency"):Connect(function()
		local requested = faceStroke.Transparency
		if requested < 0.999 then
			edge.ImageTransparency = math.clamp(requested * 0.56, 0.03, 0.55)
			faceStroke.Transparency = 1
		end
	end)
	b.Parent = holder
	b:GetPropertyChangedSignal("Visible"):Connect(function()
		holder.Visible = b.Visible
	end)
	b:GetPropertyChangedSignal("ZIndex"):Connect(function()
		holder.ZIndex = b.ZIndex
		liquidLip.ZIndex = math.max(0, b.ZIndex - 1)
		edge.ZIndex = liquidLip.ZIndex
	end)
	b.Destroying:Connect(function()
		if holder.Parent then holder:Destroy() end
	end)
	local float,tide
	if text~="" then
		float=Instance.new("UIPadding",b)
		tide=Instance.new("UIGradient",b)
		tide.Rotation=82
		tide.Color=ColorSequence.new({
			ColorSequenceKeypoint.new(0,Color3.fromRGB(102,194,249)),
			ColorSequenceKeypoint.new(.36,Color3.fromRGB(224,253,255)),
			ColorSequenceKeypoint.new(.46,Color3.new(1,1,1)),
			ColorSequenceKeypoint.new(.52,Color3.fromRGB(154,215,255)),
			ColorSequenceKeypoint.new(.68,Color3.fromRGB(213,248,255)),
			ColorSequenceKeypoint.new(1,Color3.fromRGB(111,203,246))})
		b.TextStrokeColor3=Color3.fromRGB(20,46,80)
		b.TextStrokeTransparency=.51
	end
	table.insert(animatedButtons, { float=float, tide=tide, button = b, body = liquidLip, edge = edge, phase = math.random(0, 31), quiet = isQuiet })
	startButtonAnimationLoop()
	b.MouseEnter:Connect(function() b:SetAttribute("LiquidHover", true) end)
	b.MouseLeave:Connect(function() b:SetAttribute("LiquidHover", false) end)

	b.MouseEnter:Connect(function()
		TweenService:Create(edge, TweenInfo.new(0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { ImageTransparency = 0.02 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(edge, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { ImageTransparency = 0.08 }):Play()
	end)
	if onClick then
		local activating = false
		b.Activated:Connect(function()
			if activating then return end
			if GuiService.ReducedMotionEnabled then
				onClick()
				return
			end
			if b:GetAttribute("FixedHover") or b:GetAttribute("GlassTheme") then
				-- Keep the pressed state in the original material, without a
				-- second pink silhouette or a delay before the action.
				b:SetAttribute("WaterImpulse",os.clock())
				onClick()
				return
			end
			activating = true
			-- Each control gets its own same-hue wave reveal on activation.
			local wave = Instance.new("ImageLabel")
			wave.Name = "WaveReveal"
			wave.AnchorPoint = Vector2.new(0.5, 0.5)
			wave.Position = UDim2.fromScale(0.5, 0.5)
			wave.Size = UDim2.fromScale(0.16, 0.42)
			wave.BackgroundTransparency = 1
			wave.ImageContent = edge.ImageContent
			wave.ImageRectOffset = edge.ImageRectOffset
			wave.ImageRectSize = edge.ImageRectSize
			wave.ImageColor3 = edge.ImageColor3
			wave.ImageTransparency = 0.52
			wave.ScaleType = Enum.ScaleType.Stretch
			wave.ZIndex = liquidLip.ZIndex
			wave.Parent = liquidLip
			TweenService:Create(wave, TweenInfo.new(0.62, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Size = UDim2.fromScale(1,1), ImageTransparency = 1,
			}):Play()
			task.delay(0.66, function() if wave.Parent then wave:Destroy() end end)
			-- Persistent navigation controls can react immediately: their reveal
			-- survives the destination changing, and a second tap must toggle back.
			if b:GetAttribute("ImmediateActivation") then
				activating = false
				onClick()
				return
			end
			-- Let the reveal become visible before navigation destroys this control.
			task.delay(0.22, function()
				activating = false
				if b.Parent then onClick() end
			end)
		end)
	end
	return b
end

-- Полоса прогресса. Возвращает таблицу { frame, set = function(fraction) }
function UiKit.bar(parent, size, pos, color)
	local back = UiKit.frame(parent, size, pos, Color3.fromRGB(40, 36, 56))
	local fill = UiKit.frame(back, UDim2.fromScale(0, 1), nil, color or C.Gold)
	return {
		frame = back,
		set = function(fraction)
			fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		end,
	}
end

function UiKit.clearChildren(frame)
	for _, child in frame:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

function UiKit.panel(parent, size, pos)
	return UiKit.frame(parent, size, pos, C.Ink, 1)
end

-- Всплывающая подсказка снизу экрана
function UiKit.toast(gui, text, color, symbol)
	local old = gui:FindFirstChild("LobbyToast")
	if old then old:Destroy() end
	local card = UiKit.frame(gui, UDim2.new(), UDim2.new(.5,0,1,-50), Color3.new(1,1,1), .06)
	card.Name = "LobbyToast"
	card.AnchorPoint = Vector2.new(.5,1)
	card.ZIndex = 100
	UiKit.corner(card,14)
	local tint = Instance.new("UIGradient",card)
	tint.Color = ColorSequence.new(Color3.fromRGB(19,26,47),Color3.fromRGB(52,30,54))
	local inset = 18
	if symbol then
		local ok, icon = pcall(require(script.Parent.MenuIcon),card,symbol,UDim2.new(0,27,.5,0))
		if ok and icon then
			icon.Size = UDim2.fromOffset(23,23)
			inset = 49
		end
	elseif color and color ~= C.Muted then
		local gem = UiKit.frame(card,UDim2.fromOffset(8,8),UDim2.new(0,18,.5,-4),color)
		gem.Rotation,gem.ZIndex = 45,101
		inset = 38
	end
	local label = UiKit.label(card,text,UDim2.new(1,-inset-18,1,-24),UDim2.fromOffset(inset,12),16,C.Text,Enum.TextXAlignment.Center)
	label.TextStrokeTransparency = 1
	label.TextYAlignment = Enum.TextYAlignment.Center
	local function fit()
		local maxWidth = math.clamp(gui.AbsoluteSize.X-inset-50,100,540)
		local size = game:GetService("TextService"):GetTextSize(text,16,label.Font,Vector2.new(maxWidth,1000))
		local width = if size.Y > 20 then maxWidth else math.min(maxWidth,size.X+4)
		card.Size = UDim2.fromOffset(width+inset+18,math.max(46,size.Y+28))
	end
	fit()
	local resize = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	card.Destroying:Once(function() resize:Disconnect() end)
	if not GuiService.ReducedMotionEnabled then
		local target = card.Position
		card.Position += UDim2.fromOffset(0,6)
		TweenService:Create(card,TweenInfo.new(.18,Enum.EasingStyle.Sine),{Position=target}):Play()
	end
	task.delay(2.5,function() card:Destroy() end)
end

function UiKit.formatNumber(n)
	local s = tostring(math.floor(n))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (formatted:gsub("^%s+", ""))
end

return UiKit