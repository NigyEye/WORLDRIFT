-- Studio Play / Client, после загрузки девяти шаблонов.
local RS=game:GetService("ReplicatedStorage")
local Motion=require(RS.Shared.HeroMotion)
local Rig=require(RS.Shared.ImportedHeroRig)
local Visual=require(RS.Shared.HeroVisual)
local settings=require(RS.Shared.Config).BattlePresentation
assert(#RS.ImportedHeroRigs:GetChildren()==9,"Дождитесь загрузки всех девяти героев")
local output={}
local box=Instance.new("Folder",workspace)
box.Name="QA_ReadyPose"
local ok,why=pcall(function()
 for _,hero in RS.ImportedHeroRigs:GetChildren() do
  for team=1,2 do
   local model=Visual.create(hero.Name,"Physical",CFrame.new(0,-120,0),1,false)
   model:SetAttribute("Team",team)
   model.Parent=box
   local rig=assert(model:WaitForChild("ImportedHeroRig",5))
   Rig.pose(model,0)
   local neutral=Motion.sampleShowcase(model,0,false)
   if hero.Name~="ash_hunter" then
    local _,yaw=rig.UpperTorso.Waist.C0:ToOrientation()
    local expected=(team==1 and -1 or 1)*settings.ClassicStanceYaw+neutral[4]
    assert(math.abs(math.deg(yaw)-expected)<1,hero.Name.." yaw "..math.deg(yaw).." expected "..expected)
   end
   for _,kind in {"Attack","Skill1","Skill2","Cutscene","BlockPressed"} do
    Motion.play(model,kind,1,{sequence=1})
    Rig.pose(model,0)
    Motion.cancel(model,1)
    Rig.pose(model,0)
   end
   table.insert(output,hero.Name..team)
   model:Destroy()
  end
 end
end)
box:Destroy()
assert(ok,why)
return #output
