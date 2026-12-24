local p=game.Players.LocalPlayer
assert(game:GetService("RunService"):IsStudio() and game.GameId==0)
local id=assert(p:GetAttribute("MatchArenaId"))
local a=workspace["CombatArena_"..id]
local theme=a:GetAttribute("ArenaTheme")
local bg=a.ArenaBackdrop
local mesh=bg[theme.."Inlay"]
assert(not mesh.CanCollide and not mesh.CanTouch and not mesh.CanQuery)
local out={theme=theme,id=id,detail=bg:GetAttribute("RockDetail"),inlay=mesh.Name,size=tostring(mesh.Size),view=tostring(workspace.CurrentCamera.ViewportSize),selected={},measurements={}}
local highlights={}
for _,m in a:GetChildren() do
 local h=m:FindFirstChild("TeamAura")
 if h then
  highlights[h]=h.OutlineTransparency
  if h.OutlineTransparency<1 then table.insert(out.selected,m.Name.." #"..h.OutlineColor:ToHex()) end
 end
end
assert(#out.selected==2)
local function measure(label)
 task.wait(.36)
 local stats={}
 for _,row in game:GetService("SceneAnalysisService"):GetTriangleCompositionAsync().Children do stats[row.Name]=row.Sizes end
 local times={}
 for i=1,20 do times[i]=math.round(game:GetService("RunService").RenderStepped:Wait()*10000)/10 end
 table.sort(times)
 table.insert(out.measurements,{pass=label,render=stats,median=times[10],p95=times[19]})
end
local ok,msg=pcall(function()
 measure("pair")
 for h in highlights do h.OutlineTransparency=.62 end
 measure("six")
end)
for h,t in highlights do h.OutlineTransparency=t end
assert(ok,msg)
measure("restored")
return game:GetService("HttpService"):JSONEncode(out)
