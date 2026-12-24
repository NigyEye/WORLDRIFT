-- Выполнить на клиенте в Studio после появления бойцов в арене.
assert(game:GetService("RunService"):IsStudio() and game.GameId==0)
local p=game.Players.LocalPlayer
local bank=assert(game.ReplicatedStorage:FindFirstChild("ArenaMeshes"),"нет набора")
local a=assert(workspace:FindFirstChild("CombatArena_"..tostring(p:GetAttribute("MatchArenaId"))),"нет матча")
local back=assert(a:FindFirstChild("ArenaBackdrop"),"нет окружения")
local theme=a:GetAttribute("ArenaTheme")
local report={templates=#bank:GetChildren(),ready=bank:GetAttribute("Ready"),failed=bank:GetAttribute("Failures"),
	theme=theme,detail=back:GetAttribute("RockDetail"),court=back:GetAttribute("CourtDetail"),matched={},view=tostring(workspace.CurrentCamera.ViewportSize),frame={}}
for _,m in back:GetDescendants() do
	if m:IsA("MeshPart") then
		for _,t in bank:GetChildren() do
			if m.MeshContent==t.MeshContent then
				report.matched[t.Name]=(report.matched[t.Name] or 0)+1
				assert(not m.CanCollide and not m.CanTouch and not m.CanQuery)
				break
			end
		end
	end
end
for _,row in game:GetService("SceneAnalysisService"):GetTriangleCompositionAsync().Children do report.frame[row.Name]=row.Sizes end
return game:GetService("HttpService"):JSONEncode(report)
