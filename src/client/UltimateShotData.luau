-- Камера задаётся в локальных координатах бойца. В третьем поле высота точки взгляда.
local V = Vector3.new
local shots = {
	mahoraga = {V(-5.4,3.8,-18), V(7.4,11,-27), 2.65},
	ash_hunter = {V(8,3,-11), V(3,1,-12), .65},
	iron_warden = {V(8,4,-15), V(4,6,-16), .72},
	pale_wanderer = {V(8,5,-13), V(4,4,-14), .55},
	lotus_healer = {V(-7,10,-21), V(-2,9,-19), -.95},
	undead_king = {V(8,5,-14), V(4,8,-19), -.28},
	void_binder = {V(7,4,-14), V(3,5,-14), .46},
	storm_duelist = {V(9,4,-15), V(2,7,-17), .4},
	soul_reaper = {V(8,2,-19), V(4,5,-21), .9},
}

return {
	-- При малой высоте кадра колесо должно пройти под верхним рядом карточек.
	SmallScreen = {mahoraga={Height=540, Compact=375, Lift=1.05, Pullback=.12}},
	Shots = shots, Enter = .4, Exit = .52, Fov = 39, Zoom = 3,
	-- К моменту расчёта эффекта игрок видит и исходную цель, и возможную замену.
	Pullback = {storm_duelist=.71, iron_warden=.76, undead_king=.73, void_binder=.76, pale_wanderer=.76},
	AshReturn = .24, DisarmFlash = .62,
	Target = {
		Start = .26, Duration = .43, Distance = 16, Side = 5, Elevation = 5.3,
		Focus = .12, ArcHeight = 7, MinDistance = 1.09, Width = 1.78, MinAspect = .45,
	},
}
