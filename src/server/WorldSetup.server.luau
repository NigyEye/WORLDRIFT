-- Минимальный мир: пол и точка появления игрока. Сцена лобби строится клиентом высоко над полом (см. client/LobbyScene).
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

-- Некоторые runtime-контексты Studio запрещают запись этого свойства.
-- Ограничение падения через физический пол и закреплённый спавн работает независимо.
pcall(function()
	Workspace.FallenPartsDestroyHeight = -1000
end)

-- Исправляем и уже существующий Baseplate: старые шаблоны часто содержат
-- одноимённую невидимую/неколлизионную плиту, из-за которой игрок летит вниз.
local base = Workspace:FindFirstChild("Baseplate")
if not (base and base:IsA("BasePart")) then
 if base then base:Destroy() end
 base = Instance.new("Part")
 base.Name = "Baseplate"
 base.Parent = Workspace
end
base.Anchored = true
base.CanCollide = true
base.CanTouch = true
base.CanQuery = true
base.Transparency = 0
-- Larger axes are clamped to 2048 by the engine; declare the effective size.
base.Size = Vector3.new(2048, 8, 2048)
base.Position = Vector3.new(0, -4, 0)
base.Color = Color3.fromRGB(20, 18, 30)
base.Material = Enum.Material.SmoothPlastic

if not Workspace:FindFirstChildOfClass("SpawnLocation") then
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Transparency = 1
	spawn.CanCollide = true
	spawn.Size = Vector3.new(32, 2, 32)
	spawn.Position = Vector3.new(0, 1, 0)
	spawn.Parent = Workspace
end

-- Keep a stable, collidable floor even if the template omitted the baseplate.
local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
if spawn then
	spawn.CanCollide = true
	spawn.Anchored = true
 spawn.Transparency = 1
	spawn.Size = Vector3.new(32, 2, 32)
	spawn.Position = Vector3.new(0, 1, 0)
end

-- Explicitly place every character on the safe spawn. This also recovers if Roblox
-- applies a stale spawn transform from the empty template.
local function protectCharacter(player, character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	-- Reset/rejoin may replace the character while WaitForChild yields. Do not
	-- reposition an obsolete model when its delayed root eventually appears.
	if not root or not root:IsA("BasePart") or player.Parent ~= Players
		or player.Character ~= character or not root:IsDescendantOf(character) then return end
 -- A noncollidable root can arrive before the physical rig. Hold only this
 -- initialization window; cosmetics and CharacterAppearanceLoaded are unrelated.
 local originalAnchored = root.Anchored
 root.Anchored = true
 local function isCurrent()
  return player.Parent == Players and player.Character == character
   and root:IsDescendantOf(character)
 end
 local function restoreAnchor()
  if root:IsDescendantOf(character) then root.Anchored = originalAnchored end
 end
 local function readyHumanoid()
  -- Connected assemblies are unavailable before the model enters Workspace.
  if not root:IsDescendantOf(Workspace) then return nil end
  local humanoid = character:FindFirstChildOfClass("Humanoid")
  local torso = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso")
  if not humanoid or not torso or not torso:IsA("BasePart") then return nil end
  local connected = {}
  for _, part in root:GetConnectedParts(true) do connected[part] = true end
  if not connected[torso] then return nil end
  if humanoid.RequiresNeck then
   local head = character:FindFirstChild("Head")
   if not head or not connected[head] then return nil end
  end
  return humanoid
 end
 local deadline = os.clock() + 10
 local humanoid = readyHumanoid()
 while not humanoid and isCurrent() and os.clock() < deadline do
  task.wait(0.05)
  if isCurrent() then humanoid = readyHumanoid() end
 end
 if not isCurrent() then restoreAnchor(); return end
 if not humanoid then
  restoreAnchor()
  warn("[CombatCore] Spawn rig did not assemble within 10 seconds; safe placement cancelled")
  return
 end
 character:PivotTo(CFrame.new(0, 4, 0))
 root.AssemblyLinearVelocity = Vector3.zero
 root.AssemblyAngularVelocity = Vector3.zero
 root.Anchored = false
 humanoid.AutoRotate = true
end

local playerConnections = {}
local function bindPlayer(player)
	if playerConnections[player] or player.Parent ~= Players then return end
	playerConnections[player] = player.CharacterAdded:Connect(function(character)
		protectCharacter(player, character)
	end)
	if player.Character then task.spawn(protectCharacter, player, player.Character) end
end

Players.PlayerAdded:Connect(bindPlayer)
Players.PlayerRemoving:Connect(function(player)
	local connection = playerConnections[player]
	if connection then connection:Disconnect() end
	playerConnections[player] = nil
end)
-- Subscribe before enumerating, so a player arriving during startup is bound
-- exactly once and a player already present is not missed.
for _, player in Players:GetPlayers() do bindPlayer(player) end
