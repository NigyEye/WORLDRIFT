-- Small fragments in a shallow current. Each group is one coloured mesh.
-- Both the camera and the fragments move in the button's local coordinates.
local D=require(script.Parent:WaitForChild("IceInsideData"))
local Import=require(script.Parent:WaitForChild("AtmosphereMesh"))
local Ice={}
local source
local sin,cos,clamp=math.sin,math.cos,math.clamp

function Ice.prepare(room,origin)
	local group=Instance.new("Folder")
	group.Name="FrazilMoulds"
	group.Parent=room
	local ok,parts=pcall(Import.build,group,origin,require(script.Parent:WaitForChild("FrazilData")))
	if not ok or #parts==0 then
		group:Destroy()
		if not ok then warn("[IceInside]",parts) end
		return
	end
	source=parts
	group.Destroying:Once(function()
		if source==parts then source=nil end
	end)
end

function Ice.mount(s,b,seed,size)
	if not source or not source[1].Parent then return end
	local family=D.Families[s.hero] or D.Families.undead_king
	local function between(a,c) return seed:NextNumber(a,c) end
	local box=Instance.new("ViewportFrame")
	box.Name="FracturedIce"
	box.BackgroundTransparency=1
	box.Active,box.Selectable=false,false
	box.ZIndex=s.z
	box.AnchorPoint=Vector2.one*.5
	box.Position=UDim2.fromScale(.5,.5)
	box.Size=UDim2.fromScale(.976,.92)
	box.LightColor,box.Ambient,box.LightDirection=D.Light,D.Ambient,D.LightDirection
	box.ImageTransparency=1-D.Opacity
	local eye=Instance.new("Camera")
	eye.Name="GlassLens"
	eye.CFrame=CFrame.new(0,0,D.Distance)
	eye.Parent=box
	box.CurrentCamera=eye
	box.Parent=s.edge
	table.insert(s.images,box)
	local mask=b:FindFirstAncestorWhichIsA("ScrollingFrame")
	local count=clamp(math.floor(size.X/D.Spacing+.5),2,D.MaxSchools)
	local pods=table.create(count)
	for j=1,count do
		local fraction=(j-.5)/count
		local outer=math.abs(fraction-.5)*2
		local model=source[seed:NextInteger(1,#source)]:Clone()
		local span=between(.82,1.12)*(.86+.175*outer)
		-- A few larger facets catch the rim light. No flake can fill the button.
		if j%4==1 then span*=1.14 end
		span*=math.min(1,math.max(D.MinHeight,size.Y*.92)/D.FullSpan)
		model.Size*=Vector3.new(span*family[3],span,span)
		local ice=family[2]:Lerp(family[1],between(.15,.98))
		-- Keep the air behind the type clear but let the surface pass underneath.
		model.Color=Color3.new():Lerp(ice,.64+.36*outer)
		model.Transparency=0
		model.Parent=box
		local a=between(0,2*math.pi)
		pods[j]={p=model,x=fraction,y=between(-.14,.14),z=between(-3.6,2.4),phase=a,
			speed=between(.7,1.28)*family[4],pitch=between(-.6,.6),roll=between(-.89,.89),
			hand=j%2==1 and 1 or -1,weight=between(.64,1.04),kick=0}
	end
	box:SetAttribute("Pieces",count*D.PerSchool)
	box:SetAttribute("Hero",s.hero)
	local elapsed=0
	local lastSize
	s.frazil=function(now,extent,bend,still,dt)
		if mask then
			local top=b.AbsolutePosition.Y-mask.AbsolutePosition.Y
			if top>mask.AbsoluteSize.Y or top+extent.Y<0 then return end
		end
		elapsed+=dt
		if not still and lastSize==extent and elapsed<D.Step and s.push<.08 then return end
		local step=math.min(.1,elapsed)
		elapsed=0
		local h=clamp(extent.Y*.92,D.MinHeight,D.MaxHeight)
		local w=h*extent.X*.976/(extent.Y*.92)
		if extent~=lastSize then
			eye.FieldOfView=math.deg(2*math.atan(h*.5/D.Distance))
			lastSize=extent
		end
		box.ImageTransparency=1-D.Opacity-D.Hover*s.warm
		local settle=math.exp(-D.Release*step)
		for _,f in pods do
			local a=f.phase+now*f.speed
			local z=f.z+sin(a*.71)*1.6
			local x=.5+(f.x-.5)*.84+sin(a*.58)*math.min(.043,9/w)
			local turn=family[5]*x*math.pi+now*family[4]*.84+s.phase
			local y=.5+f.y+sin(a)*.12+cos(turn)*.104
			local u,v=bend(s,x,y,extent,f.weight)
			local swirl=s.push/(1+((x-s.x)*6)^2)
			f.kick=still and 0 or f.kick*settle+(1-settle)*swirl*(s.vx+f.hand*s.vy)*D.Wake
			local px=math.min(.38,12/w+.032)
			local py=math.min(.36,6/h+.03)
			local sx=clamp(u,px,1-px)
			local sy=clamp(v,py,1-py)
			local rx=f.pitch+.68*sin(a*.74)+f.kick*D.Drag
			local ry=f.hand*(a*.38+swirl*.37)
			local rz=f.roll+.38*sin(a*.67)+s.tilt+f.kick
			-- Follow the projected bounding box of the rotating hull. Short controls
			-- need a wider safe zone at the rounded ends, even during a flick.
			local spin=CFrame.Angles(rx,ry,rz)
			local d=f.p.Size*.5
			local a,b,c=spin.XVector,spin.YVector,spin.ZVector
			local near=(D.Distance-z-d.Magnitude)/D.Distance
			local ex=math.abs(a.X)*d.X+math.abs(b.X)*d.Y+math.abs(c.X)*d.Z
			local ey=math.abs(a.Y)*d.X+math.abs(b.Y)*d.Y+math.abs(c.Y)*d.Z
			local wx=math.max(0,w*.45*near-ex)
			local xx=clamp(w*(sx-.5),-wx,wx)
			local endcap=clamp((math.abs(xx)+ex-w*near*.32)/(w*near*.135),0,1)
			local hy=math.max(0,h*near*(.44-.105*endcap*endcap)-ey)
			f.p.CFrame=CFrame.new(xx,clamp(h*(.5-sy),-hy,hy),z)*spin
		end
	end
end
return Ice
