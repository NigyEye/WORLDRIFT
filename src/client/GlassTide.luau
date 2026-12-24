-- Shared free surface. A local pour displaces neighbouring columns. Both
-- the glass and the clipped paths of each letter sample the same crests.
local D=require(script.Parent:WaitForChild("LiquidPointerData"))
local Film=require(script.Parent:WaitForChild("IchorFilm"))
local cells={}
local Tide={}
local count=D.Columns
local span=count-1
local clamp,abs,sin,cos=math.clamp,math.abs,math.sin,math.cos
local function get(k)
	local s=cells[k]
	if not s then
		local phase=k*2.39996323
		local rect=assert(D.Wells[k],"GlassTide channel outside atlas")
		s={offset=Vector2.new(rect[1],rect[2]),width=rect[3],height=rect[4],
			id=k,phase=phase,freq=6.9+sin(phase)*2.3,dir=k%2==0 and 1 or -1,
			x=.5,rise=0,t=0,pour=0,inlet=.5+.285*sin(phase),vx=0,age=0,
			lip=table.create(rect[3]),lake=table.create(rect[3]),
			jet={load=1,size=.81,skew=.45,bend=.41},
			dz=table.create(count,0),v=table.create(count,0),heights=table.create(count,1)}
		cells[k]=s
	end
	return s
end

local function impulse(s,x,force)
	local c=1+math.round(clamp(x,0,1)*span)
	for j=math.max(1,c-3),math.min(count,c+3) do
		s.v[j]+=force*(1-abs(j-c)*.25)^2
	end
end

function Tide.contact(k,x,weight)
	local s=cells[k]
	if s and not s.still and s.rise>.14 then impulse(s,x,-weight*D.DropPulse) end
end

local function integrate(s,dt)
	-- Reflect the disturbance at both walls. Only the pour/drain may change
	-- the volume. Recenter to remove numerical drift and damp long oscillations.
	local dz,v=s.dz,s.v
	local steps=math.max(1,math.ceil(dt/D.MaxInterval))
	local step=dt/steps
	local drag=math.exp(-D.Viscosity*step)
	for _=1,steps do
		local net=0
		for i=1,count do
			local center=dz[i]
			local curvature=(dz[i-1] or center)+(dz[i+1] or center)-2*center
			v[i]=clamp((v[i]+(curvature*D.Tension-center*D.Gravity)*step)*drag,-3.3,3.3)
			net+=v[i]
		end
		local drift=net/count
		for i=1,count do
			v[i]-=drift
			dz[i]=clamp(dz[i]+v[i]*step,-.2,.2)
		end
	end
end

function Tide.set(k,fill,x,over,dt,still)
	local s=get(k)
	local e=workspace:GetAttribute("EclipseTint") or 0
	if e<=.003 then
		if s.blood then
			s.film=nil
			s.blood,s.rise,s.pour,s.age,s.over,s.vx=nil,0,0,0,false,0
			for i=1,count do s.dz[i],s.v[i],s.heights[i]=0,0,1 end
		end
		return
	end
	s.still=still
	s.blood=e
	dt=clamp(dt,0,.1)
	s.t=still and 0 or os.clock()
	if e>.106 then s.age+=dt end
	local speed=x-s.x
	if still then
		s.rise,s.pour,s.x,s.vx=fill,0,.5,0
	else
		local entry=over and not s.over
		local leaving=s.over and not over
		if entry then
			s.inlet=x
			s.onset=s.rise
			s.jetAge=0
		end
		if over then s.jetAge=(s.jetAge or 0)+dt end
		if entry or leaving then impulse(s,entry and x or s.x,entry and 1.04 or -.68) end
		if over then
			s.inlet+=(x-s.inlet)*(1-math.exp(-dt*12))
			s.vx=clamp(s.vx*math.exp(-dt*5.2)+speed,-.65,.65)
		else
			s.vx*=math.exp(-dt*3.7)
		end
		local delta=0
		local delay=.076*((k*5)%7)
		if over or s.age>delay then
			delta=clamp(fill-s.rise,-D.FloodDrain*dt,D.FloodRise*dt)
			s.rise+=delta
		end
		local flux=delta/math.max(.001,dt)
		s.pour+=(clamp(flux*2.7,0,1)-s.pour)*(1-math.exp(-dt*10))
		impulse(s,s.inlet,delta*D.PourPulse+math.min(.28,abs(speed))*(over and 1.5 or 0))
		integrate(s,dt)
	end
	s.over=over
	s.x=x
	local a=s.t*s.dir
	local amount=math.min(1,s.rise*3)
	local ripples=still and 0 or amount*D.FillChurn
	local shelf=.038*sin(s.phase)
	local born=still and 1 or clamp((s.age-.076*((k*5)%7))*1.65,0,1)
	local width=clamp(born*1.04+.04,0,1)
	local feeding=over and not still and (s.onset or s.rise)<s.rise
	local plume=feeding and math.min(1,(s.jetAge or 0)*1.44) or 1
	for i=1,count do
		local u=(i-1)/span
		local q=u*s.freq
		local dx=u-s.inlet
		local edge=D.Meniscus*math.exp(-24*math.min(u,1-u))
		local wake=1/(1+dx*dx*162)
		local ripple=sin(q-2.27*a+s.phase)+.51*sin(2.35*q+3.16*a-s.phase)+.18*cos(4.4*q-3.13*a+2*s.phase)
		local height=s.rise-.019*amount+(shelf+edge)*amount
		if not still then
			height+=s.dz[i]*amount+ripples*ripple+s.vx*(u-.5)*.49
			height+=wake*(s.pour*.114+(over and .049 or 0))
			-- A pool first runs along the foot of the button from the inlet.
			-- Subsequent pours travel sideways over the old level of the pool.
			local dist=abs(dx)
			if born<1 then
				local front=clamp((width-dist)*7+.5,0,1)
				height=height*front*front*(3-2*front)
			elseif plume<1 and s.onset then
				local front=clamp((plume-dist)*5+.65,0,1)
				height=math.min(height,s.onset)+(math.max(0,height-s.onset))*front*front*(3-2*front)
			end
		end
		-- The finger controls the depth locally, not the height of every
		-- column on the far side. There is still a wake after a reversal.
		if over then height=math.min(height,fill+math.abs(u-x)*1.6) end
		s.heights[i]=1-clamp(height,0,D.PoolDepth)
	end
	Film.step(s,dt,Tide)
end

-- Shape-preserving Hermite interpolation through the water solver.
-- Limit tangents at each reversal so a narrow incoming jet cannot overshoot.
local floor,min,max=math.floor,math.min,math.max
local function tangent(a,b)
	if a*b<=0 then return 0 end
	return 2*a*b/(a+b)
end
local function crest(s,x)
	local at=clamp(x,0,1)*span
	local ix=min(span-1,floor(at))
	local v=s.heights
	local y,z=v[ix+1],v[ix+2]
	local d=z-y
	local a=tangent(y-(v[ix] or y),d)
	local b=tangent(d,(v[ix+3] or z)-z)
	local u=at-ix
	return y+u*(a+u*(3*d-2*a-b+u*(a+b-2*d)))
end
function Tide.level(k,x)
	return crest(get(k),x)
end

-- Rotation only changes how the atlas is sampled. The glass, lettering and
-- all other children of Suspension remain in the control's coordinate frame.
local function framing(s,on)
	local label=s.label
	local size=label.Parent.AbsoluteSize
	local port=on and s.job.port or nil
	if s.padded==on and size==s.size and s.port==port then return end
	s.port=port
	if size.X<1 or size.Y<1 then return end
	local w,h=s.width,s.height
	local pad=Vector2.zero
	if on then
		pad=D.WashMargin
		-- The pointer cell is shared. Only the very tall news card needs
		-- to surrender a few rows of depth for the extra exterior fluid.
		h=min(h,D.HoverSize.X-2*pad.Y)
	end
	local x,y=w+2*pad.X,h+2*pad.Y
	s.size,s.padded,s.pad,s.h=size,on,pad,h
	s.pos=on and D.HoverOrigin[port] or s.offset
	label.ImageRectSize=Vector2.new(y,x)
	label.ImageRectOffset=s.pos
	label.Size=UDim2.fromScale(y/h*size.Y/size.X,x/w*size.X/size.Y)
end
function Tide.mount(k,parent,tex,z)
	local s=get(k)
	local p=Instance.new("ImageLabel")
	p.Name="SanguineTide"
	p.BackgroundTransparency=1
	p.Active=false
	p.Selectable=false
	p.BorderSizePixel=0
	p.Rotation=90
	p.AnchorPoint=Vector2.one*.5
	p.Position=UDim2.fromScale(.5,.5)
	p.ImageContent=tex.content
	p.ResampleMode=Enum.ResamplerMode.Default
	p.ZIndex=z
	p.Parent=parent
	s.label,s.padded,s.dirty=p,nil,false
	framing(s,false)
	return p
end
function Tide.bind(k,job)
	local s=get(k)
	s.job=job
	s.touch=os.clock()
end
local function rgb(r,g,b,a)
	return floor(r+.5)+floor(g+.5)*256+floor(b+.5)*65536+floor(a+.5)*16777216
end
-- Integrated pigment across a pixel. Lighting varies continuously through
-- the glint into a dark translucent lower layer, including the first pixel.
local length,grades,sub=D.RampLength,D.Grades,D.Subpixels
local ramps=buffer.create(length*grades*sub*4)
local function prepareRamps()
	for i=0,grades-1 do
		local shine=i/(grades-1)
		local bank=buffer.create(length*4)
		for j=0,length-1 do
			local depth=1/(1+j*.077)
			buffer.writeu32(bank,j*4,rgb(17+depth*(35+27*shine),2+depth*shine*3,
				7+depth*(6+7*shine),205+shine*12))
		end
		for f=0,sub-1 do
			local start=(i*sub+f)*length*4
			buffer.copy(ramps,start,bank)
			for j=0,7 do
				local d=j+.5-f/sub
				local ribbon=math.exp(-((d-1.08)^2)/1.32)*(.35+shine*.65)
				local bounce=math.exp(-((d-3.74)^2)/3.2)*shine
				local depth=1/(1+max(d,0)*.077)
				local alpha=clamp(d+.5,0,1)
				local pixel=rgb(17+depth*(35+27*shine)+ribbon*110+bounce*8,
					2+depth*shine*3+ribbon*39+bounce*2,
					7+depth*(6+7*shine)+ribbon*37,alpha*(205+shine*12+ribbon*33))
				buffer.writeu32(ramps,start+j*4,pixel)
			end
		end
	end
end
prepareRamps()

-- Only sample the live rim. The opaque middle of each column is a
-- contiguous transfer. A stretched finger may have multiple intersections.
local read,write=buffer.readu8,buffer.writeu8
local function cut(glass,at,step,scale,atlas,offset,first,last,mix)
	if first>last then return end
	for j=first,last do
		local v=(j+.5)*scale-.5
		local row=floor(v)
		local b=at+step*row
		local left=read(glass,b)
		local right=read(glass,b+step)
		left+=(read(glass,b+4)-left)*mix
		right+=(read(glass,b+step+4)-right)*mix
		local a=left+(right-left)*(v-row)
		-- Let the reflected lip of the same glass show through the ink.
		if a>154 then a=154-(a-154)*.52 end
		if a<154 then
			local ix=offset+j*4+3
			write(atlas,ix,floor(read(atlas,ix)*a/154+.5))
		end
	end
end
-- Cache the 50% isocontour for all controls sharing a glass phase.
-- Only disjoint tongues and the highly curved end caps need a 2D filter.
local function edge(glass,at,step)
	local n=0
	local a=read(glass,at)
	while a<77 and n<10 do
		n+=1
		at+=step
		a=read(glass,at)
	end
	if n==0 then return .5 end
	local b=read(glass,at-step)
	return n-.5+(77-b)/max(1,a-b)
end
local function bounds(job,tick,iw,ih)
	if job.boundAt==tick then return job.upper,job.lower end
	local first,last=job.upper or {},job.lower or {}
	local stride=iw*4
	local index=(ih-1)*stride+3
	for x=job.radius+1,iw-job.radius-1 do
		first[x]=edge(job.pixels,3+x*4,stride)
		last[x]=ih-edge(job.pixels,index+x*4,-stride)
	end
	job.boundAt,job.upper,job.lower=tick,first,last
	return first,last
end
local function draw(s,atlas,stride,tick)
	local job=s.job
	local iw,ih=job.size.X,job.size.Y
	local w,h=s.width,s.h
	local padded=s.padded
	local px,py=s.pad.X,s.pad.Y
	local step,base,glass=iw*4,3,job.pixels
	local low,high,top,bottom=0,w-1,0,h-1
	local pad=padded and D.Padding or 0
	local dx,dy=iw/w,ih/h
	local x0=s.pos.X+py
	local y0=s.pos.Y+px+w-1
	local foot,wet,nearA,nearB
	if padded then
		glass,step,base=atlas,stride*4,(job.y*stride+job.x)*4+3
		foot=job.pointer.foot.X/job.target.AbsoluteSize.X
		wet=clamp((job.pointer.foot.Y/job.target.AbsoluteSize.Y-crest(s,foot))*.8+.38,0,1)
			*min(1,(job.pointer.extent or 0)*.09)*job.pointer.intensity
		local tip=job.pointer.tip.X/job.target.AbsoluteSize.X
		local reach=18/job.target.AbsoluteSize.X
		nearA,nearB=min(foot,tip)-reach,max(foot,tip)+reach
		low,high=-px,w+px-1
		top,bottom=-py,h+py-1
	end
	-- Reserve the outermost transparent samples as a bilinear gutter.
	local validX0,validX1=-pad,iw+pad-1.01
	local validY0=max(top,math.ceil((.5-pad)/dy-.5))
	local validY1=min(bottom,math.floor((ih+pad-.51)/dy-.5))
	local upper,lower=bounds(job,tick,iw,ih)
	local radius=job.radius+2
	local rim=math.ceil(8.5/dy)
	local phase=s.t*1.72+s.phase
	local prev=crest(s,0)
	for x=low,high do
		local out=((y0-x)*stride+x0)*4
		buffer.fill(atlas,out-py*4,0,(h+2*py)*4)
		local ix=(x+.5)*dx-.5
		if ix<validX0 or ix>validX1 then continue end
		local u=(x+.5)/w
		local level=crest(s,u)
		if wet and wet>0 then
			level-=.128*wet*math.exp(-abs(foot-u)*20)
		end
		local y=max(0,level*h)
		local height=floor(y)
		local slope=(level-prev)*w
		prev=level
		local column=floor(ix)
		local mix=ix-column
		local filter=ix<radius or ix>iw-radius or (padded and u>nearA and u<nearB)
		local lo,hi=validY0,validY1
		local above,below
		if not filter then
			local a,b=upper[column],lower[column]
			above=(a+(upper[column+1]-a)*mix)/dy
			below=(b+(lower[column+1]-b)*mix)/dy
			lo,hi=floor(above),floor(below)
		end
		if ix>=radius and ix<=iw-radius then
			s.lip[x]=above or (upper[column]+(upper[column+1]-upper[column])*mix)/dy
			s.lake[x]=min(y,below or (lower[column]+(lower[column+1]-lower[column])*mix)/dy)
		end
		local start=max(height,lo)
		if start>hi then continue end
		local flicker=.54+.23*sin(phase+u*18)+.21*cos(phase*1.53-u*31)+.17*min(1,abs(slope)*.3)
		local light=floor(clamp(flicker*.92,0,1)*(grades-1)+.5)
		local lookup=(light*sub+floor((y-height)*sub))*length
		local first=max(height,lo)
		if first<=hi then
			buffer.copy(atlas,out+first*4,ramps,(lookup+first-height)*4,(hi-first+1)*4)
		end
		if filter then
			local at=base+column*4
			if ix<radius or ix>iw-radius then
				cut(glass,at,step,dy,atlas,out,start,hi,mix)
			else
				cut(glass,at,step,dy,atlas,out,start,min(rim,hi),mix)
				cut(glass,at,step,dy,atlas,out,max(start,h-rim),hi,mix)
			end
		else
			local last=out+hi*4+3
			write(atlas,last,floor(read(atlas,last)*(below-hi)+.5))
			if start==lo then
				local top=out+lo*4+3
				write(atlas,top,floor(read(atlas,top)*(lo+1-above)+.5))
			end
		end
	end
	Film.paint(s,atlas,stride,x0,y0)
end

local last=-1
local active
function Tide.render(now,atlas,stride,pointed)
	local refresh=now-last>=D.FillStep
	if not refresh and not (active or pointed) then return false end
	if refresh then last=now end
	local changed=false
	local tick=os.clock()
	active=nil
	for k,s in cells do
		local valid=s.job and s.blood and tick-s.touch<.4 and s.label and s.label.Parent
		local padded=valid and pointed and s.job.pointer and s.job.target and s.job.target:GetAttribute("FlowChannel")==k
			and s.job.pointer.tip~=nil and s.job.pointer.intensity>.018 or false
		if valid then
			if padded then active=s end
			local reframed=s.padded~=padded or (padded and s.port~=s.job.port) or s.size~=s.label.Parent.AbsoluteSize
			if reframed then framing(s,padded) end
			if s.size and (refresh or padded or reframed or not s.dirty) and (not s.still or not s.dirty or s.lastRise~=s.rise or reframed) then
				draw(s,atlas,stride,tick)
				s.dirty=true
				s.lastRise=s.rise
				changed=true
			end
		elseif s.dirty then
			if s.label and s.label.Parent then s.label.Visible=false end
			s.dirty=false
		end
	end
	return changed
end
return Tide
