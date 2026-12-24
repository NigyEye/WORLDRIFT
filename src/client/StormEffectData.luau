-- Цвет и ритм разрядов. Урон и момент применения определяет сервер.
local C = Color3.fromRGB
return {
	Core=C(203,249,255), Edge=C(72,171,251), Fringe=C(126,107,227), Spark=C(106,234,255),
	Refresh=14, ChargeTime=1.28, ChargeRadius=2.27, ChargeHeight=-2.47,
	ChargeRate=2.8, ArcSteps=10, VolleySteps=12, ForkSteps=4, Flicker=.13,
	Strike={Life=.53,Width=.139,Bend=1.34,Count=1,Flare=1.92},
	DamageAll={Life=.64,Width=.112,Bend=1.72,Count=1,Flare=1.52},
	Tempest={Life=.83,Width=.18,Bend=1.46,Count=2,Flare=2.17},
	Charged={Life=.4,Width=.118,Bend=.73,Count=1,Flare=1.26},
	Wind={Arcs=3,Steps=13,Radius=3.12,Width=.12,Rise=4.62,Sweep=.71,Duration=.24},
	Preview={
		Light=C(142,222,255), LightMix=.68, Lift=.36, Pan=.21, Push=.46, Fade=.62,
		Focus=Vector3.new(-.36,3.55,0),Width=20.6,Height=13.1,Diameter=20.4,
		Spots={{7.05,-2.8},{3.9,3.15},{.25,-3.3}},
	},
}