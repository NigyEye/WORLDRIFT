local rgb=Color3.fromRGB
return {
	Eye=Vector3.new(0,44.2,-61), Pitch=math.rad(-3),
	-- Index in the shared atlas, distance, screen tangent X/Y, width,
	-- rotation, alpha, tint, local speed.
	Nebulae={
		{1,144,-.235,.296,1.12,-.23,.94,rgb(151,180,255),.051},
		{3,68,-.428,-.09,.247,.257,.47,rgb(162,211,255),.098},
	},
	Bands={
		DeepField={.19,.67,.95,.08,.113},
		HalfLight={.26,.78,.9,.13,.159},
		Dew={.325,.85,.82,.127,.234},
		FirstThree={.716,.89,.79,0,0},
		Orrery={.4,.84,.945,.32,.079},
	},
	Far=Vector3.new(0,44.2,-291), Drape=Vector3.new(1600,1720,.1),
	Zenith=rgb(32,32,62), Void=rgb(1,2,4), Starlight=2.12,
	Stir=1/25,
	Flight={Rays=52,Seed=4306,Begin=.29,Full=.57,EndAt=.89,Length=10,Power=.69,
		Cold=rgb(153,196,255),Warm=rgb(206,161,239),Width=.032},
}
