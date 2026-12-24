-- Hand-drawn letterforms with prefiltered coverage at each optical size.
-- Use a single live colour boundary per letter rather than multiple hard clips.
local D=require(script.Parent:WaitForChild("MenuTypeData"))
local tide=require(script.Parent:WaitForChild("GlassTide"))
local pool,failed
local Type={}
local function bake()
	local encoder=game:GetService("EncodingService")
	local bytes=encoder:DecompressBuffer(encoder:Base64Decode(buffer.fromstring(D.Pixels)),Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(bytes)==D.Size.X*D.Size.Y*4)
	local image=assert(game:GetService("AssetService"):CreateEditableImage({Size=D.Size}))
	image:WritePixelsBuffer(Vector2.zero,D.Size,bytes)
	return {image=image,content=Content.fromObject(image)}
end
function Type.ready()
	if failed then return false end
	if not pool then
		local ok,result=pcall(bake)
		if not ok then
			failed=true
			warn("[MenuType] using vector fallback",result)
			return false
		end
		pool=result
	end
	return true
end
local center=Vector2.one*.5
local cp=ColorSequenceKeypoint.new
local ramps={}
function Type.color(ink,foam)
	local key=ink:ToHex()..foam:ToHex()
	if not ramps[key] then
		local glint=foam:Lerp(Color3.new(1,1,1),.43)
		ramps[key]=ColorSequence.new({
			cp(0,foam),cp(.441,foam),cp(.474,glint),
			cp(.513,ink:Lerp(foam,.14)),cp(.57,ink),cp(1,ink),
		})
	end
	return ramps[key]
end
function Type.new(letter,ch)
	if ch==" " then return end
	local p=Instance.new("ImageLabel")
	p.Name="Glyph_"..ch
	p.BorderSizePixel=0
	p.BackgroundTransparency=1
	p.ImageContent=pool.content
	p.ResampleMode=Enum.ResamplerMode.Default
	p.Active=false
	p.Selectable=false
	p.AnchorPoint=center
	p.Position=UDim2.fromScale(.5,.5)
	p.ZIndex=letter.face.ZIndex
	local g=Instance.new("UIGradient")
	g.Name="Ink"
	g.Rotation=90
	g.Parent=p
	p.Parent=letter.face
	letter.glyph=p
	letter.char=ch
	letter.fade=g
end
function Type.resize(l,cap)
	local strike=D.Heights[1]
	for _,height in D.Heights do
		if math.abs(height-cap)<=math.abs(strike-cap) then strike=height end
	end
	local r=D.Strikes[strike][l.char]
	local w=math.floor(r[3]*cap/strike+.5)
	local h=math.floor(r[4]*cap/strike+.5)
	l.glyph.ImageRectOffset=Vector2.new(r[1],r[2])
	l.glyph.ImageRectSize=Vector2.new(r[3],r[4])
	l.glyph.Size=UDim2.fromOffset(w,h)
	l.glyph.Position=UDim2.fromOffset(math.floor((l.face.Size.X.Offset-w)*.5)+w*.5,(cap-h)*.5+h*.5)
	l.capScale=cap/h
	l.half=w*.41
end
function Type.set(l,level,channel,tint,x,size,slope)
	local g=l.fade
	local tilt=slope or 0
	if channel and tint>0 and size.X>0 and level>-.2 and level<1.2 then
		local a,b=(x-l.half)/size.X,(x+l.half)/size.X
		tilt=(tide.level(channel,b)-tide.level(channel,a))*size.Y/(2*l.half)
	end
	-- Keep the wash at its actual fractional height. A crossing can bisect
	-- a thin stroke, and the colour change remains smooth inside its mask.
	local cut=math.clamp((level-.5)*l.capScale,-.7,.7)
	local angle=90+math.deg(math.atan(tilt))
	if not l.angle or math.abs(angle-l.angle)>.15 then g.Rotation=angle l.angle=angle end
	if not l.offset or math.abs(cut-l.offset)>.0015 then
		g.Offset=Vector2.new(0,cut)
		l.offset=cut
	end
end
return Type
