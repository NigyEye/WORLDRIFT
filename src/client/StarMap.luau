local kit=require(script.Parent:WaitForChild("UiKit"))
local data=require(script.Parent:WaitForChild("StarMapData"))
local enc=game:GetService("EncodingService")
local atlas
local function texture()
	if atlas then return atlas end
	local size=Vector2.new(data.Tile.X*2,data.Tile.Y*data.Rows)
	local image=game:GetService("AssetService"):CreateEditableImage({Size=size})
	if not image then return end
	local raw=enc:Base64Decode(buffer.fromstring(data.Pixels))
	image:WritePixelsBuffer(Vector2.zero,size,enc:DecompressBuffer(raw,Enum.CompressionAlgorithm.Zstd))
	atlas=image
	return image
end
local rgb=Color3.fromRGB
local function draw(diagram,tier,mid,span,unlocked,chosen,grow)
	local ok,image=pcall(texture)
	local idle=tier%2==0 and rgb(176,172,255) or rgb(155,201,255)
	local active=chosen and rgb(255,218,139) or (unlocked and rgb(119,247,226) or idle)
	local gap=data.Gap
	for option=1,2 do
		local left=option==1
		local color=chosen and option~=chosen and idle or active
		local sky=Instance.new("ImageLabel")
		sky.Name="Constellation_"..tier.."_"..option
		sky.BackgroundTransparency=1
		sky.AnchorPoint=Vector2.new(left and 1 or 0,.5)
		sky.Position=mid+UDim2.fromOffset(left and -gap or gap,0)
		sky.Size=UDim2.new(span,UDim.new(0,data.Height))
		sky.ImageColor3=color
		sky.ImageTransparency=chosen and option~=chosen and .55 or 0
		sky.Parent=diagram
		if ok and image then
			sky.ImageContent=Content.fromObject(image)
			local function fit()
				local width=sky.AbsoluteSize.X
				local slice=width<data.Compact and math.clamp(math.round(width*2),28,data.Tile.X) or data.Tile.X
				local origin=left and data.Tile.X-slice or data.Tile.X
				sky.ImageRectOffset=Vector2.new(origin,(tier-1)*data.Tile.Y)
				sky.ImageRectSize=Vector2.new(slice,data.Tile.Y)
			end
			fit()
			if span.Scale~=0 then sky:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit) end
		else
			local stars=kit.label(sky,"✧ ✦",UDim2.fromScale(1,1),UDim2.new(),12,color,Enum.TextXAlignment.Center)
			stars.TextScaled=true
		end
		grow(sky,(tier-1)*.14+.04)
	end
	local core=kit.frame(diagram,UDim2.fromOffset(gap*2,gap*2),mid,rgb(24,28,58),.04)
	core.AnchorPoint=Vector2.one*.5
	core.Name="TierStar_"..tier
	kit.corner(core,gap)
	kit.stroke(core,active,1).Transparency=unlocked and 0 or .38
	grow(core,(tier-1)*.14)
	kit.label(core,tostring(tier),UDim2.fromScale(1,1),UDim2.new(),13,active,Enum.TextXAlignment.Center).TextYAlignment=Enum.TextYAlignment.Center
end
return {draw=draw}
