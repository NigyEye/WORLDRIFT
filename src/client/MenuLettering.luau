local D = require(script.Parent:WaitForChild("MenuLetterData"))
local tide=require(script.Parent:WaitForChild("GlassTide"))
local typeface=require(script.Parent:WaitForChild("MenuType"))
local gui = game:GetService("GuiService")
local symbol = require(script.Parent:WaitForChild("MenuIcon"))

return function(button, withIcon, notice)
	local control=notice and button.Parent or button
	local filtered=typeface.ready()
	local channel=control:GetAttribute("FlowChannel")
	local tracking=notice and D.NoticeTracking or D.Tracking
	button:SetAttribute("WaveLetters",true)
	local icon
	if withIcon then
		local ok, result = pcall(symbol,button)
		if ok then icon = result end
	end
	local line = Instance.new("Frame")
	line.Name = "VectorTitle"
	line.BackgroundTransparency = 1
	line.AnchorPoint = Vector2.new(.5,.5)
	line.Position = UDim2.fromScale(.5,.5)
	line.ZIndex = button.ZIndex+1
	if notice then
		line.AnchorPoint=Vector2.new(0,.5)
		line.Position=UDim2.fromScale(0,.5)
	end
	line.Parent = button
	local width = 0
	local letters = {}
	local function resize()
		if icon then
			icon.Visible = button.AbsoluteSize.X >= D.MinWidth
			if not notice then
				local nudge=icon.Visible and math.clamp((200-button.AbsoluteSize.X)*.085,0,5) or 0
				line.Position=UDim2.new(.5,nudge,.5,0)
			end
		end
		if width <= 0 then return end
		local cap = math.min(button.TextSize*D.Cap,button.AbsoluteSize.X*(notice and D.NoticeWidth or icon and icon.Visible and D.IconWidth or D.FullWidth)*D.Height/width)
		cap=math.max(1,math.round(cap))
		line.Size = UDim2.fromOffset(width*cap/D.Height,cap)
		for _, letter in letters do
			local fixed=UDim2.fromOffset(math.max(1,math.round(letter.width*line.Size.X.Offset)),cap)
			letter.face.Size=fixed
			if filtered then
				if letter.glyph then typeface.resize(letter,cap) end
				continue
			end
			letter.water.Size=fixed
			local weight=math.max(notice and D.NoticeMin or D.MinStroke,cap*(notice and D.NoticeWeight or D.Weight))
			for _,path in letter.paths do path.Thickness=weight end
			for _,strip in letter.strips do
				strip.water.Size=fixed
				for _,path in strip.ink do path.Thickness=weight end
			end
		end
	end
	local function frame(parent)
		local f=Instance.new("Frame")
		f.BackgroundTransparency=1
		f.ZIndex=parent.ZIndex
		f.Parent=parent
		return f
	end
	local sample=require(script.Parent:WaitForChild("MenuWaterLevel"))(button)
	local lastTint
	local function ripple(t,surface,slope)
		local fill=not notice and sample(os.clock(),gui.ReducedMotionEnabled)
		local tint=0
		if not button:GetAttribute("GlassTheme") and not workspace:GetAttribute("InsideHall")
			and not workspace:GetAttribute("InsideStar") then
			tint=workspace:GetAttribute("EclipseTint") or 0
		end
		tint=math.round(tint*32)/32
		if lastTint~=tint then
			lastTint=tint
			local ink=(notice or D.Water):Lerp(notice and D.PlasmaFine or D.Plasma,tint)
			local foam=D.Foam:Lerp(D.Dusk,tint)
			for _,l in letters do
				if filtered then
					if l.glyph then l.fade.Color=typeface.color(ink,foam) end
					continue
				end
				for k,path in l.paths do path.Color3=k%2==0 and ink or foam end
				for _,strip in l.strips do
					for _,path in strip.ink do path.Color3=ink end
				end
			end
		end
		local cap=line.Size.Y.Offset
		if cap<=0 then return end
		local motion=gui.ReducedMotionEnabled and 0 or (notice and D.NoticeMotion or 1)
		for _,letter in letters do
			-- One broad wave per line, independent of character count.
			local wave=math.sin(t-letter.x*D.WaveSpan)
			local offset=motion*D.WaveHeight*wave
			letter.face.Position=UDim2.fromScale(letter.x,.5+offset)
			local center=notice and button.Position.Y.Offset+button.Size.Y.Offset*.5+offset*cap
				or control.AbsoluteSize.Y*.5+offset*cap
			local tilt=(letter.x-.5)*line.Size.X.Offset*(slope or 0)
			local before=notice and .5+((surface or math.huge)+tilt-center)/cap
				or math.min(1,1-fill+D.Tide*.5*(1+wave))
			local width=letter.face.Size.X.Offset
			local absolute=control.AbsoluteSize
			if filtered then
				if letter.glyph then
					local px=line.AbsolutePosition.X-control.AbsolutePosition.X+letter.x*line.AbsoluteSize.X
					local level=before
					if channel and tint>0 and absolute.X>0 then
						local top=tide.level(channel,px/absolute.X)
						local target=.5+(top*absolute.Y-center)/cap
						level=level+(target-level)*tint
					end
					typeface.set(letter,level,channel,tint,px,absolute,slope)
				end
				continue
			end
			for j,strip in letter.strips do
				local n=#letter.strips
				-- Disjoint integer columns keep both copies of a stroke perfectly aligned.
				local x0=math.round(width*(j-1)/n)
				local x1=math.round(width*j/n)
				local level=before
				if channel and tint>0 and absolute.X>0 then
					local px=line.AbsolutePosition.X-control.AbsolutePosition.X+letter.x*line.AbsoluteSize.X+(x0+x1-width)*.5
					local meniscus=tide.level(channel,px/absolute.X)
					local target=.5+(meniscus*absolute.Y-center)/cap
					level+=(target-level)*tint
				end
				local cut=math.clamp(math.round(level*cap),-cap,2*cap)
				if cut==strip.cut and cap==strip.cap and width==strip.w then continue end
				strip.cut,strip.cap,strip.w=cut,cap,width
				strip.fill.Visible=cut<2*cap
				local left=x0-(j==1 and cap or 0)
				local right=x1+(j==n and cap or 0)
				strip.fill.Position=UDim2.fromOffset(left,cut)
				strip.fill.Size=UDim2.fromOffset(right-left,2*cap-cut)
				strip.water.Position=UDim2.fromOffset(-left,-cut)
			end
		end
	end
	local function draw()
		line:ClearAllChildren()
		table.clear(letters)
		lastTint=nil
		width = 0
		button.TextTransparency = 0
		local glyphs,chars = {},{}
		for _,code in utf8.codes(button.Text) do
			if (code>=0x430 and code<=0x44f) or (code>=0x61 and code<=0x7a) then code-=32 end
			local glyph = D.Glyphs[utf8.char(code)]
			if not glyph then return end
			table.insert(glyphs,glyph)
			table.insert(chars,utf8.char(code))
			width += glyph[1]+tracking
		end
		width -= tracking
		local x = 0
		for gi,glyph in glyphs do
			local w=glyph[1]+tracking
			local function point(dx,y) return UDim2.fromScale(dx/w,y/D.Height) end
			local face=frame(line)
			face.AnchorPoint=Vector2.new(.5,.5)
			if filtered then
				local letter={face=face,width=w/width,x=(x+glyph[1]*.5)/width}
				typeface.new(letter,chars[gi])
				table.insert(letters,letter)
				x+=w
				continue
			end
			local fill=frame(face)
			fill.ClipsDescendants=true
			local water=frame(fill)
			local paths={}
			local strips={{fill=fill,water=water,ink={}}}
			if channel and not notice then
				for part=2,(channel==1 and 5 or 2) do
					local clip=frame(face)
					clip.ClipsDescendants=true
					table.insert(strips,{fill=clip,water=frame(clip),ink={}})
				end
			end
			table.insert(letters,{face=face,fill=fill,water=water,paths=paths,strips=strips,width=w/width,x=(x+glyph[1]*.5)/width})
			for i=2,#glyph do
				local stroke = glyph[i]
				local points = {}
				local k = 1
				while k <= #stroke do
					local node = stroke[k]
					local px=type(node)=="table" and node[1] or node
					local py=type(node)=="table" and node[2] or stroke[k+1]
					local origin=point(px+tracking*.5,py)
					if type(node) == "table" then
						table.insert(points,Path2DControlPoint.new(origin,point(node[3],node[4]),point(node[5],node[6])))
						k += 1
					else
						table.insert(points,Path2DControlPoint.new(origin))
						k += 2
					end
				end
				local path = Instance.new("Path2D")
				path.Color3 = D.Foam
				path.ZIndex = line.ZIndex
				path:SetControlPoints(points)
				path.Parent = face
				table.insert(paths,path)
				local submerged=path:Clone()
				submerged.Color3=notice or D.Water
				submerged.ZIndex+=1
				submerged.Parent=water
				table.insert(paths,submerged)
				for k=2,#strips do
					local p=submerged:Clone()
					p.Parent=strips[k].water
					table.insert(strips[k].ink,p)
				end
			end
			x += w
		end
		resize()
		ripple(0)
		button.TextTransparency = 1
		button.TextStrokeTransparency = 1
	end
	button:GetPropertyChangedSignal("Text"):Connect(draw)
	button:GetPropertyChangedSignal("TextSize"):Connect(resize)
	button:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	draw()
	if notice then return ripple end
	local rate=require(script.Parent:WaitForChild("LiquidPointerData")).HitTestHz
	task.spawn(function()
		local screen=button:FindFirstAncestorWhichIsA("ScreenGui")
		while line.Parent and button.Parent do
			if screen and screen.Enabled and button.Visible and button.Parent.Visible and button.Parent.Parent and button.Parent.Parent.Visible then
				ripple(gui.ReducedMotionEnabled and 0 or os.clock()*D.Speed)
			end
			task.wait(1/rate)
		end
	end)
end
