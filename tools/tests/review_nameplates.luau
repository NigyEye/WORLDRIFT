local p=game.Players.LocalPlayer
assert(game:GetService("RunService"):IsStudio() and game.GameId==0)
local cam=workspace.CurrentCamera
local a=workspace["CombatArena_"..p:GetAttribute("MatchArenaId")]
local out={size=tostring(cam.ViewportSize),plates={}}
for _,m in a:GetChildren() do
 local h=m:FindFirstChild("Head")
 if h then
  local b=h.UnitNameplate
  local t=b.HealthBack
  local pos=cam:WorldToViewportPoint(h.Position+cam.CFrame.UpVector*b.StudsOffset.Y)
  local head=cam:WorldToViewportPoint(h.Position)
  local x=pos.X+(b.SizeOffset.X-.5)*b.AbsoluteSize.X+t.AbsolutePosition.X+t.AbsoluteSize.X/2
  local w=t.AbsoluteSize.X/2+8
  local y=pos.Y-b.SizeOffset.Y*b.AbsoluteSize.Y
  assert(math.abs(x-head.X)<.1 and x>w and x+w<cam.ViewportSize.X and y<head.Y,m.Name)
  table.insert(out.plates,{model=m.Name,headX=head.X,centerX=x,top=y,edge=math.min(x-w,cam.ViewportSize.X-x-w)})
 end
end
assert(#out.plates==6)
return game:GetService("HttpService"):JSONEncode(out)
