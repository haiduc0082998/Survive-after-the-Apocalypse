--!strict
-- ZombieGame system: ServerScriptService/Server/Systems/ZombieGame
-- Lo toàn bộ logic: vòng đợt, sinh zombie, AI, xử lý bắn, điểm, cửa hàng.
-- Server là bên quyết định mọi thứ (chống hack): client chỉ gửi "tôi bắn về hướng này".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local ZombieGame = {}

Players.CharacterAutoLoads = false -- người chết phải chờ tới lúc nghỉ giữa đợt mới hồi sinh

-- ===== Không khí ban đêm =====
Lighting.ClockTime = 19
Lighting.FogColor = Color3.fromRGB(25, 30, 25)
Lighting.FogStart = 40
Lighting.FogEnd = 260

-- ===== Remotes =====
local remotes = Instance.new("Folder")
remotes.Name = "ZombieRemotes"

local shootEvent = Instance.new("RemoteEvent")
shootEvent.Name = "Shoot"
shootEvent.Parent = remotes

local shopFunction = Instance.new("RemoteFunction")
shopFunction.Name = "Shop"
shopFunction.Parent = remotes

remotes.Parent = ReplicatedStorage

-- ===== Thư mục trong Workspace =====
local zombiesFolder = workspace:FindFirstChild("Zombies") or Instance.new("Folder")
zombiesFolder.Name = "Zombies"
zombiesFolder.Parent = workspace

-- Muốn tự đặt điểm sinh zombie: tạo Folder "ZombieSpawns" trong Workspace và bỏ vài Part vào.
local spawnsFolder = workspace:FindFirstChild("ZombieSpawns")
if not spawnsFolder then
	spawnsFolder = Instance.new("Folder")
	spawnsFolder.Name = "ZombieSpawns"
	local d = Config.DEFAULT_SPAWN_DISTANCE
	for _, offset in ipairs({ Vector3.new(d, 0, 0), Vector3.new(-d, 0, 0), Vector3.new(0, 0, d), Vector3.new(0, 0, -d) }) do
		local p = Instance.new("Part")
		p.Name = "Spawn"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.new(4, 1, 4)
		p.Position = offset + Vector3.new(0, 1, 0)
		p.Parent = spawnsFolder
	end
	spawnsFolder.Parent = workspace
end

-- =====================================================================
-- MẪU ZOMBIE (tạo bằng code, không cần tải model)
-- =====================================================================
local function newPart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Dự phòng nếu không tạo được rig R15
local function buildFallbackZombie(): Model
	local model = Instance.new("Model")
	local root = newPart("HumanoidRootPart", Vector3.new(2, 2, 1), Color3.new(), model)
	root.Transparency = 1
	root.CanCollide = false
	local torso = newPart("Torso", Vector3.new(2, 2, 1), Color3.fromRGB(80, 60, 45), model)
	torso.CFrame = root.CFrame
	local head = newPart("Head", Vector3.new(1.2, 1.2, 1.2), Color3.fromRGB(110, 150, 80), model)
	head.CFrame = root.CFrame * CFrame.new(0, 1.6, 0)
	for _, part in ipairs({ torso, head }) do
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = part
		w.Parent = root
	end
	local hum = Instance.new("Humanoid")
	hum.RequiresNeck = false
	hum.HipHeight = 2
	hum.Parent = model
	model.PrimaryPart = root
	return model
end

local function buildZombieTemplate(): Model
	local desc = Instance.new("HumanoidDescription")
	local skin = Color3.fromRGB(110, 150, 80)
	desc.HeadColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.TorsoColor = Color3.fromRGB(80, 60, 45)
	desc.LeftLegColor = Color3.fromRGB(45, 45, 60)
	desc.RightLegColor = Color3.fromRGB(45, 45, 60)

	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	local model: Model
	if ok and result then
		model = result
	else
		warn("[Zombie] Không tạo được rig R15, dùng zombie khối:", result)
		model = buildFallbackZombie()
	end

	model.Name = "Zombie"
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
	end
	model.Parent = ServerStorage
	return model
end

local zombieTemplate = buildZombieTemplate()

-- Animation đi bộ mặc định của Roblox (R15), cho zombie khỏi "trượt"
local walkAnim = Instance.new("Animation")
walkAnim.AnimationId = "rbxassetid://507777826"

local function playWalk(model: Model, hum: Humanoid)
	if not model:FindFirstChild("UpperTorso") then
		return
	end
	pcall(function()
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = hum
		local track = animator:LoadAnimation(walkAnim)
		track.Looped = true
		track:Play()
		track:AdjustSpeed(hum.WalkSpeed / 14)
	end)
end

local function spawnZombie(wave: number)
	local spawns = spawnsFolder:GetChildren()
	if #spawns == 0 then
		return
	end
	local spawnPart = spawns[math.random(#spawns)] :: BasePart

	local zombie = zombieTemplate:Clone()
	local hum = zombie:FindFirstChildOfClass("Humanoid") :: Humanoid

	local hp = Config.ZOMBIE_BASE_HEALTH + (wave - 1) * Config.ZOMBIE_HEALTH_PER_WAVE
	local speed = math.min(Config.ZOMBIE_BASE_SPEED + (wave - 1) * Config.ZOMBIE_SPEED_PER_WAVE, Config.ZOMBIE_MAX_SPEED)

	if wave >= 3 and math.random() < Config.RUNNER_CHANCE then
		-- Zombie chạy: nhanh hơn nhưng yếu hơn
		zombie.Name = "Zombie chạy"
		hp = math.floor(hp * 0.6)
		speed += 6
	end

	hum.MaxHealth = hp
	hum.Health = hp
	hum.WalkSpeed = speed

	local offset = Vector3.new(math.random(-8, 8), 4, math.random(-8, 8))
	zombie:PivotTo(CFrame.new(spawnPart.Position + offset))
	zombie.Parent = zombiesFolder

	local root = zombie:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		pcall(function()
			root:SetNetworkOwner(nil) -- server điều khiển vật lý zombie
		end)
	end

	playWalk(zombie, hum)

	hum.Died:Connect(function()
		Debris:AddItem(zombie, 3)
	end)
end

local function countAliveZombies(): number
	local n = 0
	for _, z in ipairs(zombiesFolder:GetChildren()) do
		local hum = z:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			n += 1
		end
	end
	return n
end

local function clearZombies()
	for _, z in ipairs(zombiesFolder:GetChildren()) do
		z:Destroy()
	end
end

-- =====================================================================
-- NGƯỜI CHƠI
-- =====================================================================
type PlayerData = {
	DamageLevel: number,
	FireRateLevel: number,
	LastShot: number,
	LastShop: number,
}
local playerData: { [Player]: PlayerData } = {}

local function getStat(player: Player, name: string): IntValue?
	local ls = player:FindFirstChild("leaderstats")
	return ls and ls:FindFirstChild(name) :: IntValue?
end

local function addPoints(player: Player, amount: number)
	local s = getStat(player, "Điểm")
	if s then
		s.Value += amount
	end
end

local function getAliveHumanoid(player: Player): Humanoid?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		return hum
	end
	return nil
end

local function makeGun(): Tool
	local tool = Instance.new("Tool")
	tool.Name = Config.GUN_NAME
	tool.ToolTip = "Giữ chuột trái để bắn"
	tool.CanBeDropped = false

	local handle = newPart("Handle", Vector3.new(0.4, 0.8, 2.2), Color3.fromRGB(40, 40, 45), tool)
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Massless = true

	local barrel = newPart("Barrel", Vector3.new(0.25, 0.25, 1), Color3.fromRGB(20, 20, 20), tool)
	barrel.CanCollide = false
	barrel.Massless = true
	barrel.CFrame = handle.CFrame * CFrame.new(0, 0.2, -1.5)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = barrel
	weld.Parent = handle

	return tool
end

local function resetPlayer(player: Player)
	local data = playerData[player]
	if data then
		data.DamageLevel = 0
		data.FireRateLevel = 0
	end
	player:SetAttribute("DamageLevel", 0)
	player:SetAttribute("FireRateLevel", 0)
	local points = getStat(player, "Điểm")
	local kills = getStat(player, "Hạ gục")
	if points then
		points.Value = 0
	end
	if kills then
		kills.Value = 0
	end
end

local function onPlayerAdded(player: Player)
	playerData[player] = { DamageLevel = 0, FireRateLevel = 0, LastShot = 0, LastShop = 0 }

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local points = Instance.new("IntValue")
	points.Name = "Điểm"
	points.Parent = ls
	local kills = Instance.new("IntValue")
	kills.Name = "Hạ gục"
	kills.Parent = ls
	ls.Parent = player

	player:SetAttribute("DamageLevel", 0)
	player:SetAttribute("FireRateLevel", 0)

	player.CharacterAdded:Connect(function(char)
		-- Cho súng thẳng vào tay
		makeGun().Parent = char
	end)

	-- Vào lúc đang đánh nhau thì chờ đợt nghỉ mới được xuống
	if workspace:GetAttribute("State") ~= "Wave" then
		player:LoadCharacter()
	end
end


local function countAlivePlayers(): number
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if getAliveHumanoid(p) then
			n += 1
		end
	end
	return n
end

local function respawnDeadPlayers()
	for _, p in ipairs(Players:GetPlayers()) do
		if not getAliveHumanoid(p) then
			task.spawn(function()
				p:LoadCharacter()
			end)
		end
	end
end

-- =====================================================================
-- BẮN SÚNG (server kiểm tra hết)
-- =====================================================================
local function isFiniteVector(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z
		and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function makeTracer(from: Vector3, to: Vector3)
	local dist = (to - from).Magnitude
	if dist < 0.1 then
		return
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 220, 120)
	p.Size = Vector3.new(0.08, 0.08, dist)
	p.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -dist / 2)
	p.Parent = workspace
	Debris:AddItem(p, 0.05)
end

shootEvent.OnServerEvent:Connect(function(player: Player, targetPos: any)
	if typeof(targetPos) ~= "Vector3" or not isFiniteVector(targetPos) then
		return
	end
	local data = playerData[player]
	if not data then
		return
	end

	-- Chống bắn nhanh hơn tốc độ cho phép (có chừa sai số mạng)
	local now = os.clock()
	if now - data.LastShot < Config.getFireDelay(data.FireRateLevel) * 0.75 then
		return
	end

	local char = player.Character
	if not char or not getAliveHumanoid(player) then
		return
	end
	local tool = char:FindFirstChild(Config.GUN_NAME)
	local head = char:FindFirstChild("Head") :: BasePart?
	if not tool or not tool:IsA("Tool") or not head then
		return
	end
	data.LastShot = now

	local origin = head.Position
	local dir = targetPos - origin
	if dir.Magnitude < 0.1 then
		return
	end
	dir = dir.Unit * Config.GUN_RANGE

	-- Đạn xuyên qua người chơi (không bắn trúng đồng đội)
	local exclude = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude

	local result = workspace:Raycast(origin, dir, params)
	local hitPos = if result then result.Position else origin + dir

	local handle = tool:FindFirstChild("Handle") :: BasePart?
	makeTracer(if handle then handle.Position else origin, hitPos)

	if not result then
		return
	end
	local model = result.Instance:FindFirstAncestorOfClass("Model")
	if not model or model.Parent ~= zombiesFolder then
		return
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end

	local damage = Config.getDamage(data.DamageLevel)
	if result.Instance.Name == "Head" then
		damage *= Config.HEADSHOT_MULTIPLIER
	end
	hum:TakeDamage(damage)
	addPoints(player, Config.POINTS_PER_HIT)

	if hum.Health <= 0 and not model:GetAttribute("Dead") then
		model:SetAttribute("Dead", true)
		addPoints(player, Config.POINTS_PER_KILL)
		local kills = getStat(player, "Hạ gục")
		if kills then
			kills.Value += 1
		end
	end
end)

-- =====================================================================
-- CỬA HÀNG
-- =====================================================================
shopFunction.OnServerInvoke = function(player: Player, itemId: any)
	local data = playerData[player]
	local points = getStat(player, "Điểm")
	if not data or not points then
		return false, "Lỗi dữ liệu"
	end
	if typeof(itemId) ~= "string" then
		return false, "Vật phẩm không hợp lệ"
	end

	local now = os.clock()
	if now - data.LastShop < 0.2 then
		return false, "Từ từ thôi!"
	end
	data.LastShop = now

	if itemId == "Damage" or itemId == "FireRate" then
		local item = Config.Shop[itemId]
		local key = itemId .. "Level"
		local level = data[key] :: number
		if level >= item.MaxLevel then
			return false, "Đã đạt cấp tối đa"
		end
		local cost = Config.getUpgradeCost(itemId, level)
		if points.Value < cost then
			return false, "Không đủ điểm (cần " .. cost .. ")"
		end
		points.Value -= cost
		data[key] = level + 1
		player:SetAttribute(key, level + 1)
		return true, item.Title .. " lên cấp " .. (level + 1)
	elseif itemId == "Heal" then
		local hum = getAliveHumanoid(player)
		if not hum then
			return false, "Bạn đang gục"
		end
		if hum.Health >= hum.MaxHealth then
			return false, "Máu đã đầy"
		end
		local cost = Config.Shop.Heal.Cost
		if points.Value < cost then
			return false, "Không đủ điểm (cần " .. cost .. ")"
		end
		points.Value -= cost
		hum.Health = hum.MaxHealth
		return true, "Đã hồi đầy máu"
	end

	return false, "Vật phẩm không tồn tại"
end

-- =====================================================================
-- AI ZOMBIE (một vòng lặp chung cho tất cả, nhẹ hơn mỗi con một luồng)
-- =====================================================================
local lastAttack: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function runZombieAI()
	while true do
		task.wait(Config.AI_TICK)

		local targets = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local hum = getAliveHumanoid(p)
			local root = hum and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and root then
				table.insert(targets, { hum = hum, root = root })
			end
		end

		local now = os.clock()
		for _, zombie in ipairs(zombiesFolder:GetChildren()) do
			local zHum = zombie:FindFirstChildOfClass("Humanoid")
			local zRoot = zombie:FindFirstChild("HumanoidRootPart") :: BasePart?
			if zHum and zRoot and zHum.Health > 0 then
				local best, bestDist = nil, math.huge
				for _, t in ipairs(targets) do
					local d = (t.root.Position - zRoot.Position).Magnitude
					if d < bestDist then
						best, bestDist = t, d
					end
				end
				if best then
					zHum:MoveTo(best.root.Position)
					if bestDist <= Config.ZOMBIE_ATTACK_RANGE and now - (lastAttack[zombie] or 0) >= Config.ZOMBIE_ATTACK_COOLDOWN then
						lastAttack[zombie] = now
						best.hum:TakeDamage(Config.ZOMBIE_DAMAGE)
					end
				end
			end
		end
	end
end

-- =====================================================================
-- VÒNG CHƠI CHÍNH
-- =====================================================================
local function runRounds()
	workspace:SetAttribute("State", "Waiting")
	workspace:SetAttribute("Wave", 0)
	workspace:SetAttribute("Timer", 0)
	workspace:SetAttribute("ZombiesLeft", 0)
	workspace:SetAttribute("BestWave", 0)

	local wave = 0

	while true do
		while #Players:GetPlayers() == 0 do
			task.wait(1)
		end

		-- Nghỉ giữa đợt: hồi sinh người gục, đi mua đồ
		workspace:SetAttribute("State", "Intermission")
		for t = Config.INTERMISSION, 1, -1 do
			workspace:SetAttribute("Timer", t)
			respawnDeadPlayers()
			task.wait(1)
		end

		wave += 1
		workspace:SetAttribute("Wave", wave)
		workspace:SetAttribute("State", "Wave")

		local total = Config.BASE_ZOMBIES + (wave - 1) * Config.ZOMBIES_PER_WAVE
		local spawned = 0
		local lost = false

		while true do
			if countAlivePlayers() == 0 then
				lost = true
				break
			end
			local alive = countAliveZombies()
			if spawned < total and alive < Config.MAX_ALIVE then
				spawnZombie(wave)
				spawned += 1
				alive += 1
			end
			workspace:SetAttribute("ZombiesLeft", (total - spawned) + alive)
			if spawned >= total and alive == 0 then
				break
			end
			task.wait(Config.SPAWN_INTERVAL)
		end

		if lost then
			local survived = wave - 1
			if survived > (workspace:GetAttribute("BestWave") or 0) then
				workspace:SetAttribute("BestWave", survived)
			end
			workspace:SetAttribute("State", "GameOver")
			task.wait(6)
			clearZombies()
			for _, p in ipairs(Players:GetPlayers()) do
				resetPlayer(p)
			end
			wave = 0
			workspace:SetAttribute("Wave", 0)
		else
			for _, p in ipairs(Players:GetPlayers()) do
				addPoints(p, Config.WAVE_BONUS * wave)
			end
		end
	end
end

function ZombieGame.init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		playerData[player] = nil
	end)
end

function ZombieGame.start()
	task.spawn(runZombieAI)
	runRounds()
end

return ZombieGame
