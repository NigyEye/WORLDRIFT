-- Shared motion, ink colours and individual signatures under the glass.
local rgb=Color3.fromRGB
return {
	LeafCount=13, SmallLeaves=7, MinLeaf=.102, MaxLeaf=.193,
	Step=1/35, Near=24, Push=11, Rise=13, Settle=5.1, Shear=7.5, Drift=.095,
	WetRed=rgb(54,4,15),NearBlack=rgb(5,6,12), White=Color3.new(1,1,1),
	MenuMap={heroes="Grove",portal="Portal",resonance="Crown",quests="Vellum"},
	Meadow={Sakura=2,Grove=6,Blood=26,Crown=4,Portal=5,Vellum=7,Frost=2,Ore=4,Surf=3,Dragon=6},
	Themes={
		Portal={name="StarWell",cell=16,glow=.85},
		Vellum={name="GiltLeaf",cell=4,glow=.73},
		Dragon={name="CinderShard",cell=12,glow=.72},
		Sakura={wash=rgb(171,96,129),second=rgb(214,157,174),cell=0,name="Sakura",glow=.86},
		Blood={wash=rgb(159,7,30),second=rgb(122,8,21),cell=8,name="Sanguine",glow=.99,rail=26},
		Grove={wash=rgb(100,115,91),second=rgb(187,157,84),cell=4,name="Willow",glow=.86,rail=24},
		Crown={wash=rgb(90,91,179),second=rgb(137,170,219),cell=16,name="Asterism",glow=.83},
		Frost={wash=rgb(77,148,205),second=rgb(119,193,245),cell=12,name="Sliver",glow=.74},
		Ore={wash=rgb(63,102,127),second=rgb(102,147,168),cell=12,name="Geode",glow=.79},
		Ash={wash=rgb(109,117,127),second=rgb(132,110,101),name="CharredFlake",glow=.78},
		Surf={wash=rgb(87,146,153),second=rgb(99,131,144),name="Plankton",glow=.47},
	},
	Heroes={
		ash_hunter="Dragon",storm_duelist="Crown",lotus_healer="Sakura",iron_warden="Ore",
		mahoraga="Crown",void_binder="Crown",undead_king="Frost",soul_reaper="Grove",pale_wanderer="Blood",
	},
}
