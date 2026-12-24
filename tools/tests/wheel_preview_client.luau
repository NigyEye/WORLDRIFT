-- Client в Studio. Для синхронного повтора меняйте атрибут Replay у WheelReview.
local player = game.Players.LocalPlayer
assert(game:GetService("RunService"):IsStudio() and player)
local gui = player.PlayerGui
if gui:FindFirstChild("WheelReview") then gui.WheelReview:Destroy() end
local screen = Instance.new("ScreenGui")
screen.Name = "WheelReview"
screen.DisplayOrder = 10000
screen.IgnoreGuiInset = true
screen.Parent = gui
local shared = game.ReplicatedStorage.Shared
local preview = require(player.PlayerScripts.AbilityPreview)
local aspects = require(shared.AspectData)
local base = require(shared.HeroData).mahoraga
local replays = {}
local homes = {}
for i=1,6 do
	local hero = aspects.Apply(base,aspects.Get("mahoraga",({"magical_wheel","physical_wheel","spiritual_wheel"})[(i-1)%3+1]))
	local view = Instance.new("ViewportFrame",screen)
	view.Name = "Test"..i
	view.BackgroundColor3 = Color3.fromRGB(15,28,47)
	view.Size = UDim2.fromScale(1/3,.5)
	view.Position = UDim2.fromScale((i-1)%3/3,math.floor((i-1)/3)*.5)
	local label = Instance.new("TextLabel",view)
	label.Size = UDim2.fromScale(1,.09)
	label.Position = UDim2.fromScale(0,.90)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(149,211,239)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 16
	local head = label:Clone()
	head.Parent = view
	head.Position = UDim2.fromScale(0,.02)
	local skill = hero.skills[i<=3 and 1 or 2]
	head.Text = skill.name
	replays[i] = preview.mount(view,label,"mahoraga",hero,skill)
	homes[i] = view.CurrentCamera.CFrame
end
screen:GetAttributeChangedSignal("Replay"):Connect(function()
	for _,fn in replays do fn() end
	local key=screen:GetAttribute("Replay")
	if key==0 then return end
	screen:SetAttribute("Clean",false)
	-- Щит у союзника возникает позднее личного. Проверяем каждую строку в её паузе.
	local cleaned=0
	for i,home in homes do
		task.delay(i<=3 and 2.12 or 2.95,function()
			if not screen.Parent or key~=screen:GetAttribute("Replay") then return end
			local view=screen["Test"..i]
			assert(view.CurrentCamera.CFrame:FuzzyEq(home,.001),"возврат камеры "..i)
			for _,name in {"AdaptiveWard","ParryPetals","GuardianCounterBlade"} do
				assert(not view:FindFirstChild(name,true),"остаток эффекта "..name)
			end
			cleaned+=1
			if cleaned==#homes then screen:SetAttribute("Clean",true) end
		end)
	end
end)
screen:SetAttribute("Replay",0)
return #replays
