-- Scene geometry is embedded in the place by tools/build_rbxlx.py or Rojo.
-- Validate its presence without fetching a model from the network at runtime.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
task.defer(function()
	local scripts = StarterPlayer:WaitForChild("StarterPlayerScripts")
	require(scripts:WaitForChild("LunarDisc")).publish()
	require(scripts:WaitForChild("ValleyDetails")).publishWatchtower()
end)
local folder = ReplicatedStorage:FindFirstChild("CombatCoreSceneAssets")
local template = folder and folder:FindFirstChild("SakuraTreePBR")
if not template or not template:IsA("Model") then
    warn("[EnvironmentAssets] embedded sakura template missing; rebuild the place")
    return
end
for _, object in template:GetDescendants() do
    if object:IsA("BaseScript") or object:IsA("ModuleScript") then
        template:Destroy()
        warn("[EnvironmentAssets] rejected embedded template containing code")
        return
    end
end
print("[EnvironmentAssets] embedded sakura branch template ready")
