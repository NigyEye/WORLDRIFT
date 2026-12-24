local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local M=require(Shared:WaitForChild("MetallurgyData"))
local Input=game:GetService("UserInputService")
local Samples=require(script.Parent:WaitForChild("MiningContacts"))
local D=require(script.Parent:WaitForChild("FoundrySceneData")).Gallery
local c,v,cf=Color3.fromRGB,Vector3.new,CFrame.new
local function new(room)
	local base,kiln=cf(D.Origin),cf(D.Hearth)
	local function isHot(k)
		return k:sub(1,4)=="Kiln" or k:sub(1,6)=="Hearth" or k=="Molten" or k=="Slag"
	end
	local gallery=Instance.new("Model")
	gallery.Name="Underforge"
	gallery.Parent=room
	local nodes,poses,lamps,frags={},{},{},{}
	local pick,station,inventory,loaded,err,readied,hit,slag
	local elapsed,hot,impact=0,-10,-10
	local points={}
	local pointer,aim,from=D.Rest,D.Rest,D.Rest
	local flash,depthColor
	local held,updateAt,touch=nil,nil,nil
	local function move(name,frame)
		for _,p in nodes[name] do p.CFrame=frame*poses[p] end
	end
	local function show(name,alpha,tint)
		for _,p in nodes[name] do
			p.Transparency=alpha
			if tint then p.Color=tint end
		end
	end
	local function lamp(p,color,range,power,workshop)
		local holder=Instance.new("Attachment")
		holder.Parent=(workshop and nodes.Kiln or nodes.Gneiss)[1]
		holder.WorldPosition=(workshop and D.Hearth or D.Origin)+p
		local l=Instance.new("PointLight")
		l.Color,l.Range,l.Brightness=color,range,power
		l.Parent=holder
		table.insert(lamps,l)
		return l
	end
	local function paint()
		if not loaded or not inventory then return end
		local mining=station=="Mining"
		for key in nodes do
			if isHot(key) then
				show(key,(mining or key=="KilnCascade" or key=="KilnCast") and 1 or 0)
			end
		end
		show("Bed",mining and 0 or 1)
		show("Spall",1)
		local m=inventory.mine
		local depth=m and (m.depth-1)/math.max(1,m.maxDepth-1) or 0
		local hue=c(163,197,225):Lerp(c(124,155,241),depth)
		depthColor.Color=m and m.zone=="vip" and c(190,166,224) or hue
		for i=1,M.LodeCount do
			local data,cuts,_,spent=M.rock(inventory,i)
			local factor=math.clamp(cuts/data.hits,0,1)
			local tone=Color3.fromHex(data.tone)
			show("Body"..i,mining and 0 or 1,c(247,248,255):Lerp(c(158,174,207),depth*.52+(spent and .42 or 0)))
			show("Ore"..i,(mining and not spent) and 0 or 1,tone:Lerp(c(255,255,255),factor*.16))
			show("Cut"..i,mining and 1-factor or 1)
		end
		local left=M.remaining(inventory)
		local wear=1-left/M.Durability[inventory.pick]
		show("Wear",mining and left>0 and 1-wear or 1)
		show("Haft",mining and 0 or 1)
		show("Pick",mining and left>0 and 0 or 1, Color3.fromHex(D.Tools[inventory.pick]):Lerp(c(123,71,41),wear*.62))
		if not mining then readied=false end
	end
	local function build()
		local cache=assert(Shared.Parent:FindFirstChild("UnderforgeCache"),"missing mine")
		for _,source in cache:GetChildren() do
			local part=source:Clone()
			poses[part]=part.CFrame
			part.CFrame=(isHot(part.Name) and kiln or base)*part.CFrame
			nodes[part.Name]=nodes[part.Name] or {}
			table.insert(nodes[part.Name],part)
			part.Transparency=1
			part.Parent=gallery
		end
		if not gallery.Parent then return end
		for _,name in {"Gneiss","Wick","Ember","Scaffold","Fittings","Wet"} do show(name,0) end
		for _,s in {-1,1} do lamp(v(s*3.59,3.54,-.58),c(255,154,66),8,2) end
		depthColor=lamp(v(-1,5,3),c(163,197,225),13,2.6)
		flash=lamp(v(0,1,1.8),c(255,188,121),3.7,0)
		lamp(v(.6,2.86,4.23),c(205,211,237),7.8,1.28)
		slag=lamp(v(0,2.34,0),c(255,97,32),9,0,true)
		lamp(v(0,1.94,-2.62),c(255,99,27),6.5,1.6,true)
		lamp(v(-3.54,3.54,.18),c(150,179,211),6,1.5,true)
		lamp(v(3.37,3.74,-.45),c(240,153,86),6,1.15,true)
		lamp(v(0,5.1,3.8),c(184,198,217),12,2.1,true)
		for i=1,D.Chips do
			local p=nodes.Spall[1]:Clone()
			p.Size*=.34+.18*(i%5)
			p.CastShadow=false
			p.Transparency=1
			p.Parent=gallery
			frags[i]=p
		end
		local floor=Instance.new("Part")
		floor.Anchored=true
		floor.Name="Basalt"
		floor.Size=v(90,1,80)
		floor.Position=D.Origin-v(0,.84,0)
		floor.Color=c(30,26,34)
		floor.Material=Enum.Material.Basalt
		floor.CanCollide,floor.CanTouch,floor.CanQuery=false,false,false
		floor.Parent=gallery
		local forgeFloor=floor:Clone()
		forgeFloor.Position=D.Hearth-v(0,.84,0)
		forgeFloor.Parent=gallery
		show("Molten",1,c(207,163,126))
		loaded=true
		paint()
	end
	local function load()
		local ok,why=pcall(build)
		if not ok then err=why warn("[Underforge]",why) end
	end
	local api={}
	function api.warm()
		if pick then return end
		pick=true
		task.defer(load)
	end
	function api.configure(slot,a)
		if station~=slot then
			hit,held,touch,updateAt=nil,nil,nil,nil
			aim,pointer,from=D.Rest,D.Rest,D.Rest
			if flash then flash.Brightness=0 end
		end
		station=slot
		inventory=a
		if not inventory then return end
		if slot=="Mining" or slot=="Smelting" then
			api.warm()
			if not updateAt then paint() end
		end
	end
	function api.swing(i,input)
		if not loaded or not readied or not points[i] then return false end
		local data,_,_,spent=M.rock(inventory,i)
		if not data or spent or M.remaining(inventory)==0 then return false end
		impact,from,hit,held=elapsed,aim,points[i],true
		local cam=workspace.CurrentCamera
		if input and input.UserInputType==Enum.UserInputType.Touch then
			touch=Vector2.new(input.Position.X,input.Position.Y)
		end
		local where=touch or (Input.MouseEnabled and Input:GetMouseLocation())
		if cam and where and (not input or input.KeyCode~=Enum.KeyCode.ButtonA) then
			local nearest=math.huge
			for _,p in Samples[i] do
				local q=cam:WorldToViewportPoint(D.Origin+p)
				local dist=(q.X-where.X)^2+(q.Y-where.Y)^2
				if dist<nearest then hit,nearest=p,dist end
			end
		end
		local tone=Color3.fromHex(data.tone)
		flash.Color=tone:Lerp(c(255,212,153),.38)
		flash.Parent.WorldPosition=D.Origin+hit+v(0,.15,.46)
		for j,p in frags do p.Color=j%3==0 and c(93,92,96) or tone end
		updateAt=elapsed+D.Contact*M.StrikePeriod
		return true
	end
	function api.cancel()
		hit,held,updateAt=nil,nil,nil
		paint()
	end
	function api.take(on) readied=on end
	function api.pour(key)
		hot=elapsed
		if loaded then
			local tint=Vector3.zero
			for k,n in M.decode(key) do
				local color=Color3.fromHex(M.Ingredients[k].tone)
				tint+=v(color.R,color.G,color.B)*(n/M.Width)
			end
			show("Molten",0,Color3.new(.64+tint.X*.36,.51+tint.Y*.45,.45+tint.Z*.52))
		end
	end
	function api.view(cam,dt,still)
		if station~="Mining" and station~="Smelting" then return false end
		if not loaded or not inventory then return false,err end
		elapsed+=dt
		local mining=station=="Mining"
		local size=cam.ViewportSize
		local aspect=size.X/math.max(1,size.Y)
		local lower=aspect<1.16
		local wide=math.min(418,math.max(286,size.X*.34))
		local space=lower and size.X or math.max(100,size.X-wide-size.X*.026)
		local center=lower and v(.5,.191,0) or v(space/size.X*.5,.47,0)
		local height=math.min(space/1.76,size.Y*(lower and .368 or .855))
		local span=math.clamp(4.85*size.Y/height,6,23)
		local angle=mining and -.224 or -.49
		local turn=CFrame.Angles(angle,0,0)
		local origin=(mining and base or kiln)*cf((.5-center.X)*span*aspect,1.53,0)*turn*cf(0,(center.Y-.5)*span,span*1.25)
		cam.CFrame=origin
		cam.FieldOfView=math.deg(2*math.atan(.4))
		local surge=math.clamp(1-(elapsed-hot)/D.Pour,0,1)
		slag.Brightness=mining and 0 or .78+surge*1.24
		if not mining then
			local liquid=kiln
			if not still then
				liquid=kiln*cf(0,.01*math.sin(5*elapsed)+.054*surge,0)*CFrame.Angles(0,elapsed*.084-surge*1.65,0)
			end
			move("Slag",liquid)
			move("Molten",liquid)
			local burn=elapsed-hot
			local flow=not still and burn>=0 and burn<1.04
			local bead=nodes.KilnCascade[1]
			if flow then
				local fall=math.clamp(burn/.27,0,1)
				local endOfPour=math.clamp((burn-.78)/.26,0,1)
				local length=math.max(.008,fall*fall-endOfPour*endOfPour)
				local width=math.max(.12,1-endOfPour*.9+.08*math.sin(31*burn))
				bead.Size=bead.MeshSize*v(width,length,1)
				bead.CFrame=kiln*cf(0,(1-length)*.585-1.17*endOfPour^2,0)*poses[bead]
			end
			bead.Transparency=flow and 0 or 1
			local set=still and 1 or math.clamp((burn-.22)/.82,0,1)
			local cooling=still and 1 or math.clamp((burn-.98)/1.62,0,1)
			show("KilnCast",(hot<0 or set==0) and 1 or 0,c(255,210,120):Lerp(c(139,112,81),cooling))
			move("KilnCast",kiln*cf(0,(set-1)*.104,0))
			for _,p in frags do p.Transparency=1 end
			return true
		end
		if updateAt and (still or elapsed>=updateAt) then updateAt=nil paint() end
		local duty=math.clamp((elapsed-impact)/M.StrikePeriod,0,1)
		if duty>=1 then held=nil end
		if not Input.TouchEnabled or Input:GetLastInputType()==Enum.UserInputType.MouseMovement then touch=nil end
		local cursor=touch or (Input.MouseEnabled and Input:GetMouseLocation())
		if touch and duty>=1 then touch=nil end
		pointer=D.Rest
		if readied and api.project and cursor and cursor.X>=0 and cursor.X<=space and cursor.Y>=0 and cursor.Y<=(lower and size.Y*.41 or size.Y) then
			local ray=cam:ViewportPointToRay(cursor.X,cursor.Y)
			local at=ray.Origin-D.Origin
			if ray.Direction.Z<-.05 then
				local q=at+ray.Direction*((D.Hover-at.Z)/ray.Direction.Z)
				pointer=v(math.clamp(q.X,-3.22,2.49),math.clamp(q.Y+.19,.76,3.38),D.Hover)
			end
		end
		aim=aim:Lerp(pointer,still and 1 or 1-math.exp(-D.Follow*dt))
		local ramp=math.min(1,duty/D.Contact)
		local release=math.clamp((duty-D.Contact-.044)/(1-D.Contact-.044),0,1)
		local arc=(held and not still) and ramp^2.4*(1-release*release*(3-2*release)) or 0
		local lift=(held and not still) and math.sin(math.pi*ramp)*.48 or 0
		local goal=held and from:Lerp(aim,release) or aim
		if hit then goal=goal:Lerp(hit,arc) end
		local drift=still and 0 or math.sin(elapsed*2.26)*.042
		local turnZ=(readied or held) and D.Raised or D.Grip
		local pose=base*cf(goal+v(0,drift*(1-arc)+lift,lift*.87))*CFrame.Angles(0,-.045-.64*arc,turnZ+D.Arc*arc-lift)
		for _,key in {"Haft","Pick","Wear"} do move(key,pose) end
		local age=elapsed-impact-M.StrikePeriod*D.Contact
		flash.Brightness=hit and not still and age>=0 and 2.15*math.exp(-age*18) or 0
		for i,p in frags do
			if not still and hit and age>=0 and age<.68 then
				local vel=v(math.sin(i*7.9)*3.1,2.65+i%5,1.74+math.cos(i*3.3))
				p.Transparency=math.max(0,(age-.46)/.22)
				p.CFrame=base*cf(hit+vel*age-v(0,13*age*age,0))*CFrame.Angles(i*age,3*i*age,i)
			else p.Transparency=1 end
		end
		for i=1,M.LodeCount do
			points[i]=Samples[i][math.ceil(#Samples[i]*.5)]
			local p=cam:WorldToViewportPoint(D.Origin+points[i])
			if api.project then api.project(i,p,math.max(44,size.Y*1.85/span)) end
		end
		return true
	end
	return api
end
return new
