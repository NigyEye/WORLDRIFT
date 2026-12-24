-- Timings are local to the journey. At the relay both anchors give the
-- same camera in the root gallery. Space changes behind the closed bud.
local c, v, cf, rot = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
return {
	World={
		In=3.72, Out=3.15, Shade=c(4,4,10),
		Entry=cf(0,.27,-9.45), Exit=cf(0,5.35,32.5)*rot(-.027,0,0),
		StaticMouthWidth=.84,
		Lamp=c(255,176,112), Rim=c(180,140,210), Sap=c(239,169,101), Skin=c(230,197,196),
		-- The path bends over the outer bank and down the nine steps.
		Lead={
			{.105,v(-4.13,18.55,92.88),-8.06,15,-.91},
			{.214,v(-9.8,6.1,59),-6.46,-1.46,-1.7},
			{.302,v(-4.84,1.11,31),-2.37,-7.41,-1.34},
			{.389,v(-.58,.054,14.58),-.62,-3.43,1.08},
		},
	},
	Star={
		In=3.41, Out=2.91, Shade=c(2,7,14),
		Entry=cf(0,-15.52,-22.3)*rot(math.rad(-66),0,0),
		Exit=cf(-.88,11.31,32.55)*rot(-.34,-.069,0),
		Lamp=c(98,173,255), Rim=c(141,110,249), Sap=c(74,169,251), Skin=c(110,153,221),
		-- In the hall frame so the eye can pass freely between the stands.
		Lead={
			{.104,v(-1.41,7.44,9),-9.5,-4,.56},
			{.215,v(-3.53,7.67,-1.66),-19.56,-8,-1.99},
			{.293,v(-2.15,5.64,-9.6),-39,-8,-2.39},
			{.371,v(-.63,1.38,-15.13),-60,-3,1.22},
		},
	},
	Crown={In=3.64,Out=2.97,Shade=c(4,6,16),Surge=19,Bank=.019,Start=.32,Peak=.545,Finish=.82,Edge=.33},
	Forge={
		In=2.91, Out=2.51, Shade=c(10,6,9),
		Entry=cf(23.4,4.83,6.46)*rot(0,-1.354,0),
		Exit=cf(-6.48,5.08,32.61)*rot(-.044,-.291,0),
		Lamp=c(254,159,74), Rim=c(255,95,30), Sap=c(253,125,37), Skin=c(213,176,149),
		Lead={
			{.126,v(1.39,5.47,13.43),-4.1,-21,-1.23},
			{.226,v(4.09,5.25,11.28),-.8,-49,-2.0},
			{.334,v(9.84,4.53,9.52),1.7,-73,-.6},
		},
	},
	-- Aperture coordinates follow the same curve whether entering or leaving.
	Approach={
		{.447,v(.247,.043,8.52),-.77,1.74,.65},
		{.5,v(.093,-.061,5.82),.57,.96,.04},
		{.561,v(-.05,-.09,4.47),.87,-.2,-.81},
		{.618,v(-.16,.038,2.47),.93,-.7,-1.05},
		{.703,v(-.234,.163,-3.15),-.63,-.9,.26},
		{.802,v(.19,.084,-10.65),-1.6,.68,1.37},
	},
	Relay=.5, Open=.502, Duration=.118, Delay={0,.009,.004,.015,0,.011},
	Heel=4.15, Sweep=math.rad(-79), Fov=51, Focus=5.1,
	EmberHinge=3.47, IronSwing=math.rad(-91), IceTwist=math.rad(39),
	Split=v(2.85,1.23,-.75), IceSpread=.118, ForgeSpread=.131,
	Flash=.556, Breath=.087, InnerStart=.332, InnerEnd=.851,
	Point={
		{v(.97,1.14,3.24),6.2,1.42},
		{v(-1.62,-.34,6.8),6.51,.94},
		{v(.51,.68,-3.76),9.2,1.11},
		{v(-1.23,.86,-8.13),6.73,.79},
		{v(.45,1.74,10.71),7.19,.67},
	},
	Still=.47, Cover=.386, Black=.068, MaxFrame=.076, StopTime=.112,
	HallFocus=15,StarFocus=14,StarFov=47,RootFov=48,WideFov=68,
	InspectTime=8,ScaleTime=9,StepAway=.26,ReapAfter=6,
	Lichen=.37, CrownPower=.34,
}
