local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local PointerData = require(script.Parent:WaitForChild("LiquidPointerData"))

local Tide=require(script.Parent:WaitForChild("GlassTide"))
local LiquidSkin = {}
local sizes = {
	{ "Wide", 144, 40, 12 },
	{ "Slot", 240, 40, 15 },
	{ "Card", 96, 54, 10 },
	{ "Square", 56, 56, 11 },
}
local jobs = {}
local contents = {}
local prepared = false
local activeKeys
local diagnostics
local Spring=require(script.Parent:WaitForChild("MeniscusMotion"))
local lanes={}
local pointedTarget,pointedInset
local tau = math.pi * 2
local alphaStride = 0x1000000
local glassAlpha = 154
local lip=PointerData.Lip
-- Reserve headroom for a reflected sky line. The colour multiplier is
-- compensated once on the parent, including the stretched part of the glass.
local bodyRGB=lip.Canvas*0x10101
local polish=table.create(101)
for shine=0,100 do
	polish[shine]=math.floor(lip.Canvas+(255-lip.Canvas)*shine*.01+.5)*0x10101
end
local function matte(field,offset)
	local a=lip.Canvas/255
	local function channel(i) return math.round(buffer.readu8(field,offset+i)*a) end
	return channel(0)+channel(1)*256+channel(2)*65536
end
function LiquidSkin.tint(color)
	local m=255/lip.Canvas
	return Color3.new(math.min(1,color.R*m),math.min(1,color.G*m),math.min(1,color.B*m))
end

local art = require(script.Parent:WaitForChild("WaterSurfaceData"))
local encoding = game:GetService("EncodingService")
local function makeJob(width, height, radius, field)
	local size = Vector2.new(width,height)
	local pixels = buffer.create(width*height*4)
	local moving = {}
	local halfX, halfY = width*.5-PointerData.Inset, height*.5-PointerData.Inset
	for y = 0, height-1 do
		local dy = y+.5-height*.5
		for x = 0, width-1 do
			local dx = x+.5-width*.5
			local qx,qy = math.abs(dx)-halfX+radius, math.abs(dy)-halfY+radius
			local outsideX,outsideY = math.max(0,qx),math.max(0,qy)
			local distance = math.sqrt(outsideX*outsideX+outsideY*outsideY) + math.min(math.max(qx,qy),0)-radius
			local offset = (y*width+x)*4
			local boundary = (buffer.readu8(field,offset+3)-128)/16
			if boundary < -3.35 then
				buffer.writeu32(pixels,offset,matte(field,offset)+glassAlpha*alphaStride)
			elseif boundary <= PointerData.Inset then
				-- Одинаковое смещение вдоль нормали исключает разрывы у гребня.
				local nx,ny = 0,0
				if outsideX+outsideY > 0 then
					local length = math.sqrt(outsideX*outsideX+outsideY*outsideY)
					nx,ny = math.sign(dx)*outsideX/length,math.sign(dy)*outsideY/length
				elseif qx > qy then
					nx = math.sign(dx)
				else
					ny = math.sign(dy)
				end
				local u,v = (dx-distance*nx)/halfX,(dy-distance*ny)/halfY
				-- Фаза по длине скруглённого периметра, без сжатия волн на торцах.
				local a,b = halfX-radius,halfY-radius
				local quarter = a+b+radius*math.pi*.5
				local arc = math.min(math.abs(dy),b) + radius*math.atan2(math.abs(ny),math.abs(nx))
					+ math.max(0,a-math.abs(dx))
				if dx < 0 then arc=2*quarter-arc end
				local bearing = math.sign(dy)*arc*math.pi*.5/quarter + width*.017
				table.insert(moving,{offset=offset,distance=boundary,x=u,y=v,lift=math.max(0,1-u*u)^2,shine=math.max(0,-ny),
					sin3=math.sin(bearing*3)*1.28,cos3=math.cos(bearing*3)*1.28,
					sin7=math.sin(bearing*7+.82)*.64,cos7=math.cos(bearing*7+.82)*.64})
			end
		end
	end
	return { radius=radius, aspect=halfX/halfY, pixels=pixels, moving=moving, size=size, updated=-math.huge }
end

local function render(job, time)
	-- Both waves use the same slow direction but different wavelengths.
	-- The circular angle has no discontinuity at the texture's perimeter seam.
	local phase = time*tau/PointerData.Period
	local sin3,cos3=math.sin(phase*3),math.cos(phase*3)
	local sin7,cos7=math.sin(phase*7),math.cos(phase*7)
	local p = job.pointer
	local hover = p and p.hover * PointerData.CentreLift * (.62 + math.sin(phase * PointerData.PulseCycles) * .38) or 0
	local pull = p and p.value * PointerData.Stretch or 0
	local spread = PointerData.StreamWidth
	local spreadSquared = spread * spread
	local influence = 6 * spread * spread
	local deform = pull > .01 or p and p.compression > .01
	local feather = PointerData.Feather
	-- Оставляем полностью прозрачный край даже у соседних ячеек атласа.
	local limit = PointerData.Inset - feather - .5
	for _, pixel in job.moving do
		local wave = pixel.sin3*cos3-pixel.cos3*sin3+pixel.sin7*cos7-pixel.cos7*sin7
		if deform then
			local dx,dy = (pixel.x-p.x)*job.aspect, pixel.y-p.y
			local distance2 = dx*dx+dy*dy
			if distance2 < influence then
				local attenuation = math.exp(-distance2/spreadSquared)
				local flow = pull * attenuation
				local room = limit-wave
				wave += room * flow / (room+flow) - p.compression * attenuation
			end
		end
		if hover > 0 then
			-- На торцах lift равен нулю. Гребень внутри кнопки остаётся в пределах ячейки атласа.
			local mix = pixel.lift*p.hover
			wave = wave*(1-mix) + math.min(limit,hover*pixel.lift + wave*(1-hover/limit))*mix
		end
		local depth=wave-pixel.distance
		if job.depth then
			buffer.writeu8(job.depth,pixel.offset/4,math.clamp(math.floor(128.5+depth*lip.Precision),0,255))
		end
		local shine=(lip.Side+(lip.Sun-lip.Side)*pixel.shine)*math.max(0,1-math.abs(depth-lip.Offset)*lip.Sharp)
		local alpha = math.floor(math.clamp((depth+feather)/(2*feather),0,1)*(glassAlpha+shine)+.5)
		buffer.writeu32(job.pixels,pixel.offset,polish[math.floor(shine+.5)]+alpha*alphaStride)
	end
	job.updated=time
end

-- The active tile includes the overhang around the button. Body, neck and
-- trailing glass share a single alpha field, draw order, tint and gradient.
local padding=PointerData.Padding
local inset=Vector2.one*padding
local function reset(job,atlas,stride)
	local ox,oy=job.x-padding,job.y-padding
	local size=job.size+inset*2
	for row=0,size.Y-1 do
		buffer.fill(atlas,((row+oy)*stride+ox)*4,0,size.X*4)
	end
end

-- Work in signed distances until the last pass. In particular a highlight
-- on the old body is NOT coverage. It has to disappear inside a new neck.
local step=lip.Precision
local span=PointerData.Origins[2].X-PointerData.Origins[1].X
local field=buffer.create(span*(PointerData.Origins[3].Y-PointerData.Origins[1].Y))
local clamp=math.clamp
local xmin,xmax,ymin,ymax
local floor,sqrt,min,max=math.floor,math.sqrt,math.min,math.max
local get,put=buffer.readu8,buffer.writeu8
local function startFilm()
	buffer.fill(field,0,0)
	xmin,xmax,ymin,ymax=span,-span,span,-span
end

-- Sweep a tapered segment in UI pixels. This also covers the fine endpoints
-- on wide, non-square texels without leaving a row of circular scallops.
local function sweep(job,a,b,r0,r1,unit)
	local ax,ay,bx,by=a.X,a.Y,b.X,b.Y
	local vx,vy=bx-ax,by-ay
	local weight=1/max(.0001,vx*vx+vy*vy)
	local dx,dy=1/unit.X,1/unit.Y
	local g=min(unit.X,unit.Y)
	local margin=lip.Blend+PointerData.Feather
	local left=max(1-padding,floor(min(ax-r0,bx-r1)*unit.X-margin))
	local right=min(job.size.X+padding-2,math.ceil(max(ax+r0,bx+r1)*unit.X+margin))
	local low=max(1-padding,floor(min(ay-r0,by-r1)*unit.Y-margin))
	local high=min(job.size.Y+padding-2,math.ceil(max(ay+r0,by+r1)*unit.Y+margin))
	xmin,xmax,ymin,ymax=min(xmin,left),max(xmax,right),min(ymin,low),max(ymax,high)
	local dr=r1-r0
	for y=low,high do
		local rel=(y+.5)*dy-ay
		local idx=(y+padding)*span+left+padding
		local x=(left+.5)*dx-ax
		for _=left,right do
			local t=clamp((x*vx+rel*vy)*weight,0,1)
			local ux,uy=x-vx*t,rel-vy*t
			local d=(r0+dr*t-sqrt(ux*ux+uy*uy))*g
			local sample=128+d*step
			if sample>get(field,idx) then put(field,idx,min(255,floor(sample+.5))) end
			x+=dx
			idx+=1
		end
	end
end

local function glaze(job,out,stride,pressure)
	local w,h=job.size.X,job.size.Y
	local distance=job.depth
	local blend=lip.Blend
	local feather=PointerData.Feather
	for y=ymin,ymax do
		local i=(y+padding)*span+padding+xmin
		local k=y*w+xmin
		local row=y>=0 and y<h
		for x=xmin,xmax do
			local d=get(field,i)
			local base=row and x>=0 and x<w and get(distance,k) or 0
			local mix=max(0,blend*step-math.abs(d-base))/(blend*step)
			put(field,i,min(255,floor(max(base,d)+.25*blend*step*mix*mix+.5)))
			k+=1
			i+=1
		end
	end
	for y=ymin+1,ymax-1 do
		local i=(y+padding)*span+padding+xmin+1
		local at=((y+job.y)*stride+job.x+xmin+1)*4
		for x=xmin+1,xmax-1 do
			local d=(get(field,i)-128)/step
			if d>-feather and d<lip.Band then
				local ny=(get(field,i+span)-get(field,i-span))/(2*step)
				local lit=lip.Side+(lip.Sun-lip.Side)*clamp(ny,0,1)
				local fade=clamp((d+feather)/(2*feather),0,1)
				local shine=lit*max(0,1-math.abs(d-lip.Offset)*lip.Sharp)
				local a=fade*(glassAlpha+shine)
				if pressure<1 then a=a*pressure+get(out,at+3)*(1-pressure) end
				buffer.writeu32(out,at,polish[floor(shine+.5)]+floor(a+.5)*alphaStride)
			elseif d>=lip.Band and get(out,at+3)~=glassAlpha then
				local alpha=glassAlpha*pressure+get(out,at+3)*(1-pressure)
				buffer.writeu32(out,at,bodyRGB+floor(alpha+.5)*alphaStride)
			end
			i+=1
			at+=4
		end
	end
end

-- Intersect the live alpha field after this frame's waves and cursor pull.
-- Even a corner uses exactly the pixels sampled by OnePieceLiquidBody.
local function shoreline(job,x,y,nx,ny)
	local w,h=job.size.X,job.size.Y
	local px,py=x+nx*4,y+ny*4
	local old=0
	for i=0,23 do
		local ix,iy=math.floor(px),math.floor(py)
		local alpha=0
		if ix>=0 and ix<w and iy>=0 and iy<h then
			alpha=buffer.readu8(job.pixels,(iy*w+ix)*4+3)
		end
		if alpha>=88 then
			local f=(alpha-88)/math.max(1,alpha-old)*.38-.63
			return px+nx*f,py+ny*f
		end
		old=alpha
		px-=nx*.38
		py-=ny*.38
	end
	return x-nx,y-ny
end

local function wetPoint(job,point,size)
	local mid=job.size*.5
	local v=point/size*job.size-mid
	local core=mid-Vector2.one*(PointerData.Inset+job.radius)
	local box=Vector2.new(math.clamp(v.X,-core.X,core.X),math.clamp(v.Y,-core.Y,core.Y))
	local n=v-box
	if n.Magnitude<.001 then return point end
	n=n.Unit
	local edge=box+n*job.radius+mid
	local x,y=shoreline(job,edge.X,edge.Y,n.X,n.Y)
	return Vector2.new(x,y)/job.size*size
end

-- Three vertical samples give the centre-line displacement perceived by the
-- overlapping water layers, including the independent pointer variant.
local function followWave(job)
	local w,h=job.size.X,job.size.Y
	local function shift(x)
		local _,a=shoreline(job,w*x,PointerData.Inset,0,-1)
		local _,b=shoreline(job,w*x,h-PointerData.Inset,0,1)
		return (a+b-h)*.5/h
	end
	job.left,job.center,job.right=shift(.15),shift(.50),shift(.85)
end
local fronts={}
function LiquidSkin.bind(channel,texture)
	Tide.bind(channel,fronts[texture])
end
function LiquidSkin.surface(job)
	local ref=job and fronts[job]
	if ref then return ref.left or 0,ref.center or 0,ref.right or 0 end
	return 0,0,0
end

local function drawFlow(job, elapsed, out, stride)
	local body = job.body
	local p = job.pointer
	if not body or not body.Parent or p.intensity<.027 or not p.foot then return end
	local size=body.AbsoluteSize
	if size.X<1 or size.Y<1 then return end
	local unit=job.size/size
	local foot=wetPoint(job,p.foot,size)
	local d=p.tip-p.foot
	if d.Magnitude<.45 then return end
	local dir=d.Unit
	local tangent=Vector2.new(-dir.Y,dir.X)
	local length=math.min(d.Magnitude,(padding-4)/math.max(math.abs(dir.X*unit.X),math.abs(dir.Y*unit.Y),.01))
	local scale=math.clamp(math.min(size.X,size.Y)/43,.52,1.08)
	local t=elapsed*PointerData.FlowRate
	local strength=math.min(1,p.intensity*1.55,(length-.45)*.34)
	-- Surface tension pushes the broad base back first. At the final few
	-- pixels the wake must be smaller than the tip, not a lingering lump.
	local width=PointerData.FlowRadius*scale*math.min(1,.13+.088*length)
	local spacing=PointerData.FlowSpread*scale*math.min(1,.22+length*.062)
	-- A single drooping crest separates into fine tips. The flanks peel
	-- from that crest at different rates as the handle moves.
	startFilm()
	local drift=math.sin(t*3.47+job.phase)
	for branch=0,2 do
		local side=branch==1 and -1 or branch==2 and 1 or 0
		local time=t+side*.37
		local reach=length*(side==0 and 1 or .59+.12*math.sin(4.3*time+side))
		local root=wetPoint(job,p.foot+tangent*(side*spacing*.46),size)
		local slices=math.max(7,math.ceil((reach+width)*lip.Detail))
		local previous,lastRadius
		for i=0,slices do
			local unitStep=i/slices
			local u=unitStep*(1.62-.62*unitStep)
			local back=1-u
			local pulse=math.sin(math.pi*u)
			local sway=spacing*(.17*drift+.11*math.sin(3.14*u+time*3.02))*pulse
			local bend=side*spacing*(.41*u+.14*pulse)+sway
			local pt=root:Lerp(foot+dir*reach,u)+tangent*bend-dir*width*.84*back^3
			local bodyRadius=side==0 and .57+2.42*back^2.26 or .32+1.43*back^2.35
			local radius=width*(bodyRadius+.22*u^8+.093*pulse*math.cos(u*12-time*5))
			if previous then sweep(job,previous,pt,lastRadius,radius,unit) end
			previous,lastRadius=pt,radius
		end
	end
	glaze(job,out,stride,strength)
end

-- The padding changes the sampled texture only. Its children keep the same
-- coordinates as the unpadded control, including during handoff at a corner.
function LiquidSkin.fit(edge,texture)
	local job=texture and fronts[texture]
	local pad=job and job.pointer and inset/job.size or Vector2.zero
	edge.Position=UDim2.fromScale(-pad.X,-pad.Y)
	edge.Size=UDim2.fromScale(1+2*pad.X,1+2*pad.Y)
	local frame=edge:FindFirstChild("Suspension")
	if frame then
		frame.Size=UDim2.fromScale(1/(1+2*pad.X),1/(1+2*pad.Y))
	end
end

local function forget(i,job)
	job.target,job.body,job.drawn=nil,nil,false
	lanes[i]=nil
end

-- Reserve the previous UV cells until their own motion has ended. The most
-- settled tail yields first if more than three controls are crossed rapidly.
function LiquidSkin.beginPointer(target,guiInset,now)
	pointedTarget,pointedInset=target,guiInset
	local assigned=false
	local slot,least=nil,math.huge
	for i,job in lanes do
		local obj=job.target
		if not obj or not obj.Parent or not job.body.Parent or GuiService.ReducedMotionEnabled then
			forget(i,job)
		elseif target==obj then
			assigned=true
			job.untilTime=nil
		else
			job.untilTime=job.untilTime or now+PointerData.ReleaseTime
			if job.untilTime<=now or not job.drawn then
				forget(i,job)
			else
				local p=job.pointer
				local tension=(p.extent or 0)*p.intensity+p.value+p.hover+(job.untilTime-now)
				if tension<least then slot,least=i,tension end
			end
		end
	end
	if target and not assigned and slot then
		for i=1,#PointerData.Origins do
			if not lanes[i] then return end
		end
		forget(slot,lanes[slot])
	end
end

function LiquidSkin.choose(button,body,variants,texture,active)
	local found
	local best
	for i=1,#PointerData.Origins do
		local job=lanes[i]
		if job and job.target==button then
			if variants.Pointer[i]==job.tex then
				found=job
				break
			end
			forget(i,job)
			job=nil
		end
		if not job and not best then best=i end
	end
	if not found and pointedTarget==button and best then
		local i=best
		if lanes[i] then forget(i,lanes[i]) end
		found=fronts[variants.Pointer[i]]
		found.pointer=Spring.new()
		found.target,found.body,found.phase=button,body,texture.phase
		found.untilTime,found.drawn=nil,false
		lanes[i]=found
	end
	if found then
		active[found.key]=true
		if found.drawn then return found.tex end
	end
	active[fronts[texture].key]=true
	return texture
end

local function updatePointer(job,dt)
	local target=job.target
	local pos
	if target==pointedTarget and target.AbsoluteSize.X>0 and target.AbsoluteSize.Y>0 then
		pos=(UserInputService:GetMouseLocation()-pointedInset-target.AbsolutePosition)/target.AbsoluteSize
	end
	Spring.step(job,dt,pos,pos and target:GetAttribute("LiquidHover"))
end

function LiquidSkin.prepare()
	if prepared then return contents end
	prepared = true
	-- Roblox displays changes to only one EditableImage per frame. All nine
	-- styles/phases share one atlas, so every visible button advances together.
	local atlasSize=PointerData.Atlas
	local ok,atlas=pcall(AssetService.CreateEditableImage,AssetService,{Size=atlasSize})
	if not ok or not atlas then return contents end
	local atlasPixels=buffer.create(atlasSize.X*atlasSize.Y*4)
	-- In ordinary weather all motion is in the lower band of the atlas.
	-- Keep the upload bounded to that band, even on a 144 Hz display.
	local glassStart=PointerData.Origins[1].Y
	local lowerPosition=Vector2.new(0,glassStart)
	local lowerSize=atlasSize-lowerPosition
	local lower=buffer.create(lowerSize.X*lowerSize.Y*4)
	local function upload(dyed)
		if dyed then
			atlas:WritePixelsBuffer(Vector2.zero,atlasSize,atlasPixels)
		else
			buffer.copy(lower,0,atlasPixels,glassStart*atlasSize.X*4,buffer.len(lower))
			atlas:WritePixelsBuffer(lowerPosition,lowerSize,lower)
		end
	end
	local content=Content.fromObject(atlas)
	local function copy(job)
		local width=job.size.X
		for row=0,job.size.Y-1 do
			buffer.copy(atlasPixels,((job.y+row)*atlasSize.X+job.x)*4,job.pixels,row*width*4,width*4)
		end
	end
	for _,spec in sizes do
		local name,width,height,radius=table.unpack(spec)
		local field=encoding:DecompressBuffer(encoding:Base64Decode(buffer.fromstring(art[name].pixels)),Enum.CompressionAlgorithm.Zstd)
		assert(buffer.len(field)==width*height*4)
		local variants={}
		local at=PointerData.Banks[name]
		for variant=1,3 do
			local job=makeJob(width,height,radius,field)
			job.key=name..":"..variant
			job.phase=({0,.173,.419})[variant]*PointerData.Period
			job.x,job.y=at.X+(variant-1)*width,at.Y
			render(job,job.phase)
			copy(job)
			variants[variant]={content=content,offset=Vector2.new(job.x,job.y),size=job.size,phase=job.phase}
			fronts[variants[variant]]=job
			table.insert(jobs,job)
		end
		variants.Pointer={}
		-- Share the immutable signed-distance samples. Only the small RGBA
		-- scratch and motion state belong to an individual switchable cell.
		local master=fronts[variants[1]]
		for port,origin in PointerData.Origins do
			local reactive=table.clone(master)
			reactive.depth=buffer.create(width*height)
			for k=0,width*height-1 do
				if buffer.readu8(master.pixels,k*4+3)>0 then buffer.writeu8(reactive.depth,k,255) end
			end
			reactive.pixels=buffer.create(buffer.len(master.pixels))
			buffer.copy(reactive.pixels,0,master.pixels)
			reactive.key=name..":Pointer"..port
			reactive.port=port
			reactive.base=origin+inset
			reactive.x,reactive.y=reactive.base.X,reactive.base.Y
			reactive.pointer=Spring.new()
			reactive.tex={content=content,offset=origin,size=reactive.size+inset*2}
			variants.Pointer[port]=reactive.tex
			fronts[reactive.tex]=reactive
			table.insert(jobs,reactive)
		end
		contents[name]=variants
	end
	atlas:WritePixelsBuffer(Vector2.zero,atlasSize,atlasPixels)
	if #jobs > 0 then
		local elapsed,latest,ambient = 0,-1,-1
		RunService.RenderStepped:Connect(function(dt)
			elapsed+=dt
			if GuiService.ReducedMotionEnabled then
				local unpoint=false
				for i,job in lanes do
					reset(job,atlasPixels,atlasSize.X)
					forget(i,job)
					unpoint=true
				end
				if Tide.render(elapsed,atlasPixels,atlasSize.X,false) or unpoint then
					atlas:WritePixelsBuffer(Vector2.zero,atlasSize,atlasPixels)
				end
				return
			end
			local step=elapsed-latest
			if step<PointerData.FastStep and step>=0 then return end
			latest=elapsed
			local steady=elapsed-ambient>=PointerData.FillStep
			if steady then ambient=elapsed end
			local begin=diagnostics and os.clock()
			local rendered=0
			local pointed=false
			for _,job in jobs do
				if (job.pointer or steady) and (not activeKeys or activeKeys[job.key]) then
					if job.pointer then
						if not job.target or not job.target.Parent or lanes[job.port]~=job then continue end
						updatePointer(job,math.min(.1,step))
						pointed=true
					end
					render(job,elapsed+(job.phase or 0))
					followWave(job)
					if job.pointer then
						reset(job,atlasPixels,atlasSize.X)
						job.drawn=true
					end
					copy(job)
					if job.pointer then drawFlow(job,elapsed,atlasPixels,atlasSize.X) end
					rendered+=1
					if diagnostics then diagnostics.updates[job.key]=(diagnostics.updates[job.key] or 0)+1 end
				end
			end
			local dyed=Tide.render(elapsed,atlasPixels,atlasSize.X,pointed)
			if rendered>0 or dyed then upload(dyed) end
			if diagnostics then
				if rendered>0 then diagnostics.writes+=1 end
				if RunService:IsStudio() and script:GetAttribute("TraceSprings") then
					script:SetAttribute("SpringFrame",game.HttpService:JSONEncode(LiquidSkin.getSprings()))
				end
				diagnostics.frames+=1
				local cpu=os.clock()-begin
				diagnostics.cpuSeconds+=cpu
				diagnostics.peakSeconds=math.max(diagnostics.peakSeconds,cpu)
				if #diagnostics.samples<240 then table.insert(diagnostics.samples,cpu) end
				diagnostics.active=rendered
				if elapsed-(diagnostics.lastReport or 0)>.25 then
					diagnostics.lastReport=elapsed
					script:SetAttribute("LiquidFrames",diagnostics.frames)
					script:SetAttribute("LiquidWrites",diagnostics.writes)
					script:SetAttribute("LiquidActive",rendered)
					script:SetAttribute("LiquidMeanCPUms",diagnostics.cpuSeconds/diagnostics.frames*1000)
					local samples=table.clone(diagnostics.samples);table.sort(samples)
					script:SetAttribute("LiquidP95CPUms",(samples[math.max(1,math.ceil(#samples*.95))] or 0)*1000)
				end
			end
		end)
	end
	return contents
end

function LiquidSkin.setActiveKeys(keys)
	activeKeys=keys
	for i,job in lanes do
		if not keys[job.key] then forget(i,job) end
	end
end

function LiquidSkin.pointerPosition()
	if GuiService.ReducedMotionEnabled or not UserInputService.MouseEnabled then return nil end
	local input=UserInputService:GetLastInputType()
	if input == Enum.UserInputType.Touch or input.Name:sub(1,7) == "Gamepad" then return nil end
	local cursor=UserInputService:GetMouseLocation()
	if cursor.X < 0 or cursor.Y < 0 then return nil end
	return cursor, GuiService:GetGuiInset()
end

-- Opt-in counters for Studio QA; no timers/counters in the normal path.
function LiquidSkin.setDiagnostics(enabled)
	diagnostics=enabled and {frames=0,writes=0,cpuSeconds=0,peakSeconds=0,updates={},samples={},active=0} or nil
end
function LiquidSkin.getSprings()
	if not RunService:IsStudio() then return nil end
	local result={}
	for i,job in lanes do
		local p=job.pointer
		result[job.target.Name]={cell=i,force=p.intensity,length=p.extent or 0,compression=p.compression,releasing=p.returning}
	end
	return result
end
function LiquidSkin.getDiagnostics()
	if not diagnostics then return nil end
	local copy=table.clone(diagnostics)
	copy.updates=table.clone(diagnostics.updates)
	copy.samples=table.clone(diagnostics.samples)
	return copy
end

script:GetAttributeChangedSignal("LiquidMeasure"):Connect(function()
	LiquidSkin.setDiagnostics(script:GetAttribute("LiquidMeasure")==true)
end)

return LiquidSkin
