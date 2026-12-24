local AssetService = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local RS = game:GetService("ReplicatedStorage")
local ClassicHeroRig = require(script.Parent.ClassicHeroRig)

local function build(section, config)
	local b = if section[1] == "Halo" or section[1] == "WingL" or section[1] == "WingR" then require(script.Parent.GuardianWheelData)(section[1])
		else Encoding:Base64Decode(buffer.fromstring(config.payload or require(section[2])))
	local nv, nf = buffer.readu16(b, 0), buffer.readu16(b, 2)
	local mesh = assert(AssetService:CreateEditableMesh(), "mesh memory exhausted")
	local ok, part, center = pcall(function()
		local vertices, palette, offset = {}, {}, 4
		local modern = config.version == 2
		local normals, tints, normalIds, colorIds = {}, {}, {}, {}
		local lo, hi = Vector3.one*math.huge, -Vector3.one*math.huge
		for i = 1, nv do
			local v = Vector3.new(buffer.readi16(b,offset),buffer.readi16(b,offset+2),buffer.readi16(b,offset+4))/1024
			vertices[i] = mesh:AddVertex(v)
			lo, hi = lo:Min(v), hi:Max(v)
			offset += 6
			if modern then
				local normalKey = buffer.readu32(b,offset) % 16777216
				if not normalIds[normalKey] then
					local n = Vector3.new(buffer.readi8(b,offset),buffer.readi8(b,offset+1),buffer.readi8(b,offset+2))
					normalIds[normalKey] = mesh:AddNormal(n.Magnitude > 0 and n.Unit or Vector3.yAxis)
				end
				local r,g,blue = buffer.readu8(b,offset+3),buffer.readu8(b,offset+4),buffer.readu8(b,offset+5)
				local tintKey = r*65536+g*256+blue
				if not colorIds[tintKey] then colorIds[tintKey] = mesh:AddColor(Color3.fromRGB(r,g,blue),1) end
				normals[i],tints[i] = normalIds[normalKey],colorIds[tintKey]
				offset += 6
			end
		end
		for i,c in config.palette or {} do palette[i] = mesh:AddColor(Color3.fromRGB(table.unpack(c)),1) end
		local center = (lo+hi)*.5
		for _,id in vertices do mesh:SetPosition(id,mesh:GetPosition(id)-center) end
		for i = 1, nf do
			local a,c,d = buffer.readu16(b,offset)+1,buffer.readu16(b,offset+2)+1,buffer.readu16(b,offset+4)+1
			local face = mesh:AddTriangle(vertices[a],vertices[c],vertices[d])
			offset += 6
			if modern then
				mesh:SetFaceNormals(face,{normals[a],normals[c],normals[d]})
				mesh:SetFaceColors(face,{tints[a],tints[c],tints[d]})
			else
				local color = palette[buffer.readu8(b,offset)+1]
				mesh:SetFaceColors(face,{color,color,color})
				if config.flat then
					local normal=mesh:AddNormal()
					mesh:SetFaceNormals(face,{normal,normal,normal})
				end
				offset += 1
			end
		end
		local result,content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(result == Enum.CreateContentResult.Success,tostring(result))
		return AssetService:CreateMeshPartAsync(content),center
	end)
	mesh:Destroy()
	assert(ok,part)
	part.Name = section[1]
	part.Anchored = true
	part.CanCollide,part.CanTouch,part.CanQuery = false,false,false
	part.Color = Color3.new(1,1,1)
	part:SetAttribute("Center",section[1] == "Halo" and Vector3.new(0,3.54,0) or center)
	if section[3] then part:SetAttribute("ArmorPiece", section[3]) end
	if section[4] then part:SetAttribute("ArmorFitSize", section[4]) end
	if section[5] then part:SetAttribute("ArmorOffset", section[5]) end
	if section[6] ~= nil then part:SetAttribute("ArmorCover", section[6]) end
	return part
end

return function()
	-- Один набор форм для всех девяти костюмов. Цвет задаёт конкретный герой.
	local palette={{75,77,93},{120,123,136},{175,177,188},{215,217,225},{255,255,255}}
	local forms={}
	for name,payload in require(script.Parent.ArmorFormsData) do
		local ok,form=pcall(build,{name},{palette=palette,payload=payload,flat=true})
		if ok then forms[name]=form else warn("[ArmorForms]",name,form) end
	end
	ClassicHeroRig.setForms(forms)
	local styles = require(RS.Shared.ClassicStyleData)
	for hero in styles do
		if hero ~= "ash_hunter" and hero ~= "storm_duelist" then ClassicHeroRig.publish(nil, hero) end
	end
	local data = RS.Shared.HeroMeshData
	local library = RS:FindFirstChild("CombatCoreHeroTemplates")
	if not library then
		library = Instance.new("Folder")
		library.Name = "CombatCoreHeroTemplates"
		library.Parent = RS
	end
	for _, hero in {"storm_equipment","ash_equipment","mahoraga"} do
		local source = data:FindFirstChild(hero == "storm_equipment" and "storm_armor" or hero)
		if not source then continue end
		if library:FindFirstChild(hero) then continue end
		local group = Instance.new("Model")
		group.Name = hero
		local ok,err = pcall(function()
			local config = require(source)
			for i,section in config.sections do
				if hero == "storm_equipment" and section[1] ~= "RightHand" then continue end
				if hero == "mahoraga" and section[1] ~= "WingL" and section[1] ~= "WingR" and section[1] ~= "Halo" then continue end
				local part = build(section,config)
				part.Name = string.format("%02d_%s",i,part.Name)
				part:SetAttribute("Rig",section[1])
				part.Parent = group
			end
			for name, position in config.joints or {} do
				group:SetAttribute("Joint" .. name, position)
			end
			group:SetAttribute("Count",#group:GetChildren())
			group.Parent = library
		end)
		if not ok then group:Destroy() warn("[HeroBake]",hero,err) end
	end
	ClassicHeroRig.publish(nil, "storm_duelist")
	ClassicHeroRig.publish(nil, "ash_hunter")
	return library
end
