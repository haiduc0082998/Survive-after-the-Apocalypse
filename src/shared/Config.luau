--!strict
-- Config: ReplicatedStorage/Shared/Config
-- NOTE: replicated to clients — nothing secret here; the server never trusts client values.
-- Mọi con số cân bằng game nằm ở đây, chỉnh thoải mái.

local Config = {}

-- ===== Vòng chơi =====
Config.INTERMISSION = 15          -- giây nghỉ giữa các đợt
Config.SPAWN_INTERVAL = 0.6       -- giây giữa 2 lần thả zombie
Config.BASE_ZOMBIES = 6           -- số zombie đợt 1
Config.ZOMBIES_PER_WAVE = 4       -- mỗi đợt thêm bao nhiêu con
Config.MAX_ALIVE = 35             -- tối đa zombie cùng lúc (chống lag)
Config.DEFAULT_SPAWN_DISTANCE = 90 -- nếu không có folder ZombieSpawns thì tự tạo 4 điểm cách tâm map ngần này

-- ===== Zombie =====
Config.ZOMBIE_BASE_HEALTH = 60
Config.ZOMBIE_HEALTH_PER_WAVE = 15
Config.ZOMBIE_BASE_SPEED = 9
Config.ZOMBIE_SPEED_PER_WAVE = 0.6
Config.ZOMBIE_MAX_SPEED = 19
Config.ZOMBIE_DAMAGE = 12
Config.ZOMBIE_ATTACK_RANGE = 4.5
Config.ZOMBIE_ATTACK_COOLDOWN = 1
Config.RUNNER_CHANCE = 0.15       -- tỉ lệ ra "zombie chạy" (từ đợt 3)
Config.AI_TICK = 0.25             -- zombie cập nhật mục tiêu mỗi ... giây

-- ===== Súng =====
Config.GUN_NAME = "Súng"
Config.GUN_DAMAGE = 25
Config.GUN_FIRE_DELAY = 0.25      -- giây giữa 2 phát
Config.GUN_RANGE = 300
Config.HEADSHOT_MULTIPLIER = 2

-- ===== Điểm =====
Config.POINTS_PER_HIT = 10
Config.POINTS_PER_KILL = 50
Config.WAVE_BONUS = 100           -- nhân với số đợt khi sống sót qua đợt

-- ===== Cửa hàng =====
Config.Shop = {
	Damage = { Title = "Sát thương", BaseCost = 200, CostStep = 150, MaxLevel = 10, PerLevel = 10 },
	FireRate = { Title = "Tốc độ bắn", BaseCost = 250, CostStep = 200, MaxLevel = 6, Multiplier = 0.85 },
	Heal = { Title = "Hồi đầy máu", Cost = 150 },
}

function Config.getUpgradeCost(itemId: string, level: number): number
	local item = Config.Shop[itemId]
	return item.BaseCost + level * item.CostStep
end

function Config.getDamage(level: number): number
	return Config.GUN_DAMAGE + level * Config.Shop.Damage.PerLevel
end

function Config.getFireDelay(level: number): number
	return Config.GUN_FIRE_DELAY * (Config.Shop.FireRate.Multiplier ^ level)
end

return Config
