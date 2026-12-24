-- Миниатюры общие для магазина и быстрых покупок. Координаты в сетке 32 × 32.
local ItemIcons = {}
local tones = {
	Blade = "EAD1FA", Crystal = "66DAFF", BloodVial = "FF567A", Bandage = "FFE1AB",
	Plate = "89BBEC", Gem = "B281FF", Gloves = "F6A66C", Charm = "FFCC68",
	VampireFang = "FF6B91", EtherBlade = "5CE1EE", Splitter = "FF8E4F", SealBreaker = "D384FF",
	CounterSeal = "FFCF7C", AstralCloak = "B8A0FF", ThornedPlate = "FA909F", LifePearl = "8DEDB1",
	SpiritBanner = "5DD7C6",
}

function ItemIcons.mount(parent, id, size, position)
	local tint = Color3.fromHex(tones[id] or "FBB3CD")
	local ink = Color3.fromRGB(21, 17, 35)
	local shade = tint:Lerp(ink, .5)
	local light = tint:Lerp(Color3.new(1,1,1), .66)
	local back = Instance.new("Frame")
	back.Name = id .. "Icon"
	back.BackgroundColor3 = tint:Lerp(ink,.72)
	back.BorderSizePixel = 0
	back.Size = UDim2.fromOffset(size,size)
	back.Position = position or UDim2.new()
	back.ZIndex = parent.ZIndex + 1
	back.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(.24,0)
	corner.Parent = back
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.new(1,1,1),Color3.new(.42,.42,.55))
	gradient.Rotation = 65
	gradient.Parent = back
	local function mark(x,y,w,h,angle,color,radius)
		local part = Instance.new("Frame")
		part.AnchorPoint = Vector2.new(.5,.5)
		part.Size = UDim2.fromScale(w/32,h/32)
		part.Position = UDim2.fromScale(x/32,y/32)
		part.BackgroundColor3 = color or tint
		part.BorderSizePixel = 0
		part.Rotation = angle or 0
		part.ZIndex = back.ZIndex + 1
		part.Parent = back
		if radius then
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(radius,0)
			round.Parent = part
		end
	end
	local function dot(x,y,d,color)
		mark(x,y,d,d,0,color,.5)
	end
	if id == "Blade" then
		mark(9,23,3,10,45,shade)
		mark(18,14,5,16,45)
		mark(24,8,5,5,0,light)
		mark(12,20,13,3,45,light,.4)
	elseif id == "Crystal" then
		mark(11,19,6,12,-30,shade)
		mark(22,18,5,13,30,light)
		mark(16,16,9,19,8)
		mark(17,7,6,6,53)
		mark(14,14,2,12,8,light)
	elseif id == "BloodVial" then
		dot(15,19,17,light)
		dot(15,19,14,tint)
		mark(17,11,7,8,15)
		mark(18,7,10,4,15,light,.25)
		dot(12,17,4,light)
	elseif id == "Bandage" then
		mark(16,16,9,26,45,shade,.5)
		mark(16,16,9,26,-45,tint,.5)
		mark(16,16,8,8,45,light)
		for _,x in {10,22} do dot(x,x,2,shade) end
	elseif id == "Plate" or id == "ThornedPlate" then
		if id == "ThornedPlate" then
			for _,s in {-1,1} do
				mark(16+9*s,10,3,11,30*s,light)
				mark(16+9*s,17,3,10,55*s,light)
			end
		end
		mark(16,18,13,13,45,shade)
		mark(16,13,17,13,0,tint,.2)
		mark(16,15,3,16,0,light)
		mark(16,13,7,7,45,shade)
		dot(16,13,4,light)
	elseif id == "Gem" then
		mark(16,16,17,17,45,tint,.18)
		mark(16,16,12,12,45,shade,.2)
		dot(16,16,8,tint)
		dot(14,14,4,light)
	elseif id == "Gloves" then
		mark(16,17,14,13,0,tint,.35)
		for i=0,3 do mark(10+i*4,11,3,13-math.abs(i-1)*2,0,light,.5) end
		mark(8,17,5,11,-38,tint,.5)
		mark(16,24,14,5,0,shade,.23)
		dot(16,24,3,light)
	elseif id == "Charm" then
		for _,s in {-1,1} do mark(16+s*5,11,2,16,38*s,light) end
		dot(16,19,15,tint)
		dot(16,19,11,shade)
		mark(16,19,6,6,45,light)
	elseif id == "VampireFang" then
		mark(15,10,17,8,15,tint,.36)
		for _,x in {10,20} do
			mark(x,16,5,10,13,light)
			mark(x-2,21,3,7,29,tint,.4)
		end
		dot(23,25,4,tint)
	elseif id == "EtherBlade" or id == "Splitter" then
		for _,s in {-1,1} do
			mark(16+s*4,15,4,18,id == "Splitter" and 23*s or 32,s == 1 and light or tint,.3)
		end
		mark(16,22,12,3,0,shade)
		mark(16,23,6,6,45,tint)
	elseif id == "CounterSeal" or id == "SealBreaker" then
		dot(16,16,22,tint)
		dot(16,16,17,ink)
		mark(16,16,10,10,45,shade)
		if id == "SealBreaker" then
			mark(16,16,6,29,30,ink)
			mark(16,16,2,29,30,light)
		else
			mark(16,16,5,5,45,light)
			for _,x in {6,26} do dot(x,16,5,light) end
		end
	elseif id == "AstralCloak" then
		dot(16,12,15,tint)
		for _,s in {-1,1} do mark(16+s*6,20,7,13,19*s,tint,.2) end
		dot(16,13,10,ink)
		mark(16,17,5,5,45,light)
	elseif id == "LifePearl" then
		for _,s in {-1,1} do mark(16+s*6,22,6,14,52*s,shade,.5) end
		dot(16,13,16,tint)
		dot(14,11,7,light)
	elseif id == "SpiritBanner" then
		mark(9,16,3,24,0,light)
		mark(17,12,15,11,0,tint)
		mark(20,18,10,6,0,shade)
		mark(16,12,6,6,45,light)
	else
		mark(16,16,14,14,45,tint)
	end
	return back
end

return ItemIcons
