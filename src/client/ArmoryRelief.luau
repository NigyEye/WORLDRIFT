-- Ornamentation is optional. The unmodified foundry remains usable if mesh
-- allocation failed. Install before FoundryScene takes its joint snapshot.
local RS = game:GetService("ReplicatedStorage")
local joints = table.freeze({
	ChaseMantle = "Master",
	ChaseMaul = "Mallet",
})
return function(room, base, parts)
	local cache = RS:FindFirstChild("ArmoryChaseCache")
	if not cache or not cache:GetAttribute("Ready") then return end
	for index, source in cache:GetChildren() do
		if not source:IsA("MeshPart") then continue end
		local joint = joints[source.Name]
		if joint and not parts[joint] then continue end
		local part = source:Clone()
		part.CFrame = base * source.CFrame
		if joint then
			part:SetAttribute("PivotAt", source.Position)
			part:SetAttribute("Joint", joint)
			parts[part.Name .. tostring(index)] = part
		end
		part.Parent = room
	end
end
