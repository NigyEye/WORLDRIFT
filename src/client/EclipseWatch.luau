local data = require(script.Parent:WaitForChild("LobbyWeatherData"))
local storage = game:GetService("ReplicatedStorage")
local cfg = data.Orb
local lunar = require(script.Parent:WaitForChild("LunarData"))
local bloodData = lunar.Blood
local fluid = require(script.Parent:WaitForChild("BloodFluid"))
local gui = game:GetService("GuiService")
local Watch = {}
local profile = game:GetService("RunService"):IsStudio()

local function bead(parent, name)
	local p=Instance.new("Part")
	p.Name=name
	p.Shape=Enum.PartType.Ball
	p.Anchored=true
	p.CanCollide,p.CanQuery,p.CanTouch,p.CastShadow=false,false,false,false
	p.Material=Enum.Material.Neon
	p.Color=cfg.Stream
	p.Parent=parent
	return p
end

local function smooth(v)
	v=math.clamp(v,0,1)
	return v*v*(3-2*v)
end

-- Силуэт задаёт русло, а низкочастотное поле и бегущие волны изгибают
-- его между корнем и нижними опорами. Точки не обходят башню по окружности.
local function plan(f,t,rotation)
	local nodes=f.nodes
	local axis=f.normal
	local rise=bloodData.Neck[#bloodData.Neck][2]*f.density
	nodes[1]=axis*(f.radius+rise)
	nodes[2]=nodes[1]+axis*.28
	nodes[0]=nodes[1]-axis*.28
	local phase=t*.69+f.phase*23
	local pull=Vector3.new(math.sin(phase),math.sin(phase*.89+3),math.cos(phase))*.065
	local count=#f.path
	for j,base in f.path do
		local u=j/count
		local a=phase+u*6.2
		local v=t*.29+u*3
		local sway=Vector3.new(
			math.sin(a)+1.62*math.noise(v,f.phase*11,.7),
			.62*math.sin(4.14*u+phase*.91)+1.15*math.noise(.5,v,f.phase*7),
			math.cos(a*1.08)+math.noise(f.phase*21,3.8,v))
		local widening=(.16+1.17*math.sin(math.pi*u*.91))*cfg.Drift*smooth(j*.49)
		local gesture=Vector3.new(base.X*.093,0,base.Z*.1)*math.sin(.76*phase+u*2)
		local p=rotation:VectorToObjectSpace(base+sway*widening+gesture)
		if j<=2 then
			local minTravel=2.14+(j-1)*.34
			p+=axis*math.max(0,minTravel-axis:Dot(p))
		end
		nodes[j+3]=p
	end
	-- Распределяем изгиб от устья до первой волны. Сохраняем радиус
	-- поворота больше толщины струи в момент максимального напора.
	nodes[4]=nodes[4]:Lerp(nodes[2]:Lerp(nodes[5],.67),.4)
	nodes[3]=nodes[2]:Lerp(nodes[4],.48)+pull
	nodes[count+4]=nodes[count+3]*2-nodes[count+2]
end

-- Кубический B-сплайн с общей касательной на шейке.
local function sample(f,s,t)
	local nodes=f.nodes
	local along=math.clamp(s,0,1)*(#nodes-2)
	local j=math.min(math.floor(along)+1,#nodes-2)
	local u=along-(j-1)
	local u2,u3=u*u,u*u*u
	local pos=(nodes[j-1]*((1-u)^3)+nodes[j]*(3*u3-6*u2+4)
		+nodes[j+1]*(1+3*u+3*u2-3*u3)+nodes[j+2]*u3)/6
	local q=smooth((s-.21)*3.3)
	local a=19*s+t*1.1+f.phase*29
	return pos+Vector3.new(math.sin(a),math.cos(1.7*a),math.cos(a))*(.066*q)
end

-- У каждого притока собственные моменты захвата и отпускания.
-- Внутри интервала случайны и начало, и напор, и продолжительность.
-- Граница между интервалами всегда приходится на разделённые ветви.
local function surge(f,t)
	if not f.fork then
		f.merge,f.fold,f.strength=0,0,0
		return
	end
	local period=f.fork[2]
	local elapsed=t+period*f.fork[3]
	local slot=math.floor(elapsed/period)
	if f.slot~=slot then
		f.slot=slot
		local r=Random.new((f.seed+slot*3079)%2147483647)
		f.join=cfg.MergeIn*r:NextNumber(.85,1.31)
		f.hold=cfg.MergeHold*r:NextNumber(.72,1.59)
		f.release=cfg.MergeOut*r:NextNumber(.74,1.32)
		f.begin=r:NextNumber(.18,period-f.join-f.hold-f.release-.16)
		f.strength=cfg.MergeGain*r:NextNumber(.79,1.21)
	end
	local dt=elapsed-slot*period-f.begin
	local shut=smooth(dt/f.join)
	local reopen=smooth((dt-f.join-f.hold)/f.release)
	f.fold=shut*(1-reopen)
	f.knot=f.fork[1]+(cfg.MaxKnot-f.fork[1])*f.fold
	f.merge=smooth((dt-.25)/f.join)*(1-smooth((dt-f.join-f.hold+.29)/f.release))
end

-- Развилка ползёт вдоль тела. По мере её движения один утолщённый ствол
-- занимает место двух прядей. Они остаются только за точкой разветвления.
local function section(f,i,len)
	if not f.fork then return i/len end
	local split=f.cut-#bloodData.Neck+.5
	local delta=i-split
	local before=(f.knot-.0026)/(split-.5)
	local after=(1-f.knot-.0026)/(len-split-.5)
	if delta<0 then return (i*before) end
	return f.knot+.0026+(delta-.5)*after
end

local function drawBranch(positions,f,branch,t,radius)
	local seam=branch.seam
	local a,b,c=positions[seam[1]],positions[seam[2]],positions[seam[3]]
	local d,e,g=positions[seam[4]],positions[seam[5]],positions[seam[6]]
	local center=(b+e)*.5
	local extent=smooth((f.growth-.48)*2.1)*(1-smooth((f.fold-.74)*4))
	branch.extent=extent
	local side=(c+d)-(a+g)
	local forward=(d+e+g)-(a+b+c)
	local normal=side:Cross(forward)
	if extent<=.001 or normal.Magnitude<1e-10 then
		for j,ring in branch.sections do
			local r=1-j/(cfg.ForkSegments+1)
			for k,id in ring do positions[id]=center:Lerp(positions[seam[k]],r) end
		end
		positions[branch.tip]=center
		return
	end
	normal=normal.Unit
	local edge=a-center
	local right=(edge-normal*edge:Dot(normal)).Unit
	local axis=normal
	local binormal=normal:Cross(forward).Unit
	local width=math.min((b-e).Magnitude*.4,side.Magnitude*.2)
	local start=f.growth*f.knot
	local phase=f.phase*17+branch.sector+t*.67
	local shift=sample(f,start,t)
	local length=(1-f.knot)/(1-f.fork[1])
	local reach=(1-start)*(.78+.14*math.sin(phase*.47))*extent^1.28
	local scale=f.width/radius*cfg.ForkRadius*math.sqrt(length*extent)
	local last=shift
	local function point(j)
		local u=j/(cfg.ForkSegments+1)
		local lead=u*(1-.72*math.exp(-u*12))
		local p=sample(f,start+reach*lead,t)
		local delta=p-last
		last=p
		if delta.Magnitude>.00001 then
			local tangent=delta.Unit
			local projected=axis:Cross(tangent)
			if projected.Magnitude>.001 then
				binormal=projected.Unit
				axis=tangent:Cross(binormal)
			end
		end
		local roll=(1.34*u+.52*math.sin(phase+u*6)*smooth(u*5))*length
		local spread=(.74+.27*math.sin(phase+5*u)+.24*math.sin(phase*1.43+u*8))
			*(1-math.exp(-7*u))*(1+.43*u)*length*extent
		-- Перед поворотом ветвь отходит от поверхности спинки. У основания
		-- остаётся разрыв между сечениями даже в последние кадры захвата.
		local lift=(.055+scale)*math.min(1,extent*4)*(1-math.exp(-22*u))*(1-smooth(u))
		local outward=(axis*math.cos(roll)+binormal*math.sin(roll))*(spread+lift)
		return center+(p-shift)+outward
	end
	-- На крутом повороте внешняя кромка проходит больший путь. Убираем
	-- заломы прядей по обе стороны от изгиба, оставляя устье неподвижным.
	local path=branch.path
	local lastIndex=cfg.ForkSegments+1
	path[0]=center
	for j=1,lastIndex do path[j]=point(j) end
	for pass=1,5 do
		local prior=center
		for j=1,lastIndex-1 do
			local p=path[j]
			path[j]=(prior+p*2+path[j+1])*.25
			prior=p
		end
	end
	-- Между соседними сечениями резко изогнутого ствола внешний отросток
	-- может завернуться внутрь. Отводим его вдоль ближайшей нормали.
	-- Сначала пропускаем целые блоки заведомо далёких сегментов.
	local margin=scale*1.25+.026
	for j=3,lastIndex do
		local p=path[j]
		for _,box in f.boxes do
			local rel=p-box.center
			if rel:Dot(rel)>box.limit then continue end
			for i=box.first,box.last do
				local s=f.spine[i]
				local v=p-s.a
				local u=math.clamp(s.n:Dot(v),0,1)
				local delta=v-s.d*u
				local clear=s.w+margin
				local squared=delta:Dot(delta)
				if squared<clear*clear and squared>1e-10 then
					p+=delta*(clear/math.sqrt(squared)-1)*smooth((j-2)*.34)*smooth(extent*4)
				end
			end
		end
		path[j]=p
	end
	local prev=center
	local pos=path[1]
	for j,ring in branch.sections do
		local u=j/(cfg.ForkSegments+1)
		local following=path[j+1]
		local tangent=following-prev
		if tangent.Magnitude<1e-7 then tangent=normal end
		local up=tangent.Unit:Cross(right)
		if up.Magnitude<1e-6 then up=forward.Unit:Cross(normal) end
		up=up.Unit
		right=up:Cross(tangent.Unit)
		local pulse=math.sin(f.angle+(start+reach*u)*29)
		local w=scale*(.95+.19*pulse+.26*math.sin(phase*2+u*16))
		w=(width+(w-width)*smooth(u*8))*(1-smooth((u-.56)*2.27)*.94)
		local twist=.86*math.sin(phase+u*7)*smooth(u*6)
		local x=(right*math.cos(twist)+up*math.sin(twist))*w
		local y=(up*math.cos(twist)-right*math.sin(twist))*(w*.82)
		for k,id in ring do
			local uv=branch.offsets[k]
			local shaped=pos+x*uv.X+y*uv.Y
			if extent<.25 then
				local inner=center:Lerp(positions[seam[k]],1-u)
				shaped=inner:Lerp(shaped,smooth(extent*4))
			end
			positions[id]=shaped
		end
		prev,pos=pos,following
	end
	positions[branch.tip]=center:Lerp(pos,smooth(extent*4))
end

local function drawStream(positions,f,t,radius)
	local growth=f.growth
	if growth==0 and f.dormant then return end
	f.dormant=growth==0
	local rings=f.sections
	local neck=bloodData.Neck
	local n=#neck
	local len=f.count+1-n
	local d,right,up=f.normal,f.right,f.up
	local wide=f.width/radius
	local mouth=f.opening
	local pulse=f.pressure
	local squeeze=(.86+.28*pulse)*(1+f.strength*f.merge)
	local rise=f.density*growth
	local start=math.max(f.radius,.90)
	local hub=d*start
	local first=sample(f,0,t)
	for j=1,n do
		local p=neck[j]
		local w=p[1]*mouth
		local mix=(j/n)^2
		w=w+(wide*squeeze-w)*mix
		local r=w*growth+mouth*(1-growth)*(1-j/(n+1))
		local cap=start-.5*r*r
		local center=d*(cap+p[2]*rise)
		for k,id in rings[j] do
			local uv=f.offsets[k]
			positions[id]=center+(right*uv.X+up*uv.Y)*r
		end
	end
	-- Без притока устье закрыто гладкой кожицей, а не срезанной трубкой.
	if growth==0 then
		for j=n+1,f.count do
			local r=mouth/(n+1)*(1-(j-n)/len)
			for k,id in rings[j] do
				local uv=f.offsets[k]
				positions[id]=hub+(right*uv.X+up*uv.Y)*r
			end
		end
		positions[f.tip]=hub
		for _,branch in f.branches do drawBranch(positions,f,branch,t,radius) end
		return
	end
	local shift=hub:Lerp(first,growth)-first
	local function at(index)
		return sample(f,growth*section(f,index,len),t)+shift
	end
	local prev=first+shift
	local point=at(1)
	for j=n+1,f.count do
		local index=j-n
		local following=at(index+1)
		local value=section(f,index,len)
		local along=growth*value
		local step=following-prev
		if step.Magnitude>.00001 then
			local tangent=step.Unit
			-- Параллельный перенос поперечного сечения от корня наружу.
			local cross=tangent:Cross(right)
			if cross.Magnitude>.001 then
				up=cross.Unit
				right=up:Cross(tangent)
			end
		end
		local q=smooth(along*6)
		local pulseHere=.5+.5*math.sin(f.angle+along*29)
		local ripple=cfg.Fray*math.sin(81*along+t*6+f.phase*18)
		local swell=math.noise(along*9+t*.72,f.phase*18,.37)
		local twist=(1.12*math.sin(11*along+t*.92+f.phase*5)+along*2.7)*q
		local gain=1
		f.along[j]=along
		local collar=0
		if f.fork then
			local knot=f.knot*growth
			collar=1-smooth(math.abs(along-knot)*9)
			twist=twist*(1-collar*.5)+.28*math.sin(t*.53+f.phase*5)*collar
			local crest=smooth((knot-along+.06)*4)
			local mass=1-.35*smooth((along-.32)*2)
			gain+=f.strength*f.merge*(.77+.39*pulseHere)*crest*mass
		end
		local a,b=math.cos(twist),math.sin(twist)
		local w=wide*gain*(.86+.28*pulseHere+q*(1-collar)*(.75*swell+ripple-.09))
		local taper=1-.38*smooth((value-.27)/.57)-.59*smooth((value-.73)/.27)
		w=(math.max(w,wide*.16)*growth+(1-growth)*mouth/(n+1))*taper
		if gain>1.01 then
			local firstEdge,secondEdge=point-prev,following-point
			local span=firstEdge.Magnitude+secondEdge.Magnitude
			if span>1e-6 and firstEdge.Magnitude>1e-6 and secondEdge.Magnitude>1e-6 then
				local turn=(firstEdge.Unit-secondEdge.Unit).Magnitude
				local bend=(2*w*turn)/span
				local limit=1/(1+(bend/.87)^4)^.25
				w*=1-(1-limit)*smooth((gain-1)*3)
			end
		end
		local x=(right*a+up*b)*w*(1+.14*q*math.sin(13*along+t))
		local y=(up*a-right*b)*w*(1-.23*q)
		for k,id in rings[j] do
			local uv=f.offsets[k]
			positions[id]=point+(x*uv.X+y*uv.Y)*(1+q*(ripple*uv.Y+.08*math.sin(3.77*k+along*45+t*4)))
		end
		if f.fork then
			local s=f.spine[index]
			s.a=point
			s.d=following-point
			s.n=s.d/math.max(1e-10,s.d:Dot(s.d))
			s.w=w
		end
		prev,point=point,following
	end
	if f.fork then
		for _,box in f.boxes do
			local startPoint=f.spine[box.first].a
			local tail=f.spine[box.last]
			box.center=(startPoint+tail.a+tail.d)*.5
			local limit=0
			for i=box.first,box.last do
				local s=f.spine[i]
				local d=s.a-box.center
				limit=math.max(limit,d:Dot(d))
			end
			box.limit=(math.sqrt(limit)+.55)^2
		end
	end
	positions[f.tip]=point
	for _,branch in f.branches do drawBranch(positions,f,branch,t,radius) end
end

-- На устройствах без бюджета EditableMesh сохраняем те же привязки и
-- B-сплайн. Соседние отрезки используют общую точку и касательную.
local function ribbons(orb,flows)
	local count=cfg.RibbonSteps
	for _,f in flows do
		f.normal=fluid.inlet(f.spec)
		f.radius=1
		f.ribbon={}
		for j=0,count do
			local node=Instance.new("Attachment")
			node.Parent=orb
			local edge
			if j>0 then
				edge=Instance.new("Beam")
				edge.FaceCamera=true
				edge.Attachment0=f.ribbon[j-1].node
				edge.Attachment1=node
				edge.Enabled=false
				edge.Segments=cfg.RibbonDetail
				edge.Color=ColorSequence.new(cfg.RibbonDark:Lerp(cfg.Stream,.25+.18*math.sin(j)),
					cfg.RibbonDark:Lerp(cfg.Stream,.25+.18*math.sin(j+1)))
				edge.Transparency=NumberSequence.new(0)
				edge.LightInfluence=.38
				edge.Parent=node
			end
			f.ribbon[j]={edge=edge,node=node}
		end
	end
end

local function drawRibbon(f,t,radius)
	local count=cfg.RibbonSteps
	local mass=f.width*f.growth*radius*4/cfg.Diameter
	local previous
	for j=0,count do
		local item=f.ribbon[j]
		local q=j/count
		local u=q*f.growth
		local p=j==0 and f.normal or sample(f,u,t)
		-- Во время роста держим первый узел на коже, начиная с нулевой длины.
		if j>0 then p-=(sample(f,0,t)-f.normal)*(1-smooth(u*count)) end
		local tangent=j==0 and f.normal or sample(f,math.min(1,u+.01),t)-sample(f,math.max(0,u-.01),t)
		item.node.Position=p*radius
		if tangent.Magnitude>.0001 then item.node.Axis=tangent.Unit end
		item.w=mass*(1-.98*q^2)*(1+f.merge*f.strength*(1-q))*(1+.11*math.sin(f.angle+u*21))
		if j==0 then item.w*=1.68 end
		if previous then
			local beam=item.edge
			local curve=(item.node.Position-previous.node.Position).Magnitude/3
			beam.CurveSize0,beam.CurveSize1=curve,curve
			beam.Width0,beam.Width1=previous.w,item.w
			beam.Enabled=mass>.001
		end
		previous=item
	end
end

function Watch.new(model,origin,schedule,slot)
	schedule = schedule or task.spawn
	local cf = CFrame.new(origin)*data.Keep
	local center=cf:PointToWorldSpace(cfg.Offset*data.KeepScale)
	local effects=Instance.new("Folder")
	effects.Name="BloodConvergence"
	local root=bead(effects,"Convergence")
	root.Transparency=1
	root.CFrame=CFrame.new(center)
	local light=Instance.new("PointLight",root)
	light.Color,light.Range=cfg.Light,cfg.Range
	local sparks=Instance.new("ParticleEmitter",root)
	sparks.Texture="rbxasset://textures/particles/sparkles_main.dds"
	sparks.Rate=0
	sparks.SpreadAngle=Vector2.new(180,180)
	sparks.Speed=NumberRange.new(cfg.Radius*.5,cfg.Radius)
	sparks.Lifetime=NumberRange.new(.35,.8)
	sparks.Color=ColorSequence.new(cfg.Light,cfg.Stream)
	sparks.Size=NumberSequence.new(cfg.DropSize*2,0)
	sparks.LightEmission=1
	local orb,deform,editable,coordinates,commit
	local view=CFrame.lookAt(center,2*center-(origin+lunar.CameraOffset))
	local lights={}
	for i,spec in cfg.Reflections do
		local node=Instance.new("Attachment",root)
		node.Name="Meniscus"..i
		node.Position=view:VectorToWorldSpace(spec[1])
		local l=Instance.new("PointLight",node)
		l.Color,l.Range,l.Brightness=spec[2],spec[3],0
		lights[i]=l
	end
	local seed=profile and 48301 or Random.new():NextInteger(1,10000000)
	local flows={}
	local rng=Random.new(771)
	local textures={}
	local enc=game:GetService("EncodingService")
	local assets=game:GetService("AssetService")
	local function decode(raws,span)
		local pool={}
		local size=Vector2.one*span
		for _,raw in raws do
			local image=assets:CreateEditableImage({Size=size})
			if not image then break end
			image:WritePixelsBuffer(Vector2.zero,size,enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(raw)),Enum.CompressionAlgorithm.Zstd))
			table.insert(textures,image)
			table.insert(pool,Content.fromObject(image))
		end
		return pool
	end
	local mistData=require(script.Parent:WaitForChild("BloodMistData"))
	local mist=decode(mistData.sprites,mistData.size)
	local function billboard(name,content)
		local node=Instance.new("Attachment",root)
		local board=Instance.new("BillboardGui",node)
		board.Name=name
		board.Enabled=false
		board.LightInfluence=0
		local sprite=Instance.new("ImageLabel",board)
		sprite.BackgroundTransparency=1
		sprite.Size=UDim2.fromScale(1,1)
		sprite.ImageContent=content
		return node,board,sprite
	end
	for i,spec in bloodData.Inlets do
		local main=i<=cfg.MainStreams
		local flow={
			clots={},phase=rng:NextNumber(),speed=cfg.Speed*rng:NextNumber(.74,1.28),
			density=main and 1 or .62, spec=spec,nodes={},along={},path=bloodData.Paths[i],seed=seed+i*7919,
			count=main and cfg.Segments or cfg.FineSegments,
			width=main and cfg.Width or cfg.FineWidth,
			radius=1,
		}
		flow.fork=cfg.Forks[i]
		flow.branches={}
		if flow.fork then
			flow.spine,flow.boxes={},{}
			local count=flow.count-#bloodData.Neck
			for j=1,count do
				flow.spine[j]={}
				if j%8==1 then table.insert(flow.boxes,{first=j,last=math.min(j+7,count)}) end
			end
			flow.cut=math.floor((flow.count+1-#bloodData.Neck)*cfg.ForkRatio)+#bloodData.Neck
			for _,sector in flow.fork[4] do
				table.insert(flow.branches,{sector=sector,path=table.create(cfg.ForkSegments+1)})
			end
		end
		if #mist>0 then
			for j=1,cfg.Clots do
				local clot={delay=(j-1+rng:NextNumber())/cfg.Clots,width=rng:NextNumber(.45,1.3),
					depth=rng:NextNumber(-1,1)}
				clot.vapor,clot.cloud,clot.wisp=billboard("BloodMist",mist[(i+j)%#mist+1])
				flow.clots[j]=clot
			end
		end
		flows[i]=flow
	end
	schedule(function()
		local template=storage:WaitForChild("EclipseKeepTemplate",30)
		if not template or not model.Parent then return end
		local tower=template:Clone()
		tower.Name,tower.CFrame="EclipseKeep",cf
		tower.Size*=data.KeepScale
		tower.Color=cfg.Stone
		tower.Parent=model
		local trim=storage:WaitForChild("EclipseBridgeTemplate",30)
		if not model.Parent then return end
		if trim then
			local bridge=trim:Clone()
			bridge.Name="EclipseMasonry"
			bridge.Size*=data.KeepScale
			bridge.CFrame=cf*CFrame.new(trim:GetAttribute("KeepOffset")*data.KeepScale)
			bridge.Color=cfg.Stone
			bridge.Parent=model
		end
		local ok,part,animate,geometry,points,apply=pcall(function()
			if profile and workspace:GetAttribute("CombatCoreRibbonPreview") then return nil end
			return fluid.createFluid(flows,slot)
		end)
		if not model.Parent then
			if ok and part then part:Destroy() geometry:Destroy() end
			return
		end
		if ok and part then
			orb,deform,editable,coordinates,commit=part,animate,geometry,points,apply
			orb:SetAttribute("Fluid",true)
		else
			if not ok then warn("BloodOrb",part) end
			orb=bead(effects,"BloodOrb")
			orb:SetAttribute("Fluid",false)
			ribbons(orb,flows)
		end
		model:SetAttribute("OrbFluid",editable~=nil)
		model:SetAttribute("OrbMarbled",orb:GetAttribute("Marbled")==true)
		model:SetAttribute("OrbFaces",orb:GetAttribute("Faces") or 0)
		orb.Name="BloodOrb"
		orb.Material=Enum.Material.SmoothPlastic
		orb.Color=editable and cfg.Core or cfg.RibbonDark:Lerp(cfg.Stream,.49)
		orb.Parent=effects
	end)
	model.Destroying:Once(function() effects:Destroy() for _,image in textures do image:Destroy() end if editable then editable:Destroy() end end)
	local last=-math.huge
	local burst=false
	local started
	return function(blood,phase)
		if not orb or blood<=0 then
			if effects.Parent then effects.Parent=nil sparks:Clear() end
			burst=false
			started=nil
			return
		end
		local now=os.clock()
		if now-last<1/cfg.Rate then return end
		last=now
		local t=gui.ReducedMotionEnabled and now*.25 or now
		if profile then t=workspace:GetAttribute("CombatCoreOrbPreviewSeconds") or t end
		local ending=phase>cfg.FallStart
		local collapse=math.clamp((phase-cfg.CollapseAt)/(cfg.EndAt-cfg.CollapseAt-1),0,1)
		started=started or now
		local scale=math.min(ending and 1 or blood,.04+(now-started)/cfg.RiseTime)*(1-collapse^3)
		local size=cfg.Diameter*data.KeepScale*scale*(1+cfg.Pulse*math.sin(t*4))
		local spin=t*cfg.Spin
		local rotation=CFrame.Angles(bloodData.Pitch*math.cos(spin*.63),bloodData.Yaw*math.sin(spin),bloodData.Roll*math.sin(spin*.7))
		local radius=math.max(.025,size*.5)
		orb.Size=(editable and orb.MeshSize or Vector3.one*2)*radius
		orb.CFrame=view*rotation
		orb.Transparency=scale>0 and 0 or 1
		light.Brightness=cfg.Power*scale
		for i,l in lights do l.Brightness=cfg.Reflections[i][4]*scale end
		for i,flow in flows do
			flow.growth=smooth((scale-.12-i*cfg.StartDelay)*3)
			flow.angle=t*bloodData.CurrentPulse+flow.phase*2*math.pi
			flow.sine,flow.cosine=math.sin(flow.angle),math.cos(flow.angle)
			flow.pressure=.5+.5*flow.sine
			surge(flow,t)
		end
		-- При одновременных приливах дальние пряди остаются тоньше.
		local total=0
		for i=1,cfg.MainStreams do total+=flows[i].merge end
		for i=1,cfg.MainStreams do
			local f=flows[i]
			f.merge*=1-.56*smooth((total-f.merge-1)*1.25)
		end
		if deform and scale>0 then deform(t) end
		for i,flow in flows do
			local showMist=scale>.08+i*cfg.StartDelay*.5
			if showMist or flow.growth>0 or not flow.dormant then
				plan(flow,t,rotation)
			end
			if editable and scale>0 then drawStream(coordinates,flow,t,radius)
			elseif flow.ribbon then drawRibbon(flow,t,radius) end
			if not showMist and not flow.mistVisible then continue end
			flow.mistVisible=showMist
			for j,clot in flow.clots do
				clot.cloud.Enabled=showMist
				if not showMist then continue end
				local u=(t*flow.speed+flow.phase+clot.delay)%1
				local fade=smooth((scale-.08-.42*clot.delay-i*cfg.StartDelay*.5)*2.2)*math.min(1,u*7,(1-u)*5)
				local swirl=t*1.7+j
				local offset=Vector3.new(math.cos(swirl),clot.depth,math.sin(swirl))*5*(1-u)
				clot.vapor.Position=orb.CFrame:VectorToWorldSpace(sample(flow,1-u,t)*radius)+offset
				local span=cfg.Radius*(.77-.48*u)*clot.width
				clot.cloud.Size=UDim2.fromScale(span,span*1.25)
				clot.wisp.Rotation=u*103+j*73+21*math.sin(swirl)
				clot.wisp.ImageTransparency=1-.29*fade
			end
		end
		if commit and scale>0 then commit(t) end
		effects.Parent=model
		if collapse==1 and not burst then sparks:Emit(cfg.Sparks) end
		burst=collapse==1
		if profile then effects:SetAttribute("UpdateMs",(os.clock()-now)*1000) end
	end
end
return Watch
