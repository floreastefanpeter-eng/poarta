--!strict

export type WeaponSpec = {
	damage: number,
	stun: number, -- seconds; 0 = lethal weapon
	range: number,
	cooldown: number,
	magazine: number,
	reload: number,
	spread: number, -- radians
	automatic: boolean,
	color: Color3,
	recoil: number,
}

return {
	Taser = {
		damage = 0,
		stun = 6,
		range = 45,
		cooldown = 1.2,
		magazine = 2,
		reload = 2.4,
		spread = 0,
		automatic = false,
		color = Color3.fromRGB(236, 196, 44),
		recoil = 0.5,
	},
	Pistol = {
		damage = 24,
		stun = 0,
		range = 220,
		cooldown = 0.22,
		magazine = 12,
		reload = 1.8,
		spread = 0.012,
		automatic = false,
		color = Color3.fromRGB(34, 36, 38),
		recoil = 1,
	},
	Carbine = {
		damage = 17,
		stun = 0,
		range = 320,
		cooldown = 0.11,
		magazine = 30,
		reload = 2.4,
		spread = 0.02,
		automatic = true,
		color = Color3.fromRGB(40, 44, 40),
		recoil = 0.7,
	},
} :: { [string]: WeaponSpec }
