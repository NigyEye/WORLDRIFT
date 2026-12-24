-- Only immutable, compressed art is shared. The renderer bakes it locally
-- so delayed entry and re-entry don't depend on transient network content.
local library=Instance.new("Folder")
library.Name="FoundryLibrary"
local layout=script.Parent:WaitForChild("FoundryLayoutData")
layout:Clone().Parent=library
for _,row in require(layout) do
	local data=script.Parent:WaitForChild("Foundry"..row.Name.."Data")
	data:Clone().Parent=library
end
library.Parent=game:GetService("ReplicatedStorage")
