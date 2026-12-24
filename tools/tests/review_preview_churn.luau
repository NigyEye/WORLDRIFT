-- Клиент локального Play. Начать с открытого лобби, без других демонстраций.
-- Для каждого шага ждём только короткую долю секунды, часть закрывается до появления.
assert(game:GetService("RunService"):IsStudio() and game.GameId==0)
local function batch()
	local pl=game.Players.LocalPlayer
	local preview=require(pl.PlayerScripts.AbilityPreview)
	local sh=game.ReplicatedStorage.Shared
	local aspects=require(sh.AspectData)
	local hero=aspects.Apply(require(sh.HeroData).mahoraga,aspects.Get("mahoraga","physical_wheel"))
	local root=Instance.new("ScreenGui",pl.PlayerGui)
	root.Name="RapidPreview"
	local last
	local live=0
	for i=1,24 do
	 if last then last:Destroy() end
	 local view=Instance.new("ViewportFrame",root)
	 view.Size=UDim2.fromOffset(306,244)
	 local label=Instance.new("TextLabel",view)
	 local replay=preview.mount(view,label,"mahoraga",hero,hero.skills[2])
	 last=view
	 task.wait(.11)
	 if view:FindFirstChild("ImportedHeroRig",true) then live+=1 end
	 if i%2==0 then replay() end
	end
	root:Destroy()
	return live
end
local gui=game.Players.LocalPlayer.PlayerGui
assert(not gui:FindFirstChild("WheelReview") and not gui:FindFirstChild("RapidPreview"))
local starting=#gui:GetDescendants()
local samples={gcinfo()}
for _=1,2 do
	assert(batch()==24,"Не все миниатюры загрузились")
	task.wait(.5)
	assert(not gui:FindFirstChild("RapidPreview"))
	table.insert(samples,gcinfo())
end
return {heapKiB=samples,guiBefore=starting,guiAfter=#gui:GetDescendants()}
