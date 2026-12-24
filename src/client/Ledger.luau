-- Shared soft wash behind the writing. One alpha field per material,
-- independent of the number of objectives. No strokes or rectangular outlines.
local data=require(script.Parent:WaitForChild("LedgerData"))
local fade=require(script.Parent:WaitForChild("MistData"))
local gallery=require(script.Parent:WaitForChild("RelicGallery"))
local images={}
local function ease(t)
	t=math.clamp(t,0,1)
	return t*t*(3-2*t)
end
local function pigment(isPanel)
	local size=isPanel and Vector2.one*fade.Size or fade.RowSize
	local w,h=size.X,size.Y
	local raw=buffer.create(w*h*4)
	for x=0,w-1 do
		local u=x/(w-1)
		local axis=.51+.042*math.sin(11*u)+.028*math.sin(24*u-.31)
		local bulge=.47+.047*math.sin(21*u+1.6)+.02*math.cos(45*u)
		for y=0,h-1 do
			local a
			if isPanel then
				local tx=math.max(0,1-math.min(x,w-1-x)/fade.Inset)
				local ty=math.max(0,1-math.min(y,h-1-y)/fade.Inset)
				a=1-ease(math.sqrt(tx*tx+ty*ty))
			else
				local v=y/(h-1)
				local k=math.abs(v-axis)
				local grit=math.noise(u*8,v*3,.441)
				local wash=ease((bulge+.081*grit-k)*3.93)
				local streak=ease(1-math.abs(v-axis+.34+.021*grit)*38)
				a=math.min(1,wash*(.8+.16*grit)+streak*.32)*ease(u*12)*ease((1-u)*7)
			end
			buffer.writeu32(raw,4*(x+y*w),0xffffff+math.round(255*a)*0x1000000)
		end
	end
	local image=game:GetService("AssetService"):CreateEditableImage({Size=size})
	if image then image:WritePixelsBuffer(Vector2.zero,size,raw) end
	return image or false
end

local function attach(host,isPanel,ready,tint)
	host.BackgroundTransparency=1
	host.BorderSizePixel=0
	if images[isPanel]==nil then
		local ok,img=pcall(pigment,isPanel)
		images[isPanel]=ok and img or false
	end
	local skin=Instance.new("ImageLabel")
	skin.Name="LedgerSurface"
	skin.ZIndex=math.max(0,host.ZIndex-1)
	skin.BorderSizePixel=0
	skin.BackgroundTransparency=1
	local pad=isPanel and fade.Inset or 0
	skin.Position=UDim2.fromOffset(-pad,-pad)
	skin.Size=UDim2.new(1,pad*2,1,pad*2)
	tint=tint or (isPanel and fade.Shade or (ready and fade.Ready or fade.Row))
	if images[isPanel] then
		skin.ImageContent=Content.fromObject(images[isPanel])
		if isPanel then
			skin.ScaleType=Enum.ScaleType.Slice
			skin.SliceCenter=Rect.new(fade.Inset,fade.Inset,fade.Size-fade.Inset,fade.Size-fade.Inset)
			skin.SliceScale=fade.Scale
		end
		skin.ImageColor3=tint
		skin.ImageTransparency=isPanel and fade.Alpha or fade.RowAlpha
	else
		skin.BackgroundTransparency=isPanel and fade.Alpha or fade.RowAlpha
		skin.BackgroundColor3=tint
		local gradient=Instance.new("UIGradient",skin)
		gradient.Transparency=fade.Fallback
		local round=Instance.new("UICorner",skin)
		round.CornerRadius=UDim.new(.34,0)
	end
	skin.Parent=host
	return skin
end

local function progress(parent,size,pos,amount,color)
	local back=Instance.new("Frame")
	back.Name="Current"
	back.BorderSizePixel=0
	back.Size,back.Position=size,pos
	back.BackgroundColor3=fade.Trail
	back.BackgroundTransparency=.45
	back.Parent=parent
	local fraction=math.clamp(amount,0,1)
	if fraction>0 then
		local flow=Instance.new("Frame")
		flow.Name="Stream"
		flow.Size=UDim2.fromScale(fraction,1)
		flow.BackgroundColor3=Color3.new(1,1,1)
		flow.BorderSizePixel=0
		local grad=Instance.new("UIGradient",flow)
		grad.Color=ColorSequence.new(color:Lerp(fade.Trail,.42),color)
		flow.Parent=back
	end
	local marker=Instance.new("Frame")
	marker.AnchorPoint=Vector2.one*.5
	marker.Size=UDim2.fromOffset(size.Y.Offset+2,size.Y.Offset+2)
	marker.Position=UDim2.fromScale(fraction,.5)
	marker.Rotation=45
	marker.BorderSizePixel=0
	marker.BackgroundColor3=fraction>0 and color or fade.Wax
	marker.Parent=back
	return back
end

return {attach=attach,style=data,ink=fade,seal=gallery.seal,progress=progress}
