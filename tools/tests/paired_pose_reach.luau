local cfg=require(game.ReplicatedStorage.Shared.Config).PairedPose
local a={}
for _,id in {"storm_duelist","soul_reaper"} do
 local d=cfg[id]
 local r=game.ReplicatedStorage.ImportedHeroRigs[id]
 for name,keys in d do
 if type(keys)~="table" then continue end
 local from=d.Rest
 local peak=0
 for i=1,#keys+1 do
  local to=keys[i] or d.Rest
  for j=0,100 do
   local frame=from:Lerp(to,j/100)
   for _,side in {"Right","Left"} do
    local sign=side=="Right" and 1 or -1
    local s=r[side.."UpperArm"][side.."Shoulder"]
    local e=r[side.."LowerArm"][side.."Elbow"]
    local w=r[side.."Hand"][side.."Wrist"]
    local reach=(e.C0.Position-s.C1.Position).Magnitude+(w.C0.Position-e.C1.Position).Magnitude
    local dist=frame:PointToWorldSpace(w.C1.Position+Vector3.yAxis*sign*cfg.Spacing)-s.C0.Position
    local err=(dist+Vector3.yAxis*math.sign(dist.Y)*cfg.Breath).Magnitude-reach
    if err>peak then peak=err a[id..name]={i,j,side,err} end
   end
  end
  from=to
 end
 end
end
return a