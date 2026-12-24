-- The relics have separate cuts for night, fog and eclipse. Every symbol
-- shares one immutable plate, including the small notices under the menu.
local D=require(script.Parent:WaitForChild("MenuLetterData"))
local freeze=require(script.Parent:WaitForChild("StaticPaint"))
local encoding=game:GetService("EncodingService")
local P=require(script.Parent:WaitForChild("MenuPatinaData"))
local gui=game:GetService("GuiService")
local frames=game:GetService("RunService")
local atlas,building
local icons={}
local function source()
	if atlas then return atlas end
	if building then building.Event:Wait() return atlas end
	building=Instance.new("BindableEvent")
	local ok,result=pcall(function()
		local raw=encoding:DecompressBuffer(encoding:Base64Decode(buffer.fromstring(D.Relief)),Enum.CompressionAlgorithm.Zstd)
		local mid=encoding:DecompressBuffer(encoding:Base64Decode(buffer.fromstring(P.Relief)),Enum.CompressionAlgorithm.Zstd)
		local size=Vector2.new(D.Plate.X,D.IconSize.Y)
		assert(buffer.len(raw)==4*size.X*size.Y*3 and buffer.len(mid)==4*size.X*size.Y)
		local img=assert(game:GetService("AssetService"):CreateEditableImage({Size=D.Plate}))
		img:WritePixelsBuffer(Vector2.zero,Vector2.new(size.X,size.Y*3),raw)
		img:WritePixelsBuffer(Vector2.new(0,size.Y*3),size,mid)
		return freeze(img)
	end)
	if ok then atlas=result else warn("[MenuIcon] "..tostring(result)) end
	local gate=building
	building=nil
	gate:Fire()
	task.defer(function() gate:Destroy() end)
	return atlas
end

local function weather()
	local eclipse=workspace:GetAttribute("EclipseTint") or 0
	local mist=workspace:GetAttribute("ValleyVeil") or 0
	return eclipse>=.43 and 2 or mist>=.41 and 1 or 0
end
local row=weather()
local wanted,now,connection=row,0,nil
local function rect(index,r)
	return Vector2.new(index*D.IconSize.X,r*D.IconSize.Y)
end
local function show(icon,item,from,to,t)
	-- The two sides of the gold seam match at the handoff. Their combined
	-- opacity stays near one, even across dark, narrow parts of the engraving.
	t=t*t*(3-2*t)
	icon.ImageRectOffset=rect(item.index,from)
	icon.ImageTransparency=t*t
	local face=item.face
	face.Visible=t>0
	if t>0 then
		face.ImageRectOffset=rect(item.index,to)
		face.ImageTransparency=(1-t)^2
	end
end
local function paint()
	local from,to,u=row,3,math.min(1,now/P.Crest)
	if now>=P.Crest then
		from,to,u=3,wanted,math.min(1,(now-P.Crest)/(1-P.Crest))
	end
	for icon,item in icons do show(icon,item,from,to,u) end
end
local function tick(dt)
	now+=dt/P.Duration
	if now>=1 or gui.ReducedMotionEnabled or not next(icons) then
		row,now=wanted,0
		if connection then connection:Disconnect() connection=nil end
	end
	paint()
end
local function change()
	local nextRow=weather()
	if nextRow==wanted then return end
	-- If the forecast changes after the crest, retrace to the exposed
	-- gold before revealing the new metal. Do not cut across an inlay.
	if connection and now>P.Crest then
		row=wanted
		now=(1-now)*P.Crest/(1-P.Crest)
	end
	wanted=nextRow
	if not next(icons) or gui.ReducedMotionEnabled then tick(P.Duration) return end
	if not connection then connection=frames.Heartbeat:Connect(tick) end
end
workspace:GetAttributeChangedSignal("EclipseTint"):Connect(change)
workspace:GetAttributeChangedSignal("ValleyVeil"):Connect(change)

return function(button,key,position)
	key=key or button:GetAttribute("MenuSymbol")
	local index=D.Icons[key]
	if not index then return end
	local content=source()
	if not content or not button.Parent then return end
	local icon=Instance.new("ImageLabel")
	icon.Name="MenuIcon"
	icon.BackgroundTransparency=1
	icon.AnchorPoint=Vector2.one*.5
	icon.BorderSizePixel=0
	icon.Active=false
	icon.Selectable=false
	icon.ImageContent=content
	icon.ImageRectSize=D.IconSize
	icon.ImageRectOffset=Vector2.new(index*D.IconSize.X,row*D.IconSize.Y)
	icon.ZIndex=button.ZIndex+1
	local function fit()
		local size=button.AbsoluteSize
		if size.X<1 or size.Y<1 then return end
		if position then
			icon.Position=position
			local d=math.min(D.Display,size.Y*.59)
			icon.Size=UDim2.fromOffset(d,d)
		else
			local left=math.max(D.IconX*size.X,math.min(26,size.X*.16))
			local d=math.max(1,math.floor(math.min(D.Display,size.Y*.596,left*1.23,(.5-D.IconWidth*.5)*size.X*2-2*left-4)))
			icon.Position=UDim2.fromScale(left/size.X,.5)
			icon.Size=UDim2.fromScale(d/size.X,d/size.Y)
			icon.Visible=size.X>=D.MinWidth
		end
	end
	local face=icon:Clone()
	face.Name="ExposedGold"
	face.Size=UDim2.fromScale(1,1)
	face.Position=UDim2.fromScale(.5,.5)
	face.Visible=false
	face.Parent=icon
	icons[icon]={index=index,face=face}
	if connection then paint() end
	icon.Parent=button
	local resize=button:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	icon.Destroying:Once(function() icons[icon]=nil resize:Disconnect() end)
	fit()
	return icon
end
