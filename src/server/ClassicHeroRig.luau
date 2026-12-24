local RS = game:GetService("ReplicatedStorage")

local ClassicHeroRig = {}
local styles = require(RS.Shared.ClassicStyleData)
local bodyColor = Color3.fromRGB(29, 43, 61)
local clothColor = Color3.fromRGB(22, 30, 44)
local skinColor = Color3.fromRGB(189, 159, 130)
local V = Vector3.new

local forms = {}
function ClassicHeroRig.setForms(templates)
	forms = templates
end

local function addPart(rig, name, at, size, color, form)
	local template = form and forms[form]
	local part = template and template:Clone() or Instance.new("Part")
	part.Anchored = false
	if template then part:SetAttribute("Finish",form) end
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(at)
	part.Color = color
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.Parent = rig
	return part
end

local function joint(name, parent, child, at)
	local pivot = CFrame.new(at)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = parent
	motor.Part1 = child
	motor.C0 = parent.CFrame:ToObjectSpace(pivot)
	motor.C1 = child.CFrame:ToObjectSpace(pivot)
	motor.Parent = child
end

local function bodyPart(rig,name,at,size,color)
	local profile = name=="Head" and "Head" or name:find("Hand") and "Palm" or name:find("Foot") and "Sabaton" or "Soft"
	local part = addPart(rig,name,at,size,color,profile)
	if name:find("Leg") or name:find("Foot") then part.Material = Enum.Material.Leather end
	return part
end

local function buildBody(hero)
	local rig = Instance.new("Model")
	rig.Name = hero or "storm_duelist"
	rig:SetAttribute("ClassicR15", true)
	rig:SetAttribute("RigBaseFloor", -3.1)
	local root = addPart(rig, "HumanoidRootPart", V(0, 0, 0), V(1.7, 1.3, .8), bodyColor)
	root.Transparency = 1
	root.Anchored = true
	rig.PrimaryPart = root
	local hips = bodyPart(rig, "LowerTorso", V(0, -.02, 0), V(1.68, .68, .9), clothColor)
	local torso = bodyPart(rig, "UpperTorso", V(0, .89, 0), V(1.67, 1.18, .7), clothColor)
	local head = bodyPart(rig, "Head", V(0, 2.06, 0), V(1.19, 1.12, 1.09), skinColor)
	joint("Root", root, hips, V(0, 0, 0))
	joint("Waist", hips, torso, V(0, .29, 0))
	joint("Neck", torso, head, V(0, 1.48, 0))

	for _, label in {"Left", "Right"} do
		local side = label == "Left" and -1 or 1
		local x = side * 1.30
		local shoulder = bodyPart(rig, label .. "UpperArm", V(x, .82, 0), V(.7, 1.02, .72), bodyColor)
		local forearm = bodyPart(rig, label .. "LowerArm", V(x, -.12, 0), V(.62, .92, .64), clothColor)
		local hand = bodyPart(rig, label .. "Hand", V(x, -.83, 0), V(.60, .54, .47), clothColor)
		joint(label .. "Shoulder", torso, shoulder, V(side * 1.02, 1.25, 0))
		joint(label .. "Elbow", shoulder, forearm, V(x, .32, 0))
		joint(label .. "Wrist", forearm, hand, V(x, -.56, 0))
		x = side * .43
		local thigh = bodyPart(rig, label .. "UpperLeg", V(x, -.88, 0), V(.78, 1.05, .83), clothColor)
		local shin = bodyPart(rig, label .. "LowerLeg", V(x, -1.94, 0), V(.67, 1.07, .76), bodyColor)
		local foot = bodyPart(rig, label .. "Foot", V(x, -2.78, -.13), V(.69, .64, 1.02), clothColor)
		joint(label .. "Hip", hips, thigh, V(x, -.36, 0))
		joint(label .. "Knee", thigh, shin, V(x, -1.41, 0))
		joint(label .. "Ankle", shin, foot, V(x, -2.48, 0))
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.EvaluateStateMachine = false
	humanoid.Parent = rig
	return rig
end

-- All coordinates on a piece come from one Meshy source. Fit the union, so
-- multiple editable-mesh buffers preserve their relative seams.
local fittings = {
	Head = { size = V(1.38, 1.30, 1.26), offset = CFrame.new(0, .015, -.09), cover = true },
	LowerTorso = { size = V(1.68, .68, .9), offset = CFrame.identity },
	UpperTorso = { size = V(2.39, 1.35, 1.44), offset = CFrame.new(0, -.025, -.11) },
	LeftUpperArm = { size = V(.98, .83, .96), offset = CFrame.new(-.21, .34, -.045) },
	RightUpperArm = { size = V(.98, .83, .96), offset = CFrame.new(.21, .34, -.045) },
	LeftLowerArm = { size = V(.69, .70, .74), offset = CFrame.new(-.025, .015, -.08), cover = true },
	RightLowerArm = { size = V(.69, .70, .74), offset = CFrame.new(.025, .015, -.08), cover = true },
	LeftUpperLeg = { size = V(.78, 1.05, .83), offset = CFrame.identity, cover = true },
	RightUpperLeg = { size = V(.78, 1.05, .83), offset = CFrame.identity, cover = true },
	LeftLowerLeg = { size = V(.76, 1.20, .84), offset = CFrame.new(-.025, .025, -.08), cover = true },
	RightLowerLeg = { size = V(.76, 1.20, .84), offset = CFrame.new(.025, .025, -.08), cover = true },
	LeftHand = { size = V(.75,3.4,.14), offset = CFrame.new(0,0,-.15) },
	LeftFoot = { size = V(.76,.65,1.08), offset = CFrame.identity },
	RightFoot = { size = V(.76,.65,1.08), offset = CFrame.identity },
	RightHand = { size = V(.92,3.72,.37), offset = CFrame.new(0,1.56,-.27) },
}

-- Keep the authoring offset when Studio re-parents a posed rig, changes
-- scale and wakes its assembly. Re-solving the offset from a sleeping pose
-- used to bury the face and the gloves after a few turns of the carousel.
local function mountPiece(socket, part)
	local weld = Instance.new("Weld")
	weld.Name = "WardrobeJoint"
	weld.C0 = socket.CFrame:ToObjectSpace(part.CFrame)
	weld.Part0, weld.Part1 = socket, part
	weld.Parent = part
end

local function mountArmor(rig, armor, skipTorso)
	local pieces = {}
	for _, section in armor:GetChildren() do
		if not section:IsA("MeshPart") then continue end
		local socket = section:GetAttribute("Rig")
		if skipTorso and (socket == "UpperTorso" or socket == "LowerTorso") then continue end
		local fitting = fittings[socket]
		local center = section:GetAttribute("Center")
		if not fitting or typeof(center) ~= "Vector3" then continue end
		local key = socket .. "/" .. (section:GetAttribute("ArmorPiece") or socket)
		local piece = pieces[key]
		if not piece then
			piece = { socket = rig[socket], sections = {},
				low = center - section.Size * .5, high = center + section.Size * .5,
				size = section:GetAttribute("ArmorFitSize") or fitting.size,
				offset = section:GetAttribute("ArmorOffset") or fitting.offset,
				cover = section:GetAttribute("ArmorCover") }
			pieces[key] = piece
		end
		piece.low = piece.low:Min(center - section.Size * .5)
		piece.high = piece.high:Max(center + section.Size * .5)
		table.insert(piece.sections, section)
	end

	local count = 0
	for _, piece in pieces do
		local size = piece.high - piece.low
		local center = (piece.low + piece.high) * .5
		-- Scale every buffer of the same accessory in the same local frame.
		local scale = piece.size / size:Max(Vector3.one * .001)
		if piece.cover == true or (piece.cover == nil and fittings[piece.socket.Name].cover) then
			piece.socket.Transparency = 1
		end
		for _, section in piece.sections do
			local copy = section:Clone()
			copy.Name = "Armor_" .. section.Name
			local factor = piece.socket.Name=="LeftHand" and 1.18 or 1
			copy.Size = section.Size * scale * factor
			copy.CFrame = piece.socket.CFrame * (piece.offset.Rotation + piece.offset.Position*factor)
				* CFrame.new((section:GetAttribute("Center") - center) * scale * factor)
			copy.Anchored = false
			copy.Massless = true
			copy.Parent = rig
			mountPiece(piece.socket, copy)
			count += 1
		end
	end
	return count
end

local profiles = {
	Helm="Dome", Hood="Head", HairCrown="Dome", HairBack="Head", Crown="Dome", Cowl="Head",
	Mask="Panel", Faceguard="Panel", Cheek="Panel", Peak="Panel", Jaw="Panel",
	CrownShard="Spire", Horn="Spire", Sweep="Spire", Fin="Spire", Plume="Spire",
	Pauldron="Pauldron", Shoulder="Pauldron", Shell="Pauldron", LowerGuard="Pauldron",
	Boot="Shin", RoyalGreave="Shin", Shin="Shin", Sabatons="Shoe", Toe="Shoe",
	Bracer="Sleeve", Vambrace="Sleeve", Sleeve="Sleeve", Cuirass="Head", Breastplate="Head",
	Belt="Belt", Obi="Belt", Girdle="Braid", Cord="Belt", Scarf="Belt", Fold="Belt",
	Knee="CutStone", Seal="CutStone", Setting="CutStone", Buckle="CutStone", Sun="CutStone",
	SealRim="CutStone", Inset="CutStone", Sigil="CutStone", Clasp="Panel", Core="CutStone",
	Cape="Drape", Stream="Drape", Robe="Drape", Tabard="Drape", CourtTrain="Drape", Tail="Drape",
	Pouch="Panel", Closure="Panel", Plate="Panel", Rib="Panel", Tasset="Lamellar", Cloth="Lamellar", Flap="Lamellar",
	Greave="Panel", Field="Panel", Tip="Panel", Point="Panel", Wing="Panel", Kimono="Soft",
}
local function finish(piece)
	if piece.shape then return nil end
	if piece.form then return piece.form end
	local n,s=piece.name,piece.size
	if piece.socket:find("UpperArm") and (n=="Guard" or n=="Mantle") then return "Pauldron" end
	if n=="Mantle" and s.Y>2 then return "Drape" end
	if n=="Mantle" or n=="Sash" then return s.Z>.6 and "Belt" or "Panel" end
	if n=="Guard" then return "Panel" end
	if s.Y<.21 and s.Z>.66 and s.X>.55 then return "Braid" end
	if profiles[n] then return profiles[n] end
	if s.X>.12 and s.Y>.11 and s.Z>.1 then return "Soft" end
	return nil
end

local function mountLayers(rig,pieces)
	for _, piece in pieces do
		local socket = rig[piece.socket]
		local part = addPart(rig, piece.name, Vector3.zero, piece.size, piece.color, finish(piece))
		if piece.material then part.Material = piece.material end
		if piece.shape then part.Shape = piece.shape end
		part.CFrame = socket.CFrame * piece.offset
		mountPiece(socket, part)
	end
end

local function dressClassic(rig, style)
	local presentation = require(RS.Shared.Config).BattlePresentation
	rig:SetAttribute("ClassicStyle", true)
	rig:SetAttribute("StanceYaw", presentation.ClassicStanceYaw)
	rig:SetAttribute("StanceRate", presentation.ClassicStanceRate)
	for _, part in rig:GetChildren() do
		if part:IsA("BasePart") then
			part.Color = style.body[part.Name] or style.default
		end
	end
	local trim = require(script.Parent.HeroTrimData)[rig.Name] or {}
	mountLayers(rig,style.pieces)
	mountLayers(rig,trim)
	-- Мягкая вставка на оси плеча закрывает стык при взмахах рук.
	for _,side in {"Left","Right"} do
		local arm = rig[side.."UpperArm"]
		local pivot = arm[side.."Shoulder"].C1
		local insert = addPart(rig,side.."Gusset", Vector3.zero, V(.66,.65,.68),arm.Color,"Gusset")
		insert.CFrame = arm.CFrame * pivot
		insert.Material = Enum.Material.Leather
		mountPiece(arm, insert)
	end
	return #style.pieces + #trim + 2
end

function ClassicHeroRig.publish(armor, hero)
	hero = hero or "storm_duelist"
	local library = RS:FindFirstChild("ImportedHeroRigs")
	if library and library:FindFirstChild(hero) then return end
	local rig = buildBody(hero)
	if hero == "mahoraga" then rig:SetAttribute("KeepAdaptiveOrbit", true) end
	local templates = RS:FindFirstChild("CombatCoreHeroTemplates")
	local count = if styles[hero] then dressClassic(rig, require(script.Parent[styles[hero]]))
		else mountArmor(rig, armor)
	if hero == "storm_duelist" then
		local equipment = templates and templates:FindFirstChild("storm_equipment")
		if equipment then count += mountArmor(rig, equipment) end
	end
	if hero == "ash_hunter" then
		rig:SetAttribute("BracerEquipped", true)
		local equipment = templates and templates:FindFirstChild("ash_equipment")
		if equipment then
			local mounted = mountArmor(rig, equipment)
			count += mounted
			rig:SetAttribute("BowEquipped", mounted > 0)
			local config = require(RS.Shared.HeroMeshData.ash_equipment)
			if config.bowString then
				rig:SetAttribute("BowStringUpper", config.bowString.upper * 1.18)
				rig:SetAttribute("BowStringLower", config.bowString.lower * 1.18)
				rig:SetAttribute("BowArrowRest", config.bowString.arrowRest * 1.18)
			end
		end
	end
	if count == 0 then
		rig:Destroy()
		return
	end
	-- Gloved fingers follow the existing wrist and do not change R15 joints.
	for _,side in {"Left","Right"} do
		local hand=rig[side.."Hand"]
		local mirror=side=="Left" and -1 or 1
		local shade=hand.Color:Lerp(Color3.fromRGB(28,21,29),.35)
		local settings=require(RS.Shared.Config).CastHands
		local open=settings[hero] ~= nil
		local function grip(name,size,offset,tint,parent,pivot)
			local form=if name:find("Seam") then nil elseif name:find("Knuckle") or name:find("Finger") then "Phalanx" else "Soft"
			if open then form="Palm" end
			local part=addPart(rig,side..name,Vector3.zero,size,tint,form)
			part.CastShadow=false
			part.CFrame=hand.CFrame*offset
			if pivot then
				local joint=Instance.new("Motor6D")
				joint.Part0,joint.Part1=parent or hand,part
				joint.Name=side..name.."Bend"
				local frame=hand.CFrame*pivot
				joint.C0=joint.Part0.CFrame:ToObjectSpace(frame)
				joint.C1=part.CFrame:ToObjectSpace(frame)
				joint.Parent=part
			else
				mountPiece(parent or hand,part)
			end
			return part
		end
		local paired = hero=="storm_duelist" or hero=="soul_reaper"
		local holding = paired or (hero=="ash_hunter" and side=="Left")
		local edge=shade:Lerp(Color3.fromRGB(193,172,147),.32)
		if holding then
			hand.Size=V(.56,.55,.35)
			if paired and side=="Right" and hero=="storm_duelist" then
				grip("StormWrap",V(.19,1.34,.19),CFrame.new(0,-.52,-.27),shade)
				for k=0,6 do
					grip("StormBraid",V(.21,.045,.21),CFrame.new(0,-.17-k*.155,-.27)*CFrame.Angles(0,0,.14),k%3==0 and edge or hand.Color)
				end
				grip("StormSeal",V(.27,.21,.27),CFrame.new(0,-1.19,-.27),edge)
			end
			for i=1,4 do
				local y=(2.5-i)*.132
				local x=mirror*(.193-.012*math.abs(i-2))
				grip("Knuckle"..i,V(.19,.122,.31),CFrame.new(x,y,-.235)*CFrame.Angles(0,mirror*.19,0),shade)
				grip("Finger"..i,V(.32,.12,.145),CFrame.new(mirror*.054,y,-.416)*CFrame.Angles(0,-mirror*.14,0),hand.Color)
				grip("Tip"..i,V(.14,.115,.16),CFrame.new(-mirror*.11,y,-.371)*CFrame.Angles(0,-mirror*.54,0),shade)
				grip("Seam"..i,V(.09,.032,.018),CFrame.new(mirror*.091,y+.022,-.493),edge)
			end
			grip("Thumb",V(.18,.31,.29),CFrame.new(-mirror*.20,.09,-.26)*CFrame.Angles(.29,0,-mirror*.5),hand.Color)
			grip("ThumbTip",V(.18,.14,.15),CFrame.new(-mirror*.131,.094,-.45)*CFrame.Angles(0,.18,mirror*.4),shade)
		else
			for i=1,4 do
				local x=(i-2.5)*.148*mirror
				local y=-.069+.022*math.abs(i-2)
				local base=CFrame.new(x,y,-.245)*CFrame.Angles(open and -.09 or .22,0,open and x*.37 or 0)
				if open then base+=settings.PalmOffset end
				local knuckle=grip("Knuckle"..i,V(.136,.31,.20),base,shade,nil,open and base*CFrame.new(0,.14,0))
				if not open then grip("Seam"..i,V(.106,.038,.025),base*CFrame.new(0,.042,-.103),edge,knuckle) end
				local fold=base*CFrame.new(0,-.149,0)*CFrame.Angles(open and (-.14-.045*i) or -1.38,0,0)
				local finger=grip("Finger"..i,V(.132,.178,.166),fold*CFrame.new(0,-.071,0),hand.Color,knuckle,open and fold)
				grip("Tip"..i,V(.127,.131,.142),fold*CFrame.new(0,-.184,.015)*CFrame.Angles(-.35,0,0),shade,finger)
			end
			local shift=open and settings.ThumbOffset or Vector3.zero
			local base=CFrame.new(-mirror*.269,.056,-.216)*CFrame.Angles(.29,0,-mirror*.5)+shift
			if open then
				base=CFrame.new(-mirror*.283,-.098,.012)*CFrame.Angles(-.32,0,-mirror*.52)
			end
			local thumb=grip("Thumb",V(.18,.31,.23),base,hand.Color,nil,open and base*CFrame.new(0,.14,0))
			grip("ThumbTip",V(.15,.168,.17),open and base*CFrame.new(0,-.196,.03)*CFrame.Angles(-.35,0,mirror*.32) or CFrame.new(-mirror*.184,-.079,-.298)+shift,shade,thumb)
		end
	end
	rig:SetAttribute("ArmorSections", count)
	if not library then
		library = Instance.new("Folder")
		library.Name = "ImportedHeroRigs"
		library.Parent = RS
	end
	rig.Parent = library
end

return ClassicHeroRig
