-- Faceted frazil in dark glass. Dimensions in the projection are screen pixels.
local rgb=Color3.fromRGB
return {
	Step=1/25, Distance=94, MinHeight=24, MaxHeight=114, FullSpan=35, Spacing=17, MaxSchools=20, PerSchool=25,
	Light=rgb(233,243,255), Ambient=rgb(161,189,222), LightDirection=Vector3.new(-.38,-.72,-.74),
	Opacity=.86, Hover=.12, Wake=3.1, Release=5.8, Drag=.64,
	-- Reflected light, depth colour, habit, angular velocity and eddy count.
	Families={
		undead_king={rgb(178,233,255),rgb(104,165,233),1.18,.53,2},
		iron_warden={rgb(237,222,184),rgb(108,158,192),.86,.42,3},
		lotus_healer={rgb(165,252,239),rgb(255,179,207),.92,.56,4},
		mahoraga={rgb(255,238,199),rgb(184,189,208),1.06,.62,5},
		storm_duelist={rgb(177,239,254),rgb(117,146,238),1.19,.96,4},
		soul_reaper={rgb(196,252,229),rgb(98,189,178),1.16,.5,3},
		void_binder={rgb(224,195,255),rgb(134,117,215),.94,-.68,5},
		pale_wanderer={rgb(233,219,218),rgb(228,105,126),1.05,-.38,4},
		ash_hunter={rgb(255,214,178),rgb(218,128,95),1.10,.75,3},
	},
}
