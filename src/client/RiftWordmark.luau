-- A single immutable master plate and a shared loop of studio-authored light masks.
local Gui=game:GetService("GuiService")
local Run=game:GetService("RunService")
local Encoding=game:GetService("EncodingService")
local language=require(script.Parent:WaitForChild("WorldLanguage"))
local edition=if language.english then "Worldrift" else "Rift"
local art=require(script.Parent:WaitForChild(edition.."WordmarkData"))
local light=require(script.Parent:WaitForChild(edition.."LightData"))
local D=require(script.Parent:WaitForChild("RiftWordmarkStyleData"))
local atlas={}
local immutable=require(script.Parent:WaitForChild("StaticPaint"))
local function texture(data)
	if atlas[data] then return atlas[data] end
	local ok,pic=pcall(function()
		local raw=Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(data.Pixels)),Enum.CompressionAlgorithm.Zstd)
		local img=game:GetService("AssetService"):CreateEditableImage({Size=data.Size})
		if img then img:WritePixelsBuffer(Vector2.zero,data.Size,raw) end
		return img and immutable(img)
	end)
	if not ok or not pic then return nil end
	atlas[data]=pic
	return pic
end
local function part(parent,name,image,x,y,w,h,z)
	local p=Instance.new("ImageLabel")
	p.Name=name
	p.ImageContent=image
	p.BackgroundTransparency=1
	p.Active=false
	p.Selectable=false
	p.BorderSizePixel=0
	p.Size=UDim2.fromScale(w/art.Size.X,h/art.Size.Y)
	p.Position=UDim2.fromScale(x/art.Size.X,y/art.Size.Y)
	p.ZIndex=z
	p.Parent=parent
	return p
end
local Wordmark={}
function Wordmark.mount(title,centered)
	local plate=texture(art)
	if not plate then return end
	local mark=Instance.new("Frame")
	mark.Name="RiftWordmark"
	mark:SetAttribute("Language",language.code)
	mark.BackgroundTransparency=1
	mark.Size=UDim2.fromScale(1,1)
	mark.AnchorPoint=Vector2.new(centered and .5 or 0,.5)
	mark.Position=UDim2.fromScale(mark.AnchorPoint.X,.5)
	mark.ZIndex=title.ZIndex
	local aspect=Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio=art.Size.X/art.Size.Y
	aspect.Parent=mark
	mark.Parent=title
	title.TextTransparency=1
	title.TextStrokeTransparency=1
	local relief=part(mark,"Obsidian",plate,0,0,art.Size.X,art.Size.Y,mark.ZIndex)
	relief.ImageColor3=D.Patina
	-- Use an identical cutout for the blood. It cannot cover the counters or the background.
	local vein=part(mark,"Undertow",plate,0,0,art.Size.X,art.Size.Y,mark.ZIndex+1)
	vein.ImageColor3=Color3.fromRGB(244,47,63)
	local stain=Instance.new("UIGradient")
	stain.Rotation=90
	stain.Transparency=NumberSequence.new({
		NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.48,1),
		NumberSequenceKeypoint.new(.68,.35),NumberSequenceKeypoint.new(1,.08)})
	stain.Parent=vein
	vein.Visible=false
	local sheet=texture(light)
	local paths={}
	if sheet then
		local dx,dy=light.PadX,light.PadY
		for i,slice in ipairs(art.Glyphs) do
			local name,x,w=unpack(slice)
			local p=part(mark,name,sheet,x-dx,-dy,w+2*dx,art.Size.Y+2*dy,mark.ZIndex+2)
			p.ImageRectSize=light.Cell
			p.ImageTransparency=1-(D.Strength[name] or .78)
			paths[i]={icon=p,y=(i-1)*light.Cell.Y,period=D.Periods[name],offset=D.Sync[name] and 0 or i*.232}
		end
	end
	local elapsed=0
	local last=-1
	local old
	local function advance(dt)
		if not title.Visible or not title.Parent then return end
		local gui=title:FindFirstAncestorWhichIsA("ScreenGui")
		if not gui or not gui.Enabled then return end
		local eclipse=workspace:GetAttribute("EclipseTint") or 0
		local still=Gui.ReducedMotionEnabled
		if not still then elapsed+=dt end
		if elapsed-last<1/D.FrameHz and old==eclipse then return end
		old=eclipse
		last=elapsed
		vein.Visible=eclipse>.01
		if vein.Visible then
			vein.ImageTransparency=1-eclipse*.91
			stain.Offset=Vector2.new(0,(1-eclipse)*D.HighWater+D.LowWater*.26*math.sin(elapsed*1.82))
		end
		for _,glyph in paths do
			local index=math.floor((elapsed/glyph.period+glyph.offset)*light.Count)%light.Count
			if index~=glyph.index then
				glyph.icon.ImageRectOffset=Vector2.new(index*light.Cell.X,glyph.y)
				glyph.index=index
			end
		end
	end
	advance(0)
	local ticker=Run.Heartbeat:Connect(advance)
	mark.Destroying:Once(function() ticker:Disconnect() end)
end
return Wordmark
