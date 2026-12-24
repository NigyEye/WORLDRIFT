-- Physical ranges in studs for the author's 102 stud cherry.
return {
	Rain={
		Source=71327, MaxBeads=84, Radius=Vector2.new(.162,.314),
		Grow=.56, Break=.68, Life=Vector2.new(1.86,4.35), Gravity=78, WindSlip=.44,
		RadiusAtTip=.61, MoistureRise=1.65, MoistureFall=.82,
		MaximumReach=5.8, StationaryTransparency=.185, Droop=math.rad(5.2),
		SoftTip=math.rad(9.2), WindFlex=.0098, WindLag=2.3, Lift=math.rad(1.19),
		Near=54, Far=141, PoolDistance=2.1, VisibleFloor=5,
		Water=Color3.fromRGB(189,222,239), WetBark=Color3.fromRGB(176,179,187),
		BloodBark=Color3.fromRGB(230,107,119), NightBark=Color3.fromRGB(243,239,244),
		WetBloom=Color3.fromRGB(215,217,225), Shadow=Color3.fromRGB(154,22,42),
		Poppy=Color3.fromRGB(255,60,67), Runoff=Color3.fromRGB(194,47,63),
	},
	Print={Radius=.43,Concavity=.049,Strength=1.038,TipTone=1.12},
	-- Two shoulders, a folded notch and a valley between adjacent petals.
	-- Entry 1 is the transverse spread, entry 2 the extension, then the
	-- height of the curl and a relative reflectance.
	Lobes={
		{-.42,.405,-.004,.70},{-.32,.828,.055,.92},{-.185,1.016,.093,1.04},
		{.005,.914,.025,1},{.201,1.02,.087,1.10},{.311,.796,.064,.96},
	},
}
