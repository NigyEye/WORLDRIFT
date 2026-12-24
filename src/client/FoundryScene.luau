local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local Run=game:GetService("RunService")
local RS=game:GetService("ReplicatedStorage")
local GuiService=game:GetService("GuiService")
local D=require(script.Parent:WaitForChild("FoundrySceneData"))
local Sound=require(script.Parent:WaitForChild("FoundrySound"))
local finish=require(script.Parent:WaitForChild("FoundryFinishes"))
local provider=game:GetService("ContentProvider")
local v,rgb=Vector3.new,Color3.fromRGB
local base=CFrame.new(D.Origin)
local scene={}
local function anchor(root,name,p,size,c,material,alpha)
	local b=Instance.new("Part")
	b.Name=name
	b.Size=size or v(.1,.1,.1)
	b.CFrame=base*CFrame.new(p)
	b.Color=c or Color3.new()
	b.Transparency=alpha or (size and 0 or 1)
	b.Material=material or Enum.Material.Slate
	b.CanQuery=false
	b.CanTouch=false
	b.CanCollide=false
	b.Anchored=true
	b.CastShadow=false
	b.Parent=root
	return b
end
local function light(root,name,p,c,power,range,at,angle,shadow)
	local obj=anchor(root,name,p)
	local l=Instance.new(at and "SpotLight" or "PointLight")
	if at then
		obj.CFrame=base*CFrame.lookAt(p,at)
		l.Angle=angle
		l.Face=Enum.NormalId.Front
	end
	l.Color=c
	l.Brightness=power
	l.Range=range
	l.Shadows=shadow or false
	l.Parent=obj
	return l
end
local function motes(parent,name,color,speed,lifetime,rate,texture,emission,spread,size,lightInfluence)
	local p=Instance.new("ParticleEmitter")
	p.Name=name
	p.Texture="rbxasset://textures/particles/"..texture.."_main.dds"
	p.Color=ColorSequence.new(color)
	p.Size=size
	p.Brightness=1.18
	p.Speed=speed
	p.LightInfluence=lightInfluence or 0
	p.LightEmission=emission
	p.Lifetime=lifetime
	p.Rate=rate
	p.SpreadAngle=Vector2.one*spread
	p.Rotation=NumberRange.new(0,360)
	p.RotSpeed=NumberRange.new(-30,30)
	p.Transparency=NumberSequence.new({
		NumberSequenceKeypoint.new(0,.15),NumberSequenceKeypoint.new(.6,.32),NumberSequenceKeypoint.new(1,1)})
	p.Parent=parent
	return p
end
local function attach(parent,p)
	local a=Instance.new("Attachment")
	a.Position=p
	a.Parent=parent
	return a
end
local function shaft(basePart,p1,p2,top,bottom,color,opacity)
	local beam=Instance.new("Beam")
	beam.Name="ColdMist"
	beam.Attachment0=attach(basePart,p1)
	beam.Attachment1=attach(basePart,p2)
	beam.Width0=top
	beam.Width1=bottom
	beam.Segments=10
	beam.FaceCamera=true
	beam.LightEmission=.72
	beam.LightInfluence=0
	beam.Texture="rbxasset://textures/particles/smoke_main.dds"
	beam.TextureMode=Enum.TextureMode.Stretch
	beam.TextureSpeed=0
	beam.Color=ColorSequence.new(color)
	beam.Transparency=NumberSequence.new({
		NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.27,1-opacity),
		NumberSequenceKeypoint.new(.63,1-opacity*.71),NumberSequenceKeypoint.new(1,1)})
	beam.Parent=basePart
end
local function smooth(t)
	t=math.clamp(t,0,1)
	return t*t*(3-2*t)
end
local function pivot(center,rotate)
	return CFrame.new(center)*rotate*CFrame.new(-center)
end
local function pose(phase)
	if phase<.41 then return .075+.925*smooth(phase/.41)
	elseif phase<.485 then return 1-.022*smooth((phase-.41)/.075)
	elseif phase<.63 then return .978*(1-((phase-.485)/.145)^2.38)
	elseif phase<.705 then return .132*math.sin((phase-.63)/.075*math.pi*.5)
	elseif phase<.85 then return .132-.099*smooth((phase-.705)/.145)
	end
	return .033+.042*smooth((phase-.85)/.15)
end
local function layoutCamera(slot,aspect)
	local pt,target,fov=unpack(D[slot])
	if slot=="Main" then
		-- Match left and right pedestals to the usable width on phones.
		local distance=math.max(pt.Z,9.12/math.tan(math.rad(fov*.5))/aspect)
		pt=v(0,4.35+(distance-pt.Z)*.096,distance)
	elseif aspect<1.16 then
		-- Place the face in the top half, controls below in portrait.
		local x=slot=="Plate" and 5.86 or slot=="Blades" and -5.86 or slot=="Mining" and 2.06 or 0
		local d=math.max(9.9,2.77/math.tan(math.rad(fov*.5))/aspect)
		pt=v(x-1.22,4.44,d)
		target=v(x,2.95-d*.128,0)
	end
	return base*CFrame.lookAt(pt,target),fov
end
function scene.open()
	local bank=RS:FindFirstChild("FoundryMeshes")
	if not bank or not bank:GetAttribute("Ready") then return nil,tr("Открываем зал кузницы…") end
	local room=Instance.new("Model")
	room.Name="Tidekeeper"
	local parts={}
	local decor=0
	for _,obj in bank:GetChildren() do
		if obj.Name=="Sign" or obj.Name=="Inlay" or obj.Name=="Bracket" then
			decor+=1
		elseif obj:IsA("MeshPart") then
			local p=obj:Clone()
			p.CFrame=base*CFrame.new(obj:GetAttribute("PivotAt"))
			parts[p.Name]=p
			p.Parent=room
		end
	end
	if bank:GetAttribute("Failures")==0 and #room:GetChildren()+decor<(bank:GetAttribute("Expected") or 0) then
		room:Destroy()
		return nil,tr("Готовим стойки…")
	end
	-- Close the room against the valley sky at every aspect ratio.
	anchor(room,"DistantFog",v(0,5,-18),v(48,34,.5),rgb(29,40,49),Enum.Material.Neon)
	for _,s in {-1,1} do
		anchor(room,"SideVoid",v(s*12,5,16),v(1,70,100),rgb(6,7,10))
	end
	anchor(room,"Roof",v(0,11.19,7),v(40,1,80),rgb(8,10,14))
	anchor(room,"DarkSlabs",v(0,-.66,17),v(62,.64,87),rgb(7,9,13))
	if bank:GetAttribute("Failures")>0 then
		require(script.Parent.FoundryRelief)(room,base,parts,anchor)
	end
	require(script.Parent:WaitForChild("ArmoryRelief"))(room,base,parts)
	finish(room)
	local cold=anchor(room,"Skylight",v(0,0,0))
	local highlights={}
	for _,s in {-1,1} do
		light(room,"GalleryKey",v(5.58*s,5.8,1.66),D.PlateLight,3.54,8.35,v(5.89*s,1.46,0),65,true)
		light(room,"Edge",v(5.9*s,3.8,-1.02),D.Fill,.61,4.6)
		highlights[s<0 and "Blades" or "Plate"]=light(room,"Metal glint",v(6.6*s,3.6,2.68),D.PlateLight,s==-1 and 1.24 or .59,5.25)
		shaft(cold,v(5.55*s,6.65,1.83),v(6.09*s,.01,-.3),1.81,4.67,D.BeamColor,.135)
	end
	light(room,"ArchKey",v(.96,7.03,-3.04),D.Fill,2.1,10.6,v(-.82,2.32,1.36),55,true)
	light(room,"Vault",v(-.8,6.04,-6.34),D.BeamColor,.89,8.85)
	light(room,"Bounce",v(-1.6,5.87,4.45),D.Fill,1.08,9.43,v(.15,2.89,.32),70)
	highlights.Master=light(room,"Brow",v(-1.76,3.74,2.62),rgb(229,161,96),.85,4.71)
	local fire=light(room,"Coals",D.Coals+v(0,.44,0),D.ForgeColor,2.13,6.8)
	local glow=light(room,"Table",D.Contact+v(0,.36,.15),D.Heat,.59,4.7)
	local flash=light(room,"Impact",D.Contact+v(0,.26,.54),rgb(255,195,107),0,6.1)
	shaft(cold,v(1.39,9.2,-4.32),v(-1.4,-.27,2.67),2.1,6.86,D.BeamColor,.28)
	shaft(cold,v(1.194,9,-4.01),v(-1.09,.157,2.14),.54,1.11,D.BeamColor,.31)
	shaft(cold,v(2.07,8.93,-3.82),v(.66,.213,2.44),.21,1.45,D.BeamColor,.18)
	local coal=anchor(room,"LivingCoals",D.Coals+v(0,.061,0),v(1.32,.2,1.32),rgb(250,91,16),Enum.Material.Neon,.07)
	coal.Shape=Enum.PartType.Ball
	local tablet=anchor(room,"Seal",D.Contact-v(0,.033,0),v(.81,.106,.65),rgb(255,143,54),Enum.Material.Neon,.02)
	tablet.Shape=Enum.PartType.Ball
	local embers={}
	for j=1,16 do
		local a=j*2.39996
		local width=.05+(j%5)*.032
		local e=anchor(room,"Coal",D.Coals+v(math.cos(a)*.58,.08+math.sin(j)*.034,math.sin(a)*.58),v(width,.115,width*1.6),D.Heat,Enum.Material.Neon)
		e.CFrame*=CFrame.Angles(a*.8,a,-a*.5)
		embers[j]=e
	end
	local fuel=motes(coal,"Kindling",D.ForgeColor,NumberRange.new(.62,1.26),NumberRange.new(.31,.601),27,"fire",.97,16,NumberSequence.new(1.11,.021))
	fuel.Rotation=NumberRange.new(-25,25)
	local smoke=motes(coal,"Smoke",rgb(97,77,62),NumberRange.new(.87,1.51),NumberRange.new(1.44,2.21),6,"smoke",.02,12,NumberSequence.new(.326,1.8),.6)
	smoke.Transparency=NumberSequence.new(.82,1)
	local sparks=motes(tablet,"Sparks",D.Heat,NumberRange.new(3.9,9.7),NumberRange.new(.147,.56),0,"sparkles",1,75,NumberSequence.new(.124,.032))
	sparks.Acceleration=v(0,-27,0)
	local dust=motes(coal,"Floaters",rgb(255,160,40),NumberRange.new(.71,2.4),NumberRange.new(.5,2.2),D.Floaters,"sparkles",1,34,NumberSequence.new(.084,.023))
	local mist=motes(anchor(room,"MistOrigin",v(0,4.21,-4.7)),"Fog",rgb(117,146,167),NumberRange.new(.21,.56),NumberRange.new(3.74,5.69),1.9,"smoke",.2,45,NumberSequence.new(2.7,6.4))
	mist.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.39,.8),NumberSequenceKeypoint.new(1,1)})
	mist:Emit(6)
	-- Pooled incandescent fragments arc out from the contact and cool in flight.
	local chips={}
	for i=1,D.Flecks do
		local p=anchor(room,"Cinder",D.Contact,v(.024,.024,.139),D.Heat,Enum.Material.Neon,1)
		chips[i]={p=p}
	end
	room.Parent=workspace
	local geometryReady=false
	task.spawn(function()
		local preload={}
		for _,p in parts do if p:IsA("MeshPart") then table.insert(preload,p) end end
		local ok=pcall(provider.PreloadAsync,provider,preload)
		if room.Parent then
			room:SetAttribute("Preloaded",ok)
			geometryReady=true
		end
	end)
	local audioOK,mix,hit=pcall(Sound.attach,room,tablet,coal)
	if not audioOK then warn("[Armory sound]",mix) end
	local rng=Random.new()
	local function rand(a,b) return rng:NextNumber(a,b) end
	local punch=-10
	local nHit=0
	local hot=0
	local function impact(now,strength,finish,reduced)
		punch=now
		nHit+=1
		hot=strength
		flash.Brightness=reduced and 0 or D.Flash*strength
		if not reduced then
			sparks:Emit(math.round(D.Embers*strength))
			for i,node in chips do
				local sign=i%2==0 and 1 or -1
				node.vel=v(rand(1.7,5.48)*sign,rand(.86,5.61),rand(-1.18,4.21))*strength
				node.ttl=rand(.18,.498)
				node.p.Transparency=0
			end
		end
		if audioOK then hit(strength,finish) end
		room:SetAttribute("Hits",nHit)
		room:SetAttribute("LastImpact",now)
	end
	local state={}
	function state.ready() return geometryReady end
	local focus=nil
	local levels={}
	for name,source in highlights do levels[name]=source.Brightness end
	function state.highlight(name,on)
		if on then focus=name elseif name==focus then focus=nil end
	end
	local slot="Main"
	local motionStart=0
	local startFrame,frame,startFov,fov
	local travel=0
	local swingStart=.35
	local duration=D.Swing
	local strength=1
	local beats=rng:NextInteger(D.Strokes[1],D.Strokes[2])
	local swung=false
	local order=false
	local crafted=false
	local t=0
	state.gallery=require(script.Parent:WaitForChild("MiningRoom"))(room)
	state.gallery.warm()
	function state.go(code)
		startFrame,startFov=frame,fov
		slot=code
		focus=nil
		motionStart=t
		travel=code=="Main" and D.Return or D.Dolly
	end
	function state.strike()
		order=true
		if t<swingStart or t>swingStart+.63*duration then
			swingStart=t
			swung=false
		end
	end
	-- Capture each local pivot once. Trim, hair and hems move with their joint.
	local joints={Master={},Mallet={},Head={},Lid={}}
	for name,part in parts do
		local list=joints[part:GetAttribute("Joint") or name]
		if list then
			table.insert(list,{part=part,localFrame=CFrame.new(part:GetAttribute("PivotAt"))})
		end
	end
	local function move(name,cf)
		local world=base*cf
		for _,node in joints[name] do node.part.CFrame=world*node.localFrame end
	end
	local blink=D.Blink
	local nextBlink=rand(blink.Pause[1],blink.Pause[2])
	local function eye(now)
		local elapsed=now-nextBlink
		if elapsed<=0 then return 0 end
		if elapsed<blink.Close then return smooth(elapsed/blink.Close) end
		elapsed-=blink.Close+blink.Hold
		if elapsed<0 then return 1 end
		if elapsed<blink.Open then return 1-smooth(elapsed/blink.Open) end
		nextBlink=now+rand(blink.Pause[1],blink.Pause[2])
		return 0
	end
	function state.update(dt,volume)
		local cam=workspace.CurrentCamera
		if not cam then return end
		local reduced=GuiService.ReducedMotionEnabled
		t+=math.min(.1,dt)
		local fade=reduced and 1 or 1-math.exp(-D.Accent.Rate*dt)
		for name,source in highlights do
			local goal=levels[name]+((name==focus or slot==name) and D.Accent.Gain or 0)
			if math.abs(source.Brightness-goal)>.002 then
				source.Brightness+=(goal-source.Brightness)*fade
			end
		end
		local aspect=cam.ViewportSize.X/math.max(1,cam.ViewportSize.Y)
		local target,angle=layoutCamera(slot,aspect)
		local u=(reduced or not startFrame or travel==0) and 1 or smooth((t-motionStart)/travel)
		frame=u==1 and target or startFrame:Lerp(target,u)
		fov=u==1 and angle or startFov+(angle-startFov)*u
		cam.CFrame=frame
		cam.FieldOfView=fov
		if slot=="Mining" or slot=="Smelting" then
			local ready,why=state.gallery.view(cam,dt,reduced)
			if ready then
				if audioOK then mix(volume*.35) end
				return
			end
		end
		if audioOK then mix(volume) end
		local elapsed=(t-swingStart)/duration
		if elapsed>=1 then
			beats-=1
			local pause=rand(.036,.16)
			if beats<=0 or crafted then
				pause=rand(D.Rest[1],D.Rest[2])
				beats=rng:NextInteger(D.Strokes[1],D.Strokes[2])
			end
			swingStart=t+pause
			swung=false
			crafted=false
			duration=D.Swing*rand(.82,1.14)
			strength=rand(.78,1.08)
			elapsed=-1
		end
		local lift=pose(math.max(0,elapsed))
		if elapsed>=.63 and not swung then
			swung=true
			crafted=order
			order=false
			lift=0 -- the flash frame always lands, even at 15 fps
			impact(t,crafted and 1.24 or strength,crafted,reduced)
		end
		local quiet=elapsed<0 and math.clamp((swingStart-t)*1.3,0,1) or 0
		local flex=reduced and 0 or lift
		local rise=(reduced and 0 or quiet*.017*math.sin(2.94*t))
		local back=CFrame.new(0,rise,0)*pivot(D.RestChest,CFrame.Angles(-flex*.036,flex*.018,flex*-.034))
		local chin=back*pivot(D.RestChin,CFrame.Angles(.06+flex*.084-quiet*.123,quiet*.132*math.sin(t),-.028-flex*.051))
		local angleUp=D.ImpactTilt+flex*D.LiftAngle*math.min(1.04,strength)
		local hand=back*pivot(D.RestHand,CFrame.fromAxisAngle(v(-.43,-.39,.81).Unit,angleUp))
		move("Master",back)
		move("Head",chin)
		move("Lid",chin*CFrame.new(blink.Travel*eye(t)))
		move("Mallet",hand)
		local age=t-punch
		local wave=reduced and 0 or math.sin(9*t)*.091+math.noise(t*3,0,1)*.34
		fire.Brightness=2.61+wave
		for j,e in embers do
			local f=reduced and .56 or .46+math.noise(t*1.42,j*.38,.137)*.59
			e.Color=rgb(159,29,5):Lerp(rgb(255,182,52),math.clamp(f,0,1))
		end
		glow.Brightness=.66+wave*.25
		flash.Brightness=reduced and 0 or hot*D.Flash*math.exp(-D.FlashDecay*age)
		tablet.Color=rgb(255,97,26):Lerp(rgb(255,221,132),math.exp(-2.87*age))
		coal.Color=rgb(245,99+wave*70,21)
		dust.Enabled=not reduced
		fuel.Enabled=not reduced
		smoke.Enabled=not reduced
		mist.Enabled=not reduced
		for _,node in chips do
			if node.ttl and age<node.ttl and not reduced then
				local f=age/node.ttl
				local p=D.Contact+age*node.vel-v(0,13.32*age*age,0)
				local d=node.vel-v(0,26.64*age,0)
				local b=node.p
				b.CFrame=base*CFrame.lookAt(p,p+d)
				b.Size=v(.026,.026,math.clamp(d.Magnitude*.032,.053,.29))
				b.Color=rgb(255,230,136):Lerp(rgb(193,55,14),f)
				b.Transparency=f*f
			elseif node.ttl then
				node.p.Transparency=1
				node.ttl=nil
			end
		end
	end
	function state.quiet() if audioOK then mix(0) end end
	function state.close()
		room:Destroy()
	end
	return state
end
return scene

