-- Орнамент создаётся один раз. Шкала движется под неподвижной насечкой.
local D = require(game.ReplicatedStorage.Shared:WaitForChild("HeroHealthData"))
local TweenService = game:GetService("TweenService")
local Gui = game:GetService("GuiService")
local Health = {}

local function layer(parent,name,x,y,w,h,tint,z,angle)
	local f = Instance.new("Frame")
	f.Name, f.BorderSizePixel, f.BackgroundColor3 = name, 0, tint
	f.AnchorPoint = Vector2.new(.5,.5)
	f.Position = UDim2.fromScale(x,y)
	f.Size = UDim2.fromScale(w,h)
	f.ZIndex = z
	f.Rotation = angle or 0
	f.Parent = parent
	return f
end

local function gradient(f,colors,rotation)
	local g=Instance.new("UIGradient")
	g.Color=colors
	g.Rotation=rotation
	g.Parent=f
end

local function round(f)
	Instance.new("UICorner", f).CornerRadius = UDim.new(1,0)
end

local function emblem(back,s)
	local hub = layer(back,s.shape,0,.5,1,1.52,D.Ink,6)
	local constraint = Instance.new("UIAspectRatioConstraint")
	constraint.DominantAxis = Enum.DominantAxis.Height
	constraint.AspectType = Enum.AspectType.ScaleWithParentSize
	constraint.Parent = hub
	local function accent(x,y,w,h,c,angle,z)
		return layer(hub,"Facet",x,y,w,h,c,z or 7,angle)
	end
	local kind = s.shape
	if kind == "Wheel" then
		round(hub)
		round(accent(.5,.5,.86,.86,s.trim))
		round(accent(.5,.5,.68,.68,D.Ink,0,8))
		for a=0,135,45 do accent(.5,.5,.085,1.12,s.light,a,9) end
		round(accent(.5,.5,.35,.35,D.Ink,0,10))
		accent(.5,.5,.19,.19,s.light,45,11)
	elseif kind == "Lotus" then
		round(hub)
		for i=-1,1 do
			local p=accent(.5+.21*i,.48+.10*math.abs(i),.25,.67,s.trim,42*i)
			round(p)
		end
		accent(.5,.64,.27,.27,s.light,45,9)
	elseif kind=="Moon" or kind=="Eclipse" then
		round(hub)
		round(accent(.5,.5,.84,.84,s.trim))
		round(accent(kind=="Moon" and .65 or .5,.4,.69,.69,D.Ink,0,8))
		accent(.53,.44,.2,.2,s.light,45,9)
	else
		hub.BackgroundTransparency=1
		accent(.5,.5,.79,.79,D.Ink,45)
		if kind=="Frost" then
			for i=-1,1 do
				gradient(accent(.5+i*.27,.42+.14*math.abs(i),.22,1.28-.45*math.abs(i),Color3.new(1,1,1),i*35,8),
					ColorSequence.new(s.light,s.shade),90)
			end
		elseif kind=="Storm" or kind=="Cinder" then
			accent(.57,.30,.23,.69,s.trim,33,8)
			accent(.43,.69,.22,.69,s.light,33,8)
		elseif kind=="Fang" then
			for _,side in {-1,1} do accent(.5+.20*side,.55,.18,.88,s.trim,side*21,8) end
		else
			accent(.5,.5,.61,.61,s.trim,45,8)
			accent(.5,.5,.41,.41,D.Ink,45,9)
		end
		accent(.5,.5,.29,.29,s.light,45,10)
	end
end

function Health.decorate(fill,heroId)
	local s = D.Skins[heroId]
	if not s or fill:FindFirstChild("Enamel") then return end
	local track = fill.Parent
	for _,f in {track,fill} do
		for _,c in f:GetChildren() do
			if c:IsA("UICorner") or c:IsA("UIGradient") then c:Destroy() end
		end
	end
	track.BackgroundColor3,track.BackgroundTransparency = D.Empty,0
	gradient(track,ColorSequence.new(D.Ink, D.Empty),90)
	fill.BackgroundColor3=Color3.new(1,1,1)
	fill.ZIndex=3
	gradient(fill,ColorSequence.new({
		ColorSequenceKeypoint.new(0,s.light),ColorSequenceKeypoint.new(.21,s.body),
		ColorSequenceKeypoint.new(.59,s.body),ColorSequenceKeypoint.new(1,s.shade),
	}),90)
	fill.UIGradient.Name="Enamel"
	local echo=layer(track,"RecentHit",0,0,fill.Size.X.Scale,1,D.HitColor,2)
	echo.AnchorPoint=Vector2.zero
	local count=s.cuts
	for i=1,count-1 do
		local notch=layer(track,"Cut",i/count,.5,.012,1,D.Ink,4,s.shape=="Wheel" and 16 or -18)
		notch.BackgroundTransparency = s.shape=="Wheel" and .05 or .42
	end
	local cap=layer(track,"Tip",1,.5,.035,.68,s.trim,5,45)
	local ratio=Instance.new("UIAspectRatioConstraint",cap)
	ratio.DominantAxis=Enum.DominantAxis.Height
	ratio.AspectType=Enum.AspectType.ScaleWithParentSize
	if s.shape=="Frost" then
		for i=1,3 do
			local shard=layer(track,"Ice",1-i*.03,.3,.026,1.7-i*.23,s.trim,4,30)
			gradient(shard,ColorSequence.new(s.light,s.shade),90)
		end
	end
	emblem(track,s)
	local previous=fill.Size.X.Scale
	local tween
	fill:GetPropertyChangedSignal("Size"):Connect(function()
		local value=fill.Size.X.Scale
		if tween then tween:Cancel() tween=nil end
		if value<previous and value>0 and not Gui.ReducedMotionEnabled then
			tween=TweenService:Create(echo,TweenInfo.new(D.HitTime,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Size=fill.Size})
			tween:Play()
		else
			echo.Size=fill.Size
		end
		previous=value
	end)
end

-- Snapshot order does not imply screen order. Use the nearest ally of
-- each scaled fighter and any additional ally inside the tight pair width.
local narrow, projected, distances = {}, {}, {}
local function headX(cam, actor)
	local x = projected[actor]
	if x == nil then
		local head = actor:FindFirstChild("Head")
		local plate = head and head:FindFirstChild("UnitNameplate")
		x = false
		local track = plate and plate:FindFirstChild("HealthBack")
		local fill = track and track:FindFirstChild("HealthFill")
		if fill and fill.Size.X.Scale>0 then
			local point = cam:WorldToViewportPoint(head.Position)
			if point.Z > 0 then x = point.X end
		end
		projected[actor] = x
	end
	return x
end

function Health.measure(models)
	table.clear(narrow)
	local cam = workspace.CurrentCamera
	if not cam then return end
	for _, actor in models do
		if not actor:GetAttribute("BattleScale") then continue end
		local team = actor:GetAttribute("Team")
		local x = team and headX(cam, actor)
		if not x then continue end

		local closest = math.huge
		for _, other in models do
			if other == actor or other:GetAttribute("Team") ~= team then continue end
			local px = headX(cam, other)
			if px then
				local spacing = math.abs(x - px)
				distances[other] = spacing
				closest = math.min(closest, spacing)
			end
		end
		if closest < D.Width then
			narrow[actor] = math.min(narrow[actor] or closest, closest)
			for other, spacing in distances do
				if spacing == closest or spacing < D.PairWidth then
					narrow[other] = math.min(narrow[other] or spacing, spacing)
				end
			end
		end
		table.clear(distances)
	end
	table.clear(projected)
end

-- У всех шести табличек общая система координат камеры. Проекция берётся
-- после движения камеры и головы. Смещения от края экрана или команды нет.
local layerGui
local labels = {}
local function remove(actor)
	local rec=labels[actor]
	if not rec then return end
	labels[actor]=nil
	rec.life:Disconnect()
	rec.gone:Disconnect()
	rec.box:Destroy()
end

function Health.reset()
	for actor in labels do remove(actor) end
	if layerGui then layerGui:Destroy() layerGui=nil end
end

local function attach(actor,head,board,track,title,heroId)
	if not layerGui then
		local gui=Instance.new("ScreenGui")
		gui.Name="CombatPlates"
		gui.ResetOnSpawn=false
		gui.ScreenInsets=Enum.ScreenInsets.None
		gui.DisplayOrder=D.PlateOrder
		gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
		gui.Enabled=false
		gui.Parent=game.Players.LocalPlayer.PlayerGui
		layerGui=gui
	end
	local box=Instance.new("Frame")
	box.Name=actor.Name
	box.BackgroundTransparency=1
	box.AnchorPoint=Vector2.new(.5,.5)
	box.Visible=false
	box.Parent=layerGui
	local bar=track:Clone()
	bar.Parent=box
	local name=title:Clone()
	name.Parent=box
	Health.decorate(bar.HealthFill,heroId)
	local source=track.HealthFill
	local rec={box=box,bar=bar,label=name,source=source,board=board,head=head,actor=actor}
	rec.life=source:GetPropertyChangedSignal("Size"):Connect(function()
		bar.HealthFill.Size=source.Size
	end)
	rec.gone=board.Destroying:Connect(function() remove(actor) end)
	labels[actor]=rec
	return rec
end

function Health.locate(visible)
	if not layerGui then return end
	local cam=workspace.CurrentCamera
	layerGui.Enabled=visible and cam~=nil
	if not layerGui.Enabled then return end
	local view=cam.ViewportSize
	local up=cam.CFrame.UpVector
	for actor,rec in labels do
		if not actor.Parent or not rec.head.Parent or not rec.board.Parent then remove(actor) continue end
		local p,inside=cam:WorldToViewportPoint(rec.head.Position+up*rec.board.StudsOffset.Y)
		local x,y=p.X,p.Y-rec.clearance
		local show=inside and rec.source.Size.X.Scale>0 and p.Z > D.MinDistance and p.Z < D.MaxDistance
			and x>rec.half and x<view.X-rec.half and y>rec.halfH
		rec.box.Visible=show
		if show then rec.box.Position=UDim2.fromOffset(x,y) end
	end
end

function Health.parry(actor,broken)
	local rec=labels[actor]
	local G=D.Guard
	local glow=actor:FindFirstChild("TeamAura")
	if glow and glow:IsA("Highlight") and not Gui.ReducedMotionEnabled then
		local original = require(game.ReplicatedStorage.Shared.Config).BattlePresentation
		glow.FillColor=broken and G.Broken or G.Sky
		glow.FillTransparency=.58
		TweenService:Create(glow,TweenInfo.new(broken and G.CrumbleTime or G.FlashTime),
			{FillTransparency=original.TeamFillTransparency}):Play()
	end
	if rec then
		rec.label.TextColor3=broken and G.Broken or G.Sky
		TweenService:Create(rec.label,TweenInfo.new(G.CrumbleTime),{TextColor3=rec.board:FindFirstChild("Name").TextColor3}):Play()
	end
end

function Health.overhead(actor,heroId,compact)
	local head=actor:FindFirstChild("Head")
	local plate=head and head:FindFirstChild("UnitNameplate")
	if not plate then return end
	local width=compact and D.CompactWidth or D.Width
	local spacing=narrow[actor]
	if spacing and spacing<width then
		width=math.clamp(math.floor(spacing)+D.PairGap,D.PairCompactWidth,compact and D.PairCompactWidth or D.PairWidth)
	end
	local rec=labels[actor]
	if rec and rec.board~=plate then remove(actor) rec=nil end
	if rec and rec.width==width and rec.compact==compact then return end
	local track=plate:FindFirstChild("HealthBack")
	local title=plate:FindFirstChild("Name")
	if not title or not track or not track:FindFirstChild("HealthFill") then return end
	rec=rec or attach(actor,head,plate,track,title,heroId)
	-- Сохраняем размеры реплики для отладки и резервного отображения.
	plate.Enabled=false
	local h = compact and D.CompactHeight or D.Height
	local clearance=compact and D.CompactClearance or D.Clearance
	plate.Size=UDim2.fromOffset(width,h)
	plate.SizeOffset=Vector2.new(0,clearance/h)
	rec.box.Size=plate.Size
	rec.clearance,rec.width,rec.half,rec.halfH,rec.compact=clearance,width,width/2,h/2,compact
	local barWidth=math.max(D.MinBarWidth,math.round((width-2*D.Margin)*D.BarWidthScale))
	track.AnchorPoint=Vector2.new(.5,0)
	rec.bar.AnchorPoint=track.AnchorPoint
	track.Size=UDim2.fromOffset(barWidth,compact and D.CompactBar or D.BarHeight)
	track.Position=UDim2.new(.5,0,.5,compact and -D.CompactBar/2 or D.BarOffset)
	rec.bar.Size,rec.bar.Position=track.Size,track.Position
	local name=rec.label
	name.Visible=not compact
	if not compact then
		name.Size=UDim2.new(1,-D.PairGap*2,0,D.TitleHeight)
		name.Position=UDim2.fromOffset(D.PairGap,0)
		name.TextScaled=true
		local cap=name:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint",name)
		cap.MaxTextSize=width<D.Width and D.PairNameSize or D.TitleSize
	end
	plate:SetAttribute("Compact",compact)
end
return Health
