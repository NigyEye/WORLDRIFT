-- Запустить на клиенте после загрузки шести окон tools/tests/wheel_preview_client.luau.
-- Отдельно проверить видимость всех десяти фигур на кадре. Координаты этого не доказывают.
assert(game:GetService("RunService"):IsStudio() and game.GameId==0)
local r=game.Players.LocalPlayer.PlayerGui.WheelReview
local actors,links,swings,peak,angles=0,0,0,0,{}
for _,m in r:GetDescendants() do
 if m.Name=="ImportedHeroRig" then actors+=1 end
 if m:IsA("Motor6D") and m:FindFirstAncestor("PreviewEnsemble"):GetAttribute("DirectPreview") then
  links+=1 angles[m]=m.Part1.CFrame:ToObjectSpace(m.Part0.CFrame)
 end
end
r:SetAttribute("Replay",r:GetAttribute("Replay")+1)
local start=os.clock()
local moved={}
repeat
 game:GetService("RunService").RenderStepped:Wait()
 for m,rest in angles do
  local a,b=m.Part0.CFrame*m.C0*m.Transform,m.Part1.CFrame*m.C1
  peak=math.max(peak,(a.Position-b.Position).Magnitude+(a.UpVector-b.UpVector).Magnitude)
  if (rest.UpVector-m.Part1.CFrame:ToObjectSpace(m.Part0.CFrame).UpVector).Magnitude>.05 then moved[m]=true end
 end
until os.clock()-start>3.1
for _ in moved do swings+=1 end
assert(actors==10 and links>0 and swings>0,"Нет всех фигур или движения")
assert(peak<.001,"Расхождение позы с суставами")
assert(r:GetAttribute("Clean"),"Проверьте очистку и возврат камеры")
return {actors=actors,links=links,moved=swings,maxError=peak,clean=r:GetAttribute("Clean")}
