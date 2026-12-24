-- Таблички в зале сакуры. При нажатии движется только лицевая часть.
local TweenService = game:GetService("TweenService")
local WoodControls = {}
local Art = require(script.Parent:WaitForChild("WoodArtData"))
local AssetService = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local rgb, pos = Color3.fromRGB, UDim2.fromScale
local brass = rgb(245,193,101)
local rim = rgb(45,23,20)
local images = {}

-- Обе картинки общие для всех экранов и состояний кнопок.
local function skin(key)
	if images[key] == nil then
		local data = Art[key]
		local ok, image = pcall(function()
			local packed = Encoding:Base64Decode(buffer.fromstring(data.pixels))
			local pixels = Encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
			local result = AssetService:CreateEditableImage({Size=data.size})
			if result then result:WritePixelsBuffer(Vector2.zero,data.size,pixels) end
			return result
		end)
		images[key] = ok and image or false
	end
	return images[key]
end

local D = require(script.Parent:WaitForChild("WoodMotionData"))
local Gui = game:GetService("GuiService")
local Run = game:GetService("RunService")
local tau = 2*math.pi
local active = {}
local clockConnection
local sequence = 0

local function visible(face)
	local parent = face
	while parent do
		if parent:IsA("GuiObject") and not parent.Visible then return false end
		if parent:IsA("ScreenGui") then return parent.Enabled end
		parent = parent.Parent
	end
	return false
end

-- Росток вытягивается от одного торца к другому. Вторая лоза ползёт навстречу.
local function crawl(vine, phase, width, height)
	local stem = D.Stem*height
	local reach = (1-math.cos(phase))*.5
	local length = 1-D.Edge*2-D.Inset*(1-reach)
	local frequency = tau*D.Cycles
	local function sample(t)
		local envelope = math.sin(math.pi*t)
		local a = t*frequency-phase
		local b = a*2+phase*D.Fold
		local wave = math.sin(a)+D.Overtone*math.sin(b)
		local slope = math.pi*math.cos(math.pi*t)*wave+envelope*frequency*(math.cos(a)+2*D.Overtone*math.cos(b))
		local x = D.Edge+t*length
		local y = D.Midline+D.Rise*envelope*wave
		return vine.dir==1 and x or 1-x, vine.dir==1 and y or 1-y, D.Rise*slope
	end
	local dx = vine.dir*length/(3*D.Knots)
	for k=0,D.Knots do
		local x,y,slope = sample(k/D.Knots)
		local dy = vine.dir*slope/(3*D.Knots)
		for j,layer in D.Layers do
			vine.points[j][k+1] = Path2DControlPoint.new(pos(x,y+layer.Offset*D.Stem),pos(-dx,-dy),pos(dx,dy))
		end
	end
	for j,path in vine.paths do
		if vine.height ~= height then path.Thickness=stem*D.Layers[j].Width end
		path:SetControlPoints(vine.points[j])
	end
	vine.height=height
	local x,y,slope=sample(.5+D.LeafTravel*math.sin(phase))
	vine.leaf.Position=pos(x,y)
	vine.leaf.Size=UDim2.fromOffset(height*D.LeafWidth,height*D.LeafHeight)
	vine.leaf.Rotation=math.deg(math.atan2(slope*height,width*length))-vine.dir*D.LeafTilt
end

local function animate(face)
	sequence+=1
	local record={phase=sequence*D.PhaseStep, vines={}}
	for _,dir in {1,-1} do
		local vine={dir=dir,paths={},points={}}
		for j,color in {D.Shadow,D.Bark,D.Shine} do
			local path=Instance.new("Path2D")
			path.Name="LivingRoot"
			path.Color3=color
			path.ZIndex=face.ZIndex+j
			path.Parent=face
			vine.paths[j]=path
			vine.points[j]=table.create(D.Knots+1)
		end
		local leaf=Instance.new("Frame")
		leaf.Name="Bud"
		leaf.AnchorPoint=Vector2.new(.5,.5)
		leaf.Size=UDim2.new()
		leaf.BorderSizePixel=0
		leaf.BackgroundColor3=D.Leaf
		leaf.ZIndex=face.ZIndex+#vine.paths+1
		Instance.new("UICorner",leaf).CornerRadius=UDim.new(1,0)
		local gradient=Instance.new("UIGradient")
		gradient.Rotation=90
		gradient.Color=ColorSequence.new(Color3.new(1,1,1),D.Shadow)
		gradient.Parent=leaf
		leaf.Parent=face
		vine.leaf=leaf
		table.insert(record.vines,vine)
	end
	active[face]=record
	face.Destroying:Once(function()
		active[face]=nil
		if not next(active) and clockConnection then
			clockConnection:Disconnect()
			clockConnection=nil
		end
	end)
	if clockConnection then return end
	local last=0
	clockConnection=Run.Heartbeat:Connect(function()
		local now=os.clock()
		if now-last < 1/D.Hz then return end
		last=now
		for surface,item in active do
			local bounds=surface.AbsoluteSize
			if bounds.X<=0 or bounds.Y<=0 or not visible(surface) then continue end
			if Gui.ReducedMotionEnabled and item.still==bounds then continue end
			item.still=Gui.ReducedMotionEnabled and bounds or nil
			for i,vine in item.vines do
				crawl(vine,now*tau/D.Period+item.phase+i*D.PhaseShift,bounds.X,bounds.Y)
			end
		end
	end)
end

function WoodControls.button(parent,text,bounds,position,callback,style)
	local arrow,main=style=="arrow",style=="main"
	local b=Instance.new("TextButton")
	b.Name="WoodButton"
	b.Text,b.Size,b.Position=text,bounds,position or UDim2.new()
	b.AutoButtonColor=false
	b.BackgroundTransparency,b.TextTransparency=1,1
	b.Font=arrow and Enum.Font.GothamBold or Enum.Font.Merriweather
	b.TextColor3=arrow and brass or rgb(255,224,169)
	local node=parent
	local z=2
	while node and not node:IsA("LayerCollector") do
		if node:IsA("GuiObject") then z=math.max(z,node.ZIndex+1) end
		node=node.Parent
	end
	b.ZIndex=z
	local face=Instance.new("ImageLabel")
	face.Name="Timber"
	face.AnchorPoint=Vector2.new(.5,.5)
	face.Position=pos(.5,.5)
	face.Size=pos(1,1)
	face.ZIndex=z+1
	face.BorderSizePixel=0
	face.BackgroundTransparency=1
	face.Parent=b
	local image=skin(arrow and "bud" or "vine")
	if image then
		face.ImageContent=Content.fromObject(image)
		if not arrow then
			face.ScaleType=Enum.ScaleType.Slice
			face.SliceCenter=Art.Slice
			local function fit()
				face.SliceScale=math.min(face.AbsoluteSize.Y/Art.vine.size.Y,face.AbsoluteSize.X/Art.vine.size.X*2)
			end
			face:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
			fit()
		end
	else
		face.BackgroundColor3=rim
		face.BackgroundTransparency=0
		Instance.new("UICorner",face).CornerRadius=UDim.new(.5,0)
		Instance.new("UIStroke",face).Color=brass
	end
	if not arrow then animate(face) end
	local label=Instance.new("TextLabel")
	label.Name="Caption"
	label.AnchorPoint=Vector2.new(.5,.5)
	label.Position=pos(.5,.5)
	label.Size=UDim2.new(1,arrow and -8 or -34,.68,0)
	label.BackgroundTransparency=1
	label.TextScaled=true
	label.TextStrokeTransparency=.32
	label.TextStrokeColor3=rim
	label.ZIndex=z+9
	local limit=Instance.new("UITextSizeConstraint",label)
	limit.MinTextSize,limit.MaxTextSize=arrow and 15 or 10,arrow and 30 or string.find(text,"\n") and 12 or main and 16 or 14
	local function caption()
		label.Text,label.Font,label.TextColor3=b.Text,b.Font,b.TextColor3
	end
	caption()
	label.Parent=face
	for _,key in {"Text","Font","TextColor3"} do b:GetPropertyChangedSignal(key):Connect(caption) end
	local hovered,focused,held=false,false,false
	local function update()
		local hot=b.Interactable and (hovered or focused)
		local down=held and b.Interactable
		local reduced=game:GetService("GuiService").ReducedMotionEnabled
		local dt=TweenInfo.new(reduced and 0 or down and .07 or .16,Enum.EasingStyle.Quad)
		TweenService:Create(face,dt,{
			Position=UDim2.new(.5,0,.5,reduced and 0 or down and 1 or hot and -2 or 0),
			ImageColor3=down and rgb(169,134,113) or hot and rgb(255,255,255) or rgb(227,216,205),
		}):Play()
		label.TextTransparency=b.Interactable and 0 or .08
	end
	b.MouseEnter:Connect(function() hovered=true update() end)
	b.MouseLeave:Connect(function() hovered,held=false,false update() end)
	b.SelectionGained:Connect(function() focused=true update() end)
	b.SelectionLost:Connect(function() focused,held=false,false update() end)
	b.MouseButton1Down:Connect(function() held=true update() end)
	b.MouseButton1Up:Connect(function() held=false update() end)
	b:GetPropertyChangedSignal("Interactable"):Connect(update)
	if callback then b.Activated:Connect(callback) end
	b.Parent=parent
	update()
	return b
end

return WoodControls

