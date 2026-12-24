local AssetService = game:GetService("AssetService")
local data = require(script.Parent:WaitForChild("LobbyWeatherData"))

local LobbyRain = {}
local cachedTexture

local function makeTexture()
	local size = data.RainTextureSize
	local dimensions = Vector2.new(size, size)
	local pixels = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		local t = (y + .5) / size
		local taper = .043 + .063 * t
		local fade = math.sin(t * math.pi) ^ .75
		for x = 0, size - 1 do
			local centerDistance = math.abs((x + .5) / size - .5)
			local edge = math.max(0, 1 - centerDistance / taper)
			local pixel = (y * size + x) * 4
			buffer.writeu32(pixels, pixel, 0x00FFFFFF)
			buffer.writeu8(pixels, pixel + 3, math.floor(255 * fade * edge ^ 2))
		end
	end
	local image = AssetService:CreateEditableImage({ Size = dimensions })
	if not image then return nil end
	local ok, status, content = pcall(function()
		image:WritePixelsBuffer(Vector2.zero, dimensions, pixels)
		return AssetService:CreateDataModelContentAsync(Content.fromObject(image))
	end)
	image:Destroy()
	if ok and status == Enum.CreateContentResult.Success then return content end
	return nil
end

function LobbyRain.configure(rain)
	if not cachedTexture then
		local ok, texture = pcall(makeTexture)
		if ok then cachedTexture = texture end
	end
	if cachedTexture then
		rain.TextureContent = cachedTexture
	else
		rain.Texture = data.FallbackRainTexture
		rain.Squash = NumberSequence.new(data.FallbackRainSquash)
	end
end

return LobbyRain
