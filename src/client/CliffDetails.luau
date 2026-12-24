local Data = require(script.Parent:WaitForChild("LobbyOutcropData"))
local CliffDetails = {}

local supportOffsets = {Vector2.zero, Vector2.xAxis, -Vector2.xAxis, Vector2.yAxis, -Vector2.yAxis}

function CliffDetails.build(scene, origin, groundAt, templates)
	if not groundAt then return end
	local holder = Instance.new("Folder")
	holder.Name = "CliffDetails"
	for groupIndex, group in ipairs(Data) do
		local outcrop = Instance.new("Folder")
		outcrop.Name = "Outcrop" .. groupIndex
		for memberIndex, row in group do
			local templateIndex, x, z, scale, yaw, pitch, height, burial = table.unpack(row)
			local width = Data.NativeWidth[templateIndex] * scale
			local support
			for _, offset in supportOffsets do
				local point = offset * width * Data.ProbeRadiusFraction
				local sample = groundAt(x + point.X, z + point.Y)
				if sample then support = math.min(support or sample, sample) end
			end
			if not support then continue end
			local rock = templates[templateIndex]:Clone()
			rock.Name = memberIndex == 1 and "OutcropCore" or "OutcropBoulder"
			local native = rock.Size
			rock.Size = native * (width / math.max(native.X, native.Z))
			rock.CFrame = CFrame.new(origin + Vector3.new(x, support + height * (0.5 - (burial or Data.BuriedFraction)), z))
				* CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
			rock.Parent = outcrop
		end
		if #outcrop:GetChildren() > 0 then outcrop.Parent = holder else outcrop:Destroy() end
	end
	if #holder:GetChildren() > 0 then holder.Parent = scene else holder:Destroy() end
end

return CliffDetails
