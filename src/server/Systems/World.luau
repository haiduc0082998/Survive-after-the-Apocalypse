--!strict
-- World: procedurally generated forest (trees, rocks, berry bushes), the campfire
-- (fuel, light radius = safe zone, upgrades) and the crafting bench.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))

local World = {}

local CAMP = Config.CAMP_POSITION
World.CAMP = CAMP

local root = Instance.new("Folder")
root.Name = "Forest"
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

local function prompt(parent: Instance, action: string, object: string, hold: number): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action
	pr.ObjectText = object
	pr.HoldDuration = hold
	pr.MaxActivationDistance = 10
	pr.RequiresLineOfSight = false
	pr.Parent = parent
	return pr
end

-- =====================================================================
-- CAMPFIRE
-- =====================================================================
local fireModel = Instance.new("Model")
fireModel.Name = "Lửa trại"

for i = 0, 7 do
	local a = i / 8 * math.pi * 2
	part({
		Name = "Stone",
		Size = Vector3.new(1.6, 1, 1.6),
		Color = Color3.fromRGB(100, 100, 105),
		Material = Enum.Material.Slate,
		CFrame = CFrame.new(CAMP + Vector3.new(math.cos(a) * 3.2, 0.5, math.sin(a) * 3.2)),
	}, fireModel)
end
for i = 0, 2 do
	part({
		Name = "Log",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(4.5, 0.8, 0.8),
		Color = Color3.fromRGB(90, 60, 35),
		Material = Enum.Material.Wood,
		CFrame = CFrame.new(CAMP + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, i * math.pi / 3, 0),
	}, fireModel)
end

local flame = part({
	Name = "Flame",
	Size = Vector3.new(2, 2, 2),
	Transparency = 1,
	CanCollide = false,
	CFrame = CFrame.new(CAMP + Vector3.new(0, 1.5, 0)),
}, fireModel)
local fire = Instance.new("Fire")
fire.Heat = 12
fire.Parent = flame
local light = Instance.new("PointLight")
light.Color = Color3.fromRGB(255, 170, 90)
light.Shadows = true
light.Parent = flame
local firePrompt = prompt(flame, "Thêm củi", "Lửa trại", 0.3)
firePrompt.Name = "FirePrompt"
firePrompt.MaxActivationDistance = 12

-- Faint ring on the ground showing the safe zone
local ring = part({
	Name = "SafeRing",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(0.1, 10, 10),
	Color = Color3.fromRGB(255, 160, 70),
	Material = Enum.Material.Neon,
	Transparency = 0.9,
	CanCollide = false,
	CanQuery = false,
	CanTouch = false,
	CastShadow = false,
	CFrame = CFrame.new(CAMP + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.pi / 2),
}, fireModel)
fireModel.Parent = root

local fuel = Config.FIRE_START_FUEL
local level = 1

function World.getFireLevel(): number
	return level
end

function World.getMaxFuel(): number
	return Config.FIRE_MAX_FUEL[level]
end

function World.getFireRadius(): number
	if fuel <= 0 then
		return 0
	end
	local ratio = fuel / World.getMaxFuel()
	local minRatio = Config.FIRE_MIN_RADIUS_RATIO
	return Config.FIRE_RADIUS[level] * (minRatio + (1 - minRatio) * ratio)
end

function World.isInFireLight(pos: Vector3): boolean
	local r = World.getFireRadius()
	local flat = Vector3.new(pos.X - CAMP.X, 0, pos.Z - CAMP.Z)
	return r > 0 and flat.Magnitude < r
end

local function updateFire()
	local maxFuel = World.getMaxFuel()
	local ratio = math.clamp(fuel / maxFuel, 0, 1)
	local radius = World.getFireRadius()
	fire.Enabled = fuel > 0
	fire.Size = 4 + level * 1.5 * (0.4 + 0.6 * ratio)
	light.Enabled = fuel > 0
	light.Range = math.min(60, radius + 6)
	light.Brightness = 1.5 + level * 0.5
	ring.Size = Vector3.new(0.1, math.max(radius * 2, 0.1), math.max(radius * 2, 0.1))
	ring.Transparency = if fuel > 0 then 0.88 else 1

	workspace:SetAttribute("FireFuel", math.floor(fuel))
	workspace:SetAttribute("FireMaxFuel", maxFuel)
	workspace:SetAttribute("FireLevel", level)
	workspace:SetAttribute("FireRadius", math.floor(radius * 10) / 10)
end

function World.addFuel(amount: number)
	fuel = math.clamp(fuel + amount, 0, World.getMaxFuel())
	updateFire()
end

function World.tickFire(dt: number, isNight: boolean)
	if fuel > 0 then
		World.addFuel(-(if isNight then Config.FIRE_DECAY_NIGHT else Config.FIRE_DECAY_DAY) * dt)
	end
end

function World.upgradeFire(): boolean
	if level >= #Config.FIRE_MAX_FUEL then
		return false
	end
	level += 1
	World.addFuel(Config.FUEL_PER_WOOD * 3) -- small bonus
	return true
end

firePrompt.Triggered:Connect(function(player: Player)
	local wood = PlayerData.getResource(player, "Wood")
	local room = World.getMaxFuel() - fuel
	if wood <= 0 then
		return
	end
	local use = math.min(wood, math.ceil(room / Config.FUEL_PER_WOOD))
	if use <= 0 then
		return
	end
	PlayerData.addResource(player, "Wood", -use)
	PlayerData.addStat(player, PlayerData.WOOD_GIVEN, use)
	World.addFuel(use * Config.FUEL_PER_WOOD)
end)

-- =====================================================================
-- CRAFTING BENCH
-- =====================================================================
local benchPos = CAMP + Config.BENCH_OFFSET
World.BENCH = benchPos
local bench = Instance.new("Model")
bench.Name = "Bàn chế tạo"
local top = part({
	Name = "Top",
	Size = Vector3.new(6, 0.6, 3.5),
	Color = Color3.fromRGB(130, 95, 60),
	Material = Enum.Material.WoodPlanks,
	CFrame = CFrame.new(benchPos + Vector3.new(0, 3, 0)),
}, bench)
for _, x in ipairs({ -2.6, 2.6 }) do
	for _, z in ipairs({ -1.4, 1.4 }) do
		part({
			Name = "Leg",
			Size = Vector3.new(0.5, 2.7, 0.5),
			Color = Color3.fromRGB(100, 70, 45),
			Material = Enum.Material.Wood,
			CFrame = CFrame.new(benchPos + Vector3.new(x, 1.35, z)),
		}, bench)
	end
end
local craftPrompt = prompt(top, "Chế tạo", "Bàn chế tạo", 0)
craftPrompt.Name = "CraftPrompt"
craftPrompt.KeyboardKeyCode = Enum.KeyCode.C
bench.Parent = root

function World.isNearBench(pos: Vector3): boolean
	return (pos - benchPos).Magnitude <= Config.CRAFT_RANGE
end

-- =====================================================================
-- HARVESTABLES (trees, rocks, bushes)
-- =====================================================================
export type Harvestable = {
	kind: string, -- "Tree" | "Rock"
	model: Model,
	position: Vector3,
	hp: number,
	alive: boolean,
}
local harvestables: { Harvestable } = {}
local occupied: { Vector3 } = {}

local function randomSpot(minGap: number): Vector3?
	for _ = 1, 20 do
		local a = math.random() * math.pi * 2
		local d = Config.FOREST_INNER + math.random() * (Config.FOREST_OUTER - Config.FOREST_INNER)
		local pos = CAMP + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local ok = true
		for _, other in ipairs(occupied) do
			if (other - pos).Magnitude < minGap then
				ok = false
				break
			end
		end
		if ok then
			table.insert(occupied, pos)
			return pos
		end
	end
	return nil
end

local function setVisible(model: Model, visible: boolean)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Transparency = if visible then (d:GetAttribute("BaseTransparency") or 0) :: number else 1
			d.CanCollide = visible
			d.CanQuery = visible
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = visible
		end
	end
end

local function makeTree(pos: Vector3)
	local m = Instance.new("Model")
	m.Name = "Cây"
	local h = 10 + math.random() * 8
	part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, 1.8, 1.8),
		Color = Color3.fromRGB(85, 60, 40),
		Material = Enum.Material.Wood,
		CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
	}, m)
	local green = Color3.fromRGB(40 + math.random(0, 20), 85 + math.random(0, 30), 40)
	for i = 0, 2 do
		local s = 9 - i * 2.5
		part({
			Name = "Leaves",
			Size = Vector3.new(s, 3, s),
			Color = green,
			Material = Enum.Material.Grass,
			CFrame = CFrame.new(pos + Vector3.new(0, h - 1 + i * 2.6, 0)) * CFrame.Angles(0, math.random() * math.pi, 0),
		}, m)
	end
	m.Parent = root
	table.insert(harvestables, { kind = "Tree", model = m, position = pos, hp = Config.TREE_HITS, alive = true })
end

local function makeRock(pos: Vector3)
	local m = Instance.new("Model")
	m.Name = "Tảng đá"
	local s = 3 + math.random() * 2.5
	part({
		Name = "Rock",
		Size = Vector3.new(s * 1.3, s, s),
		Color = Color3.fromRGB(115, 115, 120),
		Material = Enum.Material.Slate,
		CFrame = CFrame.new(pos + Vector3.new(0, s / 2 - 0.3, 0)) * CFrame.Angles(0, math.random() * math.pi, math.rad(math.random(-10, 10))),
	}, m)
	m.Parent = root
	table.insert(harvestables, { kind = "Rock", model = m, position = pos, hp = Config.ROCK_HITS, alive = true })
end

local function makeBush(pos: Vector3)
	local m = Instance.new("Model")
	m.Name = "Bụi quả"
	local body = part({
		Name = "Bush",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(4, 3.2, 4),
		Color = Color3.fromRGB(45, 95, 45),
		Material = Enum.Material.Grass,
		CFrame = CFrame.new(pos + Vector3.new(0, 1.4, 0)),
	}, m)
	local berries = {}
	for _ = 1, 6 do
		local a = math.random() * math.pi * 2
		local b = part({
			Name = "Berry",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.6, 0.6, 0.6),
			Color = Color3.fromRGB(70, 60, 200),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 1.8, 1.2 + math.random() * 1.2, math.sin(a) * 1.8)),
		}, m)
		table.insert(berries, b)
	end
	local pr = prompt(body, "Hái quả", "Bụi quả", 0.4)
	pr.Triggered:Connect(function(player: Player)
		if not pr.Enabled or not PlayerData.getAliveHumanoid(player) then
			return
		end
		pr.Enabled = false
		for _, b in ipairs(berries) do
			b.Transparency = 1
		end
		PlayerData.addResource(player, "Food", Config.BERRIES_PER_BUSH)
		task.delay(Config.BUSH_REGROW, function()
			for _, b in ipairs(berries) do
				b.Transparency = 0
			end
			pr.Enabled = true
		end)
	end)
	m.Parent = root
end

for _ = 1, Config.TREE_COUNT do
	local pos = randomSpot(7)
	if pos then
		makeTree(pos)
	end
end
for _ = 1, Config.ROCK_COUNT do
	local pos = randomSpot(7)
	if pos then
		makeRock(pos)
	end
end
for _ = 1, Config.BUSH_COUNT do
	local pos = randomSpot(6)
	if pos then
		makeBush(pos)
	end
end

-- Closest living tree/rock within range of a position
function World.findHarvestable(pos: Vector3, range: number): Harvestable?
	local best: Harvestable? = nil
	local bestDist = range
	for _, h in ipairs(harvestables) do
		if h.alive then
			local flat = Vector3.new(h.position.X - pos.X, 0, h.position.Z - pos.Z).Magnitude
			if flat < bestDist then
				best, bestDist = h, flat
			end
		end
	end
	return best
end

-- One hit with a tool. Returns the resource id and amount gained.
function World.hit(h: Harvestable, power: number): (string, number)
	if not h.alive then
		return "Wood", 0
	end
	h.hp -= 1
	local res = if h.kind == "Tree" then "Wood" else "Stone"
	local gained = power
	if h.hp <= 0 then
		h.alive = false
		gained += if h.kind == "Tree" then 2 else 1 -- bonus for finishing it
		setVisible(h.model, false)
		task.delay(if h.kind == "Tree" then Config.TREE_REGROW else Config.ROCK_REGROW, function()
			h.hp = if h.kind == "Tree" then Config.TREE_HITS else Config.ROCK_HITS
			h.alive = true
			setVisible(h.model, true)
		end)
	end
	return res, gained
end

function World.reset()
	level = 1
	fuel = Config.FIRE_START_FUEL
	updateFire()
end

updateFire()

return World
