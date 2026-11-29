--!strict
-- Zombies: building/spawning zombies (+ the boss) and the shared AI loop:
-- direct chase when in sight, PathfindingService through streets and doorways otherwise.
-- Zombies fear the base floodlight: they ignore players standing in it and burn if they enter.
-- By day a few wander the streets and only chase players who come close.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")
local PathfindingService = game:GetService("PathfindingService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local City = require(script.Parent:WaitForChild("City"))
local Base = require(script.Parent:WaitForChild("Base"))

local Zombies = {}

-- ===== Folders =====
local folder = workspace:FindFirstChild("Zombies") or Instance.new("Folder")
folder.Name = "Zombies"
folder.Parent = workspace
Zombies.folder = folder

-- Tự đặt điểm sinh: tạo Folder "ZombieSpawns" trong Workspace và bỏ vài Part vào.
local spawnsFolder = workspace:FindFirstChild("ZombieSpawns")
if not spawnsFolder then
	local newFolder = Instance.new("Folder")
	newFolder.Name = "ZombieSpawns"
	local d = City.EXTENT + 8
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local offset = Base.CENTER + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local p = Instance.new("Part")
		p.Name = "Spawn"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.new(4, 1, 4)
		p.Position = offset + Vector3.new(0, 1, 0)
		p.Parent = newFolder
	end
	newFolder.Parent = workspace
	spawnsFolder = newFolder
end

-- =====================================================================
-- TEMPLATES (built in code, no assets needed)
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

-- Fallback if an R15 rig cannot be created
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

local function buildRig(skin: Color3, shirt: Color3, pants: Color3): Model
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.TorsoColor = shirt
	desc.LeftLegColor = pants
	desc.RightLegColor = pants
	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and result then
		return result
	end
	warn("[Zombies] Could not create R15 rig, using block zombie:", result)
	return buildFallbackZombie()
end

local zombieTemplate = buildRig(Color3.fromRGB(110, 150, 80), Color3.fromRGB(80, 60, 45), Color3.fromRGB(45, 45, 60))
zombieTemplate.Name = "Xác sống"
zombieTemplate.Parent = ServerStorage

local bossTemplate = buildRig(Color3.fromRGB(140, 60, 60), Color3.fromRGB(40, 20, 20), Color3.fromRGB(30, 30, 30))
bossTemplate.Name = Config.BOSS_NAME
pcall(function()
	bossTemplate:ScaleTo(Config.BOSS_SCALE)
end)
bossTemplate:SetAttribute("IsBoss", true)
bossTemplate.Parent = ServerStorage

for _, template in ipairs({ zombieTemplate, bossTemplate }) do
	local hum = template:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
	end
end

-- Default Roblox R15 walk animation so zombies don't slide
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

-- =====================================================================
-- SPAWNING
-- =====================================================================
function Zombies.spawn(night: number, isBoss: boolean, at: Vector3?)
	local spawnPos: Vector3
	if at then
		spawnPos = at
	else
		local spawns = {}
		for _, child in ipairs(spawnsFolder:GetChildren()) do
			if child:IsA("BasePart") then
				table.insert(spawns, child)
			end
		end
		if #spawns == 0 then
			return
		end
		spawnPos = spawns[math.random(#spawns)].Position
	end

	local zombie = (if isBoss then bossTemplate else zombieTemplate):Clone()
	local hum = zombie:FindFirstChildOfClass("Humanoid") :: Humanoid

	local hp, speed, damage, range
	if isBoss then
		local bossNumber = math.max(1, math.floor(night / Config.BOSS_EVERY))
		hp = Config.BOSS_BASE_HEALTH + (bossNumber - 1) * Config.BOSS_HEALTH_PER_BOSS
		speed = Config.BOSS_SPEED
		damage = Config.BOSS_DAMAGE
		range = Config.BOSS_ATTACK_RANGE
	else
		hp = Config.ZOMBIE_BASE_HEALTH + (night - 1) * Config.ZOMBIE_HEALTH_PER_WAVE
		speed = math.min(
			Config.ZOMBIE_BASE_SPEED + (night - 1) * Config.ZOMBIE_SPEED_PER_WAVE,
			Config.ZOMBIE_MAX_SPEED
		)
		damage = Config.ZOMBIE_DAMAGE
		range = Config.ZOMBIE_ATTACK_RANGE
		local roll = math.random()
		local runnerChance = if night >= 3 then Config.RUNNER_CHANCE else 0
		if roll < runnerChance then
			zombie.Name = "Xác sống chạy" -- faster but weaker
			hp = math.floor(hp * 0.6)
			speed += 6
		elseif night >= 2 and roll < runnerChance + Config.FAT_CHANCE then
			zombie.Name = "Xác sống béo" -- slow, tanky, hits hard
			hp = math.floor(hp * Config.FAT_HEALTH_MULT)
			speed = math.max(6, speed - Config.FAT_SPEED_PENALTY)
			damage = math.floor(damage * Config.FAT_DAMAGE_MULT)
			range += 1
			pcall(function()
				zombie:ScaleTo(Config.FAT_SCALE)
			end)
			local bodyColors = zombie:FindFirstChildOfClass("BodyColors")
			if bodyColors then
				bodyColors:Destroy() -- otherwise it would override the tint below
			end
			for _, d in ipairs(zombie:GetDescendants()) do
				if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
					d.Color = d.Color:Lerp(Color3.fromRGB(90, 110, 50), 0.4)
				end
			end
		end
	end

	hum.MaxHealth = hp
	hum.Health = hp
	hum.WalkSpeed = speed
	zombie:SetAttribute("Damage", damage)
	zombie:SetAttribute("AttackRange", range)

	local offset = Vector3.new(math.random(-8, 8), if isBoss then 8 else 4, math.random(-8, 8))
	zombie:PivotTo(CFrame.new(spawnPos + offset))
	zombie.Parent = folder

	local root = zombie:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		pcall(function()
			root:SetNetworkOwner(nil) -- server owns zombie physics
		end)
	end

	playWalk(zombie, hum)

	if isBoss then
		workspace:SetAttribute("BossMaxHealth", hp)
		workspace:SetAttribute("BossHealth", hp)
		hum.HealthChanged:Connect(function(h)
			workspace:SetAttribute("BossHealth", math.max(0, math.ceil(h)))
		end)
	end

	hum.Died:Connect(function()
		if isBoss then
			workspace:SetAttribute("BossHealth", 0)
		end
		Debris:AddItem(zombie, 3)
	end)
end

function Zombies.countAlive(): number
	local n = 0
	for _, z in ipairs(folder:GetChildren()) do
		local hum = z:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			n += 1
		end
	end
	return n
end

-- Dawn: every creature burns away
function Zombies.burnAll()
	for _, z in ipairs(folder:GetChildren()) do
		local hum = z:FindFirstChildOfClass("Humanoid")
		local rootPart = z:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health > 0 then
			if rootPart then
				Instance.new("Fire").Parent = rootPart
			end
			z:SetAttribute("Dead", true) -- no kill credit
			hum.Health = 0
		end
	end
end

function Zombies.clear()
	for _, z in ipairs(folder:GetChildren()) do
		z:Destroy()
	end
	workspace:SetAttribute("BossHealth", 0)
end

-- =====================================================================
-- AI + PATHFINDING
-- =====================================================================
type PathState = {
	waypoints: { PathWaypoint },
	index: number,
	computedAt: number,
	computing: boolean,
	goal: Vector3,
}

local paths: { [Model]: PathState } = setmetatable({}, { __mode = "k" }) :: any
local lastAttack: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local activeComputes = 0
local nextWander: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude

local function hasLineOfSight(from: Vector3, to: Vector3, targetChar: Model): boolean
	losParams.FilterDescendantsInstances = { folder, targetChar }
	return workspace:Raycast(from, to - from, losParams) == nil
end

local function requestPath(zombie: Model, state: PathState, from: Vector3, goal: Vector3)
	state.computing = true
	activeComputes += 1
	task.spawn(function()
		local isBoss = zombie:GetAttribute("IsBoss") == true
		local path = PathfindingService:CreatePath({
			AgentRadius = if isBoss then 4 else 2,
			AgentHeight = if isBoss then 10 else 5,
			AgentCanJump = true,
		})
		local ok = pcall(function()
			path:ComputeAsync(from, goal)
		end)
		activeComputes -= 1
		state.computing = false
		state.computedAt = os.clock()
		state.goal = goal
		if ok and path.Status == Enum.PathStatus.Success then
			state.waypoints = path:GetWaypoints()
			state.index = 2 -- waypoint 1 is where the zombie already stands
		else
			state.waypoints = {}
			state.index = 1
		end
	end)
end

local function moveZombie(zombie: Model, zHum: Humanoid, zRoot: BasePart, targetChar: Model, targetPos: Vector3, dist: number, now: number)
	if dist < Config.PATH_DIRECT_DISTANCE or hasLineOfSight(zRoot.Position, targetPos, targetChar) then
		paths[zombie] = nil
		zHum:MoveTo(targetPos)
		return
	end

	local state = paths[zombie]
	if not state then
		state = { waypoints = {}, index = 1, computedAt = 0, computing = false, goal = targetPos }
		paths[zombie] = state
	end

	local stale = now - state.computedAt > Config.PATH_RECOMPUTE or (state.goal - targetPos).Magnitude > 10
	if stale and not state.computing and activeComputes < Config.PATH_MAX_CONCURRENT then
		requestPath(zombie, state, zRoot.Position, targetPos)
	end

	local wp = state.waypoints[state.index]
	if wp then
		local flat = Vector3.new(wp.Position.X - zRoot.Position.X, 0, wp.Position.Z - zRoot.Position.Z)
		if flat.Magnitude < 3 then
			state.index += 1
			wp = state.waypoints[state.index]
		end
	end
	if wp then
		if wp.Action == Enum.PathWaypointAction.Jump then
			zHum.Jump = true
		end
		zHum:MoveTo(wp.Position)
	else
		zHum:MoveTo(targetPos)
	end
end

type Target = { hum: Humanoid, root: BasePart, char: Model, player: Player }

-- Gunshots: zombies within earshot hunt the shooter for a while, even by day
type Noise = { player: Player, untilTime: number }
local noise: { [Model]: Noise } = setmetatable({}, { __mode = "k" }) :: any

function Zombies.alert(player: Player, pos: Vector3)
	local untilTime = os.clock() + Config.NOISE_DURATION
	for _, child in ipairs(folder:GetChildren()) do
		local zRoot = child:FindFirstChild("HumanoidRootPart")
		if child:IsA("Model") and zRoot and zRoot:IsA("BasePart") then
			if (zRoot.Position - pos).Magnitude <= Config.GUN_NOISE_RADIUS then
				noise[child] = { player = player, untilTime = untilTime }
			end
		end
	end
end

local function tick()
	local targets: { Target } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local hum = PlayerData.getAliveHumanoid(p)
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		-- players inside the campfire light are invisible to creatures
		if hum and char and root and root:IsA("BasePart") and not Base.isInLight(root.Position) then
			table.insert(targets, { hum = hum, root = root, char = char, player = p })
		end
	end

	local now = os.clock()
	for _, child in ipairs(folder:GetChildren()) do
		local zombie = child :: Model
		local zHum = zombie:FindFirstChildOfClass("Humanoid")
		local zRoot = zombie:FindFirstChild("HumanoidRootPart")
		if zHum and zRoot and zRoot:IsA("BasePart") and zHum.Health > 0 then
			local best: Target? = nil
			local bestDist = math.huge
			for _, t in ipairs(targets) do
				local d = (t.root.Position - zRoot.Position).Magnitude
				if d < bestDist then
					best, bestDist = t, d
				end
			end
			local isDay = workspace:GetAttribute("State") == "Day"
			if best and isDay and bestDist > Config.DAY_AGGRO_RANGE then
				best = nil -- by day they only notice you up close
			end
			local heard = noise[zombie]
			if heard and now < heard.untilTime then
				for _, t in ipairs(targets) do
					if t.player == heard.player then
						best, bestDist = t, (t.root.Position - zRoot.Position).Magnitude
					end
				end
			end
			if Base.isInLight(zRoot.Position) then
				-- stepped into the light: burn and back off
				zHum:TakeDamage(Config.LIGHT_BURN_DPS * Config.AI_TICK)
				local away = Vector3.new(zRoot.Position.X - Base.CENTER.X, 0, zRoot.Position.Z - Base.CENTER.Z)
				if away.Magnitude < 0.1 then
					away = Vector3.new(1, 0, 0)
				end
				zHum:MoveTo(zRoot.Position + away.Unit * 20)
			elseif best then
				moveZombie(zombie, zHum, zRoot, best.char, best.root.Position, bestDist, now)
				local range = (zombie:GetAttribute("AttackRange") or Config.ZOMBIE_ATTACK_RANGE) :: number
				if bestDist <= range and now - (lastAttack[zombie] or 0) >= Config.ZOMBIE_ATTACK_COOLDOWN then
					lastAttack[zombie] = now
					best.hum:TakeDamage((zombie:GetAttribute("Damage") or Config.ZOMBIE_DAMAGE) :: number)
					PlayerData.onBitten(best.player)
				end
			elseif isDay then
				-- shamble around aimlessly
				if now >= (nextWander[zombie] or 0) then
					nextWander[zombie] = now + math.random(4, 9)
					zHum:MoveTo(zRoot.Position + Vector3.new(math.random(-25, 25), 0, math.random(-25, 25)))
				end
			else
				-- night, everyone is in the light: crowd around its edge
				paths[zombie] = nil
				zHum:MoveTo(Base.CENTER)
			end
		end
	end
end

function Zombies.start()
	while true do
		task.wait(Config.AI_TICK)
		local ok, err = pcall(tick)
		if not ok then
			warn("[Zombies] AI tick error:", err)
		end
	end
end

return Zombies
