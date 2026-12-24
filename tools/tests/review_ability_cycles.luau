-- Client в локальном Play. Проверяет старт, достижение эффекта и повтор, без оценки качества картинки.
local player = game.Players.LocalPlayer
assert(game:GetService("RunService"):IsStudio() and player)
local shared = game.ReplicatedStorage.Shared
local aspects = require(shared.AspectData)
local heroes = require(shared.HeroData)
local preview = require(player.PlayerScripts.AbilityPreview)
local gui = player.PlayerGui
assert(not gui:FindFirstChild("AbilitySweep"))
local screen=Instance.new("ScreenGui")
screen.Name="AbilitySweep"
screen.DisplayOrder=10000
screen.Parent=gui
local list={}
for id in heroes do
	for _,entry in aspects.List(id) do table.insert(list,{id,entry.id}) end
end
table.sort(list,function(a,b) return a[1]..a[2]<b[1]..b[2] end)
local function review(item)
	local id,aspect=table.unpack(item)
	local hero=aspects.Apply(heroes[id],aspects.Get(id,aspect))
	local rows={}
	for i,skill in {hero.skills[1],hero.skills[2],hero.ult} do
		local v=Instance.new("ViewportFrame",screen)
		v.Name="Demo"..i
		v.Size=UDim2.fromOffset(306,244)
		v.Position=UDim2.new((i-1)/3,0,.32,0)
		v.BackgroundColor3=Color3.fromRGB(20,21,35)
		local l=Instance.new("TextLabel",v)
		l.Size=UDim2.new(1,0,0,30)
		l.Position=UDim2.fromScale(0,1)
		l.Text=""
		local bar=Instance.new("Frame",v)
		bar.Position=UDim2.new(0,0,1,30)
		bar.BackgroundColor3=Color3.fromRGB(180,198,235)
		local clip=Instance.new("Frame",v)
		clip.Size=UDim2.new(1,0,0,3)
		clip.Position=bar.Position
		bar.Parent=clip
		bar.Position=UDim2.new()
		bar.Size=UDim2.new()
		local replay=preview.mount(v,l,id,hero,skill,bar)
		rows[i]={replay,l,bar}
	end
	local start=os.clock()
	repeat
		task.wait(.06)
		local running=true
		for _,row in rows do
			if row[3].Size.X.Scale<=0 then running=false end
		end
	until running or os.clock()-start>10
	for i,row in rows do
		assert(row[3].Size.X.Scale>0,id.." loading "..i)
		row[1]()
		row[4]=row[2].Text
	end
	local t=os.clock()
	repeat
		task.wait(.08)
		local all=true
		for _,row in rows do
			if row[2].Text~=row[4] and row[2].Text~="" then row[5]=true end
			if not row[5] then all=false end
		end
	until all or os.clock()-t>hero.ult.sceneTime+.9
	for i,row in rows do
		assert(row[5],id.." phase "..i.." "..row[2].Text)
		row[1]()
		assert(row[3].Size.X.Scale==0,id.." replay "..i)
	end
end
task.spawn(function()
	local passed,failures=0,{}
	for _,item in list do
		if not screen.Parent then return end
		screen:SetAttribute("Review",table.concat(item,"/"))
		local ok,err=pcall(review,item)
		if ok then passed+=1 else table.insert(failures,table.concat(item,"/").." "..tostring(err)) end
		screen:ClearAllChildren()
		screen:SetAttribute("Passed",passed)
		screen:SetAttribute("Failures",table.concat(failures," | "))
		task.wait()
	end
	screen:SetAttribute("Done",true)
end)
return #list