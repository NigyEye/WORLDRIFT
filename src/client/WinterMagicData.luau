-- Визуальные размеры даны в единицах сцены, время в секундах.
local rgb = Color3.fromRGB
return {
	Face = rgb(54, 158, 203), Crest = rgb(178, 246, 255),
	Glint = rgb(212, 252, 255), Chain = rgb(114, 204, 241),
	Floor = -3.08, Radius = 2.45, Thickness = .62, Edge = .052, Sheet = .014,
	Knee = .43, Variance = .12, Lean = .19,
	Sides = {rgb(53, 117, 171), rgb(25, 68, 127), rgb(83, 163, 207)},
	Caps = {rgb(94, 186, 218), rgb(47, 119, 191), rgb(150, 223, 251)},
	Opacity = .82, ReducedSpan = .36,
	Drain = {
		Seconds = .85, Segments = 16, Tail = .48, Width = .10, Lift = 1.18, Curl = .53,
		Hand = "RightHand", Delay = .11, Origin = Vector3.new(0, .35, 0),
	},
	Bind = {
		Links = 18, Waves = 1.35, Height = 2.38, Radius = 1.86, Width = .069,
		Depth = .185, Lock = .24, Melt = .27, Floor = -1.72, Spires = 6, HeightGain = 1.68, ToothWidth = .84,
	},
	Ward = {
		Seconds = 1.48, Count = 7, Arc = 2.54, Height = 4.12, Width = 1.02,
		Rise = .31, Stagger = .043, Fade = .53, Fold = .24,
	},
	Court = {
		Count = 12, Width = 1.05, Radius = 3.15, Height = 4.65, Start = .08, Rise = .41,
		Turn = .56, Break = .78, Throw = 2.45, Lift = 1.18, Tilt = .23, Gap = .75,
	},
	Shatter = {Seconds = .74, Count = 7, Width = .78, Height = 3.4, Fade = .51, Spread = 1.06},
}
