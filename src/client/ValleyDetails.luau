local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ValleyDetails = {}

-- x/z, right/left span, height, depth and yaw for overlapping cliff faces.
local cliffFaces = {
	{-99,-19,33,24,24,17}, {-113,-39,36,32,28,-24}, {-127,-65,31,34,32,42},
	{-147,-84,43,38,28,8}, {-165,-110,45,43,42,38}, {-189,-137,54,49,46,-12},
	{46,-25,19,12,16,27},{68,-49,28,21,24,8},{74,-74,33,29,25,-36},
	{25,-84,22,17,21,42},{17,-103,26,23,21,-24},
	{-113, -124, 32, 21, 23, 10}, {-125, -142, 30, 27, 26, 22},
	{-138, -163, 41, 29, 28, -18}, {-159, -176, 38, 25, 26, 31},
	{-174, -195, 35, 30, 22, -22}, {-201, -205, 44, 36, 27, -15},
	{47, -96, 30, 18, 21, 28}, {57, -118, 37, 25, 22, 18},
	{69, -138, 37, 25, 25, -31}, {92, -154, 43, 30, 28, 5},
	{115, -163, 34, 24, 24, -27}, {140, -177, 41, 29, 28, 37},
}

local groveData = {
	{-83,-60,5,32,8}, {-74,-54,3,14,5}, {-104,-112,6,36,13}, {-60,-159,4,22,12},
	{-56,-62,5,20,9}, {-67,-86,7,26,13}, {-82,-117,9,29,18},
	{-57,-123,4,17,8}, {-83,-177,10,26,20}, {-59,-211,7,20,16},
	{-9,-80,5,16,10}, {-22,-148,7,23,14}, {-8,-182,6,24,17},
	{-122, -77}, {-140, -109}, {-105, -149}, {-173, -174},
	{35, -101}, {62, -154}, {93, -191},
	{46,-58,7,18,11}, {53,-40,6,14,9}, {32,-68,5,21,11},
	{21,-58,4,13,7}, {4,-69,5,17,10}, {44,-29,4,12,8},
	{-84,-15,6,16,11}, {-101,-33,7,23,12}, {-117,-61,7,34,14}, {-133,-87,8,36,16},
	{-147,-112,9,38,19}, {-95,-85,6,24,12}, {-107,-49,5,21,11},
	{33,-22,5,12,7},{39,-37,6,21,13},{57,-62,6,29,13},
	{29,-76,5,32,14},{18,-93,9,36,18},{3,-105,6,33,15},{39,-115,6,30,15},
}
local fernBeds = {{0,-29},{4,-31},{12,-29},{32,-18},{38,-12},{-27,-37},{-30,-47},{-20,-50},{-17,-27},{-9,-30},{-8,-42},
	{-40,-81},{-44,-88},{-51,-74},{-62,-92},{-54,-109},{-24,-69},{-10,-93},{-14, 0}, {-9, -9}, {7, -21}, {30, -10}, {-48, -37}, {-61, -57}, {-81, -89}}

local function place(mesh, parent, name, size, cframe, material, color)
	local part = mesh:Clone()
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

local function plant(source, parent, name, point, height, angle)
	local model = source:Clone()
	model.Name = name
	local _, size = model:GetBoundingBox()
	model:ScaleTo(model:GetScale() * height / size.Y)
	model:PivotTo(CFrame.new(point) * CFrame.Angles(0, angle, 0))
	model.Parent = parent
	return model
end

local AssetService = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")

local function makeScenery(mesh,source,flat,up,units)
	local bytes = require(source)
	if source.Name == "EclipseBridgeData" then
		bytes ..= require(script.Parent:WaitForChild("EclipseBridgeTailData"))
	end
	local buf = Encoding:Base64Decode(buffer.fromstring(bytes))
	local vertices, triangles = buffer.readu16(buf,0), buffer.readu16(buf,2)
	local skyNormal = up and mesh:AddNormal(up)
	local ids, colors = {}, {}
	local offset = 4
	for i=0,vertices-1 do
		ids[i] = mesh:AddVertex(Vector3.new(buffer.readi16(buf,offset),buffer.readi16(buf,offset+2),buffer.readi16(buf,offset+4))/(units or 100))
		colors[i] = mesh:AddColor(Color3.fromRGB(buffer.readu8(buf,offset+6),buffer.readu8(buf,offset+7),buffer.readu8(buf,offset+8)),1)
		offset += 9
	end
	for i=1,triangles do
		local a,b,c = buffer.readu16(buf,offset),buffer.readu16(buf,offset+2),buffer.readu16(buf,offset+4)
		local face = mesh:AddTriangle(ids[a],ids[b],ids[c])
		mesh:SetFaceColors(face,{colors[a],colors[b],colors[c]})
		if skyNormal then
			mesh:SetFaceNormals(face,{skyNormal,skyNormal,skyNormal})
		elseif flat then
			local normal=mesh:AddNormal()
			mesh:SetFaceNormals(face,{normal,normal,normal})
		end
		offset += 6
	end
	local status,content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	assert(status == Enum.CreateContentResult.Success,tostring(status))
	local tree = AssetService:CreateMeshPartAsync(content)
	tree.Anchored,tree.DoubleSided,tree.CastShadow = true,true,true
	tree.CanCollide,tree.CanTouch,tree.CanQuery = false,false,false
	tree.Material = Enum.Material.Grass
	tree.Name = "RiverMaple"
	return tree
end

local function grove(scene,origin,groundBelow,movingFerns)
	local mesh = assert(AssetService:CreateEditableMesh())
	local ok, template = pcall(makeScenery,mesh,script.Parent.MapleData)
	mesh:Destroy()
	if not ok then error(template) end
	local rng = Random.new(684)
	local tones = {Color3.fromRGB(164,216,206),Color3.fromRGB(183,202,182),Color3.fromRGB(159,190,166),Color3.fromRGB(206,166,135)}
	for _,group in groveData do
		local x,z,count,height,radius = table.unpack(group)
		for i=1,math.ceil((count or 4)*.68) do
			local angle = i*2.4
			local dist = (radius or 14)*math.sqrt((i-1)/(count or 4))
			local hit = groundBelow(origin+Vector3.new(x+math.cos(angle)*dist,80,z+math.sin(angle)*dist),160)
			if not hit or hit.Position.Y < origin.Y-9 or hit.Normal.Y < .62 then continue end
			local tree = template:Clone()
			local scale = (height or 14)*rng:NextNumber(.43,.88)/template.Size.Y
			local width = rng:NextNumber(.7,1.05)
			tree.Size = template.Size * Vector3.new(width,1,width)*scale
			tree.CFrame = CFrame.new(hit.Position)*CFrame.Angles(0,rng:NextNumber(0,6.28),0)
			tree.Color = tones[rng:NextInteger(1,#tones)]
			tree.Parent = scene
			table.insert(movingFerns,{model=tree,base=tree:GetPivot(),phase=angle+x,maple=true})
		end
	end
	template:Destroy()
end

local garden = require(script.Parent:WaitForChild("ValleyGardenData"))

-- One shared rounded mesh for small gravel only. Keep scanned ford and cliff silhouettes.
local pebble
local function bakePebble(mesh)
	local data = garden.Pebble
	local rand = Random.new(data.Seed)
	local bottom = mesh:AddVertex(-Vector3.yAxis)
	local top = mesh:AddVertex(Vector3.yAxis)
	local previous
	for row, profile in data.Rings do
		local ring = {}
		for i = 1, data.Sides do
			local angle = math.pi*2*i/data.Sides + row*data.Twist
			local radius = profile[2]*(1+rand:NextNumber(-data.Roughness,data.Roughness))
			ring[i] = mesh:AddVertex(Vector3.new(radius*math.cos(angle),profile[1],radius*math.sin(angle)))
		end
		for i = 1, data.Sides do
			local j = i%data.Sides+1
			if previous then
				mesh:AddTriangle(previous[i],ring[i],previous[j])
				mesh:AddTriangle(previous[j],ring[i],ring[j])
			else
				mesh:AddTriangle(bottom,ring[i],ring[j])
			end
			if row == #data.Rings then mesh:AddTriangle(top,ring[j],ring[i]) end
		end
		previous = ring
	end
	local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	assert(status == Enum.CreateContentResult.Success,tostring(status))
	return AssetService:CreateMeshPartAsync(content)
end

function ValleyDetails.pebbleTemplate()
	if pebble then return pebble end
	local mesh
	local ok, result = pcall(function()
		mesh = assert(AssetService:CreateEditableMesh())
		return bakePebble(mesh)
	end)
	if mesh then mesh:Destroy() end
	if ok then pebble = result else warn("Pebble",result) end
	return pebble
end

local function wildflowers(mesh, groundAt)
	local rng = Random.new(garden.Seed)
	local green = mesh:AddColor(garden.Stem,1)
	local tip = mesh:AddColor(garden.Leaf,1)
	local heart = mesh:AddColor(garden.Heart,1)
	local function facet(a,b,c,base,color)
		local face = mesh:AddTriangle(mesh:AddVertex(a),mesh:AddVertex(b),mesh:AddVertex(c))
		mesh:SetFaceColors(face,{base,color,color})
	end
	for _,bed in garden.Beds do
		local x,z,radius,count,index = table.unpack(bed)
		local petal = mesh:AddColor(garden.Palette[index],1)
		for _=1,count do
			local angle = rng:NextNumber()*math.pi*2
			local r = math.sqrt(rng:NextNumber())*radius
			local u,v = x+r*math.cos(angle),z+r*math.sin(angle)
			local y = groundAt(u,v)
			if not y then continue end
			local foot = Vector3.new(u,y-.12,v)
			local h = garden.Height*rng:NextNumber(.38,1)
			local head = foot + Vector3.new(.23*math.sin(angle),h,.18*math.cos(angle))
			local stem = Vector3.xAxis*.052
			facet(foot-stem,foot+stem,head,green,green)
			for side=-1,1,2 do
				local axis = Vector3.new(math.cos(angle),0,math.sin(angle))*side
				local base = foot:Lerp(head,.33)
				local mid = base + axis*(h*.19)+Vector3.yAxis*(h*.15)
				local edge = mid+axis*(h*.17)+Vector3.yAxis*(h*.08)
				local width = axis:Cross(Vector3.yAxis)*(h*.073)
				facet(base,mid+width,edge,green,tip)
				facet(base,edge,mid-width,green,tip)
			end
			local size = garden.Radius*rng:NextNumber(.52,1)
			for i=1,5 do
				local a = angle+i*math.pi*2/5
				local axis = Vector3.new(math.cos(a),0,math.sin(a))
				local mid = head+(axis*.68+Vector3.yAxis*.33)*size
				local span = Vector3.new(-math.sin(a),0,math.cos(a))*size*.34
				local tipPoint = head+(axis+Vector3.yAxis*rng:NextNumber(.34,.66))*size
				facet(head,mid+span,mid-span,heart,petal)
				facet(mid-span,mid+span,tipPoint,petal,petal)
			end
		end
	end
	local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	assert(status == Enum.CreateContentResult.Success,tostring(status))
	return AssetService:CreateMeshPartAsync(content)
end

-- Сетка тропы привязана к берегу RiparianValley. При недоступной сетке оставляем старые ступени.
local function mountFloor(scenery, origin)
	local cfg = garden.Forest
	local template = ReplicatedStorage:WaitForChild("ForestFloor", cfg.Timeout)
	if not template or template:GetAttribute("Missing") then return false end
	for name in cfg.Layers do
		if not template:WaitForChild(name, cfg.Timeout) then return false end
	end
	if not scenery.Parent then return false end
	local floor = template:Clone()
	for _, layer in floor:GetChildren() do
		layer.CFrame = CFrame.new(origin)
	end
	floor.Parent = scenery
	return true
end

-- Каждый куст вращается вокруг собственной точки роста. Ветер обновляется общим циклом лобби.
local function mountUnderstory(scenery, origin, moving)
	local library = ReplicatedStorage:WaitForChild("ForestPlantLibrary", garden.Forest.Timeout)
	if not library or library:GetAttribute("Missing") then return false end
	for _, name in garden.Understory.Types do
		if not library:WaitForChild(name, garden.Forest.Timeout) then return false end
	end
	local layout = require(script.Parent:WaitForChild("HerbLayoutData"))
	if not scenery.Parent then return false end
	local group = Instance.new("Folder")
	group.Name = "Understory"
	for _, row in layout do
		local name, x, y, z, size, angle, tone = table.unpack(row)
		local herb = library[name]:Clone()
		herb.Size *= size
		herb.CFrame = CFrame.new(origin + Vector3.new(x,y,z)) * CFrame.Angles(0,angle,0)
		herb.Color = garden.Understory.Tints[tone]
		herb.Parent = group
		table.insert(moving, {model=herb, base=herb:GetPivot(), phase=angle+x})
	end
	group.Parent = scenery
	return true
end

local function gardenPath(scenery,origin,groundAt,templates,plants,moving,schedule,riparian)
	local rng = Random.new(garden.Seed)
	local function rock(x,z,size,yaw,name)
		local y,normal = groundAt(x,z)
		if not y then return end
		local up = normal or Vector3.yAxis
		if up.Y < 0 then up = -up end
		local right = up:Cross(Vector3.zAxis).Unit
		local frame = CFrame.fromMatrix(origin+Vector3.new(x,y,z),right,up)
		local shade = Color3.fromRGB(109,120,105):Lerp(Color3.fromRGB(177,169,153),rng:NextNumber())
		place(templates[rng:NextInteger(1,#templates)],scenery,name,size,frame*CFrame.Angles(0,yaw,0),Enum.Material.Slate,shade)
	end
	local mounted = riparian and mountFloor(scenery, origin)
	if not scenery.Parent then return end
	if not mounted then
		for i,point in garden.Trail do
			local nextPoint = garden.Trail[i+1] or point
			local yaw = math.atan2(nextPoint[1]-point[1],nextPoint[2]-point[2])
			rock(point[1],point[2],Vector3.new(garden.Width*rng:NextNumber(.79,1.1),garden.Depth,garden.Stride),yaw+rng:NextNumber(-.18,.18),"GardenStep")
		end
	end
	for _,row in garden.Rocks do
		local x,z,w,h = table.unpack(row)
		rock(x,z,Vector3.new(w,h,w*.72),rng:NextNumber(0,math.pi),"GardenStone")
	end
	local leafy = mounted and mountUnderstory(scenery, origin, moving)
	if not scenery.Parent then return end
	if not leafy and plants and plants:FindFirstChild("Fern") then
		for _,bed in garden.Beds do
			local y = groundAt(bed[1],bed[2])
			if y then
				local fern = plant(plants.Fern,scenery,"GardenFern",origin+Vector3.new(bed[1],y,bed[2]),garden.Height*rng:NextNumber(.7,1.24),rng:NextNumber(0,math.pi))
				table.insert(moving,{model=fern,base=fern:GetPivot(),phase=bed[1]})
			end
		end
	end
	schedule(function()
		local mesh = AssetService:CreateEditableMesh()
		if not mesh then return end
		local ok,flowers = pcall(wildflowers,mesh,groundAt)
		mesh:Destroy()
		if not ok then warn("Garden",flowers) return end
		if not scenery.Parent then flowers:Destroy() return end
		flowers.Name = "GardenFlowers"
		flowers.Anchored,flowers.DoubleSided = true,true
		flowers.CanQuery,flowers.CanCollide,flowers.CanTouch,flowers.CastShadow = false,false,false,false
		flowers.Color = Color3.new(1,1,1)
		flowers.CFrame = CFrame.new(origin)
		flowers.Parent = scenery
	end)
end

function ValleyDetails.build(scene, terrain, origin, points, modeledGroundAt, riparian, schedule)
	schedule = schedule or task.defer
	local storage = ReplicatedStorage:FindFirstChild("CombatCoreSceneAssets")
	local source = storage and storage:FindFirstChild("ValleyDetails")
	if not source then return end

	local scenery = Instance.new("Folder")
	scenery.Name = "ValleyDetails"
	scenery.Parent = scene
	local mountain = source:FindFirstChild("Mountain")
	if mountain then
		place(mountain, scenery, "WestRange", Vector3.new(399, 89, 145),
			CFrame.new(origin + Vector3.new(-206, -1, -263)) * CFrame.Angles(0, 0.27, 0),
			Enum.Material.Slate, Color3.fromRGB(96, 118, 146))
		-- Боковые склоны за краем основной долины попадают в кадр при
		-- повороте камеры к башне на компактном экране. Геометрия общая.
		for _,ridge in {
			{Vector3.new(-235,-18,-6),1.43,Vector3.new(399,129,148)},
			{Vector3.new(-145,-29,81),1.91,Vector3.new(169,94,105)},
			{Vector3.new(-106,-30,93),1.20,Vector3.new(145,82,92)},
		} do
			place(mountain,scenery,"WesternSpur",ridge[3],CFrame.new(origin+ridge[1])*CFrame.Angles(0,ridge[2],0),
				Enum.Material.Slate,Color3.fromRGB(71,86,99))
		end
		place(mountain, scenery, "EastRange", Vector3.new(342, 132, 240),
			CFrame.new(origin + Vector3.new(136, 1, -478)) * CFrame.Angles(0, math.rad(132), 0),
			Enum.Material.Rock, Color3.fromRGB(119, 130, 157))
	end

	local rocks = source:FindFirstChild("BankStones")
	local templates = rocks and rocks:GetChildren()
	if not templates or #templates == 0 then return end
	table.sort(templates, function(a, b) return a.Name < b.Name end)
	local rng = Random.new(764)
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = { terrain }
	local function groundBelow(point, distance)
		local hit = workspace:Raycast(point, Vector3.new(0, -distance, 0), ray)
		if modeledGroundAt then
			local height, normal = modeledGroundAt(point.X - origin.X, point.Z - origin.Z)
			local y = height and origin.Y + height
			if y and y < point.Y and y >= point.Y - distance and (not hit or y > hit.Position.Y) then
				return {Position = Vector3.new(point.X, y, point.Z), Normal = normal, Material = Enum.Material.Rock}
			end
		end
		return hit
	end
	local stoneDark = Color3.fromRGB(105, 108, 94)
	local stoneLight = Color3.fromRGB(150, 154, 163)

	local west = ReplicatedStorage:FindFirstChild("WestRidgeTemplate")
	local fallback = Instance.new("Folder")
	fallback.Name = "WestFallback"
	fallback.Parent = scenery
	local function installRidge(template)
		if not scenery.Parent or not template then return end
		local ridge = template:Clone()
		ridge.Name = "WestRidge"
		ridge.CFrame = CFrame.new(origin)
		ridge.Color = Color3.new(1,1,1)
		ridge.Material = Enum.Material.Rock
		ridge.Parent = scenery
		fallback:Destroy()
	end
	for index, face in cliffFaces do
		local x, z, width, height, depth, yaw = table.unpack(face)
		if x < 0 and west then continue end
		local parent = x < 0 and fallback or scenery
		local peak = origin + Vector3.new(x, 84, z)
		local hit = groundBelow(peak, 180)
		if hit and hit.Material ~= Enum.Material.Water then
			local mesh = templates[(index - 1) % #templates + 1]
			local top = CFrame.new(hit.Position + Vector3.new(0, height * 0.05, 0))
				* CFrame.Angles(math.rad(-8), math.rad(yaw), math.rad(8))
			place(mesh, parent, "CliffFace", Vector3.new(width, height, depth), top,
				Enum.Material.Rock, stoneDark:Lerp(stoneLight, rng:NextNumber(.18, .53)))
			local skirt = top * CFrame.new(width * .19, -height * .27, depth * .25) * CFrame.Angles(0, .65, -.12)
			place(templates[index % #templates + 1], parent, "CliffScree",
				Vector3.new(width * .64, height * .63, depth * .76), skirt, Enum.Material.Rock, stoneDark)
		end
	end

	if west then
		installRidge(west)
	else
		task.spawn(function()
			installRidge(ReplicatedStorage:WaitForChild("WestRidgeTemplate",30))
		end)
	end
	local plants = source:FindFirstChild("Plants")
	local movingFerns = {}
	if plants then
		local greenRng = Random.new(451)
		for _, bed in fernBeds do
			for _ = 1, 3 do
				local above = origin + Vector3.new(bed[1] + greenRng:NextNumber(-4, 4), 55, bed[2] + greenRng:NextNumber(-4, 4))
				local hit = groundBelow(above, 130)
				if hit and hit.Material ~= Enum.Material.Water and hit.Position.Y > origin.Y - 10.8 then
					local fern = plant(plants.Fern, scenery, "Fern", hit.Position, greenRng:NextNumber(1.9, 4.4), greenRng:NextNumber(0, math.pi * 2))
					table.insert(movingFerns, {model = fern, base = fern:GetPivot(), phase = greenRng:NextNumber(0, math.pi * 2)})
				end
			end
		end
	end
	schedule(function()
		local ok,err = pcall(grove,scenery,origin,groundBelow,movingFerns)
		if not ok then warn("RiverMaple",err) end
		if not scenery.Parent then return end
		if riparian then
			local built, reason = pcall(function()
				require(script.Parent:WaitForChild("Alpine")).build(scene,origin,riparian)
			end)
			if not built then warn("Alpine", reason) end
			if not scenery.Parent then return end
		end
		if modeledGroundAt and #points == 0 then gardenPath(scenery,origin,modeledGroundAt,templates,plants,movingFerns,schedule,riparian) end
	end)

	schedule(function()
		local function sample(x,z)
			local hit=groundBelow(origin+Vector3.new(x,80,z),160)
			return hit and hit.Position
		end
		local base=sample(10,-45)
		if not base then return end
		local template=ReplicatedStorage:WaitForChild("SakuraWatchTemplate",20)
		if not template or not scenery.Parent then return end
		local tower=template:Clone()
		tower.Name="SakuraWatch"
		tower.CFrame=CFrame.new(base)*CFrame.Angles(0,-.17,0)
		tower.Parent=scenery
		local moon=Instance.new("Attachment",tower)
		moon.Position=Vector3.new(-4,14,9)
		local fill=Instance.new("PointLight",moon)
		fill.Color=Color3.fromRGB(162,195,222)
		fill.Range,fill.Brightness=22,1.14
		local seed=Random.new(793)
		for _,side in {-1,1} do
			local lamp=Instance.new("Part")
			lamp.Name="GateLantern"
			lamp.Anchored=true
			lamp.CanCollide,lamp.CanTouch,lamp.CanQuery=false,false,false
			lamp.Size=Vector3.new(.45,1.08,.45)
			lamp.CFrame=tower.CFrame*CFrame.new(side*2.15,4,6.2)
			lamp.Material=Enum.Material.Neon
			lamp.Color=Color3.fromRGB(255,182,85)
			lamp.Parent=tower
			for _,sign in {-1,1} do
				local cap=lamp:Clone()
				cap.Name="BronzeCap"
				cap.CFrame=lamp.CFrame*CFrame.new(0,sign*.59,0)
				cap.Size=Vector3.new(.78,.16,.78)
				cap.Material=Enum.Material.Metal
				cap.Color=Color3.fromRGB(100,69,46)
				cap.Parent=tower
			end
			local glow=Instance.new("PointLight",lamp)
			glow.Color=Color3.fromRGB(255,159,80)
			glow.Brightness,glow.Range=1.25,9
		end
		for i=0,19 do
			local z=-39+i*1.72
			local x=9+math.sin(i*.32)*2-i*.58
			local at=sample(x,z)
			if not at then continue end
			place(templates[i%#templates+1],tower,"OldStep",Vector3.new(seed:NextNumber(3.2,5.1),.62,2.2),
				CFrame.new(at)*CFrame.Angles(0,seed:NextNumber(-.44,.2),0),Enum.Material.Slate,stoneLight)
			if plants and plants:FindFirstChild("Fern") then
				local bed=sample(x+(i%2==0 and -1 or 1)*seed:NextNumber(2.2,5),z)
				if bed then plant(plants.Fern,tower,"Ivy",bed,seed:NextNumber(1.7,3.8),i) end
			end
		end
	end)

	for i = 5, math.min(#points - 1, 32), 3 do
		local center = points[i]
		local tangent = points[i + 1] - points[i - 1]
		local side = Vector3.new(-tangent.Z, 0, tangent.X).Unit * (i % 2 == 0 and 1 or -1)
		for j = 1, rng:NextInteger(2, 4) do
			local bank = origin + center + side * rng:NextNumber(8.5, 15) + tangent.Unit * rng:NextNumber(-3, 3)
			local hit = groundBelow(bank + Vector3.new(0, 30, 0), 55)
			if hit and hit.Material ~= Enum.Material.Water then
				local width = j == 1 and rng:NextNumber(4, 7) or rng:NextNumber(1.5, 3.5)
				local height = width * rng:NextNumber(0.36, 0.64)
				local size = Vector3.new(width, height, width * rng:NextNumber(.67, .94))
				local cframe = CFrame.new(hit.Position + Vector3.new(0, height * 0.18, 0))
					* CFrame.Angles(rng:NextNumber(-.28, .28), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-.24, .24))
				place(templates[rng:NextInteger(1, #templates)], scenery, "BankStone", size, cframe,
					Enum.Material.Rock, stoneDark:Lerp(stoneLight, rng:NextNumber()))
			end
		end
	end
	-- Каменные косы на внутренней стороне излучин. Пропускаем затопленные точки.
	if modeledGroundAt and #points == 0 then
		local gravel = ValleyDetails.pebbleTemplate()
		local slots = {{-51,-76},{-47,-86},{-45,-95},{-61,-62},{-32,-46},{-24,-58},{-12,-85},{-56,-121},{-39,-29},{-62,-58},{-70,-48},{-54,-67},{-47,-78},{-42,-101},{-20,-76}}
		for _,slot in slots do
			local angle = rng:NextNumber(0,math.pi)
			for i = 1,9 do
				local along = rng:NextNumber(-6,6)
				local x = slot[1]+math.cos(angle)*along+rng:NextNumber(-2,2)
				local z = slot[2]+math.sin(angle)*along+rng:NextNumber(-2,2)
				local y,normal = modeledGroundAt(x,z)
				-- По нормали склона смещаем часть камней к мокрой полосе берега.
				if i%3 ~= 0 then
					for _ = 1,8 do
						if not y or y <= -11.2 or not normal then break end
						local downhill = Vector3.new(normal.X,0,normal.Z)
						if downhill.Magnitude < .015 then break end
						x += downhill.Unit.X
						z += downhill.Unit.Z
						y,normal = modeledGroundAt(x,z)
					end
				end
				if y and y > -12.3 and y < -7.8 then
					local span = rng:NextNumber(.59,2.75)
					local cf = CFrame.new(origin+Vector3.new(x,y,z))*CFrame.Angles(.1,rng:NextNumber(-3,3),.2)
					local original = templates[rng:NextInteger(1,#templates)]
					place(gravel or original,scenery,"Shingle",Vector3.new(span,span*.55,span*.83),cf,
						Enum.Material.Slate,stoneDark:Lerp(stoneLight,rng:NextNumber(.2,.8)))
				end
			end
		end
	end
	return movingFerns
end

local function publishFloor()
	if ReplicatedStorage:FindFirstChild("ForestFloor") then return end
	local floor = Instance.new("Folder")
	floor.Name = "ForestFloor"
	for name, material in garden.Forest.Layers do
		local source = script.Parent:WaitForChild("Trail" .. name .. "Data", garden.Forest.Timeout)
		local mesh = AssetService:CreateEditableMesh()
		if not mesh then
			floor:SetAttribute("Missing", true)
			break
		end
		local ok, layer = pcall(makeScenery, mesh, source, false, garden.Forest.Foliage[name] and garden.Forest.Normal, garden.Forest.Units)
		mesh:Destroy()
		if not ok then
			warn("ForestFloor", name, layer)
			floor:SetAttribute("Missing", true)
			break
		end
		layer.Name = name
		layer.Material = material
		layer.Color = if garden.Forest.Dry[name] then garden.Forest.DryTone
			elseif garden.Forest.Foliage[name] and name ~= "Bracken" then garden.Forest.GrassTone
			else Color3.new(1,1,1)
		layer.CastShadow = garden.Forest.Dry[name] == true or name == "Schist" or name == "Branches" or name == "Bracken"
		if name == "Pools" then layer.Reflectance = garden.Forest.Reflection end
		layer.Parent = floor
	end
	if floor:GetAttribute("Missing") then floor:ClearAllChildren() end
	floor.Parent = ReplicatedStorage
end

local function publishUnderstory()
	if ReplicatedStorage:FindFirstChild("ForestPlantLibrary") then return end
	local library = Instance.new("Folder")
	library.Name = "ForestPlantLibrary"
	for _, name in garden.Understory.Types do
		local source = script.Parent:WaitForChild("Herb" .. name .. "Data", garden.Forest.Timeout)
		local mesh = AssetService:CreateEditableMesh()
		if not mesh then
			library:SetAttribute("Missing", true)
			break
		end
		local ok, herb = pcall(makeScenery, mesh, source, false, nil, garden.Forest.Units)
		mesh:Destroy()
		if not ok then
			warn("Understory", name, herb)
			library:SetAttribute("Missing", true)
			break
		end
		herb.Name = name
		herb.Material = Enum.Material.Plastic
		herb.Parent = library
	end
	if library:GetAttribute("Missing") then library:ClearAllChildren() end
	library.Parent = ReplicatedStorage
end

function ValleyDetails.publishWatchtower()
	for name,source in {SakuraWatchTemplate=script.Parent.WatchtowerData,EclipseKeepTemplate=script.Parent.EclipseKeepData,
		EclipseBridgeTemplate=script.Parent:WaitForChild('EclipseBridgeData'),
		WestRidgeTemplate=script.Parent:WaitForChild("WestRidgeData"),
		CrownSprays=script.Parent:WaitForChild("CanopyData"),
		CrownWest=script.Parent:WaitForChild('LeftBranchData'), CrownEast=script.Parent:WaitForChild('RightBranchData')} do
		if ReplicatedStorage:FindFirstChild(name) then continue end
		local mesh=assert(AssetService:CreateEditableMesh())
		local ok,tower=pcall(makeScenery,mesh,source,not name:find("Crown"))
		mesh:Destroy()
		if not ok then warn(name,tower) continue end
		tower.Material=Enum.Material.Slate
		tower.Name=name
		if name=="EclipseBridgeTemplate" then
			tower:SetAttribute("KeepOffset",Vector3.zero)
		end
		tower.Parent=ReplicatedStorage
	end
	publishFloor()
	publishUnderstory()
end

return ValleyDetails
