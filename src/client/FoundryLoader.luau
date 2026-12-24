-- Materialise each static mesh once on the same client that renders it.
-- A template's replicated bounds alone cannot tell us whether its content arrived.
local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local RS=game:GetService("ReplicatedStorage")
local Shared=RS:WaitForChild("Shared")
local bake=require(Shared:WaitForChild("StaticSceneMesh")).bake
local settings=require(Shared:WaitForChild("Config")).BattlePresentation.MeshPreparation
local bank=Instance.new("Folder")
bank.Name="FoundryMeshes"
bank.Parent=RS
local module={}
local started=false
local scratch
function module.prepare()
	-- Allocate the transient builder before the animated orb takes its permanent space.
	-- No forge assets are built on the lobby's critical path.
	if scratch or started then return end
	local ok,mesh=pcall(function() return game:GetService("AssetService"):CreateEditableMesh() end)
	if ok then scratch=mesh end
end
local materials={
	Sign=Enum.Material.Wood, Inlay=Enum.Material.Neon, Bracket=Enum.Material.Wood,
	Blades=Enum.Material.Metal, Plate=Enum.Material.Metal, Pool=Enum.Material.Glass,
	Debris=Enum.Material.Wood, Forest=Enum.Material.Wood, Mallet=Enum.Material.Metal,
	Master=Enum.Material.SmoothPlastic, Head=Enum.Material.SmoothPlastic, Base=Enum.Material.Leather,
	Hearth=Enum.Material.Slate, Floor=Enum.Material.Slate,
}

local function cacheKit(id)
	local cache=Instance.new("Folder")
	cache.Name=id.."Cache"
	cache.Parent=RS
	local ok,why=pcall(function()
		require(script.Parent:WaitForChild("AtmosphereMesh")).build(cache,Vector3.zero,
			require(script.Parent:WaitForChild(id.."Data")),nil,nil,scratch)
	end)
	if not ok then cache:Destroy() warn("["..id.."]",why) return end
	cache:SetAttribute("Ready",true)
end

local function load()
	local relics=require(script.Parent:WaitForChild("RelicGallery"))
	bank:SetAttribute("RelicsReady",relics.prepare(scratch))
	cacheKit("CourtSkyline")
	local pack=assert(RS:WaitForChild("FoundryLibrary",30),tr("Пакет кузницы недоступен"))
	local layout=require(pack:WaitForChild("FoundryLayoutData",20))
	bank:SetAttribute("Expected",#layout)
	local failures=0
	local start=os.clock()
	for i,row in layout do
		local data=pack:WaitForChild("Foundry"..row.Name.."Data",10)
		local ok,p=pcall(bake,data,settings.Batch,true,row.Finish~=nil,scratch)
		if ok then
			p.Name=row.Name
			p.Material=(row.Finish or row.Joint) and Enum.Material.SmoothPlastic or materials[row.Name] or Enum.Material.Slate
			p.Size*=row.Scale
			p.CFrame=CFrame.new(row.Center)
			p.CastShadow=row.Name~="Pool" and row.Name~="Forest"
			p.DoubleSided=true
			if row.Name=="Blades" or row.Name=="Plate" then p.Reflectance=.05 end
			p:SetAttribute("PivotAt",row.Center)
			if row.Joint then p:SetAttribute("Joint",row.Joint) end
			if row.Finish then p:SetAttribute("Finish",row.Finish) end
			p.Parent=bank
		else
			failures+=1
			if failures==1 then warn("[Armory]",row.Name,p) end
			if failures>=settings.MaxFailures then break end
		end
		if row.Name=="Bracket" then bank:SetAttribute("SignReady",true) end
		bank:SetAttribute("Built",i)
	end
	cacheKit("ArmoryChase")
	cacheKit("Underforge")
	bank:SetAttribute("Failures",failures)
	bank:SetAttribute("Duration",os.clock()-start)
end

function module.start()
	if started then return end
	started=true
	task.defer(function()
		local ok,reason=pcall(load)
		if scratch then scratch:Destroy() scratch=nil end
		if not ok then
			warn("[Armory]",reason)
			bank:SetAttribute("Failures",settings.MaxFailures)
		end
		bank:SetAttribute("SignReady",true)
		bank:SetAttribute("Ready",true)
	end)
end
return module

