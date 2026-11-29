--!strict
-- Config: ReplicatedStorage/Shared/Config
-- Mọi con số cân bằng game nằm ở đây, chỉnh thoải mái.
-- NOTE: file này được gửi xuống client — không để gì bí mật; server không bao giờ tin giá trị client gửi lên.

local Config = {}

Config.GAME_NAME = "ĐÊM RỪNG SÂU"

-- ===== Ngày / đêm =====
Config.NIGHTS_TO_WIN = 30 -- sống sót ngần này đêm là thắng
Config.DAY_LENGTH = 150 -- giây
Config.NIGHT_LENGTH = 120 -- giây

-- ===== Bản đồ =====
Config.CAMP_POSITION = Vector3.new(0, 0, -16) -- tâm trại (lửa trại)
Config.BENCH_OFFSET = Vector3.new(14, 0, -8) -- bàn chế tạo so với lửa trại
Config.FOREST_INNER = 48 -- rừng bắt đầu cách trại
Config.FOREST_OUTER = 230 -- rừng kết thúc
Config.TREE_COUNT = 150
Config.ROCK_COUNT = 45
Config.BUSH_COUNT = 35
Config.TREE_HITS = 4 -- chặt mấy nhát thì đổ
Config.ROCK_HITS = 5
Config.TREE_REGROW = 90 -- giây mọc lại
Config.ROCK_REGROW = 120
Config.BUSH_REGROW = 60
Config.BERRIES_PER_BUSH = 2

-- ===== Lửa trại =====
-- Quái không dám vào vùng sáng của lửa. Hết củi = hết vùng an toàn!
Config.FIRE_START_FUEL = 60
Config.FIRE_MAX_FUEL = { 100, 150, 210, 280 } -- theo cấp lửa
Config.FIRE_RADIUS = { 26, 34, 44, 56 } -- bán kính vùng sáng khi đầy củi (tối đa 60)
Config.FIRE_MIN_RADIUS_RATIO = 0.45 -- gần hết củi thì vùng sáng co lại còn 45%
Config.FIRE_DECAY_DAY = 0.25 -- củi cháy mỗi giây ban ngày
Config.FIRE_DECAY_NIGHT = 0.6 -- và ban đêm
Config.FUEL_PER_WOOD = 8
Config.FIRE_BURN_DPS = 25 -- quái lỡ bước vào vùng sáng bị đốt mỗi giây
Config.FIRE_UPGRADES = { -- giá nâng lửa lên cấp 2, 3, 4
	{ Wood = 30, Stone = 15 },
	{ Wood = 60, Stone = 35 },
	{ Wood = 100, Stone = 60 },
}

-- ===== Sinh tồn =====
Config.HUNGER_MAX = 100
Config.HUNGER_DECAY = 0.35 -- mỗi giây (đầy -> đói lả mất ~5 phút)
Config.STARVE_DAMAGE = 3 -- mất máu mỗi giây khi đói lả
Config.FOOD_HUNGER = 35 -- ăn 1 quả hồi ngần này độ no
Config.FOOD_HEAL = 10

-- ===== Quái đêm =====
Config.NIGHT_BASE_CREATURES = 6
Config.CREATURES_PER_NIGHT = 3
Config.SPAWN_WINDOW = 0.7 -- quái ra rải rác trong 70% đầu của đêm
Config.MAX_ALIVE = 30
Config.DEFAULT_SPAWN_DISTANCE = 215 -- điểm sinh quái tự tạo ở rìa rừng

Config.ZOMBIE_BASE_HEALTH = 60
Config.ZOMBIE_HEALTH_PER_WAVE = 12 -- mỗi đêm
Config.ZOMBIE_BASE_SPEED = 10
Config.ZOMBIE_SPEED_PER_WAVE = 0.4
Config.ZOMBIE_MAX_SPEED = 18
Config.ZOMBIE_DAMAGE = 12
Config.ZOMBIE_ATTACK_RANGE = 4.5
Config.ZOMBIE_ATTACK_COOLDOWN = 1
Config.RUNNER_CHANCE = 0.15
Config.AI_TICK = 0.25

Config.PATH_RECOMPUTE = 1.5
Config.PATH_DIRECT_DISTANCE = 12
Config.PATH_MAX_CONCURRENT = 6

-- Kẻ Rình Rập: quái trùm mỗi 5 đêm
Config.BOSS_NAME = "KẺ RÌNH RẬP"
Config.BOSS_EVERY = 5
Config.BOSS_BASE_HEALTH = 1500
Config.BOSS_HEALTH_PER_BOSS = 1000
Config.BOSS_SPEED = 11
Config.BOSS_DAMAGE = 35
Config.BOSS_ATTACK_RANGE = 8
Config.BOSS_SCALE = 2

-- ===== Rìu (cận chiến + chặt cây/đập đá) =====
export type Melee = {
	Name: string,
	Damage: number,
	Harvest: number, -- gỗ/đá mỗi nhát
	SwingDelay: number,
	Range: number,
	Color: Color3,
}
Config.Melee = {
	Axe = { Name = "Rìu", Damage = 20, Harvest = 1, SwingDelay = 0.55, Range = 9, Color = Color3.fromRGB(150, 110, 70) },
	StoneAxe = { Name = "Rìu đá", Damage = 35, Harvest = 2, SwingDelay = 0.45, Range = 9, Color = Color3.fromRGB(120, 120, 125) },
} :: { [string]: Melee }

-- ===== Súng (chế tạo ở bàn) =====
export type Weapon = {
	Name: string,
	Damage: number,
	FireDelay: number,
	Pellets: number,
	Spread: number,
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

-- ===== Chế tạo =====
export type Cost = { Wood: number?, Stone: number?, Food: number? }
export type Recipe = { Title: string, Desc: string, Kind: string, Cost: Cost? }

Config.CRAFT_RANGE = 16
Config.RECIPE_ORDER = { "StoneAxe", "Bandage", "Pistol", "FireUpgrade", "Shotgun", "Rifle" }
Config.Recipes = {
	StoneAxe = { Title = "Rìu đá", Desc = "Chặt x2, đánh đau hơn", Kind = "Melee", Cost = { Wood = 15, Stone = 8 } },
	Bandage = { Title = "Băng gạc", Desc = "Hồi đầy máu", Kind = "Heal", Cost = { Wood = 4, Food = 2 } },
	Pistol = { Title = "Súng lục", Desc = "12 viên/băng", Kind = "Weapon", Cost = { Wood = 20, Stone = 25 } },
	FireUpgrade = { Title = "Nâng cấp lửa trại", Desc = "Vùng sáng to hơn, chứa nhiều củi hơn", Kind = "Fire" },
	Shotgun = { Title = "Shotgun", Desc = "7 viên/phát, tầm gần", Kind = "Weapon", Cost = { Wood = 45, Stone = 60 } },
	Rifle = { Title = "Súng trường", Desc = "Bắn liên thanh", Kind = "Weapon", Cost = { Wood = 70, Stone = 100 } },
} :: { [string]: Recipe }

Config.RESOURCES = { "Wood", "Stone", "Food" }
Config.RESOURCE_NAMES = { Wood = "Gỗ", Stone = "Đá", Food = "Quả" }
Config.RESOURCE_ICONS = { Wood = "🪵", Stone = "🪨", Food = "🫐" }

-- ===== Helpers =====
function Config.getFireDelay(weaponId: string): number
	return Config.Weapons[weaponId].FireDelay
end

function Config.isBossNight(night: number): boolean
	return night > 0 and night % Config.BOSS_EVERY == 0
end

function Config.getRecipeCost(recipeId: string, fireLevel: number): Cost?
	if recipeId == "FireUpgrade" then
		return Config.FIRE_UPGRADES[fireLevel] -- nil when already max level
	end
	local recipe = Config.Recipes[recipeId]
	return recipe and recipe.Cost
end

function Config.formatCost(cost: Cost): string
	local parts = {}
	for _, res in ipairs(Config.RESOURCES) do
		local n = (cost :: any)[res]
		if n and n > 0 then
			table.insert(parts, n .. " " .. Config.RESOURCE_ICONS[res])
		end
	end
	return table.concat(parts, "  ")
end

return Config
