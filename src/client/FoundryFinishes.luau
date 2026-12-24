-- Shared local material maps, pinned only while the camera is inside the forge.
local Assets=game:GetService("AssetService")
local Encoding=game:GetService("EncodingService")
local catalog=require(script.Parent:WaitForChild("FoundryFinishData"))
local names={"ColorMap","NormalMap","RoughnessMap","MetalnessMap"}
local dimensions=Vector2.one*catalog.Size
local stride=catalog.Size*catalog.Size*4
local function make(name,images)
	local chunks={}
	for i=1,catalog.Tiles[name] do
		chunks[i]=require(script.Parent:WaitForChild("FoundryTile"..name..i.."Data"))
	end
	local source=Encoding:Base64Decode(buffer.fromstring(table.concat(chunks)))
	local raw=Encoding:DecompressBuffer(source,Enum.CompressionAlgorithm.Zstd)
	local count=buffer.len(raw)/stride
	assert(count==3 or count==4,"incomplete finish")
	local maps={}
	local block=buffer.create(stride)
	for i=1,count do
		buffer.copy(block,0,raw,(i-1)*stride,stride)
		local image=assert(Assets:CreateEditableImage({Size=dimensions}),"no tile budget")
		table.insert(images,image)
		image:WritePixelsBuffer(Vector2.zero,dimensions,block)
		maps[names[i]]=Content.fromObject(image)
	end
	local proto=Assets:CreateSurfaceAppearanceAsync(maps)
	proto.Name=name
	return proto
end
local function release(images)
	for _,obj in images do obj:Destroy() end
	table.clear(images)
end
return function(room)
	local begun=os.clock()
	local batches={}
	for _,p in room:GetChildren() do
		local finish=p:GetAttribute("Finish")
		if finish then
			batches[finish]=batches[finish] or {}
			table.insert(batches[finish],p)
		end
	end
	local used={}
	local count,miss=0,0
	-- Face and working hand come first if a smaller device runs short of image memory.
	for _,name in {"Skin","Braid","Steel","Hide","Bronze","Horn","Weave"} do
		local pieces=batches[name]
		if not pieces then continue end
		local images={}
		local ok,proto=pcall(make,name,images)
		if ok then
			table.insert(used,images)
			for _,p in pieces do
				proto:Clone().Parent=p
				p:SetAttribute("TexelsPerStud",catalog.Size)
				count+=1
			end
			proto:Destroy()
		else
			release(images)
			miss+=#pieces
			if miss==#pieces then warn("[Armory] fallback finish",name,proto) end
		end
	end
	room:SetAttribute("Finished",count)
	room:SetAttribute("FallbackFinishes",miss)
	room:SetAttribute("FinishTime",os.clock()-begun)
	room.Destroying:Once(function()
		for _,images in used do release(images) end
	end)
end
