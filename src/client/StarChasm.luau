-- Fault Grotto. The rock under the feet and the pool share coordinates
-- with the Blender source. The invisible locator is never a rendered base.
local Assets=game:GetService("AssetService")
local Gui=game:GetService("GuiService")
local Run=game:GetService("RunService")
local D=require(script.Parent:WaitForChild("StarChasmData"))
local Import=require(script.Parent:WaitForChild("AtmosphereMesh"))
local Manifest=require(script.Parent:WaitForChild("FaultGrottoData"))
local StarChasm={}

local projections={
	Pool=function(p) return Vector2.new(p.X-.16*p.Z,p.Z+.14*p.X)/D.WaterTile end,
	Veil=function(p) return Vector2.new(p.X*1.73,p.Z-p.Y)/D.SheetTile end,
	Seep=function(p) return Vector2.new(p.X,p.Z-p.Y)/D.SheetTile end,
}

local function locator(chamber,name,point)
	local anchor=Instance.new("Part")
	anchor.Name=name
	anchor.Anchored=true
	anchor.CanCollide,anchor.CanTouch,anchor.CanQuery,anchor.CastShadow=false,false,false,false
	anchor.Transparency=1
	anchor.Size=Vector3.one*.1
	anchor.Position=point
	anchor.Parent=chamber
	return anchor
end

-- Two warped travelling fields sampled along different currents. The doubled
-- rows let us scroll on both axes with a single packed addition per texel.
local function current(chamber,images)
	local spec=require(script.Parent:WaitForChild("RillSpectrumData"))
	local enc=game:GetService("EncodingService")
	local packed=enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(spec.Slopes)),Enum.CompressionAlgorithm.Zstd)
	local n=spec.Size
	assert(buffer.len(packed)==n*n*4,"faulty slope data")
	local source=buffer.create(n*n*8)
	for row=0,2*n-1 do
		buffer.copy(source,row*n*4,packed,row*n*2,n*2)
		buffer.copy(source,row*n*4+n*2,packed,row*n*2,n*2)
	end
	local size=Vector2.one*n
	local function image()
		local raw=assert(Assets:CreateEditableImage({Size=size}),"grotto image budget")
		table.insert(images,raw)
		return raw
	end
	local normals,roughness=image(),image()
	local bytes=buffer.create(n*n*4)
	buffer.fill(bytes,0,D.Gloss)
	roughness:WritePixelsBuffer(Vector2.zero,size,bytes)
	local read,emit=buffer.readu16,buffer.writeu32
	local floor=math.floor
	local function write(t)
		local x0=floor(-D.Current.X*t)%n
		local y0=floor(-D.Current.Y*t)%n
		local x1=floor(-D.Riffle.X*t)%n
		local y1=floor(-D.Riffle.Y*t)%n
		local idx=0
		for row=0,n-1 do
			local a=(row+y0)%n*n*4+x0*2
			local b=((row+y1)%n+n)*n*4+x1*2
			for i=0,2*n-2,2 do
				-- Both fields are in [12,116]. The sum never carries into blue.
				emit(bytes,idx,0xfffd0000+read(source,a+i)+read(source,b+i))
				idx+=4
			end
		end
		normals:WritePixelsBuffer(Vector2.zero,size,bytes)
	end
	write(0)
	local surface=Assets:CreateSurfaceAppearanceAsync({
		NormalMap=Content.fromObject(normals),
		RoughnessMap=Content.fromObject(roughness),
	})
	if not chamber.Parent then surface:Destroy() return end
	surface.Name="ColdCurrent"
	surface:Clone().Parent=chamber.Veil
	surface:Clone().Parent=chamber.Seep
	surface.Parent=chamber.Pool
	return write
end

function StarChasm.build(parent,origin,onBatch)
	local chamber=Instance.new("Model")
	chamber.Name="StarChasm"
	chamber.Parent=parent
	local lights,images={},{}
	local heartbeat
	chamber.Destroying:Once(function()
		if heartbeat then heartbeat:Disconnect() end
		for _,image in images do image:Destroy() end
		table.clear(images)
	end)
	local ok,reason=pcall(Import.build,chamber,origin,Manifest,function(model,index,total)
		if onBatch then onBatch(index,total) end
		local tint=D.Finish[model.Name]
		if tint then model.Color=tint end
	end,projections)
	if not ok then
		chamber:Destroy()
		error(reason)
	end
	if not chamber.Parent then return end
	locator(chamber,"FootAnchor",origin+D.Foot)
	for i,source in D.Sources do
		local light=Instance.new("PointLight")
		light.Color,light.Brightness,light.Range=source[3],source[4],source[5]
		light.Shadows=source[6]==true
		light.Parent=locator(chamber,source[1],origin+source[2])
		lights[i]=light
	end
	local waterReady,write=pcall(current,chamber,images)
	if not waterReady then
		warn("[StarChasm] Surface ripples unavailable",write)
		for _,im in images do im:Destroy() end
		table.clear(images)
		write=nil
	end
	if not chamber.Parent then return end
	local shards,ice,crack=chamber.Refraction,chamber.Lustre,chamber.Fissure
	shards.LocalTransparencyModifier=D.WaterFade
	local original,depth=shards.CFrame,shards.Transparency
	local gleam,fracture=ice.Transparency,crack.Transparency
	local drops=require(script.Parent:WaitForChild("CaveRunoff"))(chamber,origin)
	local previous,clock=0,0
	heartbeat=Run.Heartbeat:Connect(function(dt)
		if not workspace:GetAttribute("InsideStar") then return end
		clock+=dt
		drops(clock,Gui.ReducedMotionEnabled)
		local tick=if Gui.ReducedMotionEnabled then 0 else math.floor(clock/D.Interval)
		if previous==tick then return end
		previous=tick
		local t=tick*D.Interval
		debug.profilebegin("CombatCore.Grotto")
		if write then write(t) end
		local pulse=math.sin(t*1.15)*.64+math.sin(t*.73)*.36
		for i,light in lights do
			local breath=tick==0 and 0 or math.sin(t*.61+i*2.08)
			light.Brightness=D.Sources[i][4]*(1+D.CrystalLight*breath)
		end
		shards.CFrame=original*CFrame.new(D.Quiver*math.sin(1.5*t),0,D.Quiver*math.sin(t*2.18))
		shards.Transparency=depth+math.sin(t*2.15)*D.Shimmer
		ice.Transparency=gleam+D.Fresnel*pulse
		chamber.Spindrift.Transparency=.52+.074*math.sin(4.35*t)+.028*math.cos(7*t)
		chamber.Inclusion.Transparency=.453+.08*math.sin(1.31*t+.47)
		crack.Transparency=fracture-D.CrystalBreathe*pulse
		debug.profileend()
	end)
	return CFrame.lookAt(origin+D.Eye,origin+D.Look)
end

return StarChasm
