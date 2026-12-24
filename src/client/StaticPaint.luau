-- GUI plates never change after decoding. Give the editable allocation back
-- before terrain, the orbiting streams and the active water atlas compete for it.
-- SurfaceAppearance maps must retain an EditableImage. Do not pass them here.
local assets=game:GetService("AssetService")
local freed=0
return function(image)
	local source=Content.fromObject(image)
	local ok,status,baked=pcall(assets.CreateDataModelContentAsync,assets,source)
	if ok and status==Enum.CreateContentResult.Success and baked.SourceType==Enum.ContentSourceType.Opaque then
		local pixels=image.Size
		image:Destroy()
		freed+=4*pixels.X*pixels.Y
		script:SetAttribute("ReleasedBytes",freed)
		return baked
	end
	return source
end
