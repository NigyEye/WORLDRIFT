return {
	Seed = 5729,
	Understory = {
		Types = {"CrownFern", "OakFern", "SplitLeaf", "RockLily"},
		Tints = {
			Color3.fromRGB(228,237,221), Color3.fromRGB(243,229,201), Color3.fromRGB(209,224,227),
		},
	},
	Forest = {
		Timeout = 20,
		Reflection = .062,
		Foliage = {Sedge = true, Fescue = true, Bracken = true, Meadow = true},
		Units = 500,
		Glade = {
			Center = Vector3.new(-23,0,4),
			Radius = Vector3.new(35,1,25),
			Dry = Color3.fromRGB(105,90,58),
			Moss = Color3.fromRGB(100,115,53),
			Scale = .18, Blend = .74, Falloff = 2,
		},
		GrassTone = Color3.fromRGB(178,192,185),
		DryTone = Color3.fromRGB(157,171,161),
		Dry = {Litter = true, Drift = true, Oak = true},
		Normal = Vector3.new(0,1,0),
		Layers = {
			Earth = Enum.Material.Ground, Pools = Enum.Material.SmoothPlastic,
			Schist = Enum.Material.Rock, Branches = Enum.Material.Wood,
			Litter = Enum.Material.SmoothPlastic, Drift = Enum.Material.SmoothPlastic,
			Sedge = Enum.Material.SmoothPlastic, Fescue = Enum.Material.SmoothPlastic,
			Bracken = Enum.Material.SmoothPlastic, Meadow = Enum.Material.SmoothPlastic,
			Humus = Enum.Material.Ground, Oak = Enum.Material.SmoothPlastic,
		},
	},
	Pebble = {
		Seed = 207, Sides = 11, Roughness = .105, Twist = .18,
		Rings = {{-.8,.57},{-.38,.92},{.12,1},{.61,.84},{.9,.46}},
	},
	Trail = {
		{-3,-5},{-4.9,-4},{-6.7,-2.7},{-8.3,-1.2},{-10.2,.1},{-12.4,1.3},
		{-14.6,2.1},{-17,2.8},{-19.2,3.8},{-21,5.1},{-22.8,6.6},
		{-24.3,8.5},{-25.7,10.6},{-26.8,12.7},{-28.3,15},
	},
	-- x, z, радиус, количество цветущих стеблей, оттенок
	Beds = {
		{-34,2,4,24,1},{-28,-5,3.8,20,2},{-25,1,3.2,16,3},
		{-20,-4,2.5,12,1},{-15,-7,3,14,2},{-13,8,4,28,1},
		{-7,5,2.4,12,3},{-4,9,3.8,19,2},{-35,12,4,23,3},
	},
	Rocks = {{-32,3,4.4,2.6},{-35,4,2.7,1.5},{-29,-5,3,1.5},{-11,7,4.8,2.2},{-8,8,2.7,1.8},{-16,-8,2.9,1.5}},
	Palette = {Color3.fromRGB(255,168,198),Color3.fromRGB(197,171,255),Color3.fromRGB(255,231,173)},
	Stem = Color3.fromRGB(90,135,58), Leaf = Color3.fromRGB(156,186,79),
	Heart = Color3.fromRGB(255,189,62),
	Depth = .62, Width = 4.5, Stride = 2.28, Height = 1.77, Radius = .295,
}
