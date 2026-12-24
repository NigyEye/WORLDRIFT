-- Bounded bootstrap preload. Success means an explicit provider Success only.
-- Scheduler/provider injection keeps timeout and late-callback checks isolated.
local AssetPreloader = {}

function AssetPreloader.key(value)
	if type(value) ~= "string" or value == "" then return nil end
	local lower = string.lower(value)
	local id = lower:match("^rbxassetid://(%d+)$")
	if not id then
		local host, path = lower:match("^https?://([^/]+)(/.*)$")
		if host == "www.roblox.com" or host == "roblox.com" or host == "assetdelivery.roblox.com" then
			id = path:match("[?&]id=(%d+)&") or path:match("[?&]id=(%d+)$")
		end
	end
	if id then
		id = id:gsub("^0+", "")
		return "rbxassetid://" .. (id ~= "" and id or "0")
	end
	return value
end

function AssetPreloader.run(provider, assets, options)
	local clock, wait, spawn = options.clock, options.wait, options.spawn
	local statuses = options.statuses
	local requests, expected = {}, {}
	local result = { total = 0, settled = 0, succeeded = 0, failed = 0,
		timedOut = 0, unresolved = 0, successes = {}, outcomes = {} }
	for _, value in pairs(assets) do
		local key = AssetPreloader.key(value)
		if key and not expected[key] then
			expected[key] = true
			table.insert(requests, value)
			result.total = result.total + 1
		end
	end
	local finished = false
	local function report()
		if options.progress then options.progress(result) end
	end
	local deliver = function(value, status)
		local key = AssetPreloader.key(value)
		if not key or not expected[key] or result.outcomes[key] then return end
		local outcome
		if status == statuses.Success then outcome = "Success"
		elseif status == statuses.Failure then outcome = "Failure"
		elseif status == statuses.TimedOut then outcome = "TimedOut"
		else return end -- None/Loading are not completed requests.
		result.outcomes[key] = outcome
		result.settled = result.settled + 1
		if outcome == "Success" then
			result.succeeded = result.succeeded + 1
			result.successes[key] = true
		elseif outcome == "Failure" then result.failed = result.failed + 1
		else result.timedOut = result.timedOut + 1 end
		report()
	end
	local complete = function(ok, err)
		if not ok then result.error = tostring(err) end
		finished = true
	end
	local function accept(value, status)
		if deliver then deliver(value, status) end
	end
	report()
	local deadline = clock() + options.timeout
	if result.total > 0 then
		spawn(function()
			local ok, err = pcall(function() provider:PreloadAsync(requests, accept) end)
			if complete then complete(ok, err) end
		end)
	else finished = true end
	while not finished and result.settled < result.total and clock() < deadline do
		wait(math.min(0.08, math.max(0, deadline - clock())))
	end
	-- A suspended provider can retain its wrapper after we return. Detach
	-- the snapshot, dedupe state and progress/UI closure from that wrapper.
	deliver, complete = nil, nil
	result.deadlineExceeded = not finished and result.settled < result.total
	for key in pairs(expected) do
		if not result.outcomes[key] then
			result.unresolved = result.unresolved + 1
			result.outcomes[key] = result.deadlineExceeded and "DeadlineExceeded" or "Unresolved"
		end
	end
	return result
end

-- Для повторяющихся моделей передаём по одному экземпляру с каждой комбинацией
-- меша и текстуры. Roblox сам разрешает зависимости шрифтов и материалов.
function AssetPreloader.sceneInstances(...)
	local requests, seen = {}, {}
	for _, root in {...} do
		for _, item in root:GetDescendants() do
			local key
			if item:IsA("MeshPart") then
				key = item.MeshId .. "|" .. item.TextureID
			elseif item:IsA("SpecialMesh") then
				key = item.MeshId .. "|" .. item.TextureId
			elseif item:IsA("Decal") or item:IsA("Beam") or item:IsA("Trail") or item:IsA("ParticleEmitter") then
				key = item.Texture
			elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then
				key = item.Image
				if item:IsA("ImageButton") then key ..= "|" .. item.HoverImage .. "|" .. item.PressedImage end
			elseif item:IsA("Sound") then
				key = item.SoundId
			elseif item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
				key = item.RichText and item or tostring(item.FontFace)
			elseif item:IsA("SurfaceAppearance") or item:IsA("Sky") or item:IsA("VideoFrame") then
				key = item
			end
			if key and key ~= "" and key ~= "|" and not seen[key] then
				seen[key] = true
				table.insert(requests, item)
			end
		end
	end
	return requests
end

return AssetPreloader
