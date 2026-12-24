-- Studio Play / Client. Режимы переключаются атрибутом Action у MotionReview.
local shared=game.ReplicatedStorage.Shared
local Rig=require(shared.ImportedHeroRig)
local Visual=require(shared.HeroVisual)
local data=require(shared.HeroData)
local gui=game.Players.LocalPlayer.PlayerGui
if gui:FindFirstChild("MotionReview") then gui.MotionReview:Destroy() end
local screen=Instance.new("ScreenGui")
screen.Name="MotionReview"
screen.DisplayOrder=10000
screen.IgnoreGuiInset=true
screen.Parent=gui
local actors={}
for i,id in {"ash_hunter","storm_duelist","soul_reaper","iron_warden","lotus_healer","void_binder","undead_king","pale_wanderer","mahoraga"} do
 local v=Instance.new("ViewportFrame")
 v.BackgroundColor3=Color3.fromRGB(36,38,53)
 v.Ambient=Color3.fromRGB(171,170,188)
 v.LightDirection=Vector3.new(.45,-.66,1)
 v.LightColor=Color3.new(1,.94,.85)
 v.Size=UDim2.fromScale(1/3,1/3)
 v.Position=UDim2.fromScale(((i-1)%3)/3,math.floor((i-1)/3)/3)
 v.Parent=screen
 local w=Instance.new("WorldModel",v)
 local c=Instance.new("Camera",v)
 c.FieldOfView=29
 c.CFrame=CFrame.lookAt(Vector3.new(4,1,-15),Vector3.zero)
 v.CurrentCamera=c
 local model=Visual.create(id,data[id].attackType,CFrame.identity,1,false)
 model.Parent=w
 assert(model:WaitForChild("ImportedHeroRig",5),id)
 local count=0 for _,child in model:GetChildren() do if child.Name=="ImportedHeroRig" then count+=1 end end assert(count==1,id)
 Rig.pose(model,0)
 local m={}
 for _,p in model.ImportedHeroRig:GetDescendants() do
  if p:IsA("Motor6D") then m[p]=p.C0 end
 end
 local label=Instance.new("TextLabel",v)
 label.Size=UDim2.fromScale(.28,.11)
 label.BackgroundTransparency=1
 label.TextColor3=Color3.new(1,1,1)
 label.Text=id
 actors[id]={model=model,joints=m,label=label}
end
local serial=0
local function run()
 serial+=1
 local n=serial
 local action=screen:GetAttribute("Action")
 local span=action=="Cutscene" and 3 or 1.35
 local still=screen:GetAttribute("Still")
 for id,a in actors do
  local index=action=="Skill1" and 1 or action=="Skill2" and 2
  local kind=index and data[id].skills[index].kind or nil
  Rig.cancelAction(a.model)
  a.peak=0 a.gap=0
  a.label.Text=action
  assert(Rig.playAction(a.model,action,span,{kind=kind,sequence=n,serverTime=workspace:GetServerTimeNow()-span*(still or 0)}))
 end
 local start=os.clock()
 repeat
  if n~=serial or not screen.Parent then return end
  for id,a in actors do
   Rig.pose(a.model,0)
   local change=0
   for motor,base in a.joints do
    local _,angle=base:ToObjectSpace(motor.C0):ToAxisAngle()
    assert(angle==angle,id)
    change=math.max(change,math.abs(math.deg(angle)))
   end
   if id=="storm_duelist" or id=="soul_reaper" then
    local function palm(side)
     local r=a.model.ImportedHeroRig
     local result=CFrame.identity
     for _,k in {r[side.."UpperArm"][side.."Shoulder"],r[side.."LowerArm"][side.."Elbow"],r[side.."Hand"][side.."Wrist"]} do
      result=result*k.C0*k.C1:Inverse()
     end
     return result
    end
    local delta=palm("Right"):ToObjectSpace(palm("Left"))
    a.gap=math.max(a.gap,(delta.Position+Vector3.yAxis*(2*require(shared.Config).PairedPose.Spacing)).Magnitude)
   end
   a.peak=math.max(a.peak,change)
   a.last=change
  end
  game:GetService("RunService").RenderStepped:Wait()
 until still or os.clock()-start>span+.85
 local report={}
 for id,a in actors do report[id]={math.round(a.peak*10)/10,math.round(a.last*10)/10,math.round(a.gap*10000)/10000} end
 screen:SetAttribute(action,game:GetService("HttpService"):JSONEncode(report))
end
screen:GetAttributeChangedSignal("Action"):Connect(run)
return #screen:GetChildren()