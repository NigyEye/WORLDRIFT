local v,c=Vector3.new,Color3.fromRGB
return {
	Eye=v(0,4.2,13.42), Look=v(2.48,-1.97,0), Foot=v(0,-4.2,0),
	-- Light originates just inside each of the crystal seams, with one weak
	-- bounce from the wet lip so the hood and eyes retain their modelling.
	Sources={
		{"WestPrism",v(-4.16,-2.32,-.37),c(112,185,217),2.59,9.7,true},
		{"EastPrism",v(3.97,-2.1,-.28),c(139,166,224),2.35,9.6,true},
		{"BackPrism",v(-4.75,.71,-10.51),c(105,144,177),2.77,14.2},
		{"FaceBounce",v(-.54,1.52,3.54),c(205,219,230),.91,9.3},
		{"SpillBounce",v(-1.64,-3.96,3.89),c(107,183,203),.93,4.1},
		{"PoolBounce",v(3.39,-4.18,2.99),c(120,165,199),.71,3.63},
		{"Moonshaft",v(-1.26,3.01,-5.7),c(134,177,196),1.2,15},
		{"FaultPrism",v(8.81,-3.9,-21.4),c(113,164,203),2.53,18},
	},
	Finish={Crystal=c(250,248,255),Chips=c(241,245,249),Facet=c(219,232,241)},
	WaterTile=4.82, SheetTile=2.49, Gloss=88,
	Current=Vector2.new(1.63,16.9), Riffle=Vector2.new(-4.45,8.29),
	Rill={
		Seed=4598,Frame=1/40,Crests=3,Beads=10,Width={.337,.18,.23},Small=.021,Large=.052,
		Radius=1.24,RingPeriod=.94,Strength=.57,Drift=.14,Stretch=4.9,
	},
	Interval=.052, Quiver=.018, Shimmer=.095, WaterFade=.29, Fresnel=.085,
	CrystalBreathe=.041, CrystalLight=.087,
}
