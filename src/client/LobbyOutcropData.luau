-- Authored outcrop groups from the night study's SceneTransferManifest.
-- Template index, x, z, Blender scale, yaw, pitch and oriented height.
-- The nearest group is shifted 9 studs east to fit the in-game camera.
-- The distant core has extra burial to connect it to its neighbouring rocks.
return {
	ProbeRadiusFraction = 0.19,
	BuriedFraction = 0.31,
	{
		{1, -90, -84, 11, 117.384, 52.271, 39.5},
		{2, -102, -89, 7.15, -86.650, 26.584, 18.5},
		{3, -82, -75, 5.28, 72.434, -14.863, 8.4},
		{4, -77, -93, 6.60, 87.554, -4.474, 12.7},
	},
	{
		{3, -104, -154, 14, 31.041, 35.781, 29.5},
		{4, -116, -159, 9.10, 141.298, 4.255, 17.4},
		{5, -96, -145, 6.72, -50.583, -1.798, 8.8},
		{6, -91, -163, 8.40, 138.204, -13.107, 15.5},
	},
	{
		{5, -143, -207, 12, -82.928, 52.762, 37.4, 0.47},
		{6, -155, -212, 7.80, 33.511, -11.744, 13.9},
		{1, -135, -198, 5.76, 125.463, 8.415, 11.3},
		{2, -130, -216, 7.20, 157.784, -0.201, 9.1},
	},
	NativeWidth = {3.390355, 3.27339, 2.106707, 2.13084, 2.994395, 2.758553},
}
