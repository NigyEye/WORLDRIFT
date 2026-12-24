local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StaticSceneMesh = {}

function StaticSceneMesh.find(pack, index)
	local bank = ReplicatedStorage:FindFirstChild("ArenaMeshes")
	local template = bank and bank:FindFirstChild(pack .. "_" .. index)
	if template and template:IsA("MeshPart") and template.MeshContent.SourceType == Enum.ContentSourceType.Opaque then
		return template
	end
	return nil
end

-- Применяем одинаковый декодер при подготовке сервера и на резервном пути клиента.
-- Одинаковые позиции разделяют вершину, а нормали и цвета остаются у каждого угла грани.
function StaticSceneMesh.bake(rock, batch, compressed, textured, scratch)
	local bytes = EncodingService:Base64Decode(buffer.fromstring(require(rock)))
	if compressed then bytes = EncodingService:DecompressBuffer(bytes, Enum.CompressionAlgorithm.Zstd) end
	local vertexCount, triangleCount = buffer.readu16(bytes, 0), buffer.readu16(bytes, 2)
	local stride = textured and 16 or 12
	assert(buffer.len(bytes) == 4 + vertexCount * stride + triangleCount * 6, "invalid scene geometry")
	local mesh = scratch or assert(AssetService:CreateEditableMesh(), "editable mesh budget exhausted")
	local ok, baked = pcall(function()
		local vertices, colors, normals = {}, {}, {}
		local uvs = textured and table.create(vertexCount) or nil
		local colorIds, normalIds, positions = {}, {}, {}
		local offset = 4
		for i = 1, vertexCount do
			local x, y, z = buffer.readi16(bytes, offset), buffer.readi16(bytes, offset+2), buffer.readi16(bytes, offset+4)
			local point = Vector3.new(x,y,z)
			if not positions[point] then positions[point] = mesh:AddVertex(point / 8192) end
			vertices[i] = positions[point]

			local r, g, b = buffer.readu8(bytes, offset+9), buffer.readu8(bytes, offset+10), buffer.readu8(bytes, offset+11)
			local tintKey = r*65536+g*256+b
			if not colorIds[tintKey] then colorIds[tintKey] = mesh:AddColor(Color3.fromRGB(r,g,b), 1) end
			colors[i] = colorIds[tintKey]

			local nx, ny, nz = buffer.readi8(bytes, offset+6), buffer.readi8(bytes, offset+7), buffer.readi8(bytes, offset+8)
			local normalKey = (nx+128)*65536+(ny+128)*256+nz+128
			if not normalIds[normalKey] then
				local normal = Vector3.new(nx, ny, nz)
				normalIds[normalKey] = mesh:AddNormal(normal.Magnitude > 0 and normal.Unit or Vector3.yAxis)
			end
			normals[i] = normalIds[normalKey]
			if uvs then
				uvs[i] = mesh:AddUV(Vector2.new(buffer.readi16(bytes,offset+12),buffer.readi16(bytes,offset+14))/8192)
			end
			offset += stride
			if batch and i % batch == 0 then task.wait() end
		end
		for i = 1, triangleCount do
			local a, b, c = buffer.readu16(bytes, offset)+1, buffer.readu16(bytes, offset+2)+1, buffer.readu16(bytes, offset+4)+1
			local face = mesh:AddTriangle(vertices[a], vertices[b], vertices[c])
			mesh:SetFaceColors(face, {colors[a], colors[b], colors[c]})
			mesh:SetFaceNormals(face, {normals[a], normals[b], normals[c]})
			if uvs then mesh:SetFaceUVs(face, {uvs[a], uvs[b], uvs[c]}) end
			offset += 6
			if batch and i % batch == 0 then task.wait() end
		end
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(status == Enum.CreateContentResult.Success, tostring(status))
		return content
	end)
	if scratch then
		-- The next section uses the same transient allocation. The baked content
		-- is immutable and does not retain references to the original vertices.
		for index, face in mesh:GetFaces() do
			mesh:RemoveFace(face)
			if batch and index % batch == 0 then task.wait() end
		end
		mesh:RemoveUnused()
	else
		mesh:Destroy()
	end
	assert(ok, baked)
	local part = AssetService:CreateMeshPartAsync(baked)
	part.Material = Enum.Material.Rock
	part.Color = Color3.new(1,1,1)
	part.Anchored = true
	part.CastShadow = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

return StaticSceneMesh
