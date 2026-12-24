local StaticSceneMesh = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("StaticSceneMesh"))
local RiverLandscape = require(script.Parent:WaitForChild("RiverLandscape"))
local RiverRocks = {}

function RiverRocks.bakeTemplate(index, sourceFolder)
	local pack = sourceFolder or "RiverRockData"
	local template = StaticSceneMesh.find(pack,index)
	if template then return template:Clone() end
	local data = assert(script.Parent:WaitForChild(pack, 8), "missing rock data")
	local rock = assert(data:WaitForChild("Rock" .. index, 8), "missing rock template")
	return StaticSceneMesh.bake(rock)
end

local function place(template, holder, position, width, heading, rng, main)
	local stone = template:Clone()
	stone.Name = main and "BankBoulder" or "BankStone"
	-- Width sets the longest horizontal dimension. Keep each scan's natural silhouette.
	local native = template.Size
	local size = native * (width / math.max(native.X, native.Z))
	stone.Size = Vector3.new(size.X, math.max(size.Y, width * .31), size.Z)
	stone.CFrame = CFrame.new(position + Vector3.yAxis * stone.Size.Y * .12)
		* CFrame.Angles(rng:NextNumber(-.17,.17), heading + rng:NextNumber(-1.1,1.1), rng:NextNumber(-.24,.24))
	if not main then stone.Color = Color3.fromRGB(205, 218, 207) end
	stone.Parent = holder
end

function RiverRocks.build(scene, origin, samples, groundAt)
	local holder = Instance.new("Folder")
	holder.Name = "RiverRockBank"
	local templates = {}
	local ok, failure = pcall(function()
		for index = 1, 6 do
			if not scene.Parent then return end
			table.insert(templates, RiverRocks.bakeTemplate(index))
			task.wait()
		end
		local rng = Random.new(1908)
		-- Offset the two strings of overlapping boulders so gaps and heights do not mirror.
		for _, side in {-1, 1} do
			local nextAt = 0
			local distance = 0
			for i = 2 + (side == 1 and 2 or 0), #samples - 1 do
				local center = samples[i]
				distance += (center-samples[i-1]).Magnitude
				if distance < nextAt or RiverLandscape.isSandy(i, side) then continue end
				local tangent = samples[i+1] - samples[i-1]
				if tangent.Magnitude < .01 then continue end
				tangent = tangent.Unit
				local normal = Vector3.new(-tangent.Z, 0, tangent.X) * side
				local heading = math.atan2(tangent.X, tangent.Z)
				local width = rng:NextNumber(5.9, 9.8)
				local isNear = i < #samples * .52
				if not isNear then width *= 1.11 end
				local point = center + normal * (RiverLandscape.halfWidth(i) + rng:NextNumber(-.04,1.65))
				local ground = groundAt and groundAt(point.X-origin.X, point.Z-origin.Z)
				local y = ground and math.clamp(ground+origin.Y, center.Y-.55, center.Y+.55) or center.Y-.18
				point = Vector3.new(point.X, y, point.Z)
				place(templates[rng:NextInteger(1,#templates)], holder, point, width, heading, rng, true)
				if isNear and rng:NextNumber() < .63 then
					local offset = tangent*rng:NextNumber(-2.5,2.5) - normal*rng:NextNumber(1.3,2.65)
					place(templates[rng:NextInteger(1,#templates)], holder, point+offset-Vector3.yAxis*.3,
						rng:NextNumber(2.1,4.1), heading, rng, false)
				end
				nextAt = distance + width * rng:NextNumber(.61,.82)
			end
		end
	end)
	if ok and scene.Parent then
		local cliffsOk, cliffsFailure = pcall(function()
			require(script.Parent.CliffDetails).build(scene, origin, groundAt, templates)
		end)
		if not cliffsOk then warn("[RiverRocks] outcrop decoration unavailable:", cliffsFailure) end
	end
	for _, template in templates do template:Destroy() end
	if not ok or not scene.Parent then
		holder:Destroy()
		if not ok then warn("[RiverRocks] keeping the existing valley shoreline:", failure) end
		return false
	end
	holder.Parent = scene
	return true
end

return RiverRocks
