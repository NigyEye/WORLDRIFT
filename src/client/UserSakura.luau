local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local RunService = game:GetService("RunService")

local Source = script.Parent:WaitForChild("UserSakuraData")
local C=require(script.Parent:WaitForChild("CherryWeatherData")).Rain
local gui=game:GetService("GuiService")
local SakuraBloom=require(script.Parent:WaitForChild("SakuraBloom"))
local SakuraRain=require(script.Parent:WaitForChild("SakuraRain"))
local UserSakura = {}
local WIND_DIR = Vector3.new(1,0,.4).Unit
local PERIOD = 12
local TAU = math.pi * 2
-- The author's broad root flare belongs below the soil, with only its upper
-- ridges exposed. Keep this proportional when the whole tree is resized.
local ROOT_EMBED_FRACTION = .18

local function decode(modules)
	local chunks = table.create(#modules)
	for i, module in modules do chunks[i] = require(module) end
	local compressed = EncodingService:Base64Decode(buffer.fromstring(table.concat(chunks)))
	return EncodingService:DecompressBuffer(compressed, Enum.CompressionAlgorithm.Zstd)
end

local function bakeAtlas()
	local info = require(Source.Atlas)
	local size = Vector2.new(info.Width,info.Height)
	local rgb = decode(info.Chunks)
	local count = info.Width*info.Height
	assert(buffer.len(rgb)==count*3, "invalid sakura atlas")
	local image = assert(AssetService:CreateEditableImage({Size=size}), "editable image budget exhausted")
	local ok, content = pcall(function()
		local rgba = buffer.create(count*4)
		-- Keep the original yields after pixels 0, 262144, ... .
		local stride = 262144
		for first=0,count-1,stride do
			buffer.copy(rgba,first*4,rgb,first*3,3)
			buffer.writeu8(rgba,first*4+3,255)
			task.wait()
			-- Read [previous blue, R, G, B] little-endian. Discard the
			-- first byte so even the last read stays inside the RGB atlas.
			for i=first+1,math.min(first+stride-1,count-1) do
				local packed = buffer.readu32(rgb,i*3-1)
				buffer.writeu32(rgba,i*4,0xff000000 + bit32.rshift(packed,8))
			end
		end
		image:WritePixelsBuffer(Vector2.zero,size,rgba)
		local result, baked = AssetService:CreateDataModelContentAsync(Content.fromObject(image))
		assert(result == Enum.CreateContentResult.Success,tostring(result))
		return baked
	end)
	image:Destroy()
	assert(ok,content)
	return content
end

-- Sculpt a tapered recess in the authored trunk, preserving its UVs.
local entrance = CFrame.Angles(0,-.39,0)
local mouthWidth = require(script.Parent:WaitForChild("PassageData")).World.StaticMouthWidth
local function carve(vertex, center, scale, groundLevel)
	local p = entrance:VectorToObjectSpace((vertex+center)*scale)
	local h = p.Y-groundLevel
	local x = (p.X-9.35-.155*h)/(2.86*mouthWidth)
	local d = math.sqrt(x*x+((h-2.2)/5.5)^2)
	local depth = math.clamp((1.14-d)/.51,0,1)
	depth = depth*depth*(3-2*depth)*math.clamp((p.Z+3.1)/3,0,1)
	return vertex-entrance.ZVector*(depth*4.25/scale),1-depth*.83
end

local function createFlowerPrint()
	local data=require(script.Parent:WaitForChild("CherryVeinsData"))
	local static=require(script.Parent:WaitForChild("StaticPaint"))
	local raw=EncodingService:DecompressBuffer(EncodingService:Base64Decode(buffer.fromstring(data.Pixels)),Enum.CompressionAlgorithm.Zstd)
	local image=assert(AssetService:CreateEditableImage({Size=data.Size}),"corolla budget")
	image:WritePixelsBuffer(Vector2.zero,data.Size,raw)
	return static(image)
end

local function bake(modules, atlas, trunkCenter, scale, groundLevel, bloom, floral)
	local data = decode(modules)
	local vertexCount, faceCount = buffer.readu16(data,0), buffer.readu16(data,2)
	assert(buffer.len(data) == 4 + vertexCount*19 + faceCount*6, "invalid sakura template")
	local mesh = assert(AssetService:CreateEditableMesh(), "editable mesh budget exhausted")
	local tips
	local ok, part = pcall(function()
		if bloom then
			tips=SakuraBloom(mesh,data,floral or atlas,floral~=nil)
			local status,content=AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
			assert(status==Enum.CreateContentResult.Success,tostring(status))
			return AssetService:CreateMeshPartAsync(content)
		end
		local ids, colors, normals = table.create(vertexCount), table.create(vertexCount), table.create(vertexCount)
		local colorIds, normalIds, uvIds, uvs = {}, {}, {}, {}
		local offset = 4
		for i = 1, vertexCount do
			local x, y, z = buffer.readi16(data,offset), buffer.readi16(data,offset+2), buffer.readi16(data,offset+4)
			local vertex, tone = Vector3.new(x,y,z)/8192, 1
			if trunkCenter then vertex,tone=carve(vertex,trunkCenter,scale,groundLevel) end
			ids[i] = mesh:AddVertex(vertex)
			local nx, ny, nz = buffer.readi8(data,offset+6), buffer.readi8(data,offset+7), buffer.readi8(data,offset+8)
			local normalKey = (nx+128)*65536+(ny+128)*256+nz+128
			if not normalIds[normalKey] then
				local normal = Vector3.new(nx,ny,nz)
				normalIds[normalKey] = mesh:AddNormal(normal.Magnitude > 0 and normal.Unit or Vector3.yAxis)
			end
			normals[i] = normalIds[normalKey]
			local tintOffset = offset + (atlas and 16 or 9)
			local r, g, b = buffer.readu8(data,tintOffset), buffer.readu8(data,tintOffset+1), buffer.readu8(data,tintOffset+2)
			if atlas then
				local uvKey = buffer.readu32(data,offset+12)
				if not uvIds[uvKey] then
					local u, v = uvKey % 65536, math.floor(uvKey/65536)
					uvIds[uvKey] = mesh:AddUV(Vector2.new(u,v)/65535)
				end
				uvs[i] = uvIds[uvKey]
			end
			if tone<1 then r,g,b=math.round(r*tone),math.round(g*tone),math.round(b*tone) end
			local colorKey = r*65536+g*256+b
			if not colorIds[colorKey] then colorIds[colorKey] = mesh:AddColor(Color3.fromRGB(r,g,b),1) end
			colors[i] = colorIds[colorKey]
			offset += 19
			if i % 2000 == 0 then task.wait() end
		end
		for i = 1, faceCount do
			local a, b, c = buffer.readu16(data,offset)+1, buffer.readu16(data,offset+2)+1, buffer.readu16(data,offset+4)+1
			local face = mesh:AddTriangle(ids[a],ids[b],ids[c])
			mesh:SetFaceColors(face,{colors[a],colors[b],colors[c]})
			mesh:SetFaceNormals(face,{normals[a],normals[b],normals[c]})
			if atlas then mesh:SetFaceUVs(face,{uvs[a],uvs[b],uvs[c]}) end
			offset += 6
			if i % 2000 == 0 then task.wait() end
		end
		local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(result == Enum.CreateContentResult.Success,tostring(result))
		return AssetService:CreateMeshPartAsync(content)
	end)
	mesh:Destroy()
	assert(ok, part)
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1,1,1)
	if bloom and floral then part.TextureContent=floral
	elseif atlas then part.TextureContent = atlas end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	if tips then part.DoubleSided=true end
	return part,tips
end

local function animate(model, branches, buds, petals, crown, height, ground)
	local interval = 1/30
	local elapsed, carry = 0, 0
	local parts, poses = {}, {}
	local drift = WIND_DIR
	local wet,previous,atmosphere=0,-1,nil
	local ready,run=pcall(SakuraRain,model,buds,height,ground)
	if not ready then warn("[SakuraRain]",run) end
	local trunk=model:FindFirstChild("Trunk")
	local connection = RunService.RenderStepped:Connect(function(dt)
		if model:GetAttribute("WindEnabled") == false or not model:IsDescendantOf(workspace)
			or workspace:GetAttribute("InsideHall") or workspace:GetAttribute("InsideStar") then return end
		elapsed += dt
		carry += dt
		local slots = math.floor((carry + 1e-9) / interval)
		if slots == 0 then return end
		-- Keep the remainder at uneven frame rates. Even after a hitch, write
		-- one pose only; wind and moisture still use the real, capped interval.
		carry = math.max(0, carry - slots * interval)
		local step=math.min(elapsed,.13)
		elapsed=0
		local quiet=gui.ReducedMotionEnabled
		local rain=model:GetAttribute("Rain") or 0
		local blood=workspace:GetAttribute("EclipseTint") or 0
		wet+=(rain-wet)*(1-math.exp(-step*(rain>wet and C.MoistureRise or C.MoistureFall)))
		local damp=math.round(wet*40)/40
		local repaint=previous~=damp or atmosphere~=blood
		local now=if quiet then 0 else os.clock()
		local t = (now % PERIOD) / PERIOD * TAU
		local wind = if quiet then Vector3.zero else model:GetAttribute("Breeze") or WIND_DIR
		drift = drift:Lerp(wind,1-math.exp(-step*C.WindLag))
		if quiet and not repaint and drift.Magnitude<.001 then return end
		table.clear(parts)
		table.clear(poses)
		local force = math.clamp((drift.Magnitude-1)/8,0,1)
		local gust = (quiet and 0 or .71+.2*math.sin(now*.37)+.98*force)*(1-.29*wet)
		local bend = Vector3.new(drift.Z,0,-drift.X)*C.WindFlex
		local dry=Color3.new(1,1,1)
		local leaves=dry:Lerp(C.WetBloom,damp)
		local bark=C.NightBark:Lerp(C.WetBark,damp):Lerp(C.BloodBark,blood)
		if repaint then
			if trunk then trunk.Color=bark end
			model:SetAttribute("Wetness",damp)
			model:SetAttribute("EclipseBloom",blood)
			previous,atmosphere=damp,blood
		end
		local function move(part, cf)
			table.insert(parts,part)
			table.insert(poses,cf)
		end
		for k, branch in branches do
			local phase = k * 1.31
			local rx = C.Lift*math.sin(2*t+phase)*gust
			local rz = C.Lift*math.sin(2*t+phase*1.3+1)*gust
			local wave=bend*(.72+.12*math.sin(t*5+phase))
			local weight=branch.drag*(wet*C.Droop)
			local turn=branch.base:VectorToObjectSpace(wave+weight)
			branch.current=branch.base*CFrame.Angles(rx+turn.X,turn.Y,rz+turn.Z)
			move(branch.part,branch.current*branch.center)
			if repaint then branch.part.Color=bark end
		end
		for _, bud in buds do
			local phase = bud.phase
			local ax = math.rad(3.6)*math.sin(3*t+phase) + math.rad(1.3)*math.sin(7*t+phase*2)
			local az = math.rad(3.6)*math.sin(3*t+phase+1.2) + math.rad(1.3)*math.sin(6*t+phase)
			ax += .042*force*math.sin(19*t+phase)
			az += .055*force*math.cos(15*t+phase*1.4)
			local pivot=bud.branch.current * bud.relative
			local down=pivot:VectorToObjectSpace(bud.drag*(wet*C.SoftTip)+bend*1.35)
			local cf=pivot*CFrame.Angles(ax*gust+down.X,down.Y,az*gust+down.Z)*bud.center
			move(bud.part,cf)
			if bud.bead then bud.worldTip=cf*bud.tip end
			if repaint then
				bud.part.Color=leaves:Lerp(bud.ink,blood)
				bud.part.Reflectance=.079*damp+.025*blood
			end
		end
		for _, petal in petals do
			local life = (now/petal.period + petal.phase) % 1
			local position = crown + petal.start + (WIND_DIR*.13+drift*.062)*life*height + Vector3.new(
				math.sin(now+petal.phase*TAU)*1.5, -height*.57*life,
				math.cos(now*.8+petal.phase*TAU)*1.2)
			move(petal.part,CFrame.new(position) * CFrame.Angles(t*2+life*3,petal.phase*TAU+life*5,t*2))
			petal.part.Transparency=if quiet then 1 else 1-math.clamp(math.min(life/.08,(1-life)/.12),0,1)*.88
			if repaint then petal.part.Color=leaves:Lerp(C.Poppy,blood) end
		end
		if ready then run(step,wet,blood,drift,quiet,move) end
		workspace:BulkMoveTo(parts,poses,Enum.BulkMoveMode.FireCFrameChanged)
	end)
	model.Destroying:Once(function() connection:Disconnect() end)
end

-- Rotation around the attachment drives the mesh and the drip together.
local function gravityAxis(delta)
	local xz=Vector3.new(delta.Z,0,-delta.X)
	return xz/math.max(.01,xz.Magnitude)
end

local function lowest(cf,stretch,points)
	if not points then return nil end
	local best,value=nil,-math.huge
	local down=cf:VectorToObjectSpace(Vector3.new(-.07,-1,.27))
	for _,tip in points do
		local localTip=tip*stretch
		local score=down:Dot(localTip)
		if score>value then value,best=score,localTip end
	end
	return best
end

function UserSakura.create(ground, height, onTemplate)
	height = height or 64
	local model = Instance.new("Model")
	model.Name = "SakuraTree"
	model:SetAttribute("UserSakura",true)
	local templateParts = {}
	local ok, center = pcall(function()
		local data = require(Source.Placements)
		local scale = height / data.Height
		local plantedGround = ground - Vector3.yAxis*height*ROOT_EMBED_FRACTION
		local anchor = plantedGround - Vector3.yAxis*data.Floor*scale
		model:SetAttribute("RootEmbedStuds", height*ROOT_EMBED_FRACTION)
		local atlasOk, atlas = pcall(bakeAtlas)
		if not atlasOk then
			warn("[UserSakura] using geometry color tints:",atlas)
			atlas = nil
		end
		model:SetAttribute("AtlasApplied",atlas ~= nil)
		local loaded,printMap=pcall(createFlowerPrint)
		if not loaded then warn("[UserSakura] retaining original petals",printMap) printMap=nil end
		model:SetAttribute("PrintedCorollas",printMap~=nil)
		local templates = require(Source.Templates)
		local trunkIndex
		local bloomIndex={[data.Petal[1]]=true}
		local anchors={}
		for _, chunk in data.Chunks do
			for _, node in require(chunk) do
				if node[1]=="Trunk" then trunkIndex=node[2] end
				if node[1]:match("^Cluster_") then bloomIndex[node[2]]=true end
			end
		end
		for i, template in templates do
			local part,tips = bake(template[2],atlas,i==trunkIndex and Vector3.new(table.unpack(template[1])) or nil,scale,ground.Y-anchor.Y,bloomIndex[i],printMap)
			anchors[i]=tips
			templateParts[i] = part
			if onTemplate then onTemplate(i,#templates) end
			task.wait()
		end

		local branches, buds, petals = {}, {}, {}
		for _, module in data.Chunks do
			for _, node in require(module) do
				local name, index = node[1], node[2]
				local translation = anchor + Vector3.new(node[3],node[4],node[5])*scale
				local base = CFrame.new(translation.X,translation.Y,translation.Z,table.unpack(node,6,14))
				local stretch = Vector3.new(node[15],node[16],node[17])*scale
				local centerOffset = CFrame.new(Vector3.new(table.unpack(templates[index][1]))*stretch)
				local part = templateParts[index]:Clone()
				part.Name = name
				part.CastShadow = true
				-- Keep the author's colour atlas, but separate rough bark from petals.
				-- SmoothPlastic on the whole tree made the trunk read as polished metal.
				if name == "Trunk" or name:match("^Branch_%d+$") then
					part.Material = Enum.Material.Wood
					part.Reflectance = 0
				end
				part.Size *= stretch
				part.CFrame = base * centerOffset
				part.Parent = model
				local branchNumber = name:match("^Branch_(%d+)$")
				if branchNumber then
					branches[tonumber(branchNumber)] = {part=part,base=base,current=base,center=centerOffset,drag=gravityAxis(part.Position-translation)}
				else
					local k, j = name:match("^Cluster_(%d+)_(%d+)$")
					local branch = k and branches[tonumber(k)]
					if branch then
						table.insert(buds,{
							part=part,branch=branch,relative=branch.base:ToObjectSpace(base),center=centerOffset,
							tip=lowest(base,stretch,anchors[index]),drag=gravityAxis(part.Position-translation),
							ink=C.Shadow:Lerp(C.Poppy,.52+.42*math.sin(tonumber(j)*1.62+tonumber(k)*.82)),
							phase=(base.Position-ground):Dot(WIND_DIR)*.16+tonumber(j)*.7,
						})
					end
				end
			end
		end
		local rng = Random.new(1707)
		local crown = plantedGround + Vector3.yAxis*height*.71
		for index = 1, 24 do
			local part = templateParts[data.Petal[1]]:Clone()
			part.Name = "WindPetal"
			part.DoubleSided = true
			part.Size *= scale * rng:NextNumber(.55,.95)
			part.Transparency = 1
			part.CFrame = CFrame.new(crown)
			part.Parent = model
			local start = Vector3.new(rng:NextNumber(-.43,.43),rng:NextNumber(-.08,.19),rng:NextNumber(-.32,.32))*height
			table.insert(petals,{part=part,start=start,phase=index/24,period=rng:NextNumber(7,12)})
		end
		animate(model,branches,buds,petals,crown,height,ground)
		local branchCount=0
		for _ in branches do branchCount+=1 end
		model:SetAttribute("BranchCount",branchCount)
		model:SetAttribute("BlossomCount",#buds)
		return crown
	end)
	for _, part in templateParts do part:Destroy() end
	if not ok then model:Destroy(); return nil,center end
	return model,center
end

return UserSakura
