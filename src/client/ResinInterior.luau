-- Small living specimens in the Hall's resin. The foreground is separate from
-- the glass, so sap and shell have their own inertia. All use UiKit's clock.
local data=require(script.Parent:WaitForChild("ResinData"))
local Resin={}
local kinds={
	RosterSlot1="ResinHeart", RosterSlot2="Fiddlehead", RosterSlot3="DormantSeed",
	LeaveHeroes="ReturningEddy", PreviousHero="Crescent", NextHero="Fork",
	InspectHero="LivingCrown", PickStarter="SeedCount", ConfirmStarters="SeedCount",
	CloseJournal="ReturningEddy",
}
local palettes={
	ResinHeart=Color3.fromRGB(95,49,32),Fiddlehead=Color3.fromRGB(17,70,62),
	DormantSeed=Color3.fromRGB(34,58,79),ReturningEddy=Color3.fromRGB(55,49,45),
	Crescent=Color3.fromRGB(29,63,64),Fork=Color3.fromRGB(29,63,64),
	LivingCrown=Color3.fromRGB(23,66,61),SeedCount=Color3.fromRGB(65,49,38),
}
local atlas
local function bake()
	local enc=game:GetService("EncodingService")
	local bytes=enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(data.Pixels)),Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(bytes)==data.Size.X*data.Size.Y*4)
	local img=assert(game:GetService("AssetService"):CreateEditableImage({Size=data.Size}))
	img:WritePixelsBuffer(Vector2.zero,data.Size,bytes)
	return {ref=require(script.Parent:WaitForChild("StaticPaint"))(img)}
end

local function specimen(s,name,alias)
	local p=Instance.new("ImageLabel")
	p.Name=alias or name
	p.AnchorPoint=Vector2.one*.5
	p.BackgroundTransparency=1
	p.BorderSizePixel=0
	p.ImageTransparency=1
	p.Active=false
	p.Selectable=false
	p.ZIndex=s.z
	local cell=data.Motifs[name]
	p.ImageContent=atlas.ref
	p.ImageRectSize=Vector2.one*data.Tile
	p.ImageRectOffset=Vector2.new((cell%8)*data.Tile,math.floor(cell/8)*data.Tile)
	p.Parent=s.edge
	table.insert(s.images,p)
	return p
end
local sin,cos,abs,min,max,clamp=math.sin,math.cos,math.abs,math.min,math.max,math.clamp

-- The two margins are sized from actual text bounds, including two-line names.
-- Artwork moves with the glass under the text. No input geometry is animated.
function Resin.mount(s,b)
	local variant=kinds[b.Name]
	if not variant then return false end
	if atlas==nil then
		local ok,answer=pcall(bake)
		atlas=ok and answer or false
		if not ok then warn("[Resin] decorations unavailable",answer) end
	end
	if not atlas then return false end
	b:SetAttribute("Specimen",variant)
	local arrow=variant=="Crescent" or variant=="Fork"
	local slot=b:GetAttribute("RosterIndex")
	local chosen=b:GetAttribute("HoldsHero")
	local count=b:GetAttribute("DraftCount") or 0
	local current=specimen(s,"Undertow","Refraction")
	local lamp=specimen(s,"Lantern","SuspendedResin")
	local function part(name) return specimen(s,name) end
	local render
	local width,height,room,glide,side,top,pulse,hot
	local function place(p,x,y,w,h,angle,alpha)
		p.Size=UDim2.fromOffset(w,h)
		p.Position=UDim2.fromOffset(x,y)
		p.Rotation=angle
		p.ImageTransparency=1-clamp(alpha,0,1)
	end
	local function companion(p,scale,phase,a)
		local w=min(max(0,room-11)*.72,height*.437)*scale
		place(p,width-side,top+height*.065*sin(phase),w,w,13*sin(phase*.6),a*glide)
	end
	local function halo(x,y,w,a)
		place(lamp,x,y,w,w*.86,0,a)
	end
	if variant=="ResinHeart" then
		local root,droplet,r=part("Clasp"),part("Amber"),part("Sprig")
		render=function(t,x,y,w)
			local beat=math.max(0,cos(t*2.15))^6
			halo(x,y,w*1.74,.61+.22*beat+.15*hot)
			local v=w*(.42+.034*beat+.085*hot)
			place(droplet,x+w*.029*sin(t),y,v,v,3*t%360,.94)
			place(root,x,y,w*1.16,w*1.07,-6+4*sin(t)+6*hot,.99)
			companion(r,1.08,-t*.77,.73)
		end
	elseif variant=="Fiddlehead" then
		local crook,frond,r=part("Crozier"),part("Fronds"),part("Rootlet")
		render=function(t,x,y,w)
			local open=.46+.2*sin(t*.92)+hot*.35
			halo(x,y,w*1.28,.32+.1*hot)
			place(crook,x,y,w*1.04,w*1.04,5-9*open,1)
			place(frond,x+(1-open)*w*.04,y,w*(.85+.22*open),w*1.05,16-20*open,.98)
			companion(r,.98,t*.73,.64)
		end
	elseif variant=="DormantSeed" then
		local core,l,r,vin=part("Sap"),part("PodL"),part("PodR"),part("Arch")
		render=function(t,x,y,w)
			local open=.45+.21*cos(t)+.34*hot
			halo(x,y,w*1.46,.36+.17*open)
			local v=w*(.49+.08*hot)
			place(core,x,y+.03*w*cos(t),v,v*1.16,12*sin(t),.89)
			local delta=w*(.057+open*.12)
			place(l,x-delta,y,w,w,-2-open*8,.99)
			place(r,x+delta,y,w,w,2+open*8,.99)
			companion(vin,1.1,t,.76)
		end
	elseif arrow then
		local v=part(variant)
		local wake=part("Wake")
		local dir=variant=="Fork" and 1 or -1
		b.TextTransparency=1
		b.TextStrokeTransparency=1
		render=function(t,x,y,w)
			x=width*.5+dir*(sin(t)*.5+hot*1.95)
			w=min(width,height)*.58
			halo(x,y,w*1.52,.32+hot*.48)
			place(wake,x+dir*w*.24,y,w,w,dir==1 and 180 or 0,.39+hot*.38)
			place(v,x,y,w,w,0,1)
		end
	elseif variant=="ReturningEddy" then
		local curl=part("Crescent")
		render=function(t,x,y,w)
			local d=min(height*.48,room-7)
			local visible=d>=14
			curl.Visible=visible
			lamp.Visible=false
			current.Visible=false
			if visible then place(curl,x,top,d,d,-5*hot,.91) end
		end
	elseif variant=="LivingCrown" then
		local crown,flow,r=part("Oak"),part("SapRise"),part("Seedbed")
		render=function(t,x,y,w)
			local angle=3*sin(t*.95)
			halo(x,y,w*1.55,.44+hot*.25)
			place(crown,x,y,w*1.2,w*1.17,angle,1)
			place(flow,x,y,w*1.2,w*1.17,angle,.12+.27*(1+sin(2*t))+.24*hot)
			companion(r,.97,t*.7,.71)
		end
	else
		local cups,cores={},{}
		local shoot=part(count==3 and "Seal" or "Seedbed")
		local thread=part("Shallow")
		for i=1,3 do
			cups[i]=specimen(s,"Chalice","Chamber"..i)
			cores[i]=specimen(s,i==1 and "Amber" or "Sap","Seed"..i)
		end
		render=function(t,x,y,w)
			halo(x,y,w*1.65,.43+.23*hot)
			place(shoot,x,y,w*1.16,w*1.15,5*sin(t*.73),1)
			local pocket=room<35
			local u=pocket and min(width*.084,height*.223) or min((room-7)/3.18,height*.39)
			local endX=pocket and width*.5+u or width-9-u*.62
			local base=pocket and height*.701 or top
			place(thread,endX-u,base+u*.48,u*3.13,u,0,count==3 and .84 or .36)
			for i=1,3 do
				local pos=endX-(3-i)*u
				local lift=base+height*.022*sin(t*1.7-i*.78)
				local lit=i<=count
				local r=u*(lit and .72 or .42)
				place(cups[i],pos,lift,u,u*1.25,4*cos(t-i),.79)
				place(cores[i],pos,lift,r,r*1.25,3*cos(i+t),lit and .95 or .25)
			end
		end
	end
	s.resin=function(time,size,bend,still)
		local t=still and 0 or time+s.phase
		width,height=size.X,size.Y
		hot=s.warm
		pulse=still and 0 or 1-clamp((os.clock()-(b:GetAttribute("WaterImpulse") or -1))/.35,0,1)
		room=max(0,(width-b.TextBounds.X)*.5-5)
		local pair=slot and chosen
		local dx,dy=bend(s,.13,pair and .315 or .51,size,.46)
		if pair then room=math.max(0,(width-5*b.TextSize)*.5-3) end
		local w=clamp((room-10)*.81,height*.22,height*.48)
		if pair then w=min(w,height*.34) end
		glide=clamp((room-7)/14,.05,1)
		local safe=w*.7+math.max(8,height*.21)
		side=clamp(.23*height+w*.5+(dx-.13)*width*.36,safe,max(safe,min(width*.3,room-w*.55+1)))
		top=clamp(dy,pair and .344 or .474,pair and .4 or .526)*height
		if arrow then side=width*.5 end
		local x,y=side,top
		local flow=min(width*.52,height*1.9)
		place(current,x*.92+flow*.28,y,flow,height*.7,6*sin(.53*t),.17+.12*hot)
		if not arrow and not pair and room<height*.37 then w=0 glide=0 end
		render(t,x,y,w*(1-.055*pulse))
	end
	s.glaze=palettes[variant]
	return true
end
return Resin
