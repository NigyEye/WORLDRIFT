-- Fixed proportions of the authored tree. UI references logical pixels.
local rgb=Color3.fromRGB
return {
	Depth=12, BackgroundDepth=12.92, Width=12.4, Height=6.5,
	Frame=1/60, Approach=1.38, Speed=15.4, Reveal=.46, Stagger=.043,
	InspectTime=.45, ExitTime=.34, HoverLift=.054, Sway=.044, Drift=.043,
	MaxBoughWidth=2.14, Narrow=1.025, SideMargin=.054,
	Header=85, Footer=75, MinHeader=54, MinFooter=54,
	HitMin=44, HitMax=139, FocusSize=286,
	BarkDepth=.235, ReachDepth=.43, KeyRange=12, KeyBrightness=1.85,
	PearlLight=rgb(255,215,179), SkyLight=rgb(166,208,255),
	Branches=rgb(224,228,248), Locked=rgb(165,176,208), Sealed=rgb(100,111,135),
	Bright=rgb(212,222,238), Chosen=rgb(232,211,148),
	Dusk=rgb(151,168,204), Silver=rgb(224,233,249), Gold=rgb(253,210,149), 
	Mist=rgb(178,212,237), Ink=rgb(4,4,14), Ready=rgb(140,225,222),
	Names={"I","II","III","IV","V","VI"},
	-- Prioritise named passives over a generic stat engraving.
	Marks={
		ChancePerStack="Wheel",DecayTime="Memory",CounterMult="Counter",MaxChance="Awaken",
		AstralDrain="Astral",SpiritFortitude="Stronghold",SpiritShield="Guard",SpiritPhysTaken="Skin",
	},
	Legends={"↑","◇","ϟ","✧","◊","✧","⌛","╱","◎","ϟ","♛","♢"},
}
