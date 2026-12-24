local c=Color3.fromRGB
return {
	SealFov=31.5, SealOffset=Vector3.new(.23,.18,4.234), SealFocus=Vector3.new(0,0,.026),
	SealAngle=.3, SealTime=.29, SealLift=.28, SealWait=18,
	SealMap={
		d_play="Journal",d_win="Laurel",d_damage="Flare",d_counter="Guard",
		w_win="Laurel",w_ults="Flare",w_portal="Vessel",m_win="Laurel",m_play="Journal",
		e_max3="Visor",e_win30="Laurel",
	},
	Step=1/30, GateField=37.6, GateOffset=Vector3.new(0,.69,9.52), GateAim=Vector3.new(0,-.055,0),
	Ambient=c(156,174,208), Light=c(254,232,195), Direction=Vector3.new(.42,-.83,-.63),
	Flood=c(203,238,255), GatePeriod=1.19, Shine=.52, Lift=.206,
	Rates={Current=-.18,Rotor=.13,Astrolabe=-.25},
	Pulse={Current=-1.24,Rotor=1.04719755,Astrolabe=-2.0943951},
	Tiers={c(166,198,219),c(115,209,231),c(197,152,240),c(245,198,131)},
}
