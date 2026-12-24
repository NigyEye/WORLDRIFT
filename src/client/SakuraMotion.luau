-- Один рисунок гребня на весь клиент. Во время движения меняются только координаты.
local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local Run=game:GetService("RunService")
local Gui=game:GetService("GuiService")

local D=require(script.Parent:WaitForChild("SakuraMotionData"))
local M={}
local C=Color3.fromRGB
local sin,cos=math.sin,math.cos
local function frame(parent,name,z)
	local f=Instance.new("Frame")
	f.Name=name
	f.BackgroundTransparency=1
	f.Size=UDim2.fromScale(1,1)
	f.BorderSizePixel=0
	f.ZIndex=z
	f.Parent=parent
	return f
end
local function texture(panel)
	local w,h=512,112
	local image=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(w,h)})
	local pixels=buffer.create(w*h*4)
	for x=0,w-1 do
		local t=x/w*math.pi*2
		local line=36+19*sin(2*t)+9*sin(3*t+.4)+5*cos(6*t)
		for y=0,h-1 do
			local d=y-line
			if d< -1 then continue end
			local crest=math.exp(-math.max(0,d)/14)
			local foam=math.exp(-math.abs(d-9-5*sin(5*t))/1.2)
			local color=D.Surface:Lerp(D.Foam,crest):Lerp(D.Gleam,math.clamp(foam*.7+math.max(0,1-d/2),0,1))
			local alpha=math.clamp(d+1,0,1)*(panel and math.clamp((h-y)/48,0,1) or 1)
			local i=(y*w+x)*4
			buffer.writeu8(pixels,i,math.round(color.R*255))
			buffer.writeu8(pixels,i+1,math.round(color.G*255))
			buffer.writeu8(pixels,i+2,math.round(color.B*255))
			buffer.writeu8(pixels,i+3,math.round(alpha*255))
		end
	end
	image:WritePixelsBuffer(Vector2.zero,image.Size,pixels)
	return Content.fromObject(image)
end
local textures={}
-- Бесшовные струи. У каждой длинный прозрачный хвост и короткий светлый нос.
local function currentMap()
	local w,h=512,144
	local image=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(w*2,h)})
	local pixels=buffer.create(w*h*8)
	for x=0,w-1 do
		local u=x/w
		local a=u*math.pi*2
		for k=1,5 do
			local p=((u+k*.391)%1)/(.48+.08*(k%4))
			if p>=1 then continue end
			local strength=p^1.8*math.min(1,(1-p)*24)
			local center=14+(k-1)*27+12*sin(a+.7*k)+5*sin(2*a+.25*k)
			local radius=(3+8*(k%3))*sin(math.pi*p)^.7
			for y=math.max(0,math.floor(center-radius-3)),math.min(h-1,math.ceil(center+radius+3)) do
				local dist=math.abs(y-center)
				local rim=math.max(0,1-math.abs(dist-radius)*.8)
				local core=math.max(0,1-dist/(radius+.1))
				local alpha=math.floor(strength*(rim*190+core*43+math.max(0,1-dist)*65))
				local offset=(y*w*2+x)*4
				if alpha>buffer.readu8(pixels,offset+3) then
					buffer.writeu32(pixels,offset,0xffffff+math.min(255,alpha)*0x1000000)
				end
			end
		end
	end
	for y=0,h-1 do buffer.copy(pixels,(2*y+1)*w*4,pixels,2*y*w*4,w*4) end
	image:WritePixelsBuffer(Vector2.zero,image.Size,pixels)
	return Content.fromObject(image)
end

local function currents(parent,panel)
	if textures.flow==nil then
		local ok,content=pcall(currentMap)
		textures.flow=ok and content or false
	end
	if not textures.flow then return function() end end
	local layers={}
	for i=1,panel and 1 or 3 do
		local band=Instance.new("ImageLabel")
		band.Name="Stream"..i
		band.BackgroundTransparency=1
		band.Size=UDim2.fromScale(2,panel and .2 or .38)
		band.ImageContent=textures.flow
		band.ImageColor3=i==2 and C(255,196,229) or C(157,243,255)
		band.ZIndex=parent.ZIndex+1
		band.Parent=parent
		layers[i]=band
	end
	return function(t,level,direction,opacity)
		for i,band in layers do
			local phase=(t*(D.CurrentSpeed+.065*i)+i*.371)%1
			band.Rotation=direction==1 and 0 or 180
			band.Position=UDim2.fromScale(direction==1 and phase-1 or -phase,level+.15+(i-1)*.321+.016*sin(i+t*3))
			band.ImageTransparency=1-opacity
			band.Visible=opacity>0
		end
	end
end

local function crest(parent,panel)
	local key=panel and "window" or "sea"
	if textures[key]==nil then
		local ok,value=pcall(texture,panel)
		textures[key]=ok and value or false
	end
	local edge=Instance.new("ImageLabel")
	edge.Name="Crest"
	edge.Size=UDim2.fromScale(1.48,.24)
	edge.BackgroundTransparency=1
	edge.ZIndex=parent.ZIndex+1
	if textures[key] then edge.ImageContent=textures[key] else
		edge.BackgroundColor3=D.Surface
		edge.BackgroundTransparency=panel and .86 or 0
	end
	edge.Parent=parent
	return edge
end
local function petals(parent,count)
	local group={}
	for i=1,count do
		local f=frame(parent,"Petal",parent.ZIndex+2)
		local size=7+(i*17%14)
		f.Size=UDim2.fromOffset(size*.73,size)
		f.AnchorPoint=Vector2.new(.5,.5)
		f.BackgroundColor3=i%3==0 and C(255,159,201) or C(255,222,230)
		local corner=Instance.new("UICorner",f)
		corner.CornerRadius=UDim.new(1,0)
		corner.BottomRightRadius=UDim.new(.12,0)
		local g=Instance.new("UIGradient",f)
		g.Color=ColorSequence.new(C(255,250,255),C(249,125,179))
		g.Rotation=70
		group[i]=f
	end
	return group
end
function M.window(panel)
	if Gui.ReducedMotionEnabled then return end
	local old=panel:FindFirstChild("SakuraWash")
	if old then old:Destroy() end
	local layer=frame(panel,"SakuraWash",110)
	layer.ClipsDescendants=true
	layer.Size=UDim2.new(1,-10,1,-10)
	layer.Position=UDim2.fromOffset(5,5)
	local edge=crest(layer,true)
	local flow=currents(layer,true)
	local leaves=petals(layer,D.PanelPetals)
	local start=os.clock()
	local connection
	connection=Run.RenderStepped:Connect(function()
		local p=math.min(1,(os.clock()-start)/D.Panel)
		if p>=1 or not layer.Parent or not panel.Visible then
			connection:Disconnect()
			layer:Destroy()
			return
		end
		local y=1-(1-(1-p)^2)*1.24
		edge.Position=UDim2.fromScale(-.42+.4*p,y)
		edge.ImageTransparency=1-.35*(1-p)*D.Opacity
		flow(p,y,1,.48*(1-p)*D.Opacity)
		for i,f in leaves do
			f.Position=UDim2.fromScale((i-.5)/#leaves+.045*sin(i+p*4),y+.15+.09*sin(i*7+p*3))
			f.Rotation=i*73+p*170
			f.BackgroundTransparency=.22+.78*p
		end
	end)
end

function M.delay()
	return Gui.ReducedMotionEnabled and D.Reduced or D.Cover
end

function M.mount(screen,card,title)
	screen.ScreenInsets=Enum.ScreenInsets.None
	local root=frame(screen,"SakuraTide",1)
	root.Active=true
	root.ClipsDescendants=true
	local sea=frame(root,"Water",2)
	sea.BackgroundTransparency=0
	sea.Size=UDim2.fromScale(1,1.1)
	sea.BackgroundColor3=Color3.new(1,1,1)
	local gradient=Instance.new("UIGradient",sea)
	gradient.Rotation=90
	gradient.Color=ColorSequence.new({
		ColorSequenceKeypoint.new(0,D.Surface),ColorSequenceKeypoint.new(.48,D.Mist),
		ColorSequenceKeypoint.new(.85,D.Depth),ColorSequenceKeypoint.new(1,D.Depth)})
	local art=require(script.Parent:WaitForChild("RiftLoading")).art
	local night=art(sea,"RiftNight",.5,.5,1,1)
	night.Size=UDim2.fromScale(1,1)
	night.ScaleType=Enum.ScaleType.Crop
	night.ZIndex=2
	night.ImageColor3=D.Wash
	local edge=crest(root,false)
	local undertow=crest(root,false)
	undertow.ImageColor3=D.Foam
	local seal=art(root,"RiftCrest",.5,.38,96,96)
	seal.ZIndex=5
	seal.ImageColor3=D.Seal
	local divider=frame(root,"Horizon",5)
	divider.AnchorPoint=Vector2.new(.5,.5)
	divider.Position=UDim2.fromScale(.5,.53)
	divider.BackgroundColor3=D.Gleam
	divider.BackgroundTransparency=.24
	divider.Size=UDim2.new(.26,0,0,1)
	Instance.new("UIGradient",divider).Transparency=NumberSequence.new({
		NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.5,0),NumberSequenceKeypoint.new(1,1)})
	local flow=currents(root,false)
	local leaves=petals(root,D.Petals)
	card.Parent=root
	card.ZIndex=6
	for _,child in card:GetChildren() do if child:IsA("GuiObject") then child.ZIndex=7 end end
	local connection,release
	local function stop()
		if connection then connection:Disconnect() connection=nil end
		screen.Enabled=false
	end
	screen.Destroying:Once(stop)
	local function begin(enter)
		stop()
		local reduced=Gui.ReducedMotionEnabled
		local duration=M.delay()
		local start=os.clock()
		release=enter and D.Timeout or duration+D.ReturnHold
		card.Visible=false
		edge.Visible=not reduced
		undertow.Visible=not reduced
		local size=math.clamp(screen.AbsoluteSize.Y*.15,46,136)
		seal.Size=UDim2.fromOffset(size,size)
		seal.Position=UDim2.new(.5,0,.5,-size*.57)
		divider.Position=UDim2.new(.5,0,.5,32)
		card.Position=UDim2.new(.5,0,.5,37)
		title.Text=tr("Подготовка арены")
		local direction=enter and 1 or -1
		local function step()
			local t=os.clock()-start
			local progress=math.min(1,t/duration)
			local out=math.clamp((t-release)/(reduced and D.Reduced or D.Reveal),0,1)
			if out>=1 then stop() return end
			local fill=math.min(progress,1-out)
			local level=1-1.25*(.5-.5*cos(math.pi*fill))
			-- За гребнем непрозрачная вода на всём интервале перестановки камеры.
			local opacity=D.Opacity
			night.ImageTransparency=1-(1-D.Veil)*fill
			undertow.Position=UDim2.fromScale(-.25+.17*cos(t*1.9),level-.034)
			undertow.ImageTransparency=.73
			sea.BackgroundTransparency=reduced and 1-fill or 1-opacity
			edge.ImageTransparency=1-opacity
			flow(t+D.Drift*fill,level,direction,reduced and 0 or D.Rapids)
			sea.Position=reduced and UDim2.new() or UDim2.new(0,0,level+.24,0)
			edge.Position=UDim2.fromScale(-.24+.21*sin(t*2.7),level)
			card.Visible=enter and progress==1 and out==0
			seal.Visible=card.Visible
			divider.Visible=card.Visible
			if card.Visible and not reduced then seal.ImageTransparency=.09+.07*cos(t*2) end
			for i,f in leaves do
				local x=(i*.618+direction*(t*(D.Drift+.014*(i%5))+fill*.11)+.02*sin(t*2+i))%1
				local y=(i*.75487766+t*(.07+i%4*.015))%1
				f.Visible=not reduced
				f.Position=UDim2.fromScale(x,level+.16+y*1.14+.036*cos(i+t*2))
				f.Rotation=i*113+t*(42+i%5*11)+sin(t*3+i)*31
				f.BackgroundTransparency=.58+.33*(i%5/5)+.05*sin(t*4+i)
			end
		end
		step()
		screen.Enabled=true
		connection=Run.RenderStepped:Connect(step)
		return function() release=math.max(duration+.04,os.clock()-start) end
	end
	return begin
end
return M
