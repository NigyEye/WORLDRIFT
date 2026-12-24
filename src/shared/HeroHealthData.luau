-- Глубина эмали, основной цвет, блик и материал торцевого знака.
local function palette(shape, shade, body, light, trim, cuts)
	return {shape=shape, shade=Color3.fromHex(shade), body=Color3.fromHex(body),
		light=Color3.fromHex(light), trim=Color3.fromHex(trim), cuts=cuts}
end

return {
	Ink=Color3.fromHex("090d15"), Empty=Color3.fromHex("242735"),
	Width=136, Height=36, BarHeight=8, LiftInHeadHeights=1.32, Clearance=10,
	CompactWidth=68, CompactHeight=19, CompactBar=5, CompactClearance=5,
	PairWidth=96, PairCompactWidth=56, PairGap=6, PairNameSize=10,
	TitleHeight=18, TitleSize=12, Margin=13, BarOffset=2, BarWidthScale=.94, MinBarWidth=32,
	PlateOrder=-3, MinDistance=1, MaxDistance=185,
	Cards={
		Width=258, OwnHeight=138, Height=73, Portrait=44, PortraitMin=226,
		LifeY=26, LifeHeight=9, ManaY=41, ManaHeight=6, ValueWidth=84, CompactDigits=65,
		SkillY=71, SkillHeight=34, UltY=109, UltHeight=23,
		Top=50, Bottom=12, Gap=7,
	},
	Guard={
		Sky=Color3.fromHex("8ed8eb"), Empty=Color3.fromHex("444752"),
		Broken=Color3.fromHex("e99773"), Strain=Color3.fromHex("edc787"),
		PipSize=8, SmallPip=5, Gap=5, MobileWidth=38,
		FlashTime=.17, CrumbleTime=.35, PoseLength=.36, FlashMaxAge=.28,
	},
	CompactBelow=940, SmallHeight=700, LowHealth=.24,
	HitTime=.38, HitColor=Color3.fromHex("ca6448"),
	Skins={
		mahoraga=palette("Wheel","565965","d7d8db","fffdf2","efece2",8),
		undead_king=palette("Frost","22538b","63bce0","ddfcff","a4e7ff",5),
		ash_hunter=palette("Cinder","882c1e","ec7235","ffdb88","ffac5c",5),
		iron_warden=palette("Bastion","694029","bf884d","ffe2a2","d3ad79",6),
		lotus_healer=palette("Lotus","146053","5ac39f","e1ffdc","ffbcca",4),
		storm_duelist=palette("Storm","24546b","55cad4","e2fbf4","8eeee4",6),
		void_binder=palette("Eclipse","412279","9c79e9","eee0ff","caabff",4),
		soul_reaper=palette("Fang","433064","a25cac","ffd6fb","cf94ea",5),
		pale_wanderer=palette("Moon","782345","d34e72","ffe1d3","ecb9aa",4),
	},
}
