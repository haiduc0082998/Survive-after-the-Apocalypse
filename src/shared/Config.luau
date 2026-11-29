--!strict
-- Config: ReplicatedStorage/Shared/Config
-- Mọi con số cân bằng game nằm ở đây, chỉnh thoải mái.
-- NOTE: file này được gửi xuống client — không để gì bí mật; server không bao giờ tin giá trị client gửi lên.

local Config = {}

Config.GAME_NAME = "THÀNH PHỐ CHẾT"

-- ===== Ngày / đêm =====
Config.NIGHTS_TO_WIN = 30
Config.DAY_LENGTH = 180 -- giây
Config.NIGHT_LENGTH = 120

-- ===== Thành phố =====
Config.BLOCK_SIZE = 58 -- một ô phố (không tính đường)
Config.ROAD_WIDTH = 18
Config.CITY_RADIUS = 3 -- số ô phố tính từ tâm ra mỗi phía (3 => lưới 7x7)
Config.BUILDING_HEIGHT = 14
Config.DOOR_WIDTH = 7
Config.DOOR_HEIGHT = 9
Config.CARS_PER_ROAD = 0.5 -- xác suất có xe hỏng ở mỗi đoạn đường
Config.RESTOCK_CHANCE = 0.5 -- mỗi sáng, xác suất 1 rương đã mở được làm mới

-- Loại nhà: Weight = độ phổ biến, Containers = các loại tủ/rương bên trong
export type BuildingType = {
	Sign: string,
	Weight: number,
	Color: Color3,
	Containers: { string },
	ContainerCount: { number }, -- {min, max}
	Furniture: { string },
	FurnitureCount: { number },
}
Config.BuildingTypes = {
	House = {
		Sign = "NHÀ DÂN",
		Weight = 5,
		Color = Color3.fromRGB(170, 150, 130),
		Containers = { "Fridge", "Cabinet", "Chest" },
		ContainerCount = { 2, 3 },
		Furniture = { "Table", "Chair", "Chair", "Crate" },
		FurnitureCount = { 3, 5 },
	},
	Market = {
		Sign = "SIÊU THỊ",
		Weight = 2,
		Color = Color3.fromRGB(140, 160, 180),
		Containers = { "Shelf", "Shelf", "Fridge" },
		ContainerCount = { 3, 5 },
		Furniture = { "Crate", "Crate", "Barrel" },
		FurnitureCount = { 2, 4 },
	},
	Police = {
		Sign = "ĐỒN CẢNH SÁT",
		Weight = 1,
		Color = Color3.fromRGB(90, 100, 130),
		Containers = { "GunLocker", "GunLocker", "Cabinet" },
		ContainerCount = { 2, 3 },
		Furniture = { "Table", "Chair", "Barrel" },
		FurnitureCount = { 2, 4 },
	},
	Clinic = {
		Sign = "PHÒNG KHÁM",
		Weight = 1,
		Color = Color3.fromRGB(200, 200, 205),
		Containers = { "MedCabinet", "MedCabinet", "Fridge" },
		ContainerCount = { 2, 3 },
		Furniture = { "Table", "Chair" },
		FurnitureCount = { 2, 3 },
	},
	Garage = {
		Sign = "GARA",
		Weight = 2,
		Color = Color3.fromRGB(120, 110, 100),
		Containers = { "Toolbox", "Toolbox", "Chest" },
		ContainerCount = { 2, 3 },
		Furniture = { "Barrel", "Barrel", "Crate", "Car" },
		FurnitureCount = { 2, 4 },
	},
} :: { [string]: BuildingType }

-- ===== Đồ trong nhà =====
-- Mỗi dòng loot: Item, Chance (0..1), Min, Max
export type LootRoll = { Item: string, Chance: number, Min: number, Max: number }
export type Container = { Name: string, Size: Vector3, Color: Color3, Loot: { LootRoll } }
Config.Containers = {
	Fridge = {
		Name = "Tủ lạnh",
		Size = Vector3.new(3, 6, 2.5),
		Color = Color3.fromRGB(230, 230, 235),
		Loot = {
			{ Item = "Food", Chance = 0.6, Min = 1, Max = 2 },
			{ Item = "Water", Chance = 0.7, Min = 1, Max = 2 },
		},
	},
	Cabinet = {
		Name = "Tủ đồ",
		Size = Vector3.new(3.5, 5, 1.6),
		Color = Color3.fromRGB(120, 85, 55),
		Loot = {
			{ Item = "Food", Chance = 0.3, Min = 1, Max = 1 },
			{ Item = "Water", Chance = 0.3, Min = 1, Max = 1 },
			{ Item = "Bandage", Chance = 0.25, Min = 1, Max = 1 },
			{ Item = "Ammo", Chance = 0.15, Min = 6, Max = 12 },
			{ Item = "Bat", Chance = 0.06, Min = 1, Max = 1 },
		},
	},
	Chest = {
		Name = "Rương",
		Size = Vector3.new(3.2, 2, 2),
		Color = Color3.fromRGB(140, 95, 50),
		Loot = {
			{ Item = "Scrap", Chance = 0.4, Min = 2, Max = 4 },
			{ Item = "Ammo", Chance = 0.3, Min = 6, Max = 15 },
			{ Item = "Bandage", Chance = 0.2, Min = 1, Max = 1 },
			{ Item = "Medicine", Chance = 0.05, Min = 1, Max = 1 },
			{ Item = "Fuel", Chance = 0.15, Min = 1, Max = 1 },
			{ Item = "Bat", Chance = 0.1, Min = 1, Max = 1 },
			{ Item = "Pistol", Chance = 0.07, Min = 1, Max = 1 },
		},
	},
	Shelf = {
		Name = "Kệ hàng",
		Size = Vector3.new(6, 5, 1.6),
		Color = Color3.fromRGB(180, 180, 185),
		Loot = {
			{ Item = "Food", Chance = 0.75, Min = 1, Max = 3 },
			{ Item = "Water", Chance = 0.75, Min = 1, Max = 3 },
		},
	},
	GunLocker = {
		Name = "Tủ súng",
		Size = Vector3.new(2.6, 6, 1.6),
		Color = Color3.fromRGB(60, 75, 60),
		Loot = {
			{ Item = "Ammo", Chance = 0.75, Min = 10, Max = 24 },
			{ Item = "Pistol", Chance = 0.3, Min = 1, Max = 1 },
			{ Item = "Shotgun", Chance = 0.15, Min = 1, Max = 1 },
			{ Item = "Rifle", Chance = 0.07, Min = 1, Max = 1 },
			{ Item = "Bandage", Chance = 0.3, Min = 1, Max = 1 },
		},
	},
	MedCabinet = {
		Name = "Tủ thuốc",
		Size = Vector3.new(3, 5, 1.4),
		Color = Color3.fromRGB(240, 240, 240),
		Loot = {
			{ Item = "Bandage", Chance = 0.8, Min = 1, Max = 3 },
			{ Item = "Medicine", Chance = 0.4, Min = 1, Max = 1 },
			{ Item = "Water", Chance = 0.4, Min = 1, Max = 2 },
		},
	},
	Toolbox = {
		Name = "Hộp đồ nghề",
		Size = Vector3.new(2.6, 1.4, 1.4),
		Color = Color3.fromRGB(190, 40, 40),
		Loot = {
			{ Item = "Scrap", Chance = 0.8, Min = 2, Max = 5 },
			{ Item = "Fuel", Chance = 0.5, Min = 1, Max = 2 },
			{ Item = "FireAxe", Chance = 0.08, Min = 1, Max = 1 },
		},
	},
	-- Hàng tiếp tế thả dù: mỗi ngày 1 thùng ở một con phố ngẫu nhiên
	AirDrop = {
		Name = "Hàng tiếp tế",
		Size = Vector3.new(4, 3, 4),
		Color = Color3.fromRGB(70, 95, 60),
		Loot = {
			{ Item = "Ammo", Chance = 1, Min = 20, Max = 40 },
			{ Item = "Medicine", Chance = 0.7, Min = 1, Max = 2 },
			{ Item = "Bandage", Chance = 0.8, Min = 2, Max = 3 },
			{ Item = "Food", Chance = 0.8, Min = 2, Max = 4 },
			{ Item = "Water", Chance = 0.8, Min = 2, Max = 4 },
			{ Item = "Fuel", Chance = 0.7, Min = 1, Max = 2 },
			{ Item = "Shotgun", Chance = 0.3, Min = 1, Max = 1 },
			{ Item = "Rifle", Chance = 0.25, Min = 1, Max = 1 },
		},
	},
} :: { [string]: Container }
Config.OPEN_TIME = 1 -- giây giữ E để cạy mở

-- ===== Đồ đập được (lấy vật liệu) =====
export type Breakable = { Name: string, Size: Vector3, Color: Color3, Material: Enum.Material, Hits: number, Drop: string, Min: number, Max: number, FuelChance: number? }
Config.Breakables = {
	Table = { Name = "Bàn", Size = Vector3.new(5, 2.8, 3), Color = Color3.fromRGB(130, 90, 55), Material = Enum.Material.Wood, Hits = 3, Drop = "Wood", Min = 2, Max = 4 },
	Chair = { Name = "Ghế", Size = Vector3.new(2, 3.4, 2), Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood, Hits = 2, Drop = "Wood", Min = 1, Max = 2 },
	Crate = { Name = "Thùng gỗ", Size = Vector3.new(3, 3, 3), Color = Color3.fromRGB(150, 110, 60), Material = Enum.Material.WoodPlanks, Hits = 2, Drop = "Wood", Min = 2, Max = 3 },
	Barrel = { Name = "Thùng sắt", Size = Vector3.new(2.4, 3.4, 2.4), Color = Color3.fromRGB(80, 90, 100), Material = Enum.Material.CorrodedMetal, Hits = 3, Drop = "Scrap", Min = 1, Max = 3, FuelChance = 0.2 },
	Car = { Name = "Xe hỏng", Size = Vector3.new(6, 4, 11), Color = Color3.fromRGB(120, 40, 40), Material = Enum.Material.CorrodedMetal, Hits = 6, Drop = "Scrap", Min = 4, Max = 7, FuelChance = 0.4 },
} :: { [string]: Breakable }

-- ===== Vật phẩm =====
Config.ITEMS = { "Food", "Water", "Bandage", "Medicine", "Ammo", "Wood", "Scrap", "Fuel" }
Config.ITEM_NAMES = {
	Food = "Đồ ăn",
	Water = "Nước",
	Bandage = "Băng gạc",
	Medicine = "Kháng sinh",
	Ammo = "Đạn",
	Wood = "Gỗ",
	Scrap = "Sắt vụn",
	Fuel = "Xăng",
}
Config.ITEM_ICONS = { Food = "🥫", Water = "💧", Bandage = "🩹", Medicine = "💊", Ammo = "🔫", Wood = "🪵", Scrap = "⚙", Fuel = "⛽" }
Config.START_ITEMS = { Food = 1, Water = 1 }

-- ===== Sinh tồn =====
Config.HUNGER_MAX = 100
Config.HUNGER_DECAY = 0.3
Config.THIRST_MAX = 100
Config.THIRST_DECAY = 0.45
Config.STARVE_DAMAGE = 3 -- mỗi giây khi đói lả hoặc khát khô
Config.FOOD_HUNGER = 40
Config.WATER_THIRST = 45
Config.BANDAGE_HEAL = 50

-- Nhiễm trùng: bị zombie cắn có thể nhiễm; nhiễm sẽ tăng dần, tới 100 là mất máu liên tục.
-- Chỉ thuốc kháng sinh (phòng khám, hàng tiếp tế) mới chữa được.
Config.INFECT_CHANCE = 0.25 -- mỗi cú cắn
Config.INFECT_ON_BITE = 10
Config.INFECT_RATE = 0.5 -- mỗi giây khi đã nhiễm
Config.INFECT_MAX = 100
Config.INFECT_DAMAGE = 4 -- mỗi giây khi nhiễm 100%

-- Chạy nhanh (Shift) — xử lý ở client
Config.WALK_SPEED = 16
Config.SPRINT_SPEED = 24
Config.STAMINA_MAX = 100
Config.STAMINA_DRAIN = 22 -- mỗi giây khi chạy
Config.STAMINA_REGEN = 14

-- Tiếng ồn: nổ súng sẽ gọi zombie quanh đó tới, kể cả ban ngày
Config.GUN_NOISE_RADIUS = 90
Config.NOISE_DURATION = 10

-- Hàng tiếp tế thả dù mỗi ngày
Config.AIRDROP_AT = 0.3 -- thả lúc 30% thời gian ban ngày
Config.AIRDROP_MIN_DISTANCE = 110 -- cách căn cứ tối thiểu

-- Đài phát thanh mỗi sáng
Config.RADIO_LINES = {
	"...đây là đài khẩn cấp. Nếu còn ai nghe được, hãy tránh xa các khu chợ đông người...",
	"...lực lượng cứu hộ đã rút khỏi thành phố. Lặp lại: đã rút khỏi thành phố...",
	"...nước máy không còn an toàn. Chỉ uống nước đóng chai...",
	"...chúng bị thu hút bởi tiếng động. Đừng nổ súng nếu không cần thiết...",
	"...ai bị cắn hãy tìm kháng sinh ngay, đừng đợi sốt...",
	"...máy bay tiếp tế sẽ thả hàng trong ngày. Tìm khói đỏ...",
	"...ban đêm chúng đông gấp bội. Giữ đèn sáng, giữ đèn sáng...",
	"...đây là ngày thứ mấy rồi? Tôi không còn đếm nữa... còn ai không?",
	"...con lớn nhất xuất hiện mỗi vài đêm. Đừng đối đầu một mình...",
	"...gara và trạm xăng vẫn còn nhiên liệu. Đi theo nhóm...",
}

-- ===== Căn cứ =====
-- Đèn pha chạy bằng máy phát điện. Zombie sợ ánh sáng: không thấy người đứng trong vùng sáng,
-- bước vào thì bị đốt. Máy phát ăn xăng liên tục — đi lùng xăng trong gara, xe hỏng!
Config.BASE_POSITION = Vector3.new(0, 0, 0)
Config.GENERATOR_OFFSET = Vector3.new(6, 0, -6)
Config.BENCH_OFFSET = Vector3.new(-6, 0, -6)
Config.FUEL_START = 80
Config.FUEL_PER_CAN = 30
Config.FUEL_DECAY_DAY = 0.1
Config.FUEL_DECAY_NIGHT = 0.4
Config.LIGHT_MAX_FUEL = { 100, 140, 190, 250 } -- theo cấp đèn
Config.LIGHT_RADIUS = { 24, 32, 42, 54 } -- tối đa 60
Config.LIGHT_MIN_RATIO = 0.5
Config.LIGHT_BURN_DPS = 25
Config.FENCE_HALF = 25 -- rào quanh căn cứ (nửa cạnh hình vuông)
Config.FENCE_HEIGHT = { 7, 10 }
Config.FENCE_GATE = { 9, 7 }
Config.TURRET_RANGE = { 45, 55, 65 }
Config.TURRET_DAMAGE = { 15, 22, 30 }
Config.TURRET_DELAY = { 0.8, 0.55, 0.35 }

-- ===== Zombie =====
Config.DAY_ZOMBIES_BASE = 5 -- zombie lang thang ban ngày
Config.DAY_ZOMBIES_PER_DAY = 1
Config.DAY_AGGRO_RANGE = 55 -- ban ngày zombie chỉ đuổi khi bạn tới gần
Config.NIGHT_BASE_CREATURES = 8
Config.CREATURES_PER_NIGHT = 3
Config.SPAWN_WINDOW = 0.7
Config.MAX_ALIVE = 35

Config.ZOMBIE_BASE_HEALTH = 60
Config.ZOMBIE_HEALTH_PER_WAVE = 12 -- mỗi đêm
Config.ZOMBIE_BASE_SPEED = 10
Config.ZOMBIE_SPEED_PER_WAVE = 0.4
Config.ZOMBIE_MAX_SPEED = 18
Config.ZOMBIE_DAMAGE = 12
Config.ZOMBIE_ATTACK_RANGE = 4.5
Config.ZOMBIE_ATTACK_COOLDOWN = 1
Config.RUNNER_CHANCE = 0.15
Config.FAT_CHANCE = 0.12 -- "xác sống béo" từ đêm 2: trâu, chậm, đánh đau
Config.FAT_HEALTH_MULT = 3
Config.FAT_SPEED_PENALTY = 4
Config.FAT_DAMAGE_MULT = 1.6
Config.FAT_SCALE = 1.3
Config.AI_TICK = 0.25

Config.PATH_RECOMPUTE = 1.5
Config.PATH_DIRECT_DISTANCE = 12
Config.PATH_MAX_CONCURRENT = 6

Config.BOSS_NAME = "GÃ KHỔNG LỒ"
Config.BOSS_EVERY = 5
Config.BOSS_BASE_HEALTH = 1500
Config.BOSS_HEALTH_PER_BOSS = 1000
Config.BOSS_SPEED = 11
Config.BOSS_DAMAGE = 35
Config.BOSS_ATTACK_RANGE = 8
Config.BOSS_SCALE = 2

-- ===== Vũ khí cận chiến =====
export type Melee = {
	Name: string,
	Damage: number,
	Smash: number, -- số "nhát" tính lên đồ đập được mỗi cú
	SwingDelay: number,
	Range: number,
	Color: Color3,
	Length: number,
}
Config.MELEE_ORDER = { "Crowbar", "Bat", "FireAxe" }
Config.Melee = {
	Crowbar = { Name = "Xà beng", Damage = 18, Smash = 1, SwingDelay = 0.55, Range = 8, Color = Color3.fromRGB(160, 40, 40), Length = 3 },
	Bat = { Name = "Gậy bóng chày", Damage = 30, Smash = 1, SwingDelay = 0.6, Range = 8, Color = Color3.fromRGB(190, 150, 100), Length = 3.4 },
	FireAxe = { Name = "Rìu cứu hỏa", Damage = 45, Smash = 2, SwingDelay = 0.65, Range = 9, Color = Color3.fromRGB(200, 30, 30), Length = 3.6 },
} :: { [string]: Melee }

-- ===== Súng (chỉ tìm được trong nhà) =====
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
	Pistol = { Name = "Súng lục", Damage = 25, FireDelay = 0.25, Pellets = 1, Spread = 0.5, MagSize = 12, ReloadTime = 1.2, Range = 300, Color = Color3.fromRGB(40, 40, 45), Length = 1.6 },
	Shotgun = { Name = "Shotgun", Damage = 14, FireDelay = 0.85, Pellets = 7, Spread = 7, MagSize = 6, ReloadTime = 2, Range = 120, Color = Color3.fromRGB(110, 70, 40), Length = 2.6 },
	Rifle = { Name = "Súng trường", Damage = 20, FireDelay = 0.1, Pellets = 1, Spread = 1.5, MagSize = 30, ReloadTime = 1.8, Range = 350, Color = Color3.fromRGB(60, 75, 55), Length = 3 },
} :: { [string]: Weapon }
Config.HEADSHOT_MULTIPLIER = 2
Config.DUPLICATE_WEAPON_AMMO = 12 -- nhặt được súng đã có thì đổi thành đạn

-- ===== Bàn chế tạo & nâng cấp căn cứ =====
export type Cost = { [string]: number }
export type Recipe = { Title: string, Desc: string, Kind: string, Cost: Cost?, Levels: { Cost }? }
Config.CRAFT_RANGE = 16
Config.RECIPE_ORDER = { "Light", "Fence", "Turret", "Bandage", "Ammo" }
Config.Recipes = {
	Light = {
		Title = "Đèn pha",
		Desc = "Vùng sáng to hơn, máy phát chứa nhiều xăng hơn",
		Kind = "Light",
		Levels = { { Wood = 20, Scrap = 15 }, { Wood = 40, Scrap = 30 }, { Wood = 70, Scrap = 55 } },
	},
	Fence = {
		Title = "Rào chắn",
		Desc = "Rào quanh căn cứ, zombie phải đi qua cổng",
		Kind = "Fence",
		Levels = { { Wood = 40, Scrap = 10 }, { Wood = 30, Scrap = 50 } },
	},
	Turret = {
		Title = "Súng máy tự động",
		Desc = "Tự bắn zombie tới gần căn cứ",
		Kind = "Turret",
		Levels = { { Scrap = 40, Wood = 10 }, { Scrap = 70 }, { Scrap = 110 } },
	},
	Bandage = { Title = "Băng gạc", Desc = "Chế 1 băng gạc", Kind = "Item", Cost = { Wood = 2, Scrap = 1 } },
	Ammo = { Title = "Đạn tự chế", Desc = "Chế 10 viên đạn", Kind = "Item", Cost = { Scrap = 4 } },
} :: { [string]: Recipe }
Config.RECIPE_GIVES = { Bandage = { Bandage = 1 }, Ammo = { Ammo = 10 } }

-- ===== Helpers =====
function Config.isBossNight(night: number): boolean
	return night > 0 and night % Config.BOSS_EVERY == 0
end

-- Cost of the next level of an upgrade (nil = maxed), or the fixed cost of an item recipe
function Config.getRecipeCost(recipeId: string, currentLevel: number): Cost?
	local recipe = Config.Recipes[recipeId]
	if not recipe then
		return nil
	end
	if recipe.Levels then
		return recipe.Levels[currentLevel + (if recipe.Kind == "Light" then 0 else 1)]
	end
	return recipe.Cost
end

-- Light starts at level 1; fence and turret start at level 0
function Config.getMaxLevel(recipeId: string): number
	local recipe = Config.Recipes[recipeId]
	local n = if recipe and recipe.Levels then #recipe.Levels else 0
	return if recipeId == "Light" then n + 1 else n
end

function Config.formatCost(cost: Cost): string
	local parts = {}
	for _, item in ipairs(Config.ITEMS) do
		local n = cost[item]
		if n and n > 0 then
			table.insert(parts, n .. " " .. Config.ITEM_ICONS[item])
		end
	end
	return table.concat(parts, "  ")
end

function Config.isWeaponItem(item: string): boolean
	return Config.Melee[item] ~= nil or Config.Weapons[item] ~= nil
end

function Config.itemDisplayName(item: string): string
	if Config.Melee[item] then
		return Config.Melee[item].Name
	elseif Config.Weapons[item] then
		return Config.Weapons[item].Name
	end
	return (Config.ITEM_ICONS[item] or "") .. " " .. (Config.ITEM_NAMES[item] or item)
end

return Config
