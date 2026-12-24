local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")

local AuthoredSakura = {}

local function unpackData(encoded)
	local compressed = EncodingService:Base64Decode(buffer.fromstring(encoded))
	return EncodingService:DecompressBuffer(compressed,Enum.CompressionAlgorithm.Zstd)
end

local function makeBarkTexture(data, resources)
	local width = data.BarkSize
	local rgb = unpackData(data.BarkPixels)
	assert(buffer.len(rgb)==width*width*3,"invalid bark texture")
	local size = Vector2.new(width,width)
	local image = AssetService:CreateEditableImage({ Size=size })
	if not image then return nil end
	table.insert(resources,image)
	local rgba = buffer.create(width*width*4)
	for i=0,width*width-1 do
		buffer.copy(rgba,i*4,rgb,i*3,3)
		buffer.writeu8(rgba,i*4+3,255)
	end
	image:WritePixelsBuffer(Vector2.zero,size,rgba)
	return Content.fromObject(image)
end

local function makeSection(model, resources, encoded, palette, name, ground, scale, barkTexture)
	local bytes = unpackData(encoded)
	local vertexCount, faceCount = buffer.readu16(bytes,0), buffer.readu16(bytes,2)
	local center = Vector3.new(buffer.readf32(bytes,4),buffer.readf32(bytes,8),buffer.readf32(bytes,12))
	local bark = name=="Trunk"
	local stride = bark and 10 or 6
	assert(buffer.len(bytes)==16+vertexCount*stride+faceCount*7,"invalid sakura geometry")
	local mesh = assert(AssetService:CreateEditableMesh(),"sakura mesh memory limit")
	table.insert(resources,mesh)
	local vertices, uvs = table.create(vertexCount), table.create(vertexCount)
	local colors = {}
	for i, color in palette do colors[i]=mesh:AddColor(Color3.fromRGB(table.unpack(color)),1) end
	local offset=16
	for i=1,vertexCount do
		vertices[i]=mesh:AddVertex(Vector3.new(buffer.readi16(bytes,offset),buffer.readi16(bytes,offset+2),
			buffer.readi16(bytes,offset+4))/1024)
		if bark and barkTexture then
			local u,v=buffer.readi16(bytes,offset+6)/2048,buffer.readi16(bytes,offset+8)/2048
			uvs[i]=mesh:AddUV(Vector2.new(u,math.clamp(v/4.5,0,1)))
		end
		offset+=stride
		if i%3500==0 then task.wait() end
	end
	for i=1,faceCount do
		local a,b,c=buffer.readu16(bytes,offset)+1,buffer.readu16(bytes,offset+2)+1,buffer.readu16(bytes,offset+4)+1
		local face=mesh:AddTriangle(vertices[a],vertices[b],vertices[c])
		if bark and barkTexture then
			mesh:SetFaceUVs(face,{uvs[a],uvs[b],uvs[c]})
		else
			local color=colors[buffer.readu8(bytes,offset+6)+1]
			mesh:SetFaceColors(face,{color,color,color})
		end
		offset+=7
		if i%3000==0 then task.wait() end
	end
	local part=AssetService:CreateMeshPartAsync(Content.fromObject(mesh))
	part.Name=name
	part.Anchored=true
	part.CanCollide=false
	part.CanTouch=false
	part.CanQuery=false
	part.DoubleSided=not bark
	part.Color=Color3.new(1,1,1)
	part.Material=Enum.Material.SmoothPlastic
	if bark and barkTexture then part.TextureContent=barkTexture end
	part.Size*=scale
	part.CFrame=CFrame.new(ground+center*scale)
	part.Parent=model
	return part
end

function AuthoredSakura.create(ground,scale)
	local model=Instance.new("Model")
	model.Name="SakuraTree"
	model:SetAttribute("AuthoredGeometry",true)
	local resources={}
	model.Destroying:Once(function()
		for _, resource in resources do resource:Destroy() end
	end)
	local ok,result=pcall(function()
		local data=require(script.Parent:WaitForChild("SakuraGeometry"))
		local textured, barkTexture=pcall(makeBarkTexture,data,resources)
		makeSection(model,resources,data.Bark,data.Palette,"Trunk",ground,scale,textured and barkTexture or nil)
		local outer=makeSection(model,resources,data.Outer,data.Palette,"OuterBlossoms",ground,scale)
		local inner=makeSection(model,resources,data.Inner,data.Palette,"InnerBlossoms",ground,scale)
		return {outer,inner}
	end)
	if not ok then model:Destroy(); return nil,result end
	return model,result
end

return AuthoredSakura
