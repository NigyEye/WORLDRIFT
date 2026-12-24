-- A finite pool of droplet meshes, each tied to a vertex on a moving petal.
local Asset=game:GetService("AssetService")
local D=require(script.Parent:WaitForChild("CherryWeatherData")).Rain
local v=Vector3.new
local function shape(mesh)
	local previous
	local slices=13
	-- A transparent meniscus at the neck and a denser lower lens. Reflected
	-- sky, the dark upper bank and an off-axis catchlight rotate with the drop.
	for _,profile in {{-.50,.056},{-.458,.265},{-.40,.364},{-.25,.472},{-.11,.488},{.02,.459},
		{.16,.359},{.29,.243},{.42,.127},{.5,.041}} do
		local y,r=profile[1],profile[2]
		local ring={}
		for i=1,slices do
			local a=math.pi*2*(i-1)/slices
			local x,z=math.sin(a)*r,math.cos(a)*r
			local glint=math.exp(-((x+.212)^2*44+(y-.123)^2*86))*math.max(0,math.cos(a))
			local arc=math.exp(-(y+.407)^2*165)*(.6+.4*math.cos(a-.6))
			local rim=math.abs(math.sin(a))^4
			local lum=.159+glint*1.68+.88*arc+.466*rim+.31*math.max(y,0)
			local color=Color3.new(math.min(1,lum*.8+.17*glint),math.min(1,lum),math.min(1,lum*1.04+.026))
			local key=mesh:AddVertex(v(x,y,z))
			ring[i]={key,mesh:AddColor(color,1)}
		end
		if previous then
			for i=1,slices do
				local j=i%slices+1
				local a,b,c,d=previous[i],previous[j],ring[j],ring[i]
				mesh:SetFaceColors(mesh:AddTriangle(a[1],b[1],c[1]),{a[2],b[2],c[2]})
				mesh:SetFaceColors(mesh:AddTriangle(a[1],c[1],d[1]),{a[2],c[2],d[2]})
			end
		end
		previous=ring
	end
	local result,content=Asset:CreateDataModelContentAsync(Content.fromObject(mesh))
	assert(result==Enum.CreateContentResult.Success,tostring(result))
	return Asset:CreateMeshPartAsync(content)
end

local function lens()
	local mesh=assert(Asset:CreateEditableMesh(),"no room for wet leaf lens")
	local success,part=pcall(shape,mesh)
	mesh:Destroy()
	if not success then error(part) end
	part.Name="RainLens"
	part.Anchored=true
	part.CanCollide,part.CanQuery,part.CanTouch,part.CastShadow=false,false,false,false
	part.DoubleSided=true
	part.Material=Enum.Material.Neon
	part.Transparency=1
	return part
end

local function setup(model,buds,height,ground)
	local candidates={}
	local rng=Random.new(D.Source)
	local count=D.MaxBeads
	-- Prefer tips that taper toward the viewer rather than the occluded
	-- back of the crown. Sort before sampling for a reproducible arrangement.
	for _,bud in buds do
		local delta=bud.part.Position-ground
		if bud.tip and delta.Y<D.Near and delta.Z>-32 and delta.X<36 then
			local pos=bud.part.CFrame*bud.tip
			local near=(ground.Z+99-pos.Z)
			local screen=(pos-ground-v(-30,25,99))/near
			local rank=near+rng:NextNumber(-20,21)+math.abs(delta.Y-31)*.39
			if math.abs(screen.Y)<.54 and screen.X<.89 then
				table.insert(candidates,{bud=bud,rank=rank,p=pos})
			end
		end
	end
	table.sort(candidates,function(a,b) return a.rank<b.rank end)
	local pool={}
	local original=lens()
	for _,row in candidates do
		if #pool>=count then break end
		local far=true
		for _,other in pool do
			if (other.p-row.p).Magnitude<D.PoolDistance then far=false break end
		end
		if far then
			local drop=original:Clone()
			local radius=rng:NextNumber(D.Radius.X,D.Radius.Y)*height/102
			drop.Size=v(radius*2,radius*2.6,radius*2)
			drop.Color=D.Water
			drop.CFrame=CFrame.new(row.p)
			drop.Parent=model
			row.bud.bead=true
			row.lens=drop
			row.radius=radius
			row.length=rng:NextNumber(D.Life.X,D.Life.Y)
			row.phase=rng:NextNumber(0,1)
			row.yaw=rng:NextNumber(-.51,.49)
			row.threshold=rng:NextNumber(.01,.84)
			table.insert(pool,row)
		end
	end
	original:Destroy()
	model:SetAttribute("RainLenses",#pool)
	local previousColor
	local full,retired=0,true
	return function(dt,wet,blood,wind,reduced,move)
		if wet<.005 then
			if retired then return end
			for _,r in pool do r.lens.Transparency=1 r.release=nil end
			model:SetAttribute("HeldBeads",0)
			model:SetAttribute("FallingBeads",0)
			retired=true
			return
		end
		retired=false
		local color=D.Water:Lerp(D.Runoff,blood)
		local held,drops=0,0
		for _,r in pool do
			local part=r.lens
			if color~=previousColor then part.Color=color end
			local amount=math.clamp((wet-r.threshold)*6.5,0,1)
			if amount<.001 then part.Transparency=1 r.release=nil continue end
			if not reduced then r.phase=(r.phase+dt/r.length*(.56+.61*amount))%1 end
			local u=if reduced then D.Grow*.8 else r.phase
			local radius=r.radius
			local anchor=r.bud.worldTip
			local size=.22+.78*math.min(1,u/D.Grow)^.63
			local gravity=(u-D.Break)*r.length
			local tension=math.clamp((u-D.Grow)/(D.Break-D.Grow),0,1)^2
			local axial=1.16+.98*tension
			local fall=math.max(0,gravity)
			local position
			if fall>0 then
				drops+=1
				if not r.release then
					r.release=anchor-v(0,radius*axial,0)
					r.air=wind*D.WindSlip
				end
				position=r.release+r.air*fall+v(0,-D.Gravity*.5*fall*fall,0)
				axial=1.16+.98*math.exp(-fall*26)+math.min(1.7,fall*2.2)
				amount*=math.clamp((1-u)*16,0,1)
				if position.Y<ground.Y then amount=0 end
			else
				held+=1
				r.release=nil
				position=anchor-v(0,radius*size*axial*.88,0)+wind*(.0017*size)
				amount*=math.clamp(u*11,0,1)
			end
			local width=radius*size*2
			part.Size=v(width/math.sqrt(axial),width*axial,width/math.sqrt(axial))
			part.Transparency=1-amount*(1-D.StationaryTransparency)
			move(part,CFrame.new(position)*CFrame.Angles(0,r.yaw,0))
		end
		previousColor=color
		full+=dt
		if full>.26 then
			model:SetAttribute("HeldBeads",held)
			model:SetAttribute("FallingBeads",drops)
			full=0
		end
	end
end

return setup
