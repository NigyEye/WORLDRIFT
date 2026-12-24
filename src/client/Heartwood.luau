local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Hollow = {}
local D = require(script.Parent:WaitForChild("HeartwoodData"))

local function anchor(part,frame,parent)
	part.Anchored,part.CanCollide,part.CanTouch,part.CanQuery=true,false,false,false
	part.CFrame=frame
	part.Parent=parent
end

function Hollow.build(parent,ground)
	for _,obj in parent:GetDescendants() do
		if obj:IsA("BasePart") and obj.Name:match("tree_support_0[2-6]$") then
			obj.CFrame -= Vector3.yAxis*obj.Size.Y*.85
		end
	end
	local base=CFrame.new(ground)*CFrame.Angles(0,-.39,0)
	base=base*CFrame.new(9.6,0,1.8)
	local assets=ReplicatedStorage:FindFirstChild("CombatCoreSceneAssets")
	local valley=assets and assets:FindFirstChild("ValleyDetails")
	local bank=valley and valley:FindFirstChild("BankStones")
	local stones=bank and bank:GetChildren() or {}
	local rng=Random.new(873)
	if #stones>0 then
		for i=1,9 do
			local step=stones[1+i%#stones]:Clone()
			step.Name="RootStep"
			step.Size=Vector3.new(rng:NextNumber(5,7),1.25,2.5)
			step.Color=Color3.fromRGB(108,112,97)
			anchor(step,base*CFrame.new(math.sin(i*.48),1-i*.20,i*1.35)*CFrame.Angles(0,rng:NextNumber(-.18,.18),0),parent)
		end
	end
	return base*CFrame.new(0,4.1,10)
end

-- Отдельная сцена внутри ствола. Начало координат на поверхности центрального спила.
function Hollow.room(parent,origin,schedule)
	schedule = schedule or task.defer
	local camera=CFrame.lookAt(origin+D.HallCamera,origin+Vector3.new(0,2.7,0))
	if parent:FindFirstChild("HeroHall") then return camera end
	local room=Instance.new("Model")
	room.Name="HeroHall"
	local v,cf,rot,rgb=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
	local rng=Random.new(409)
	local wood,metal,glow=Enum.Material.Wood,Enum.Material.Metal,Enum.Material.Neon
	local bark,cedar,walnut=rgb(36,24,31),rgb(126,76,45),rgb(77,44,36)
	local bronze,gold=rgb(142,78,38),rgb(235,166,81)
	local function part(name,at,size,color,material,shape)
		local p=Instance.new("Part")
		p.Name,p.Size,p.Color,p.Material=name,size,color,material or wood
		if shape then p.Shape=shape end
		p.CastShadow=material~=glow
		anchor(p,at+origin,room)
		return p
	end
	local function disk(name,at,w,h,color,material)
		return part(name,at*rot(0,0,math.pi/2),v(h,w,w),color,material,Enum.PartType.Cylinder)
	end
	local function light(p,c,r,b)
		local l=Instance.new("PointLight")
		l.Color,l.Range,l.Brightness=c,r,b
		l.Shadows=true
		l.Parent=p
	end
	-- Внизу виден провал между спилами. Дальний тёмный слой скрывает небо.
	part("Deep",cf(D.Deep),D.Backdrop,rgb(4,6,13),glow)
	part("Chasm",cf(D.Floor),D.FloorSize,rgb(3,5,11),glow)
	-- The primary anchors are also a low-cost safety surface if an
	-- individual client's mesh budget has already been consumed.
	local landing={}
	local function addAltars()
		local batch=Instance.new("Model")
		batch.Name="HeartAltars"
		batch.Parent=room
		local ok,parts=pcall(function()
			local importer=require(script.Parent:WaitForChild("AtmosphereMesh"))
			return importer.build(batch,origin,require(script.Parent:WaitForChild("HeartAltarsData")))
		end)
		if not ok or #parts==0 then
			if not ok then warn("[HeartAltars]",parts) end
			batch:Destroy()
			return false
		end
		-- HeroHall measures the Y datum from each locator's cylinder axis.
		for _,p in landing do p.Transparency=1 p.CastShadow=false end
		for i,position in D.Accents do
			local lamp=part("AmberWash",cf(position),v(.08,.08,.08),gold)
			lamp.Transparency=1
			light(lamp,i==2 and D.Honey or D.Moonwash,D.WashRange,i==2 and D.KeyWash or D.SideWash)
			lamp.PointLight.Shadows=false
		end
		return true
	end
	local crownLights={}
	local sky
	for _,name in {"CrownWest","CrownEast","CrownSprays"} do
		schedule(function()
			local asset=ReplicatedStorage:WaitForChild(name,15)
			if not asset or not room.Parent then return end
			local tree=asset:Clone()
			tree.Material=name=="CrownSprays" and Enum.Material.SmoothPlastic or wood
			tree.CastShadow=false
			tree.Color=name=="CrownSprays" and D.Leaves or rgb(199,180,178)
			anchor(tree,cf(origin),room)
		end)
	end
	for _,at in {v(0,7,-11),v(-5,12,-14),v(6,19,-18),v(-6,29,-26),v(5,36,-32),v(-7,45,-43),v(7,48,-53),v(-6,51,-56)} do
		local lamp=part("CanopyLight",cf(at),Vector3.one*.1,D.Halo)
		lamp.Transparency=1
		light(lamp,rgb(144,186,255),22,0)
		lamp.PointLight.Shadows=false
		table.insert(crownLights,lamp)
	end
	for i=1,36 do
		local x=(i%2==0 and -1 or 1)*rng:NextNumber(2.8,8)
		local y=rng:NextNumber(-4,8)
		local fleck=part("Spore",cf(x,y,rng:NextNumber(-13,-6)),v(.018,.018,.018),rgb(141,218,191),glow,Enum.PartType.Ball)
		fleck.Transparency=rng:NextNumber(.24,.81)
	end
	for i=1,3 do
		local center=i==2
		local stand=cf((i-2)*6.25,center and 0 or -.45,center and 0 or -1.65)
		local width=center and 5.75 or 4.65
		table.insert(landing,disk("Trunk",stand*cf(0,-4,0),width-.68,7.77,bark))
		table.insert(landing,disk("Stand"..i,stand*cf(0,-.08,0),width,.16,center and cedar or walnut))
	end
	local pendulums,lamps={},{}
	local function lantern(x,y,z,scale,standing)
		local at=cf(x,y,z)
		local seat=at+origin
		local chain
		if not standing then
			local tip=D.Swivel*scale
			local cord=disk("Cord",at*cf(0,(D.Hanger+tip)*.5,0),.044,D.Hanger-tip,bark)
			local pivot=seat*cf(0,D.Hanger,0)
			chain={pivot,{[cord]=pivot:ToObjectSpace(cord.CFrame)},x}
			table.insert(pendulums,chain)
		end
		-- Compact fallback and light anchor. The replacement only happens
		-- once all panels, fittings and silk have been built successfully.
		local paper=disk("Paper",at,.95*scale,1.25*scale,D.LampPaper,glow)
		light(paper,rgb(255,160,91),D.LampRange*scale,D.Lamp)
		local fallback={}
		for _,s in {-1,1} do
			table.insert(fallback,disk("Cap",at*cf(0,.71*s*scale,0),1.09*scale,.19*scale,bark))
		end
		if chain then
			chain[2][paper]=chain[1]:ToObjectSpace(paper.CFrame)
			for _,p in fallback do chain[2][p]=chain[1]:ToObjectSpace(p.CFrame) end
		end
		table.insert(lamps,{at=seat,scale=scale,chain=chain,paper=paper,fallback=fallback})
	end
	local function fitLanterns(importer)
		local blank=Instance.new("Folder")
		blank.Parent=script
		local ok,parts=pcall(importer.build,blank,Vector3.zero,require(script.Parent:WaitForChild("SilkLampData")))
		if ok and #parts>0 then
			for i,lamp in lamps do
				local chain=lamp.chain
				local holder=Instance.new("Model")
				holder.Name="Lantern"..i
				for _,source in parts do
					if chain or source.Name~="Fringe" then
						local clone=source:Clone()
						clone.Size=source.Size*lamp.scale
						clone.CFrame=lamp.at*cf(source.Position*lamp.scale)
						clone.Parent=holder
						if chain then chain[2][clone]=chain[1]:ToObjectSpace(clone.CFrame) end
					end
				end
				for _,obj in lamp.fallback do
					if chain then chain[2][obj]=nil end
					obj:Destroy()
				end
				lamp.paper.Transparency=1
				holder.Parent=room
			end
		elseif not ok then
			warn("[SilkLamp]",parts)
		end
		blank:Destroy()
		return ok and #parts>0
	end
	local function fitGallery()
		local importer=require(script.Parent:WaitForChild("AtmosphereMesh"))
		local batch=Instance.new("Model")
		batch.Name="HeartGallery"
		batch.Parent=room
		local ok,parts=pcall(importer.build,batch,origin,require(script.Parent:WaitForChild("HeartGalleryData")))
		if not ok or #parts==0 then
			batch:Destroy()
			if not ok then warn("[HeartGallery]",parts) end
		else
			for _,spec in D.Understory do
				local p=part("CanopyBounce",cf(spec[1]),Vector3.one*.1,D.Halo)
				p.Transparency=1
				light(p,spec[2],spec[3],spec[4])
				p.PointLight.Shadows=false
			end
		end
		return fitLanterns(importer) and ok and #parts>0
	end
	for _,s in {-1,1} do
		lantern(s*5.25,5.92+s*.34,-5.7,.74)
		lantern(s*10.15,6.45-s*.61,-3,.58)
		local post=cf(s*3.94,-1,-2.36)
		disk("LampStand",post*cf(0,-.96,0),.39,3.8,walnut)
		disk("LampTop",post*cf(0,.94,0),.78,.14,bronze,metal)
		lantern(s*3.94,.39,-2.36,.53,true)
	end
	local key=part("PortraitLight",cf(0,6,5),v(.1,.1,.1),gold)
	key.Transparency=1
	light(key,rgb(255,225,199),D.PortraitRange,D.Key)
	for _,s in {-1,1} do
		local p=part("PortraitRim",cf(s*6.23,3.96,1.65),v(.1,.1,.1),D.SideHue)
		p.Transparency=1
		light(p,D.SideHue,D.SideRange,D.SidePower)
		p.PointLight.Shadows=false
		local rim=part("BarkBounce",cf(s*8.65,4.47,.15),v(.1,.1,.1),D.BarkHue)
		rim.Transparency=1
		light(rim,D.BarkHue,D.BarkRange,D.BarkPower)
		rim.PointLight.Shadows=false
	end
	room.Parent=parent
	local previous
	local flightGlow={}
	local crownModifier=require(script.Parent:WaitForChild("PassageData")).CrownPower
	local function reveal(progress,elapsed)
		if sky then sky(progress,elapsed) end
		local u=math.clamp((progress-D.RevealStart)/(D.RevealEnd-D.RevealStart),0,1)
		if u==previous then return end
		previous=u
		local fade=u*u*(3-2*u)
		if u>0 and #flightGlow==0 then
			local canopy=room:FindFirstChild("LivingCambium")
			if canopy then
				for _,p in canopy:GetChildren() do
					if p.Name=="Firefly" then table.insert(flightGlow,p) end
				end
			end
		end
		for _,p in flightGlow do p.LocalTransparencyModifier=1-fade*(1-crownModifier) end
		for _,lamp in crownLights do
			lamp.PointLight.Brightness=D.CrownLight*math.min(1,fade*3.4)
		end
	end
	reveal(0,0)
	local nextTick=0
	local Gui=game:GetService("GuiService")
	local motion=game:GetService("RunService").Heartbeat:Connect(function()
		if not workspace:GetAttribute("InsideHall") or Gui.ReducedMotionEnabled then return end
		local t=os.clock()
		if t<nextTick then return end
		nextTick=t+D.LampRate
		for _,chain in pendulums do
			local pivot=chain[1]*rot(0,0,.026*math.sin(1.48*t+chain[3])+.009*math.sin(2.2*t))
			for obj,offset in chain[2] do obj.CFrame=pivot*offset end
		end
	end)
	room.Destroying:Once(function() motion:Disconnect() end)
	return camera,reveal,function()
		local carved=addAltars()
		local finished=fitGallery()
		require(script.Parent:WaitForChild("IceInside")).prepare(room,origin)
		sky=require(script.Parent:WaitForChild("CrownSky"))(room,origin)
		sky(0,0)
		return carved and finished
	end
end

return Hollow
