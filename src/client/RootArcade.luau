-- The camera always sees real meshes in front of it. One animated vault
-- bridges the sets; a folded sepal covers the distant exit during the relay.
local Import=require(script.Parent:WaitForChild("AtmosphereMesh"))
local Manifest=require(script.Parent:WaitForChild("RootVaultData"))
local D=require(script.Parent:WaitForChild("PassageData"))
local H=require(script.Parent:WaitForChild("HeartwoodData"))
local F=require(script.Parent:WaitForChild("FoundrySceneData"))
local cf,rad= CFrame.new,math.rad
local V={}
local current

local function smooth(u)
	u=math.clamp(u,0,1)
	return u*u*(3-2*u)
end
local function pose(row)
	return cf(row[2])*CFrame.fromOrientation(rad(row[3]),rad(row[4]),rad(row[5]))
end

-- Hermite segments with common world-space derivatives and real knot times.
-- Use a second curve for the gaze so the eye leads around the bends.
local function blend(a,b,c,d,dt,du,dv,u)
	local m=(c-a)*du/dt
	local n=(d-b)*du/dv
	return b+(m+((c-b)*3-m*2-n+((b-c)*2+m+n)*u)*u)*u
end
local function along(nodes,u,first,last)
	local i=1
	while i<#nodes and nodes[i][1]<u do i+=1 end
	local function key(index)
		if index<1 then return 0,first end
		if index>#nodes then return 1,last end
		return nodes[index][1],nodes[index][2]
	end
	if u>nodes[i][1] then i+=1 end
	local ta,a=key(i-2)
	local tb,b=key(i-1)
	local tc,c=key(i)
	local td,d=key(i+1)
	local span=tc-tb
	local t=(u-tb)/span
	if i==1 then a=c end
	if i==#nodes+1 then d=b end
	local left,right=tc-ta,td-tb
	local pos=blend(a.Position,b.Position,c.Position,d.Position,left,span,right,t)
	local look=blend(a.LookVector,b.LookVector,c.LookVector,d.LookVector,left,span,right,t)
	local up=blend(a.UpVector,b.UpVector,c.UpVector,d.UpVector,left,span,right,t)
	return CFrame.lookAt(pos,pos+look,up)
end

local function route(name,from,to,hall)
	local r={from=from,to=to,knots={}}
	for _,item in D[name].Lead do
		local at=pose(item)
		if name~="World" then at=from:ToObjectSpace(hall*at) end
		table.insert(r.knots,{item[1],at})
	end
	for _,item in D.Approach do
		table.insert(r.knots,{item[1],pose(item)})
	end
	return r
end

local function lamp(parent,spec)
	local att=Instance.new("Attachment")
	att.Position=parent.CFrame:PointToObjectSpace(spec[1])
	att.Parent=parent
	local source=Instance.new("PointLight")
	source.Shadows=false
	source.Range=spec[2]
	source.Brightness=0
	source.Parent=att
	return source
end

local function placement(data,edge,entry)
	local record=data.paths[edge]
	local anchor=if entry then record.from else record.to
	local palette=D[edge]
	if edge~=data.theme then
		for _,node in data.still do
			local part=node.part
			local active=(node.only==nil or node.only==edge)
			part.LocalTransparencyModifier=if active then 0 else 1
			if node.sap then part.Color=palette.Sap
			elseif node.wood then part.Color=palette.Skin end
		end
		for _,panel in data.gates do
			panel.part.LocalTransparencyModifier=if edge==panel.edge then 0 else 1
		end
		for i,source in data.lamps do
			source.Color=if i%2==0 then palette.Rim else palette.Lamp
		end
		data.theme=edge
	end
	if data.anchor~=anchor then
		data.anchor=anchor
		data.last=nil
		data.group:PivotTo(anchor)
	end
	return anchor
end

local function stage(data,edge,u)
	local anchor=placement(data,edge,u<D.Relay)
	if data.last==u then return anchor end
	data.last=u
	local theme=D[edge]
	local live=smooth((u-D.InnerStart)/.111)*smooth((D.InnerEnd-u)/.142)
	local pulse=math.exp(-((u-D.Flash)/D.Breath)^2)
	local rear=smooth((u-.499)/.182)
	for i,source in data.lamps do
		local weight=if i==5 then 1-smooth((u-D.InnerStart)/.16)
			elseif i>2 then rear else 1-rear*.86
		source.Brightness=D.Point[i][3]*weight*(.58+live*.69+pulse*.57)
	end
	for i,wing in data.wings do
		wing.skin.LocalTransparencyModifier=if edge=="World" then 0 else 1
		if edge~="World" then
			wing.vein.LocalTransparencyModifier=1
			continue
		end
		local open=smooth((u-D.Open-D.Delay[i])/D.Duration)
		local turn=anchor*wing.center*CFrame.Angles(0,0,D.Sweep*open)
			*CFrame.Angles(0,open*.146,0)
		wing.skin.CFrame=turn*wing.rest
		wing.vein.CFrame=turn*wing.light
		wing.skin.Color=theme.Skin
		wing.vein.Color=theme.Sap:Lerp(Color3.new(1,1,1),.43*pulse*(1-open))
		wing.vein.LocalTransparencyModifier=D.Lichen*(1-live)
	end
	-- The glacier splits in staggered planes. The fire doors turn around
	-- their actual steel jambs and go behind the wall as the eye passes.
	for _,panel in data.gates do
		if edge~=panel.edge then continue end
		local sign=panel.sign
		local spread=if edge=="Star" then D.IceSpread else D.ForgeSpread
		local t=smooth((u-D.Open-(sign+1)*.005)/spread)
		local turn
		if edge=="Star" then
			local split=D.Split
			local slip=sign*(1-t)*.012
			local drift=Vector3.new(sign*split.X,sign*split.Y,split.Z)*t
			turn=cf(drift+Vector3.zAxis*slip)*CFrame.fromOrientation(0,D.IceTwist*t*sign,-t*.073*sign)
		else
			turn=CFrame.Angles(0,D.IronSwing*t*sign,0)
		end
		panel.part.CFrame=anchor*panel.hinge*turn*panel.relative
		if panel.glow then
			panel.part.Color=theme.Sap:Lerp(Color3.new(1,1,1),.43+.56*pulse)
			panel.part.LocalTransparencyModifier=.47*(1-live)+.34*(1-pulse)
		end
	end
	local pollen=data.pollen
	pollen.CFrame=anchor*CFrame.new(0,.27*math.sin(11*u),2.32*(u-.5))
		*CFrame.Angles(0,0,(u-.5)*1.79)*data.dust
	pollen.Color=theme.Sap
	pollen.LocalTransparencyModifier=1-live*.67
	for _,sap in data.sap do
		sap.LocalTransparencyModifier=1-(.24+.52*live+.23*pulse)
	end
	return anchor
end
function V.ready()
	return current and current.group.Parent~=nil
end
function V.rest()
	if V.ready() then stage(current,"World",0) end
end
function V.travel(edge,u,first,last,fromFov,toFov)
	local data=current
	local record=data.paths[edge]
	if edge=="Forge" and u>=D.Relay then
		local shift=math.max(last.Z-F.Origin.Z-F.Main[1].Z,0)
		record.to=cf(F.Origin+Vector3.zAxis*shift)*D.Forge.Exit
	end
	local anchor=stage(data,edge,u)
	local lift=smooth(u/.41)*smooth((1-u)/.24)
	local fov=fromFov+(toFov-fromFov)*smooth(u)
	local view=along(record.knots,u,record.from:ToObjectSpace(first),record.to:ToObjectSpace(last))
	local rel=anchor*view
	local far=if edge=="World" then 96 else D.HallFocus
	local focus=far+(D.Focus-far)*smooth(u/.43)+(D.HallFocus-D.Focus)*smooth((u-.654)/.32)
	return rel,fov+(D.Fov-fov)*lift,focus
end
function V.build(model,origin,onBatch,hollow)
	local group=Instance.new("Model")
	group.Name="HeartwoodThreshold"
	group.WorldPivot=CFrame.identity
	group.Parent=model
	local hall=cf(origin+H.Origin)
	local canopy=Instance.new("Folder")
	canopy.Name="LivingCambium"
	canopy.Parent=model.HeroHall
	local data={paths={
		World=route("World",hollow*D.World.Entry,hall*D.World.Exit,hall),
		Star=route("Star",hall*D.Star.Entry,cf(origin+Vector3.zAxis*800)*D.Star.Exit,hall),
		Forge=route("Forge",hall*D.Forge.Entry,cf(F.Origin)*D.Forge.Exit,hall),
	},group=group,still={},wings={},gates={},lamps={},sap={}}
	data.foothold=Instance.new("Folder")
	data.foothold.Name="SakuraEntrance"
	data.foothold.Parent=model
	for i=1,#D.Delay do
		data.wings[i]={center=CFrame.Angles(0,0,(i-1)*math.pi*2/#D.Delay)*cf(D.Heel,0,0)}
	end
	local function fitted(p,index,total)
		if onBatch then onBatch(index,total) end
		local id=p.Name
		local leaf=tonumber(id:match("^Bud(%d)$"))
		local vein=tonumber(id:match("^Pith(%d)$"))
		local side=id:match("Left$") or id:match("Right$")
		if side then
			local s=if side=="Left" then -1 else 1
			local hinge=cf(s*D.EmberHinge,0,0)
			local edge=if id:match("^Iron") or id:match("^Fire") then "Forge" else "Star"
			local glow=id:match("^Fire") or id:match("^Crack")
			table.insert(data.gates,{part=p,sign=s,hinge=hinge,relative=hinge:ToObjectSpace(p.CFrame),
				edge=edge,glow=glow})
		elseif leaf or vein then
			local wing=data.wings[leaf or vein]
			if leaf then wing.skin,wing.rest=p,wing.center:ToObjectSpace(p.CFrame)
			else wing.vein,wing.light=p,wing.center:ToObjectSpace(p.CFrame) end
		elseif id=="Arbor" or id=="Firefly" or id=="CanopyPetal" then
			p.CFrame=hall*p.CFrame
			p.Parent=canopy
			if id=="Firefly" then p.LocalTransparencyModifier=1 end
		elseif id=="Portico" or id=="Footing" or id=="Hepatica" then
			-- All exterior shards use the same local X scale so adjacent roots and moss stay together.
			local width=D.World.StaticMouthWidth
			local localFrame=p.CFrame
			p.Size*=Vector3.new(width,1,1)
			p.CFrame=data.paths.World.from*(localFrame.Rotation+localFrame.Position*Vector3.new(width,1,1))
			p.Parent=data.foothold
		elseif id=="Seeds" then
			data.pollen,data.dust=p,p.CFrame
		else
			local exclusive=if id=="Forge" or id=="Bronze" then "Forge"
				elseif id=="Flint" or id=="Frozen" then "Star" else nil
			table.insert(data.still,{part=p,only=exclusive,sap=id=="Sap",
				wood=id=="Grain" or id=="Earth" or id=="Relief"})
			if id=="Sap" then table.insert(data.sap,p) end
		end
	end
	local ok,err=pcall(Import.build,group,Vector3.zero,Manifest,fitted)
	if not ok or not group.Parent then
		group:Destroy()
		canopy:Destroy()
		data.foothold:Destroy()
		if not ok then error(err,2) end
		return
	end
	for i,spec in D.Point do data.lamps[i]=lamp(group.Earth,spec) end
	group.Destroying:Once(function()
		if current==data then current=nil end
	end)
	stage(data,"World",0)
	current=data
	return true
end
return V
