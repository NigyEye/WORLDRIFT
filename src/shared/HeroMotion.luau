-- Poses are shoulder, offhand and head rotations in degrees, followed by torso twist.
local V = Vector3.new
local Config = require(script.Parent:WaitForChild("Config"))
local Timing = Config.AttackTiming
local Reaction = Config.BattlePresentation.HitReaction
local poses = {
	draw = {V(68,20,-19), V(61,-26,24), V(-6,19,0), 18},
	loose = {V(82,6,-9), V(34,-38,44), V(3,10,0), 8},
	volley = {V(118,14,-12), V(88,-18,29), V(-24,10,0), 12},
	stab = {V(90,-12,7), V(5,18,-27), V(-4,-10,2), -18},
	coil = {V(10,38,42), V(27,-8,-18), V(6,15,0), 26},
	slash = {V(69,-52,-40), V(14,18,-29), V(2,-22,0), -35},
	high = {V(148,12,7), V(32,-18,-16), V(-14,5,-3), 16},
	guard = {V(39,31,-18), V(69,-19,23), V(11,-8,0), -12},
	channel = {V(50,10,23), V(66,-6,-24), V(-13,0,0), 0},
	bloom = {V(79,11,44), V(100,-14,-36), V(-20,-6,0), 4},
	gather = {V(63,16,-22), V(62,-15,23), V(15,-8,0), -8},
	reap = {V(87,-36,-66), V(30,18,-22), V(4,-22,0), -32},
	pierce = {V(95,-15,-3), V(80,25,-22), V(0,-5,0), -18},
	shroud = {V(41,21,-43), V(35,-20,38), V(19,13,0), 20},
	-- Overlapping rigid guardian sections allow a compact motion around each joint.
	guardianCoil = {V(9,9,6), V(13,-4,-4), V(3,7,0), 7},
	guardianStrike = {V(26,-6,2), V(18,6,-3), V(0,-5,0), -8},
	guardianGather = {V(13,6,-3), V(16,-8,3), V(6,0,0), -4},
	guardianBrace = {V(18,7,-4), V(23,-8,5), V(4,-5,0), -6},
	guardianSweep = {V(27,-10,-6), V(10,4,-5), V(1,-10,0), -10},
	guardianRise = {V(24,4,2), V(21,-3,-2), V(-8,5,-2), 7},
}
-- Each sequence moves from anticipation to contact, then recovers to rest.
local profiles = {
	ash_hunter = {"draw loose","gather draw","draw volley","volley loose","coil guard"},
	pale_wanderer = {"coil stab","shroud pierce","coil shroud","shroud slash","coil guard"},
	storm_duelist = {"coil slash","coil high","high slash","high reap","slash guard"},
	soul_reaper = {"high reap","gather stab","reap gather","channel reap","coil guard"},
	lotus_healer = {"gather channel","gather bloom","channel bloom","gather bloom","coil guard"},
	undead_king = {"high stab","gather pierce","channel slash","shroud bloom","guard gather"},
	void_binder = {"gather pierce","channel gather","pierce gather","bloom shroud","gather guard"},
	mahoraga = {"guardianCoil guardianStrike","guardianGather guardianBrace","guardianBrace guardianSweep","guardianRise guardianStrike","guardianCoil guardianBrace"},
}
local slots = {Attack=1, Skill1=2, Skill2=3, Cutscene=4, BlockPressed=5}

-- Iron Warden uses rigid armor sections. Keep shoulders and props together,
-- animate the torso above planted feet, and give the hammer its own arcs.
local rest = {V(0,0,0), V(0,0,0), V(0,0,0), 0, 0, 0, 0, 0}
local function bodyPose(right, left, head, yaw, pitch, drop, roll)
	return {right, left, head, yaw, 0, 0, pitch, drop, roll or 0}
end
-- Guardian wings use local spread, depth and roll. The wheel has its own pitch.
local function guardianPose(right, left, yaw, pitch, drop, wings, wheel)
	local pose = bodyPose(right, left, V(-pitch * .5, -yaw * .45, 0), yaw, pitch, drop)
	pose[10], pose[11] = wings, wheel
	return pose
end
local guardianAttacks = {}
for _, school in { "Magical", "Physical", "Spiritual" } do
	local track = {}
	for phaseIndex, phase in Config.GuardianAttackMotion[school] do
		local beats = {}
		for _, beat in phase do
			table.insert(beats, {beat[1], guardianPose(table.unpack(beat, 2))})
		end
		track[phaseIndex] = beats
	end
	table.insert(track[2], {1, rest})
	guardianAttacks[school] = track
end
local guardianShield = guardianPose(V(32,18,-16), V(43,-17,13), 0,-4,.12, V(-.42,-.75,-19), 24)
local guardianOpen = guardianPose(V(37,-16,11), V(39,12,-10), 0,6,-.21, V(.83,-.2,26), -21)
local function wheelPose(pose, expansion, turn)
	local result = table.clone(pose)
	result[12], result[13] = expansion, turn
	return result
end
local guardianLift = guardianPose(V(44,-20,15), V(47,20,-15), 0,9,-.49, V(1.05,-.35,31), -31)
local fullTurn = 2 * math.pi
local guardianBeats = {
	Skill1 = {
		{{.62, guardianPose(V(17,11,-10), V(23,-11,11), 0,2,.07, V(-.28,.2,-8), 11)},
		{1, guardianShield}},
		{{.39, guardianShield}, {1, rest}},
	},
	Cutscene = {
		{{.20, wheelPose(guardianShield, .20, .14)},
		{.49, wheelPose(guardianOpen, 1.15, .81)},
		{.80, wheelPose(guardianLift, 2.50, 2.93)},
		{.94, wheelPose(guardianOpen, 2.50, 4.65)},
		{1, wheelPose(guardianShield, 1.98, fullTurn)}},
		{{.45, wheelPose(guardianShield, .58, fullTurn)}, {1, wheelPose(rest, 0, fullTurn)}},
	},
}
local guardianCounters = {
	Magical = {
		{{.48, guardianShield}, {1, guardianPose(V(27,-9,-5), V(12,9,9), -6,-3,.03, V(.43,-1.2,11), 33)}},
		{{.34, guardianPose(V(18,-7,4), V(12,6,6), -4,1,.04, V(.26,-.5,9), 15)}, {1, rest}},
	},
	Physical = {
		{{.48, guardianPose(V(7,19,21), V(33,-14,7), 13,6,.16, V(-.4,.4,-14), 14)},
		{1, guardianPose(V(44,-22,-12), V(12,4,10), -19,-13,.24, V(.38,.47,17), -12)}},
		{{.34, guardianPose(V(30,-14,-8), V(12,4,6), -13,-7,.16, V(.19,.28,10), -8)}, {1, rest}},
	},
	Spiritual = {
		{{.48, guardianPose(V(19,15,-9), V(22,-12,9), 4,3,-.08, V(-.18,-.22,-7), 18)},
		{1, guardianPose(V(29,-12,14), V(45,17,-12), 7,7,-.22, V(.88,-.25,28), -32)}},
		{{.43, guardianOpen}, {1, rest}},
	},
}
local wardenAttackContact = bodyPose(V(58,-18,-21), V(20,-9,16), V(-5,9,2), -19, -8, .19)
local wardenShield = bodyPose(V(10,18,-16), V(48,-23,14), V(7,11,0), 14, -5, .15)
local wardenGroundContact = bodyPose(V(4,-7,11), V(22,-12,9), V(9,8,2), -12, -16, .49, -18)
-- The first beat group ends at gameplay impact. The second is recovery.
local warden = {
	Attack = {
		{{.30, bodyPose(V(-25,13,22), V(27,-9,11), V(3,-7,-4), 12, 8, .16)},
		{.72, bodyPose(V(113,12,23), V(33,-17,13), V(-10,-8,-4), 27, 11, .13)},
		{1, wardenAttackContact}},
		{{.25, bodyPose(V(25,-12,-15), V(19,-4,9), V(-3,12,3), -21, -11, .21)}, {1, rest}},
	},
	Skill1 = {
		{{.55, wardenShield}, {1, bodyPose(V(38,-24,-39), V(53,-15,14), V(8,10,0), 4, -5, .15)}},
		{{.40, wardenShield}, {1, rest}},
	},
	March = {
		{{.55, bodyPose(V(86,7,17), V(14,-6,9), V(-5,-6,0), 12, 5, .06)}, {1, wardenGroundContact}},
		{{.36, bodyPose(V(38,13,27), V(14,-6,7), V(3,4,0), 4, -4, .18)}, {1, rest}},
	},
	Skill2 = {
		{{.58, bodyPose(V(-19,12,23), V(52,11,14), V(-2,-6,0), 23, 5, .19)},
		{1, bodyPose(V(-12,21,26), V(88,-12,8), V(6,7,0), -19, -13, .20)}},
		{{.33, wardenShield}, {1, rest}},
	},
	BlockPressed = {
		{{1, wardenShield}}, {{.61, wardenShield}, {1, rest}},
	},
	Cutscene = {
		{{.20, wardenShield},
		{.48, bodyPose(V(149,14,18), V(27,-13,15), V(-15,-8,-3), 24, 10, .02)},
		{.71, bodyPose(V(153,10,15), V(25,-16,11), V(-13,-6,-2), 26, 13, .02)},
		{.87, bodyPose(V(112,-6,-5), V(24,-14,11), V(-5,-4,0), 13, 3, .11)},
		{1, wardenGroundContact}},
		{{.30, bodyPose(V(22,-9,12), V(25,-12,11), V(12,6,0), -10, -13, .36)}, {1, rest}},
	},
}
local function lotusAirPose(right, left, head, yaw, pitch, lift, rightLeg, leftLeg)
	local pose = bodyPose(right, left, head, yaw, pitch, -lift)
	pose.rightLeg = rightLeg
	pose.leftLeg = leftLeg
	return pose
end

local lotusBloom = {
	{{.24, bodyPose(V(50,12,-27), V(33,-10,21), V(13,0,0), -5, -4, 0)},
	{.37, lotusAirPose(V(60,-8,18), V(64,8,-14), V(-4,0,0), 2, 1, .24, V(-6,2,-1), V(4,-2,2))},
	{.56, lotusAirPose(V(66,-12,28), V(90,9,-25), V(-9,0,0), 6, 3, .48, V(-11,3,-2), V(7,-3,3))},
	{.83, lotusAirPose(V(53,-21,38), V(83,7,-24), V(-10,6,0), 9, 5, .55, V(-9,2,-2), V(9,-3,3))},
	{1, lotusAirPose(V(66,-14,31), V(85,10,-22), V(-5,0,0), 0, 0, .46, V(-6,1,-1), V(5,-1,1))}},
	{{.52, lotusAirPose(V(39,-7,22), V(55,7,-14), V(1,0,0), 0, 1, .21, V(-2,0,0), V(2,0,0))},
	{1, rest}},
}
local lotusWard = {
	{{.64, bodyPose(V(49,16,-24), V(33,-14,22), V(13,1,0), -6, -5, .04)},
	{1, bodyPose(V(67,-8,31), V(66,8,-27), V(-4,1,0), 4, 2, 0)}},
	{{.27, bodyPose(V(56,-10,28), V(58,8,-21), V(0,0,0), 4, 2, 0)}, {1, rest}},
}
local lotusReleasePose = bodyPose(V(79,-10,-14), V(10,-10,9), V(-2,-5,0), -11, -5, .04)
local lotusAttack = {
	{{.45, bodyPose(V(37,13,-34), V(9,-8,8), V(12,-10,0), 11, 3, 0)},
	{.75, lotusReleasePose},
	{1, bodyPose(V(72,-8,-14), V(10,-9,9), V(-3,-4,0), -9, -4, .04)}},
	{{.42, bodyPose(V(45,-2,-12), V(6,-6,6), V(0,-4,0), -7, -2, 0)}, {1, rest}},
}
local lotusGarden = {
	{{.64, bodyPose(V(27,10,-29), V(20,-8,13), V(18,0,0), -5, -4, .04)},
	{1, bodyPose(V(36,-13,28), V(27,7,-25), V(9,0,0), 0, 0, 0)}},
	{{.36, bodyPose(V(20,-8,17), V(17,5,-12), V(3,0,0), 0, 0, 0)}, {1, rest}},
}
local lotusMoon = {
	{{.58, bodyPose(V(60,12,-19), V(74,-6,16), V(-8,0,0), 3, 5, 0)},
	{1, bodyPose(V(78,-9,25), V(96,10,-22), V(-15,-4,0), 5, 4, 0)}},
	{{.42, bodyPose(V(62,-5,18), V(78,8,-17), V(-4,-2,0), 2, 1, 0)}, {1, rest}},
}
local lotusBeats = {Attack = lotusAttack, Skill1 = lotusWard, Skill2 = lotusGarden, Cutscene = lotusBloom}
local reaperSweep = bodyPose(V(28,-64,28), V(55,24,27), V(1,-38,0), -32, -6, .06)
local reaperBeats = {
	Attack = {
		{{.45, bodyPose(V(18,33,-53), V(33,-17,24), V(3,14,0), 24, 4, .14)},
		{.72, bodyPose(V(7,18,-39), V(51,7,23), V(6,5,0), 12, -8, .15)}, {1, reaperSweep}},
		{{.44, bodyPose(V(15,-37,13), V(35,12,17), V(0,-15,0), -17, -3, .05)}, {1, rest}},
	},
	Skill1 = {
		{{.64, bodyPose(V(42,19,-18), V(61,14,23), V(7,13,0), 9, 0, 0)},
		{1, bodyPose(V(19,-22,-9), V(74,-6,9), V(-2,-6,0), -9, -5, .04)}}, {{1, rest}},
	},
	Chain = {
		{{.54, bodyPose(V(7,30,-21), V(37,18,26), V(8,11,0), 17, -1, .12)},
		{1, bodyPose(V(13,11,-14), V(95,-13,7), V(-7,-5,0), -6, -8, .08)}}, {{1, rest}},
	},
	Skill2 = {
		{{.57, bodyPose(V(17,21,-40), V(61,-13,16), V(12,21,0), 14, -4, .06)},
		{1, bodyPose(V(21,9,-35), V(38,16,30), V(14,7,0), 7, 3, 0)}}, {{1, rest}},
	},
	Cutscene = {
		{{.24, bodyPose(V(31,35,-39), V(58,-13,28), V(-9,7,0), 13, 6, 0)},
		{.54, bodyPose(V(58,54,-58), V(69,-16,34), V(-14,12,0), 32, 9, -.31)},
		{.79, bodyPose(V(42,27,-38), V(64,-2,23), V(2,0,0), 16, -2, -.32)},
		{1, bodyPose(reaperSweep[1], reaperSweep[2], reaperSweep[3], -35, -11, -.23)}},
		{{.43, bodyPose(V(19,-29,15), V(37,11,17), V(2,-16,0), -18, -4, -.08)}, {1, rest}},
	},
}
local kingBeats = require(script.Parent:WaitForChild("WinterMotionData"))(rest)
local wandererStab = bodyPose(V(72,-20,-12), V(25,11,16), V(5,-9,0), -19, -6, .07)
local wandererBeats = {
	Attack = {
		{{.64, bodyPose(V(23,23,-25), V(29,-11,11), V(7,12,0), 16, 3, 0)}, {1, wandererStab}},
		{{.42, bodyPose(V(38,-13,13), V(18,9,10), V(3,-7,0), -11, -3, .04)}, {1, rest}},
	},
	Skill1 = {
		{{.58, bodyPose(V(37,12,-26), V(64,-18,18), V(13,9,0), 13, -3, .02)},
		{1, bodyPose(V(76,-39,31), V(45,18,29), V(3,-13,0), -23, -8, .10)}},
		{{.46, bodyPose(V(29,-9,10), V(54,-7,27), V(12,9,0), -5, -4, .04)}, {1, rest}},
	},
	Dusk = {
		{{.62, bodyPose(V(25,14,-16), V(68,-19,30), V(15,21,0), 8, 0, 0)}, {1, wandererStab}},
		{{.37, bodyPose(V(42,-8,2), V(59,12,29), V(11,14,0), -6, -2, .04)}, {1, rest}},
	},
	Skill2 = {
		{{1, bodyPose(V(-7,16,15), V(42,-10,35), V(19,15,4), 35, -7, .07, 8)}},
		{{.46, bodyPose(V(7,8,7), V(31,-3,27), V(12,9,1), 22, -4, .04, 4)}, {1, rest}},
	},
	Cutscene = {
		{{.20, bodyPose(V(9,8,12), V(64,-17,30), V(-9,18,0), 10, 4, 0)},
		{.48, bodyPose(V(3,10,16), V(92,-8,9), V(-3,19,0), 20, -3, .02)},
		{.80, bodyPose(V(6,5,14), V(85,-6,9), V(0,19,0), 17, -4, .02)},
		{1, bodyPose(V(13,3,7), V(59,10,34), V(11,11,2), 8, -8, .05)}}, {{1, rest}},
	},
}
local voidBeats = {
	Attack = {
		{{.54, bodyPose(V(34,12,-28), V(20,-14,19), V(7,8,0), 9, 0, 0)},
		{1, bodyPose(V(83,-15,-7), V(25,6,25), V(-4,-9,0), -14, -5, .04)}}, {{1, rest}},
	},
	Skill1 = {
		{{.62, bodyPose(V(57,27,-29), V(61,-27,28), V(7,2,0), -4, 3, 0)},
		{1, bodyPose(V(68,-21,34), V(72,23,-31), V(-3,0,0), 0, -6, .05)}}, {{1, rest}},
	},
	Skill2 = {
		{{.61, bodyPose(V(70,13,-13), V(40,-8,24), V(7,12,0), 14, -3, .04)},
		{1, bodyPose(V(43,21,-24), V(62,-15,14), V(11,10,0), 8, 3, 0)}}, {{1, rest}},
	},
	GuardEcho = {
		{{.54, bodyPose(V(31,20,-21), V(34,-24,24), V(10,0,0), 0, 1, 0)},
		{1, bodyPose(V(66,-27,33), V(68,31,-34), V(-6,0,0), 2, 4, 0)}}, {{1, rest}},
	},
	Cutscene = {
		{{.21, bodyPose(V(55,24,-33), V(58,-25,33), V(13,0,0), -3, 3, 0)},
		{.51, bodyPose(V(72,-8,-16), V(79,10,19), V(-5,12,0), 11, 6, -.28)},
		{.81, bodyPose(V(77,-16,26), V(78,17,-23), V(-4,7,0), 9, 1, -.28)},
		{1, bodyPose(V(49,19,-16), V(55,-16,22), V(8,3,0), 3, -6, -.11)}}, {{1, rest}},
	},
}
local function stormPose(right, left, head, yaw, pitch, drop, elbowR, elbowL)
	local result = bodyPose(right, left, head, yaw, pitch, drop)
	result[5], result[6] = elbowR, elbowL
	return result
end
local stormHigh = stormPose(V(139,13,-13), V(43,-12,28), V(-9,9,0), 22, 6, -.48, 47, 42)
local stormCut = stormPose(V(64,-53,-31), V(49,20,19), V(4,-17,0), -32, -10, -.10, 13, 37)
local stormBeats = {
	Attack = {
		{{.64, stormPose(V(21,27,34), V(14,-15,21), V(2,8,0), 23, 3, .04, 53, 18)},
		{1, stormPose(V(74,-44,-24), V(15,8,25), V(-1,-18,0), -21, -6, .05, 14, 22)}},
		{{.52, stormPose(V(37,-34,-32), V(18,9,17), V(1,-11,0), -15, -3, .03, 23, 16)}, {1, rest}},
	},
	Reverse = {
		{{.65, stormPose(V(39,-25,-43), V(16,-9,24), V(-2,-14,0), -16, 5, .04, 56, 23)},
		{1, stormPose(V(82,17,29), V(23,16,17), V(3,14,0), 23, -5, .06, 21, 22)}}, {{1, rest}},
	},
	Skill1 = {
		{{.66, stormPose(V(49,-17,-32), V(56,13,31), V(14,9,0), 5, -4, .02, 59, 49)},
		{1, stormPose(V(37,13,16), V(39,-18,24), V(4,6,0), 7, 0, 0, 43, 35)}}, {{1, rest}},
	},
	Skill2 = {
		{{.62, stormPose(V(-20,31,43), V(28,-21,23), V(6,14,0), 37, 6, .21, 66, 29)},
		{1, stormPose(V(66,-62,-27), V(41,21,17), V(-3,-25,0), -44, -10, .19, 13, 46)}},
		{{.39, stormPose(V(34,-25,-11), V(54,12,21), V(3,-11,0), -18, -4, .14, 39, 62)}, {1, rest}},
	},
	Fork = {
		{{.68, stormPose(V(101,12,10), V(41,-18,20), V(-13,10,0), 12, 4, 0, 60, 25)},
		{1, stormPose(V(127,8,-11), V(70,13,-8), V(-8,2,0), 4, 7, 0, 32, 24)}}, {{1, rest}},
	},
	Cutscene = {
		{{.20, stormPose(V(44,23,19), V(33,-17,28), V(10,12,0), 16, -3, 0, 51, 31)},
		{.52, stormHigh}, {.76, stormHigh}, {1, stormCut}},
		{{.34, stormPose(V(38,-35,-17), V(37,16,26), V(8,-10,0), -16, -9, .18, 30, 42)}, {1, rest}},
	},
}
-- Lobby showcase poses: right arm, left arm, head, torso yaw, then R15 elbows.
local showcase = {
	ash_hunter = {V(19, -4, -12), V(7, 0, 7), V(13, -19, 3), -6, 32, 12},
	iron_warden = {V(20, 2, -16), V(25, -12, 9), V(14, 16, -3), 9, 40, 20},
	lotus_healer = {V(35, 0, -12), V(42, 0, 11), V(20, 3, 5), 2, 40, 43},
	mahoraga = {V(24, -9, -9), V(6, 6, 2), V(13, -17, 4), -7, 58, 0},
	pale_wanderer = {V(17, 9, -7), V(27, -6, 18), V(16, 20, -8), 4, 17, 50},
	soul_reaper = {V(4, 4, -3), V(28, 8, 12), V(9, 23, -6), 7, 9, 54},
	storm_duelist = {V(29, -23, -6), V(5, 0, 7), V(6, -21, 7), -10, 32, 0},
	undead_king = {V(16, 5, -12), V(23, -10, 10), V(9, -9, 0), 6, 40, 24},
	void_binder = {V(25, 16, -12), V(29, -18, 14), V(15, -11, 4), -3, 41, 54},
}
local active = setmetatable({}, {__mode="k"})
local reactions = setmetatable({}, {__mode = "k"})
local Motion = {}

local function smooth(x)
	x = math.clamp(x,0,1)
	return x*x*(3-2*x)
end

local function hitLean(reaction, time)
	local elapsed = time - reaction.start
	if elapsed <= Reaction.Windup then
		return reaction.from:Lerp(reaction.peak, smooth(elapsed / Reaction.Windup))
	end
	return reaction.peak * (1 - smooth((elapsed - Reaction.Windup) / (Reaction.Duration - Reaction.Windup)))
end

function Motion.reactToHit(model, sourcePosition, fraction, age)
	local root = model.PrimaryPart
	if not root or age >= Reaction.Duration then return end
	local away = (root.Position - sourcePosition) * Vector3.new(1, 0, 1)
	if away.Magnitude < 0.001 then return end
	local direction = root.CFrame:VectorToObjectSpace(away.Unit)
	local weight = Reaction.Weight[model:GetAttribute("HeroId")] or 1
	local strength = math.clamp(fraction / Reaction.HeavyHealthFraction, 0, 1)
	local angle = math.rad(weight * (Reaction.MinLeanDegrees + (Reaction.MaxLeanDegrees - Reaction.MinLeanDegrees) * strength))
	local now = os.clock()
	local previous = reactions[model]
	reactions[model] = {
		start = now - age,
		from = previous and hitLean(previous, now) or Vector3.zero,
		peak = Vector3.yAxis:Cross(direction) * angle,
	}
end

function Motion.hitRotation(model, time)
	local reaction = reactions[model]
	if not reaction then return CFrame.identity end
	if time - reaction.start >= Reaction.Duration then
		reactions[model] = nil
		return CFrame.identity
	end
	local lean = hitLean(reaction, time)
	local angle = lean.Magnitude
	return angle > 0.0001 and CFrame.fromAxisAngle(lean / angle, angle) or CFrame.identity
end

function Motion.showcaseWeight(time)
	local phase = time % 9
	return smooth((phase - .85) / 1.5) * (1 - smooth((phase - 4.1) / 1.7))
end

function Motion.sampleShowcase(model, time, showcaseActive)
	local pose = showcase[model:GetAttribute("HeroId")]
	if not pose then return nil end
	local ready = Config.BattlePresentation.ReadyPose
	local weight = ready.Weight + (1-ready.Weight) * (showcaseActive and Motion.showcaseWeight(time) or 0)
	local breath = math.sin(time * ready.BreathRate) * ready.BreathDegrees
	return {pose[1] * weight + V(breath, 0, 0), pose[2] * weight - V(breath, 0, 0),
		pose[3] * weight, pose[4] * weight, pose[5] * weight, pose[6] * weight, 0, 0, 0}
end

local function sampleBeats(beats, phase, firstPose, neutral)
	local from, lastBeat = firstPose, 0
	for _, beat in beats do
		local at, to = beat[1], beat[2]
		if neutral and to == rest then to = neutral end
		if phase <= at then
			local weight = smooth((phase - lastBeat) / (at - lastBeat))
			local pose = {from[1]:Lerp(to[1], weight), from[2]:Lerp(to[2], weight), from[3]:Lerp(to[3], weight),
				from[4] + (to[4] - from[4]) * weight,
				(from[5] or 0) + ((to[5] or 0) - (from[5] or 0)) * weight,
				(from[6] or 0) + ((to[6] or 0) - (from[6] or 0)) * weight,
				(from[7] or 0) + (to[7] - (from[7] or 0)) * weight,
				(from[8] or 0) + (to[8] - (from[8] or 0)) * weight,
				(from[9] or 0) + ((to[9] or 0) - (from[9] or 0)) * weight,
				(from[10] or Vector3.zero):Lerp(to[10] or Vector3.zero, weight),
				(from[11] or 0) + ((to[11] or 0) - (from[11] or 0)) * weight,
				(from[12] or 0) + ((to[12] or 0) - (from[12] or 0)) * weight,
				(from[13] or 0) + ((to[13] or 0) - (from[13] or 0)) * weight}
			if from.rightLeg or to.rightLeg then
				pose.rightLeg = (from.rightLeg or Vector3.zero):Lerp(to.rightLeg or Vector3.zero, weight)
				pose.leftLeg = (from.leftLeg or Vector3.zero):Lerp(to.leftLeg or Vector3.zero, weight)
			end
			return pose
		end
		from, lastBeat = to, at
	end
	return from
end

local function sample(state,now,neutral)
	local track = state.beats
	if track then
		local elapsed = now - state.start
		if elapsed >= state.duration then return nil end
		local beforeImpact, afterImpact = track[1], track[2]
		if elapsed <= state.impactAt then
			local phase = elapsed / state.impactAt
			if state.releaseAt then
				local releaseBeat = state.releaseBeat
				if elapsed <= state.releaseAt then
					phase = elapsed / state.releaseAt * releaseBeat
				else
					phase = releaseBeat + (1 - releaseBeat) * (elapsed - state.releaseAt) / (state.impactAt - state.releaseAt)
				end
			end
			return sampleBeats(beforeImpact, phase, state.previous or neutral or rest, neutral)
		end
		return sampleBeats(afterImpact, (elapsed - state.impactAt) / (state.duration - state.impactAt),
			beforeImpact[#beforeImpact][2], neutral)
	end
	local u = (now-state.start)/state.duration
	if u >= 1 then return nil end
	local windEnd = state.releaseFraction or (state.basic and Timing.ReleaseFraction or .33)
	local hitAt = state.impactFraction or (state.basic and Timing.ImpactFraction or .52)
	local anticipation = smooth(u/windEnd)
	local contact = smooth((u-windEnd)/(hitAt-windEnd))
	local decay = 1-smooth((u-state.hold)/(1-state.hold))
	local function rotation(i)
		local a = state.previous and state.previous[i] or Vector3.zero
		return a:Lerp(state.wind[i],anticipation):Lerp(state.hit[i],contact)*decay
	end
	local previousYaw = state.previous and state.previous[4] or 0
	local yaw = previousYaw+(state.wind[4]-previousYaw)*anticipation
	return {rotation(1),rotation(2),rotation(3),(yaw+(state.hit[4]-yaw)*contact)*decay}
end

-- Удерживаем общий центр кистей при смене действия. Последний ключ совпадает
-- с моментом эффекта, затем обе руки вместе возвращаются в стойку.
function Motion.pairedFrame(model, time)
	local preset=Config.PairedPose[model:GetAttribute("HeroId")]
	if not preset then return nil end
	local track=active[model]
	if not track or not track.pair then return preset.Rest end
	local elapsed=math.max(0,time-track.start)
	if elapsed>=track.duration then return preset.Rest end
	local keys=track.pair
	if elapsed>=track.impactAt then
		return keys[#keys]:Lerp(preset.Rest,smooth((elapsed-track.impactAt)/(track.duration-track.impactAt)))
	end
	local u=elapsed/track.impactAt*#keys
	local index=math.min(math.floor(u)+1,#keys)
	return (keys[index-1] or track.startFrame):Lerp(keys[index],smooth(u-index+1))
end

function Motion.castPhase(model)
	local track=active[model]
	if not track then return 0,0 end
	local elapsed=math.max(0,os.clock()-track.start)
	local impact=track.impactAt or track.duration*Timing.ImpactFraction
	if elapsed < impact then return elapsed/impact,1 end
	return 1,1-smooth(math.clamp((elapsed-impact)/(track.duration-impact),0,1))
end

function Motion.play(model,kind,duration,context)
	local heroId = model:GetAttribute("HeroId")
	local profile = profiles[heroId]
	local slot = slots[kind]
	if not slot or (not profile and heroId ~= "iron_warden") then return end
	local now = os.clock()
	local previous = active[model] and sample(active[model],now)
	if previous and previous[13] then
		previous = table.clone(previous)
		previous[13] = (previous[13] + math.pi) % fullTurn - math.pi
	end
	local age = context and context.serverTime and math.max(0,workspace:GetServerTimeNow()-context.serverTime) or 0
	local heroBeats = heroId == "undead_king" and kingBeats or heroId == "lotus_healer" and lotusBeats or heroId == "soul_reaper" and reaperBeats
		or heroId == "pale_wanderer" and wandererBeats or heroId == "void_binder" and voidBeats
		or heroId == "storm_duelist" and stormBeats or heroId == "mahoraga" and guardianBeats
	local school = heroId == "mahoraga" and model:GetAttribute("AttackType")
	local guardianAttack = heroId == "mahoraga" and kind == "Attack"
		and (guardianAttacks[school] or guardianAttacks.Magical)
	local guardianCounter = heroId == "mahoraga" and kind == "Skill2"
		and (guardianCounters[school] or guardianCounters.Magical)
	if guardianAttack or guardianCounter or (heroBeats and heroBeats[kind]) then
		local cinematic = kind == "Cutscene"
		local span = cinematic and math.max(.15, duration or 3) or math.max(.12, duration or .58)
		local impact = cinematic and span or math.clamp(context and context.impactIn or span * Timing.ImpactFraction, .01, span - .01)
		local skill = context and context.kind
		local legion = heroId == "undead_king" and kind == "Skill1" and (skill or model:GetAttribute("Skill1Kind")) == "ShieldTeam"
		local moon = heroId == "lotus_healer" and kind == "Skill2" and (skill or model:GetAttribute("Skill2Kind")) == "HealTeam"
		local chain = heroId == "soul_reaper" and kind == "Skill1" and (skill or model:GetAttribute("Skill1Kind")) == "DisarmStrike"
		local dusk = heroId == "pale_wanderer" and kind == "Skill1" and (skill or model:GetAttribute("Skill1Kind")) == "ManaBurn"
		local echo = heroId == "void_binder" and kind == "Skill2" and (skill or model:GetAttribute("Skill2Kind")) == "ShieldTeam"
		local fork = heroId == "storm_duelist" and kind == "Skill2" and (skill or model:GetAttribute("Skill2Kind")) == "DamageAll"
		local reverse = heroId == "storm_duelist" and kind == "Attack" and context and typeof(context.sequence) == "number"
			and context.sequence % 2 == 0
		local beats = guardianAttack or guardianCounter or legion and kingBeats.Legion or moon and lotusMoon or chain and reaperBeats.Chain or dusk and wandererBeats.Dusk
			or echo and voidBeats.GuardEcho or fork and stormBeats.Fork or reverse and stormBeats.Reverse or heroBeats[kind]
		local release = (guardianAttack or beats == lotusAttack or (kind=="Attack" and Config.StrikeStyles[heroId]))
			and (context and context.releaseIn or span * Timing.ReleaseFraction)
		local releaseBeat = guardianAttack and Config.GuardianAttackMotion.ReleaseBeat or .75
		local pair=Config.PairedPose[heroId]
		local variant=legion and "Legion" or reverse and "Reverse" or chain and "Chain" or fork and "Fork" or kind
		local recovery = heroBeats == kingBeats and kingBeats.Recovery[variant]
		active[model] = {beats = beats, impactAt = impact,
			pair=pair and pair[variant], startFrame=pair and Motion.pairedFrame(model,now),
			releaseAt = release and release > 0 and release < impact and release or nil, releaseBeat = releaseBeat,
			duration = recovery and impact + recovery or cinematic and span + .48 or span,
			start = now - age, previous = previous, sequence = context and context.sequence}
		return
	end
	if heroId == "iron_warden" then
		local span = math.max(.12, duration or .58)
		local impact = context and context.impactIn
		local skill = context and context.kind or model:GetAttribute("Skill1Kind")
		local variant = kind == "Skill1" and skill == "ChargeNextAttack" and "March" or kind
		if kind == "Cutscene" then
			impact = span
			span += .42
		else
			local fraction = kind == "BlockPressed" and .20 or Timing.ImpactFraction
			impact = math.clamp(impact or span * fraction, .01, span - .01)
		end
		active[model] = {beats = warden[variant], impactAt = impact, duration = span,
			releaseAt = kind=="Attack" and context and context.releaseIn or nil, releaseBeat=.95,
			start = now - age, previous = previous, sequence = context and context.sequence}
		return
	end
	local wind,hit = string.match(profile[slot],"^(%w+) (%w+)$")
	local releaseFraction,impactFraction
	if context and duration and duration>0 and context.impactIn and context.impactIn>0 then
		impactFraction=math.clamp(context.impactIn/duration,.01,.99)
		releaseFraction=math.clamp((context.releaseIn or duration*Timing.ReleaseFraction)/duration,.001,impactFraction-.001)
	end
	active[model] = {releaseFraction=releaseFraction,impactFraction=impactFraction,basic=kind=="Attack" or (context and (context.timelinePreview or context.timeline)),sequence=context and context.sequence,start=now-age,duration=math.max(.12,duration or .58),
		wind=poses[wind],hit=poses[hit],previous=previous,hold=slot==5 and .86 or (kind=="Attack" or (context and (context.timelinePreview or context.timeline))) and math.max(.86,Timing.ImpactFraction+.02) or .66}
end

function Motion.cancel(model,sequence)
	local state=active[model]
	if not sequence or (state and state.sequence==sequence) then active[model]=nil end
end

function Motion.sample(model, delay, neutral)
	local state = active[model]
	if not state then return nil end
	local pose = sample(state,os.clock() - (delay or 0),neutral)
	if not pose and not delay then active[model] = nil end
	return pose
end

function Motion.transform(name,pose,joints,scale)
	if not pose then return CFrame.identity end
	if name=="LegL" or name=="LegR" then
		local lift = CFrame.new(0, math.max(0, -(pose[8] or 0)) * scale, 0)
		local angles = name == "LegR" and pose.rightLeg or pose.leftLeg
		local joint = joints[name]
		if not angles or not joint then return lift end
		local pivot = CFrame.new(joint * scale)
		local rotation = angles * (math.pi / 180)
		return lift * pivot * CFrame.Angles(rotation.X, rotation.Y, rotation.Z) * pivot:Inverse()
	end
	local twist = CFrame.Angles(0,math.rad(pose[4]),0)
	if pose[7] then
		local waist = CFrame.new(0, -.77 * scale, 0)
		twist = CFrame.new(0, -pose[8] * scale, 0) * waist
			* CFrame.Angles(math.rad(pose[7]), math.rad(pose[4]), math.rad(pose[9] or 0)) * waist:Inverse()
	end
	local i = name=="ArmR" and 1 or name=="ArmL" and 2 or name=="Head" and 3
	local joint = joints[name]
	if not i or not joint then return twist end
	local angle = pose[i]*(math.pi/180)
	local pivot = CFrame.new(joint*scale)
	return twist*pivot*CFrame.Angles(angle.X,angle.Y,angle.Z)*pivot:Inverse()
end

return Motion
