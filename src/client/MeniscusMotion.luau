-- Free end of each stream, in display pixels relative to the wet edge.
-- Exact damped spring solution keeps the first recoil visible at low FPS.
local D=require(script.Parent:WaitForChild("LiquidPointerData"))
local S=D.Spring
local Spring={}
local zero=Vector2.zero
local ratio=math.sqrt(1-S.Damping^2)
local function damp(q,v,goal,frequency,dt)
	local a=frequency*S.Damping
	local b=frequency*ratio
	local z=q-goal
	local e=math.exp(-a*dt)
	local c=math.cos(b*dt)
	local u=math.sin(b*dt)/b
	return goal+(z*c+(v+z*a)*u)*e,(v*c-(v*a+z*(frequency*frequency))*u)*e
end

function Spring.new()
	return {x=0,y=0,value=0,hover=0,intensity=0,offset=zero,velocity=zero,returning=false,compression=0}
end

local function settle(p,dt)
	if not p.foot then return end
	if not p.returning then
		local length=p.offset.Magnitude
		p.axis=length>.01 and p.offset.Unit or zero
		p.original=length
		p.released=0
		p.returning=true
		-- Keep only the outward velocity. Capping it avoids a whip across
		-- the neighbouring buttons when the cursor teleports.
		p.velocity=p.axis*math.clamp(p.velocity:Dot(p.axis)+length*.83,0,S.MaxDrift/S.Lead)
	end
	p.released+=dt
	p.offset,p.velocity=damp(p.offset,p.velocity,zero,S.Return,dt)
	local along=p.offset:Dot(p.axis)
	p.compression=math.min(1,math.max(0,-along)*S.Reseat)
	p.extent=math.max(0,along)
	p.tip=p.foot+p.axis*p.extent
	-- The glass stays opaque as the filament shortens. It becomes part of
	-- the normal crest at the last two pixels. Its base does not disappear.
	local sink=math.max(0,p.released-S.Lag)
	p.intensity=math.min(p.intensity,math.clamp(1-sink*sink*3.6,0,1))
	p.value*=math.exp(-dt*S.Return*.64)
end

function Spring.step(job,dt,point,hover)
	local p=job.pointer
	local size=job.target.AbsoluteSize
	dt=math.clamp(dt,0,D.MaxInterval*9)
	local blend=1-math.exp(-D.Response*dt)
	p.hover+=((hover and 1 or 0)-p.hover)*blend
	if not point or size.X<=0 or size.Y<=0 then settle(p,dt) return end
	local x,y=point.X*2-1,point.Y*2-1
	local distance=Vector2.new(math.max(0,math.abs(x)-1)*size.X,math.max(0,math.abs(y)-1)*size.Y).Magnitude*.5
	if distance<=0 or distance>=D.Reach then
		settle(p,dt)
		return
	end
	local mid=job.size*.5
	local at=(point-Vector2.one*.5)*job.size
	local core=mid-Vector2.one*(D.Inset+job.radius)
	local box=Vector2.new(math.clamp(at.X,-core.X,core.X),math.clamp(at.Y,-core.Y,core.Y))
	local foot=((box+(at-box).Unit*job.radius)/job.size+Vector2.one*.5)*size
	if p.foot and (p.foot-foot).Magnitude>D.Reach and p.extent>1.8 then
		settle(p,dt)
		return
	end
	if not p.foot or p.intensity<.02 or (foot-p.foot).Magnitude>D.Reach then
		p.foot,p.offset,p.velocity=foot,zero,zero
		p.x,p.y=math.clamp(x,-1,1),math.clamp(y,-1,1)
	end
	p.returning=false
	p.compression=0
	p.x+=(math.clamp(x,-1,1)-p.x)*blend
	p.y+=(math.clamp(y,-1,1)-p.y)*blend
	local follow=1-math.exp(-D.FlowResponse*dt)
	p.foot=p.foot:Lerp(foot,follow)
	local charge=1-distance/D.Reach
	local gain=math.min(1,charge*4.8)
	local attraction=math.min(1,charge*3.5)
	local desired=(point*size-foot)*(.74+.26*attraction)
	-- Once the neck has formed it can stretch almost to the limit before
	-- breaking free. Slow approach from outside still has a soft onset.
	local holding=p.intensity>.37 and distance>D.Reach*.65
	local aim=holding and 1 or gain
	p.offset,p.velocity=damp(p.offset,p.velocity,desired*(holding and 1 or attraction),S.Feed,dt)
	if p.offset.Magnitude>D.Reach then p.offset=p.offset.Unit*D.Reach end
	p.tip=p.foot+p.offset
	p.extent=p.offset.Magnitude
	p.intensity+=(aim-p.intensity)*follow
	p.value+=((.4+.6*charge)*aim-p.value)*blend
end
return Spring
