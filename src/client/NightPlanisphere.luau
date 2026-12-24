-- Separate world planes share one frozen luminosity atlas. Depth testing
-- keeps the sky behind the mountain cut, individual branches and the moon.
local assets=game:GetService("AssetService")
local enc=game:GetService("EncodingService")
local gui=game:GetService("GuiService")
local freeze=require(script.Parent:WaitForChild("StaticPaint"))
local D=require(script.Parent:WaitForChild("SiderealData"))
local lunar=require(script.Parent:WaitForChild("LunarData"))
local colors=require(script.Parent:WaitForChild("LobbyWeatherData")).Firmament
local Sky={}
local cached,preparing
local function plate()
	if cached then return cached end
	if preparing then preparing.Event:Wait() return cached end
	preparing=Instance.new("BindableEvent")
	local transient
	local ok,res=pcall(function()
		local raw=enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(D.Luminosity)),Enum.CompressionAlgorithm.Zstd)
		assert(buffer.len(raw)==D.Size.X*D.Size.Y)
		local rgba=buffer.create(buffer.len(raw)*4)
		local pixels={}
		for i=0,255 do
			local t=i/255
			local r=math.round(146+109*t)
			local g=math.round(169+86*t)
			local alpha=math.round(255*t^.84)
			pixels[i]=0xff0000+r+g*256+alpha*16777216
		end
		for i=0,buffer.len(raw)-1 do
			buffer.writeu32(rgba,4*i,pixels[buffer.readu8(raw,i)])
		end
		transient=assert(assets:CreateEditableImage({Size=D.Size}),"skylight allocation")
		transient:WritePixelsBuffer(Vector2.zero,D.Size,rgba)
		return freeze(transient)
	end)
	if ok then cached=res
	else
		if transient then transient:Destroy() end
		warn("[NightPlanisphere]",res)
	end
	local done=preparing
	preparing=nil
	done:Fire()
	task.defer(function() done:Destroy() end)
	return cached
end

function Sky.window(parent,ref,key,location,wide,raw,brightness)
	local part=Instance.new("Part")
	part.Name=key
	part.Anchored,part.CanQuery,part.CanTouch,part.CanCollide,part.CastShadow=true,false,false,false,false
	part.Size=Vector3.new(wide,wide*raw[9]/raw[8],.05)
	part.CFrame=location
	part.Transparency=1
	local view=Instance.new("SurfaceGui")
	view.Name="Glass"
	view.Face=Enum.NormalId.Back
	view.SizingMode=Enum.SurfaceGuiSizingMode.FixedSize
	view.CanvasSize=Vector2.new(raw[8],raw[9])
	view.Brightness=brightness
	view.LightInfluence=0
	view.MaxDistance=3700
	view.AlwaysOnTop=false
	view.Enabled=false
	view.Parent=part
	local layer=Instance.new("ImageLabel")
	layer.Name="Emulsion"
	layer.BackgroundTransparency=1
	layer.BorderSizePixel=0
	layer.Size=UDim2.fromScale(1,1)
	layer.ImageContent=ref
	layer.ImageRectOffset=Vector2.new(raw[6],raw[7])
	layer.ImageRectSize=view.CanvasSize
	layer.ImageTransparency=1
	layer.Parent=view
	part.Parent=parent
	return part,view,layer
end
function Sky.valley(model,origin)
	local ref=plate()
	if not ref or not model.Parent then return function() end end
	local holder=Instance.new("Folder")
	holder.Name="Sidereal"
	local base=CFrame.lookAt(origin+lunar.CameraOffset,origin+lunar.CameraFocus)
	local layers={}
	for i,spec in D.Layers do
		local key,depth,x,y,width=table.unpack(spec)
		local anchor=base*CFrame.new(x*depth,y*depth,-depth)
		local part,view,label=Sky.window(holder,ref,key,anchor,width*depth,spec,D.Brightness)
		layers[i]={part=part,view=view,label=label,base=anchor,coeff=spec,color=colors[key]}
	end
	holder.Parent=model
	local off
	return function(t,flux,red)
		flux=math.clamp(flux or 0,0,1)
		if flux<.001 and off then return end
		off=flux<.001
		if game:GetService("RunService"):IsStudio() then holder:SetAttribute("Flux",math.round(flux*1000)/1000) end
		for i,l in layers do
			local s=l.coeff
			l.view.Enabled=not off
			if off then continue end
			local a=if gui.ReducedMotionEnabled then 0 else math.pi*2*t/colors.Period
			local dx=s[11]*s[2]*math.sin(a*(i+1))
			local dy=s[11]*s[2]*math.sin(a+i)*.42
			l.part.CFrame=l.base*CFrame.new(dx,dy,0)
			l.label.ImageColor3=l.color:Lerp(colors.Ember,red*.76)
			l.label.ImageTransparency=1-math.min(1,flux*s[10]*(1-red*.45))
		end
	end
end

function Sky.source()
	return plate(),D.Layers
end
return Sky
