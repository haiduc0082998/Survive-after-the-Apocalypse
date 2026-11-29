--!strict
-- Config: ReplicatedStorage/Shared/Config
-- Mọi con số cân bằng game nằm ở đây, chỉnh thoải mái.
-- NOTE: file này được gửi xuống client — không để gì bí mật; server không bao giờ tin giá trị client gửi lên.

local Config = {}

-- ===== Vòng chơi =====
Config.INTERMISSION = 15 -- giây nghỉ giữa các đợt
Config.SPAWN_INTERVAL = 0.6 -- giây giữa 2 lần thả zombie
Config.BASE_ZOMBIES = 6 -- số zombie đợt 1
Config.ZOMBIES_PER_WAVE = 4 -- mỗi đợt thêm bao nhiêu con
Config.MAX_ALIVE = 35 -- tối đa zombie cùng lúc (chống lag)
Config.DEFAULT_SPAWN_DISTANCE = 90 -- không có folder ZombieSpawns thì tự tạo 4 điểm cách tâm map ngần này

-- ===== Zombie =====
Config.ZOMBIE_BASE_HEALTH = 60
Config.ZOMBIE_HEALTH_PER_WAVE = 15
Config.ZOMBIE_BASE_SPEED = 9
Config.ZOMBIE_SPEED_PER_WAVE = 0.6
Config.ZOMBIE_MAX_SPEED = 19
Config.ZOMBIE_DAMAGE = 12
Config.ZOMBIE_ATTACK_RANGE = 4.5
Config.ZOMBIE_ATTACK_COOLDOWN = 1
Config.RUNNER_CHANCE = 0.15 -- tỉ lệ ra "zombie chạy" (từ đợt 3)
Config.AI_TICK = 0.25 -- zombie cập nhật mục tiêu mỗi ... giây

-- ===== Tìm đường =====
Config.PATH_RECOMPUTE = 1.5 -- giây, tính lại đường đi
Config.PATH_DIRECT_DISTANCE = 12 -- gần hơn ngần này thì lao thẳng tới
Config.PATH_MAX_CONCURRENT = 6 -- số zombie được tính đường cùng lúc

-- ===== Boss =====
Config.BOSS_EVERY = 5 -- cứ mỗi ... đợt có 1 boss
Config.BOSS_BASE_HEALTH = 1500
Config.BOSS_HEALTH_PER_BOSS = 1000 -- boss sau trâu hơn boss trước
Config.BOSS_SPEED = 11
Config.BOSS_DAMAGE = 35
Config.BOSS_ATTACK_RANGE = 8
Config.BOSS_SCALE = 2
Config.BOSS_KILL_POINTS = 1000

-- ===== Súng =====
export type Weapon = {
	Name: string,
	Cost: number,
	Damage: number, -- mỗi viên
	FireDelay: number, -- giây giữa 2 phát
	Pellets: number, -- số viên mỗi phát (shotgun > 1)
	Spread: number, -- độ tản đạn (độ)
	MagSize: number,
	ReloadTime: number,
	Range: number,
	Color: Color3,
	Length: number,
}

Config.WEAPON_ORDER = { "Pistol", "Shotgun", "Rifle" }
Config.Weapons = {
	Pistol = {
		Name = "Súng lục",
		Cost = 0,
		Damage = 25,
		FireDelay = 0.25,
		Pellets = 1,
		Spread = 0.5,
		MagSize = 12,
		ReloadTime = 1.2,
		Range = 300,
		Color = Color3.fromRGB(40, 40, 45),
		Length = 1.6,
	},
	Shotgun = {
		Name = "Shotgun",
		Cost = 1200,
		Damage = 14,
		FireDelay = 0.85,
		Pellets = 7,
		Spread = 7,
		MagSize = 6,
		ReloadTime = 2,
		Range = 120,
		Color = Color3.fromRGB(110, 70, 40),
		Length = 2.6,
	},
	Rifle = {
		Name = "Súng trường",
		Cost = 2500,
		Damage = 20,
		FireDelay = 0.1,
		Pellets = 1,
		Spread = 1.5,
		MagSize = 30,
		ReloadTime = 1.8,
		Range = 350,
		Color = Color3.fromRGB(60, 75, 55),
		Length = 3,
	},
} :: { [string]: Weapon }

Config.HEADSHOT_MULTIPLIER = 2

-- ===== Điểm =====
Config.POINTS_PER_HIT = 10 -- mỗi phát trúng (shotgun tính 1 lần/phát)
Config.POINTS_PER_KILL = 50
Config.WAVE_BONUS = 100 -- nhân với số đợt khi sống sót qua đợt

-- ===== Cửa hàng nâng cấp =====
Config.Shop = {
	Damage = { Title = "Sát thương", BaseCost = 200, CostStep = 150, MaxLevel = 10, PerLevel = 0.15 },
	FireRate = { Title = "Tốc độ bắn", BaseCost = 250, CostStep = 200, MaxLevel = 6, Multiplier = 0.88 },
	Heal = { Title = "Hồi đầy máu", Cost = 150 },
}

function Config.getUpgradeCost(itemId: string, level: number): number
	local item = (Config.Shop :: any)[itemId]
	return item.BaseCost + level * item.CostStep
end

function Config.getDamageMultiplier(level: number): number
	return 1 + level * Config.Shop.Damage.PerLevel
end

function Config.getFireDelay(weaponId: string, level: number): number
	local weapon = Config.Weapons[weaponId]
	return weapon.FireDelay * (Config.Shop.FireRate.Multiplier ^ level)
end

function Config.isBossWave(wave: number): boolean
	return wave > 0 and wave % Config.BOSS_EVERY == 0
end

return Config
