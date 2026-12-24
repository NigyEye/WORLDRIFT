-- Shared importer for authored scenery. Each source object has its own
-- pivot in Blender. Only immutable objects with one finish share a batch.
local assets=game:GetService("AssetService")
local enc=game:GetService("EncodingService")
local studio=game:GetService("RunService"):IsStudio()
local Static={}
local Limits=require(script.Parent:WaitForChild("WorldLoaderData")).SurfaceImport

local function decode(info)
	local source=info[2]
	local course=assert(script.Parent:WaitForChild(source,Limits.Wait),"missing terrain "..source)
	local packet=require(course)
	local bytes=enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(packet)),Enum.CompressionAlgorithm.Zstd)
	local count=buffer.readu16(bytes,0)
	local faces=buffer.readu16(bytes,2)
	assert(buffer.len(bytes)==20+count*12+faces*6,"invalid batch "..source)
	return bytes
end

local function bake(mesh,bytes,source,project)
	local count=buffer.readu16(bytes,0)
	local faces=buffer.readu16(bytes,2)
	local shift=Vector3.new(buffer.readf32(bytes,4),buffer.readf32(bytes,8),buffer.readf32(bytes,12))
	local step=buffer.readf32(bytes,16)
	local vertices=table.create(count)
	local normals=table.create(count)
	local colors=table.create(count)
	local uvs=project and table.create(count)
	local palette,normalIds={},{}
	local idx=20
	for i=1,count do
		local p=Vector3.new(buffer.readi16(bytes,idx),buffer.readi16(bytes,idx+2),buffer.readi16(bytes,idx+4))*step
		vertices[i]=mesh:AddVertex(p)
		if uvs then uvs[i]=mesh:AddUV(project(p+shift)) end
		local red,green,blue=buffer.readu8(bytes,idx+6),buffer.readu8(bytes,idx+7),buffer.readu8(bytes,idx+8)
		local k=red*65536+green*256+blue
		if not palette[k] then palette[k]=mesh:AddColor(Color3.fromRGB(red,green,blue),1) end
		colors[i]=palette[k]
		local n=Vector3.new(buffer.readi8(bytes,idx+9),buffer.readi8(bytes,idx+10),buffer.readi8(bytes,idx+11))
		if n~=Vector3.zero then
			local id=normalIds[n]
			if not id then id=mesh:AddNormal(n.Unit) normalIds[n]=id end
			normals[i]=id
		end
		idx+=12
	end
	local normalTriplet,colorTriplet,uvTriplet={},{},{}
	for i=1,faces do
		local a=buffer.readu16(bytes,idx)+1
		local b=buffer.readu16(bytes,idx+2)+1
		local c=buffer.readu16(bytes,idx+4)+1
		local id=mesh:AddTriangle(vertices[a],vertices[b],vertices[c])
		colorTriplet[1],colorTriplet[2],colorTriplet[3]=colors[a],colors[b],colors[c]
		mesh:SetFaceColors(id,colorTriplet)
		if uvs then
			uvTriplet[1],uvTriplet[2],uvTriplet[3]=uvs[a],uvs[b],uvs[c]
			mesh:SetFaceUVs(id,uvTriplet)
		end
		if normals[a] and normals[b] and normals[c] then
			normalTriplet[1],normalTriplet[2],normalTriplet[3]=normals[a],normals[b],normals[c]
			mesh:SetFaceNormals(id,normalTriplet)
		end
		idx+=6
	end
	mesh:RemoveUnused()
	local status,content=assets:CreateDataModelContentAsync(Content.fromObject(mesh))
	assert(status==Enum.CreateContentResult.Success,tostring(status).." "..source)
	return {content=content,offset=shift,faces=faces}
end

local function realize(origin,info,item)
	local key,source,material,shadow,reflect,opacity=table.unpack(info)
	local part=assets:CreateMeshPartAsync(item.content)
	part.Name=key
	part.Material=material
	part.Color=Color3.new(1,1,1)
	part.Anchored,part.CanCollide,part.CanQuery,part.CanTouch=true,false,false,false
	part.CastShadow=shadow
	part.DoubleSided=true
	part.Reflectance=reflect
	part.Transparency=opacity
	part.CFrame=CFrame.new(origin+item.offset)
	if studio then
		part:SetAttribute("TriangleCount",item.faces)
		part:SetAttribute("Batch",source)
	end
	return part
end

-- Publish in manifest order even when small meshes finish out of order.
-- Only the content conversion needs an EditableMesh. Free it before asking
-- for a MeshPart, and never overlap more geometry than one full-size shard.
function Static.build(parent,origin,manifest,onBatch,projections,scratch)
	local parts=table.create(#manifest)
	local wake=Instance.new("BindableEvent")
	local active,finished=0,0
	local failure
	local function dispatch(index,info,bytes)
		while active>=Limits.Slots do wake.Event:Wait() end
		if failure or not parent.Parent then return end
		local mesh=scratch or assert(assets:CreateEditableMesh(),"editable surface budget exhausted for "..info[2])
		local ok,item=pcall(bake,mesh,bytes,info[2],projections and projections[info[1]])
		if scratch then
			for _,face in mesh:GetFaces() do mesh:RemoveFace(face) end
			mesh:RemoveUnused()
		else mesh:Destroy() end
		if not ok then error(item) end
		if failure or not parent.Parent then return end
		active+=1
		task.spawn(function()
			local built,result=pcall(realize,origin,info,item)
			if built then parts[index]=result
			elseif not failure then failure=tostring(result) end
			active-=1
			wake:Fire()
		end)
	end
	local function publish()
		while parts[finished+1] and parent.Parent and not failure do
			finished+=1
			local part=parts[finished]
			part.Parent=parent
			if onBatch then onBatch(part,finished,#manifest) end
		end
	end
	local ok,err=pcall(function()
		for i,info in manifest do
			if not parent.Parent or failure then break end
			dispatch(i,info,decode(info))
			publish()
		end
		while active>0 do
			wake.Event:Wait()
			publish()
		end
		publish()
	end)
	if not ok then failure=tostring(err) end
	while active>0 do wake.Event:Wait() end
	wake:Destroy()
	if failure or not parent.Parent then
		for _,part in parts do part:Destroy() end
		if failure then error(failure,2) end
		return {}
	end
	return parts
end
return Static
