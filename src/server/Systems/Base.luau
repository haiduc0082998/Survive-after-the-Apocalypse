--!strict
-- Base: the survivors' camp in the middle of the city.
--   * Generator + floodlight: a light radius zombies won't enter. Burns fuel (xăng) constantly.
--   * Fence: walls around the camp with gates, so zombies funnel in through the gaps.
--   * Turret: shoots the nearest zombie in range.
--   * Workbench: where crafting and upgrades happen (handled by Combat).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Net = require(script.Parent:WaitForChild("Net"))

local Base = {}

local CENTER = Config.BASE_POSITION + Vector3.new(0, 0.4, 0) -- on top of the plaza sidewalk
Base.CENTER = CENTER
Base.BENCH = CENTER + Config.BENCH_OFFSET

local root = Instance.new("Folder")
root.Name = "Base"
root.Parent = workspace

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function prompt(parent: Instance, name: string, action: string, object: string, key: Enum.KeyCode?): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.Name = name
	pr.ActionText = action
	pr.ObjectText = object
	pr.HoldDuration = 0.3
	pr.MaxActivationDistance = 10
	pr.RequiresLineOfSight = false
	if key then
		pr.KeyboardKeyCode = key
		pr.HoldDuration = 0
	end
	pr.Parent = parent
	return pr
end

-- =====================================================================
-- FLOODLIGHT + GENERATOR
-- =====================================================================
part({
	Name = "LightPole",
	Size = Vector3.new(1, 16, 1),
	CFrame = CFrame.new(CENTER + Vector3.new(0, 8, -4)),
	Color = Color3.fromRGB(70, 70, 75),
	Material = Enum.Material.Metal,
}, root)
local lampHead = part({
	Name = "Floodlight",
	Size = Vector3.new(3, 1.2, 3),
	CFrame = CFrame.new(CENTER + Vector3.new(0, 16.4, -4)),
	Color = Color3.fromRGB(255, 245, 210),
	Material = Enum.Material.Neon,
}, root)
local light = Instance.new("PointLight")
light.Color = Color3.fromRGB(255, 240, 210)
light.Shadows = true
light.Parent = lampHead

local genPos = CENTER + Config.GENERATOR_OFFSET
local generator = part({
	Name = "Generator",
	Size = Vector3.new(5, 3.5, 3.5),
	CFrame = CFrame.new(genPos + Vector3.new(0, 1.75, 0)),
	Color = Color3.fromRGB(200, 170, 40),
	Material = Enum.Material.Metal,
}, root)
part({
	Name = "Exhaust",
	Size = Vector3.new(0.6, 1.6, 0.6),
	CFrame = generator.CFrame * CFrame.new(1.6, 2.4, 0),
	Color = Color3.fromRGB(40, 40, 40),
	Material = Enum.Material.Metal,
}, root)
local smoke = Instance.new("Smoke")
smoke.RiseVelocity = 3
smoke.Size = 0.6
smoke.Opacity = 0.15
smoke.Parent = generator
local fuelPrompt = prompt(generator, "FuelPrompt", "Đổ xăng", "Máy phát điện")

-- Ring on the ground showing the lit (safe) area
local ring = part({
	Name = "SafeRing",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(0.1, 10, 10),
	Color = Color3.fromRGB(255, 240, 180),
	Material = Enum.Material.Neon,
	Transparency = 0.9,
	CanCollide = false,
	CanQuery = false,
	CanTouch = false,
	CastShadow = false,
	CFrame = CFrame.new(CENTER + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.pi / 2),
}, root)

local fuel = Config.FUEL_START
local lightLevel = 1
local fenceLevel = 0
local turretLevel = 0

function Base.getLevel(kind: string): number
	if kind == "Light" then
		return lightLevel
	elseif kind == "Fence" then
		return fenceLevel
	elseif kind == "Turret" then
		return turretLevel
	end
	return 0
end

function Base.getMaxFuel(): number
	return Config.LIGHT_MAX_FUEL[lightLevel]
end

function Base.getLightRadius(): number
	if fuel <= 0 then
		return 0
	end
	local ratio = fuel / Base.getMaxFuel()
	return Config.LIGHT_RADIUS[lightLevel] * (Config.LIGHT_MIN_RATIO + (1 - Config.LIGHT_MIN_RATIO) * ratio)
end

function Base.isInLight(pos: Vector3): boolean
	local r = Base.getLightRadius()
	return r > 0 and Vector3.new(pos.X - CENTER.X, 0, pos.Z - CENTER.Z).Magnitude < r
end

local function updateLight()
	local radius = Base.getLightRadius()
	light.Enabled = fuel > 0
	light.Range = math.min(60, radius + 8)
	light.Brightness = 1.5 + lightLevel * 0.5
	lampHead.Material = if fuel > 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	smoke.Enabled = fuel > 0
	ring.Size = Vector3.new(0.1, math.max(radius * 2, 0.1), math.max(radius * 2, 0.1))
	ring.Transparency = if fuel > 0 then 0.88 else 1

	workspace:SetAttribute("Fuel", math.floor(fuel))
	workspace:SetAttribute("MaxFuel", Base.getMaxFuel())
	workspace:SetAttribute("LightLevel", lightLevel)
	workspace:SetAttribute("LightRadius", math.floor(radius * 10) / 10)
	workspace:SetAttribute("FenceLevel", fenceLevel)
	workspace:SetAttribute("TurretLevel", turretLevel)
end

function Base.addFuel(amount: number)
	fuel = math.clamp(fuel + amount, 0, Base.getMaxFuel())
	updateLight()
end

function Base.tick(dt: number, isNight: boolean)
	if fuel > 0 then
		Base.addFuel(-(if isNight then Config.FUEL_DECAY_NIGHT else Config.FUEL_DECAY_DAY) * dt)
	end
end

fuelPrompt.Triggered:Connect(function(player: Player)
	local cans = PlayerData.getItem(player, "Fuel")
	if cans <= 0 then
		Net.notify(player, "Bạn không có xăng! Tìm trong gara, thùng sắt, xe hỏng", false)
		return
	end
	local room = Base.getMaxFuel() - fuel
	local use = math.min(cans, math.max(1, math.ceil(room / Config.FUEL_PER_CAN)))
	if room < 1 then
		Net.notify(player, "Máy phát đã đầy xăng", false)
		return
	end
	PlayerData.addItem(player, "Fuel", -use)
	Base.addFuel(use * Config.FUEL_PER_CAN)
	Net.notify(player, "Đã đổ " .. use .. " can xăng ⛽", true)
end)

-- =====================================================================
-- WORKBENCH
-- =====================================================================
local bench = Instance.new("Model")
bench.Name = "Bàn chế tạo"
local benchTop = part({
	Name = "Top",
	Size = Vector3.new(6, 0.6, 3.5),
	CFrame = CFrame.new(Base.BENCH + Vector3.new(0, 3, 0)),
	Color = Color3.fromRGB(130, 95, 60),
	Material = Enum.Material.WoodPlanks,
}, bench)
for _, x in ipairs({ -2.6, 2.6 }) do
	for _, z in ipairs({ -1.4, 1.4 }) do
		part({
			Name = "Leg",
			Size = Vector3.new(0.5, 2.7, 0.5),
			CFrame = CFrame.new(Base.BENCH + Vector3.new(x, 1.35, z)),
			Color = Color3.fromRGB(100, 70, 45),
			Material = Enum.Material.Wood,
		}, bench)
	end
end
prompt(benchTop, "CraftPrompt", "Nâng cấp / Chế tạo", "Bàn chế tạo", Enum.KeyCode.C)
bench.Parent = root

function Base.isNearBench(pos: Vector3): boolean
	return (pos - Base.BENCH).Magnitude <= Config.CRAFT_RANGE
end

-- =====================================================================
-- FENCE
-- =====================================================================
local fenceFolder = Instance.new("Folder")
fenceFolder.Name = "Fence"
fenceFolder.Parent = root

local function buildFence()
	fenceFolder:ClearAllChildren()
	if fenceLevel <= 0 then
		return
	end
	local h = Config.FENCE_HEIGHT[fenceLevel]
	local gate = Config.FENCE_GATE[fenceLevel]
	local half = Config.FENCE_HALF
	local metal = fenceLevel >= 2
	local color = if metal then Color3.fromRGB(110, 115, 120) else Color3.fromRGB(120, 85, 50)
	local material = if metal then Enum.Material.DiamondPlate else Enum.Material.WoodPlanks
	-- four sides, each split in two around a centred gate
	for _, side in ipairs({ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }) do
		local along = Vector3.new(side.Z, 0, side.X) -- perpendicular
		local segLen = half - gate / 2
		for _, dir in ipairs({ 1, -1 }) do
			local mid = CENTER + side * half + along * dir * (gate / 2 + segLen / 2) + Vector3.new(0, h / 2, 0)
			part({
				Name = "FenceWall",
				Size = Vector3.new(segLen + 1, h, 1),
				CFrame = CFrame.lookAt(mid, mid + side),
				Color = color,
				Material = material,
			}, fenceFolder)
		end
	end
end

-- =====================================================================
-- TURRET
-- =====================================================================
local turretFolder = Instance.new("Folder")
turretFolder.Name = "Turret"
turretFolder.Parent = root
local turretHead: BasePart? = nil

local function buildTurret()
	turretFolder:ClearAllChildren()
	turretHead = nil
	if turretLevel <= 0 then
		return
	end
	local basePos = CENTER + Vector3.new(0, 0, 9)
	part({
		Name = "Stand",
		Size = Vector3.new(2.5, 4, 2.5),
		CFrame = CFrame.new(basePos + Vector3.new(0, 2, 0)),
		Color = Color3.fromRGB(60, 65, 60),
		Material = Enum.Material.DiamondPlate,
	}, turretFolder)
	turretHead = part({
		Name = "Gun",
		Size = Vector3.new(1.6, 1.4, 3.5 + turretLevel * 0.5),
		CFrame = CFrame.new(basePos + Vector3.new(0, 4.7, 0)),
		Color = Color3.fromRGB(45, 50, 45),
		Material = Enum.Material.Metal,
	}, turretFolder)
end

local function tracer(from: Vector3, to: Vector3)
	local dist = (to - from).Magnitude
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 200, 90)
	p.Size = Vector3.new(0.12, 0.12, dist)
	p.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -dist / 2)
	p.Parent = workspace
	Debris:AddItem(p, 0.06)
end

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude

-- zombiesFolder is passed in by DayNight to avoid a require cycle
function Base.runTurret(zombiesFolder: Folder)
	while true do
		local delay = if turretLevel > 0 then Config.TURRET_DELAY[turretLevel] else 1
		task.wait(delay)
		local head = turretHead
		if turretLevel > 0 and head then
			local range = Config.TURRET_RANGE[turretLevel]
			local best: Model? = nil
			local bestDist = range
			for _, z in ipairs(zombiesFolder:GetChildren()) do
				local hum = z:FindFirstChildOfClass("Humanoid")
				local zr = z:FindFirstChild("HumanoidRootPart")
				if z:IsA("Model") and hum and hum.Health > 0 and zr and zr:IsA("BasePart") then
					local d = (zr.Position - head.Position).Magnitude
					if d < bestDist then
						best, bestDist = z, d
					end
				end
			end
			if best then
				local zr = best:FindFirstChild("HumanoidRootPart") :: BasePart
				local exclude: { Instance } = { turretFolder, fenceFolder, best }
				for _, p in ipairs(Players:GetPlayers()) do
					if p.Character then
						table.insert(exclude, p.Character)
					end
				end
				losParams.FilterDescendantsInstances = exclude
				local hit = workspace:Raycast(head.Position, zr.Position - head.Position, losParams)
				if not hit then
					head.CFrame = CFrame.lookAt(head.Position, zr.Position)
					tracer(head.Position, zr.Position)
					local hum = best:FindFirstChildOfClass("Humanoid") :: Humanoid
					hum:TakeDamage(Config.TURRET_DAMAGE[turretLevel])
					if hum.Health <= 0 then
						best:SetAttribute("Dead", true)
					end
				end
			end
		end
	end
end

-- =====================================================================
-- UPGRADES
-- =====================================================================
function Base.upgrade(kind: string): boolean
	if Base.getLevel(kind) >= Config.getMaxLevel(kind) then
		return false
	end
	if kind == "Light" then
		lightLevel += 1
		Base.addFuel(Config.FUEL_PER_CAN) -- small bonus
	elseif kind == "Fence" then
		fenceLevel += 1
		buildFence()
	elseif kind == "Turret" then
		turretLevel += 1
		buildTurret()
	else
		return false
	end
	updateLight()
	return true
end

function Base.reset()
	fuel = Config.FUEL_START
	lightLevel = 1
	fenceLevel = 0
	turretLevel = 0
	buildFence()
	buildTurret()
	updateLight()
end

updateLight()

return Base
