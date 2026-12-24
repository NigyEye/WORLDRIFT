-- Local camera-space coordinates. The hall is separate from arena and valley lighting.
local v,rgb=Vector3.new,Color3.fromRGB
return {
	Origin=v(0,400,1650), FrameRate=60,
	LoadFloor=.38,LoadLimit=5,Dolly=1.18,Return=.83,
	Sign={Depth=10.4,Pivot=1.42,Pitch=.027,Roll=.008,Frequency=1.42,Glow=.96,Light=1.96,Follow=10},
	Ash={Count=8,Small=4,Ink=rgb(30,36,45),Soot=rgb(37,41,48),
		Glass=rgb(54,63,70),Black=rgb(3,5,8),Stone=rgb(98,107,114),Coal=rgb(97,85,81),
		Dust=rgb(184,174,157),Cool=rgb(151,168,184),Umber=rgb(179,113,67),
		Density={.81,.42,.29,.8,.58},Rate=24,Speed=.091},
	Main={v(0,4.35,14.4),v(0,3.04,0),39},
	Master={v(-1.85,3.87,8.52),v(1.47,2.95,.23),39},
	Blades={v(-4.81,3.25,7.37),v(-4.54,2.34,0),41},
	Plate={v(4.09,3.3,7.45),v(7.06,2.33,0),41},
	Mining={v(4.1,2.95,6.1),v(2.94,1.96,.28),42},
	Smelting={v(4.1,2.95,6.1),v(2.94,1.96,.28),42},
	Gallery={Origin=v(104,400,1650),Hearth=v(53,400,1650),Tools={"d1b592","e4f1ff","74dafa","bb96ff"},Chips=14,Rest=v(1.22,2.44,1.58),Grip=.24,Raised=.21,Arc=.58,Hover=1.69,Follow=19,Contact=.39,Pour=1.65,Fade=.26},
	Blink={Pause={2.6,6.1},Close=.064,Hold=.043,Open=.134,Travel=v(0,-.106,.02)},
	RestHand=v(-1.78,3,.48),RestChin=v(0,3.8,-.4),RestChest=v(0,1.67,-.71),
	Contact=v(-.264,2.12,1.24),Coals=v(2.16,1.59,.13),
	-- The head's bottom face sits 0.023 stud above the workpiece at rest.
	ImpactTilt=-.015,LiftAngle=.88,
	Swing=.98,Quiet=1.18,Rest={1.7,3.43},Strokes={2,4},
	Flash=3.65,FlashDecay=18,ForgeColor=rgb(255,123,54),Heat=rgb(255,154,69),
	Fill=rgb(153,187,209),BeamColor=rgb(154,188,198),PlateLight=rgb(177,208,235),
	ShadowAmbient=rgb(17,21,28),Exposure=-.58,Clock=22.3,
	Accent={Gain=.52,Rate=8},
	Embers=23,Flecks=12,Floaters=9,
	Audio={
		-- Free Creator Store effects by Pro Sound Effects, referenced without copies.
		Rings={9113133597,9125362690},Finish=9113132828,Coals=9112780462,
		Falloff={[0]=1,[8]=.92,[15]=.72,[36]=.46,[70]=0},
		Impact=.79,Crackle=.23,Decay=1.42,Wet=-16,Gain=1.13,
	},
}

