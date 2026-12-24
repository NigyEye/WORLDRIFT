-- Только для клиентской проверки в Play. Вызывает сборку на временной копии модуля.
local p=game.Players.LocalPlayer
assert(game:GetService("RunService"):IsStudio() and game.GameId==0 and p:GetAttribute("InMatch"))
local ps=p.PlayerScripts
local arena=workspace:FindFirstChild("CombatArena_"..p:GetAttribute("MatchArenaId"))
local bg=arena:FindFirstChild("ArenaBackdrop")
assert(bg)
local temp=ps.ArenaBackdrop:Clone()
temp.Name="ArenaFallbackReview"
temp.Parent=ps
local rocks=require(ps.RiverRocks)
local saved=rocks.bakeTemplate
local calls=0
rocks.bakeTemplate=function() calls+=1 error("QA: имитация нехватки памяти") end
local ok,result,restore=pcall(require(temp).build,arena,Vector3.new(arena:GetAttribute("OriginX"),0,0),function() return arena.Parent~=nil end)
rocks.bakeTemplate=saved
temp:Destroy()
assert(ok and result,tostring(result))
bg.Parent=nil
task.delay(6,function()
	result:Destroy()
	restore()
	if arena.Parent then bg.Parent=arena else bg:Destroy() end
end)
assert(result:GetAttribute("RockDetail")=="BankStones" and calls==1)
return {#result:GetDescendants(),#result.Cliffs:GetChildren(),#result.Cascades:GetChildren(),#result.CedarBridge:GetChildren(),#result.BankFerns:GetChildren(),calls}
