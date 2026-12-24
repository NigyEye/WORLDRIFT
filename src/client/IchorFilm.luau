-- The glass itself gets wet. A pinned meniscus loads, overcomes adhesion
-- and feeds a moving bank. Even at minimum size the trail has a finite width.
-- Coordinates are in the upright control. GlassTide handles atlas rotation.
local D=require(script.Parent:WaitForChild("LiquidPointerData")).Film
local Film={}
local floor,ceil,min,max,abs=math.floor,math.ceil,math.min,math.max,math.abs
local sin,cos,sqrt,clamp=math.sin,math.cos,math.sqrt,math.clamp
local put,read=buffer.writeu32,buffer.readu8
local function ease(x)
	x=clamp(x,0,1)
	return x*x*(3-2*x)
end

local function seed(s,r,i,first)
	local rng=s.random
	local side=i%2==0 and 1 or -1
	local left=i==1 and s.id>=3 and s.id<=6 and .252 or .144
	local x=(i==1 and rng:NextNumber(left,.352) or i==2 and rng:NextNumber(.695,.869)
		or rng:NextNumber(.434,.612))
	r.source=x
	r.span=rng:NextNumber(D.Fast,D.Slow)
	r.age=first and ((s.id*.3431+i*.462+s.phase*.113)%1)*r.span or -rng:NextNumber(0,.82)
	r.phase=rng:NextNumber(0,6.28)
	r.size=rng:NextNumber(.72,1.18)
	r.skew=side*rng:NextNumber(-.75,1.08)
	r.bend=rng:NextNumber(-1.6,1.6)
	r.hit=nil
	r.dist=0
end

function Film.step(s,dt,tide)
	local n=s.id>=7 and 3 or s.id==2 and 1 or 2
	if not s.film or s.fixedFilm~=s.still then
		s.random=Random.new(s.id*4709)
		s.film=table.create(n)
		s.fixedFilm=s.still
		for i=1,n do
			local r={}
			seed(s,r,i,true)
			if s.still then r.age=r.span*(i==1 and .45 or .23) end
			s.film[i]=r
		end
	end
	for i,r in s.film do
		if not s.still then r.age+=dt end
		if r.age>=r.span then seed(s,r,i,false) end
		local t=r.age/r.span
		local load=ease(t/.245)
		-- An initial sag, a brief stick, a short slip and a faster run.
		local run=ease((t-.302)/.42)
		local shift=.114*load+.097*ease((t-.247)/.105)+.84*run^1.8
		r.dist=shift
		r.load=load
		r.strength=ease(t/.136)*(1-ease((t-.61)/.36))
		local x=r.source+r.skew*.023*shift
		if not r.hit and shift>tide.level(s.id,x)-.109 then
			r.hit=r.age
			if not s.still and t<.69 and s.age>.54 then tide.contact(s.id,x,r.size*.73) end
		end
		-- The advancing edge never unsticks if the pool subsequently recedes.
		if r.hit then
			local soak=ease((r.age-r.hit)/D.Absorption)
			r.dist+=(1.04-r.dist)*soak
			r.strength*=1-soak*.68
		end
	end
end

-- Alpha coverage and wet specular rolls use a LUT. Per fragment only the
-- transverse coordinate, light and coverage vary. Normal and tangent rotate
-- continuously over the swollen end, instead of a fixed sprite highlight.
local scale,levels=64,16
local palette=buffer.create((scale*2+1)*levels*4)
for q=0,levels-1 do
	local v=q/(levels-1)
	for i=-scale,scale do
		local u=i/scale
		local glint=math.exp(-((u+.58)*5.5)^2)*v
		local rim=math.exp(-((u-.73)*4)^2)
		local red=23+23*v+35*rim+100*glint
		local green=2+3*v+4*rim+48*glint
		local blue=9+4*v+12*rim+54*glint
		put(palette,4*(q*(scale*2+1)+scale+i),floor(red)+256*floor(green)+65536*floor(blue))
	end
end
local lookup=buffer.readu32
local function run(s,atlas,stride,x0,y0,r,flux)
	local strength=r.strength
	if strength<.025 then return end
	local w,h=s.width,s.h
	local x=clamp(r.source,.135,.865)*w
	local anchor=s.lip[floor(x)]
	if not anchor then return end
	local width=clamp(h*.075,3.8,8.2)*r.size
	local travel=max(0,r.dist*h)
	local drop=r.load*(.78+.22*sin(r.phase+.63*s.t))
	local head=anchor+travel
	local phase=r.phase
	local sway=s.vx*w*.061
	local widthAtTip=width*(.68+drop*.52)
	local last=min(h-1,ceil(head),ceil((s.lake[floor(x)] or h)+h*.18))
	local height=max(1,h)
	local top=max(0,floor(anchor)-2)
	local cutoff=head-widthAtTip
	for j=top,last do
		local v=j+.5
		local d=max(0,v-anchor)
		local u=d/height
		local fixed=width*(r.skew*u*1.65+r.bend*sin(u*6.2)*u+.27*sin(u*16+phase)*u)
		local pos=x+fixed+sway*u+width*u*.25*sin(phase+s.t*.99)
		local onGlass=clamp(d/max(1,width*1.71),0,1)
		local bank=1-onGlass
		local wet=.65+.35*sin(phase+.58*s.t+u*12)
		local shoulder=ease((v-cutoff+widthAtTip*1.62)/max(1,widthAtTip*1.62))
		local bulb=max(0,(v-cutoff)/widthAtTip)
		local roll=sqrt(max(0,1-bulb*bulb))
		local tail=flux and .61+.091*sin(u*15-phase) or .27+.144*wet
		local swelling=tail+(widthAtTip/width-tail)*shoulder
		local pool=s.lake[floor(pos)] or h
		local fuse=ease(1-abs(pool-v)/max(2,width*1.43))
		local radius=(width*(swelling+1.6*bank*bank+.54*fuse)*sqrt(strength))*roll
		local cap=clamp(head-v+.54,0,1)
		local depth=(.42+.45*shoulder+.32*bank+.29*fuse)*(flux and 1.32 or 1)
		local alpha=min(247,236*depth)*strength*cap
		local glow=clamp(.24+.54*wet+.25*drop+.24*bank+.33*bulb,0,1)
		local index=floor((levels-1)*glow+.5)*(scale*2+1)+scale
		local l=max(0,floor(pos-radius-.5))
		local rr=min(w-1,ceil(pos+radius))
		local inv=scale/max(radius,.72)
		for col=l,rr do
			local lip=s.lip[col]
			local lake=s.lake[col]
			if not lip or not lake or v<lip-.5 or v>lake+1.75 then continue end
			local dx=col+.5-pos
			local cover=min(1,radius+.51-abs(dx),v+.5-lip,lake+1.75-v)
			if cover<=0 then continue end
			local out=((y0-col)*stride+x0+j)*4
			local a=floor(alpha*cover+.5)
			if a<=read(atlas,out+3) then continue end
			local hue=clamp(floor(dx*inv+.5),-scale,scale)
			put(atlas,out,lookup(palette,(index+hue)*4)+a*16777216)
		end
	end
end

function Film.paint(s,atlas,stride,x0,y0)
	if not s.film then return end
	for _,r in s.film do run(s,atlas,stride,x0,y0,r,false) end
	if s.pour>D.InletFloor and not s.still then
		local r=s.jet
		r.strength=ease((s.pour-D.InletFloor)/(1-D.InletFloor))
		r.source=s.inlet
		r.dist=clamp(s.age*4.4,0,1)
		r.phase=s.phase+s.t
		run(s,atlas,stride,x0,y0,r,true)
	end
end
return Film
