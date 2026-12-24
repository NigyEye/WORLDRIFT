-- Client в Studio. Для синхронного повтора меняйте атрибут Replay у StormReview.
local player = game.Players.LocalPlayer
assert(game:GetService("RunService"):IsStudio() and player)
local gui = player.PlayerGui
if gui:FindFirstChild("StormReview") then gui.StormReview:Destroy() end
local screen = Instance.new("ScreenGui")
screen.Name = "StormReview"
screen.DisplayOrder = 10000
screen.IgnoreGuiInset = true
screen.Parent = gui
local shared = game.ReplicatedStorage.Shared
local preview = require(player.PlayerScripts.AbilityPreview)
local aspects = require(shared.AspectData)
local king = require(shared.HeroData).storm_duelist
local replays = {}
for i,title in {"Разгон грозы","Рассекающий шквал","Расходящийся разряд","Разрез бури"} do
	local hero = aspects.Apply(king,aspects.Get("storm_duelist",i==3 and "lightning_core" or "storm_blade"))
	local view = Instance.new("ViewportFrame",screen)
	view.Name = "Test"..i
	view.BackgroundColor3 = Color3.fromRGB(15,28,47)
	view.Size = UDim2.fromScale(.5,.5)
	view.Position = UDim2.fromScale((i-1)%2*.5,math.floor((i-1)/2)*.5)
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
	head.Text = title
	local skill = i==4 and hero.ult or hero.skills[i==1 and 1 or 2]
	replays[i] = preview.mount(view,label,"storm_duelist",hero,skill)
end
screen:GetAttributeChangedSignal("Replay"):Connect(function()
	for _,fn in replays do fn() end
end)
screen:SetAttribute("Replay",1)
return #replays
