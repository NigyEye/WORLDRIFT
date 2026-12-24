local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local Data = require(script.Parent:WaitForChild("RangeData"))
local fade = require(script.Parent:WaitForChild("LobbyWeatherData")).RangeFade
local Alpine = {}

local function ridge(parent, origin, mesh)
	local data = EncodingService:Base64Decode(buffer.fromstring(Data.Heights))
	local ids, colors = {}, {}
	local function face(a,b,c)
		local id = mesh:AddTriangle(ids[a],ids[b],ids[c])
		mesh:SetFaceColors(id,{colors[a],colors[b],colors[c]})
	end
	local width = Data.Columns
	for j = 0,Data.Rows-1 do
		for i = 0,width-1 do
			local k = j*width+i
			local h = buffer.readi16(data,k*5)/100
			ids[k] = mesh:AddVertex(Vector3.new(Data.X+i*Data.StepX,h,Data.Z-j*Data.StepZ))
			colors[k] = mesh:AddColor(Color3.fromRGB(buffer.readu8(data,k*5+2),buffer.readu8(data,k*5+3),buffer.readu8(data,k*5+4)):Lerp(fade.Haze,fade.Blend),1)
			if i>0 and j>0 then
				face(k-width-1,k-width,k)
				face(k-width-1,k,k-1)
			end
		end
		if j%8==0 then task.wait() end
	end
	
	local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	assert(status == Enum.CreateContentResult.Success, tostring(status))
	local rock = AssetService:CreateMeshPartAsync(content)
	rock.Name = "KiriRange"
	rock.Anchored = true
	rock.CanCollide, rock.CanTouch, rock.CanQuery = false,false,false
	rock.CastShadow = false
	rock.Transparency = fade.Clear
	rock.Color = Color3.fromRGB(219,219,238)
	rock.Material = Enum.Material.Slate
	rock.CFrame = CFrame.new(origin + Vector3.new(0,-12,-34))
	rock.Parent = parent
end

local function meadow(parent, origin, mesh)
	local data = require(script.Parent:WaitForChild("MeadowData"))
	local packed = EncodingService:Base64Decode(buffer.fromstring(data.Mesh .. require(script.Parent:WaitForChild("MeadowTailData")).Mesh))
	local buf = EncodingService:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	local count, faces = buffer.readu16(buf,0), buffer.readu16(buf,2)
	assert(buffer.len(buf)==6+count*7+faces*6)
	local colors, ids, palette = {}, {}, {}
	for i,color in data.Palette do palette[i] = mesh:AddColor(color,1) end
	local offset = 6
	for i=0,count-1 do
		ids[i] = mesh:AddVertex(Vector3.new(buffer.readi16(buf,offset),buffer.readi16(buf,offset+2),buffer.readi16(buf,offset+4))/100)
		colors[i] = palette[buffer.readu8(buf,offset+6)]
		offset += 7
		if i%2500==0 then task.wait() end
	end
	for i=1,faces do
		local a,b,c = buffer.readu16(buf,offset),buffer.readu16(buf,offset+2),buffer.readu16(buf,offset+4)
		local face = mesh:AddTriangle(ids[a],ids[b],ids[c])
		mesh:SetFaceColors(face,{colors[a],colors[b],colors[c]})
		offset += 6
		if i%1500==0 then task.wait() end
	end
	local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	assert(status == Enum.CreateContentResult.Success, tostring(status))
	local patch = AssetService:CreateMeshPartAsync(content)
	patch.Name = "IrisBank"
	patch:SetAttribute("Plants",buffer.readu16(buf,4))
	patch.Anchored, patch.DoubleSided = true,true
	patch.CanCollide,patch.CanTouch,patch.CanQuery,patch.CastShadow = false,false,false,false
	patch.Material = Enum.Material.SmoothPlastic
	patch.Color = Color3.new(1,1,1)
	patch.CFrame = CFrame.new(origin)
	patch.Parent = parent
end

function Alpine.build(scene, origin, valley)
	for _,build in {ridge,meadow} do
		if not scene.Parent then return end
		local mesh = AssetService:CreateEditableMesh()
		if not mesh then warn("Alpine mesh budget") return end
		local ok,err = pcall(build,scene,origin,mesh)
		mesh:Destroy()
		if not ok then
			warn("Alpine",err)
		elseif build == ridge and valley.Parent then
			for _,rock in valley.RiparianRocks:GetChildren() do
				if rock.Name:match("^RidgeBoulder") then rock:Destroy() end
			end
		end
	end
end

return Alpine

