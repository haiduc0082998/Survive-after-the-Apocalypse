--!strict
-- City: procedurally generated city — a grid of streets with enterable buildings.
-- Buildings hold lootable containers (fridges, cabinets, chests, gun lockers...) and furniture
-- you can smash for materials. Wrecked cars sit in the streets. Containers restock at dawn.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Net = require(script.Parent:WaitForChild("Net"))

local City = {}

local PITCH = Config.BLOCK_SIZE + Config.ROAD_WIDTH
local R = Config.CITY_RADIUS
City.PITCH = PITCH
City.EXTENT = (R + 0.5) * PITCH -- distance from centre to the city edge

-- Set by Combat: called when a player loots a weapon they don't own yet
City.onWeaponFound = nil :: ((player: Player, id: string) -> ())?

local root = Instance.new("Folder")
root.Name = "City"
root.Parent = workspace

-- =====================================================================
-- BUILDING BLOCKS
-- =====================================================================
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

-- Axis-aligned box from two corners
local function box(a: Vector3, b: Vector3, color: Color3, material: Enum.Material, parent: Instance, name: string?): Part?
	local size = Vector3.new(math.abs(b.X - a.X), math.abs(b.Y - a.Y), math.abs(b.Z - a.Z))
	if size.X < 0.05 or size.Y < 0.05 or size.Z < 0.05 then
		return nil
	end
	return part({
		Name = name or "Part",
		Size = size,
		CFrame = CFrame.new((a + b) / 2),
		Color = color,
		Material = material,
	}, parent)
end

local function weightedPick(types: { [string]: Config.BuildingType }): string
	local total = 0
	for _, t in pairs(types) do
		total += t.Weight
	end
	local r = math.random() * total
	for id, t in pairs(types) do
		r -= t.Weight
		if r <= 0 then
			return id
		end
	end
	return "House"
end

local function randRange(range: { number }): number
	return math.random(range[1], range[2])
end

-- =====================================================================
-- CONTAINERS (loot)
-- =====================================================================
type ContainerRec = { kind: string, main: BasePart, baseColor: Color3, prompt: ProximityPrompt, opened: boolean, single: boolean }
local containers: { ContainerRec } = {}

local function grant(player: Player, item: string, amount: number): string
	if Config.isWeaponItem(item) then
		if PlayerData.owns(player, item) then
			-- duplicate: break it down instead
			if Config.Weapons[item] then
				PlayerData.addItem(player, "Ammo", Config.DUPLICATE_WEAPON_AMMO)
				return Config.DUPLICATE_WEAPON_AMMO .. " " .. Config.ITEM_ICONS.Ammo
			end
			PlayerData.addItem(player, "Scrap", 3)
			return "3 " .. Config.ITEM_ICONS.Scrap
		end
		PlayerData.setOwned(player, item)
		if City.onWeaponFound then
			City.onWeaponFound(player, item)
		end
		return "⭐ " .. Config.itemDisplayName(item)
	end
	PlayerData.addItem(player, item, amount)
	return amount .. " " .. Config.ITEM_ICONS[item]
end

local function openContainer(rec: ContainerRec, player: Player)
	if rec.opened or not PlayerData.getAliveHumanoid(player) then
		return
	end
	rec.opened = true
	rec.prompt.Enabled = false
	rec.main.Color = rec.baseColor:Lerp(Color3.new(0, 0, 0), 0.45)
	PlayerData.addStat(player, PlayerData.LOOTED, 1)

	local found = {}
	for _, roll in ipairs(Config.Containers[rec.kind].Loot) do
		if math.random() < roll.Chance then
			table.insert(found, grant(player, roll.Item, math.random(roll.Min, roll.Max)))
		end
	end
	if rec.single then
		-- one-off supply drop: turn off its beacon once looted
		for _, d in ipairs(rec.main:GetDescendants()) do
			if d:IsA("BillboardGui") or d:IsA("Smoke") then
				d:Destroy()
			end
		end
	end
	if #found == 0 then
		Net.notify(player, Config.Containers[rec.kind].Name .. ": trống trơn...", false)
	else
		Net.notify(player, "Tìm thấy: " .. table.concat(found, ", "), true)
	end
end

local function makeContainer(kind: string, cf: CFrame, parent: Instance, single: boolean?): (ContainerRec, Model)
	local def = Config.Containers[kind]
	local m = Instance.new("Model")
	m.Name = def.Name
	local main = part({
		Name = "Body",
		Size = def.Size,
		CFrame = cf * CFrame.new(0, def.Size.Y / 2, 0),
		Color = def.Color,
		Material = if kind == "Chest" or kind == "Cabinet" then Enum.Material.Wood else Enum.Material.Metal,
	}, m)
	-- door/handle detail on the front face
	part({
		Name = "Handle",
		Size = Vector3.new(0.3, math.min(1.2, def.Size.Y * 0.4), 0.2),
		CFrame = main.CFrame * CFrame.new(def.Size.X * 0.3, 0, -def.Size.Z / 2 - 0.1),
		Color = Color3.fromRGB(40, 40, 40),
		Material = Enum.Material.Metal,
		CanCollide = false,
	}, m)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = "Mở"
	pr.ObjectText = def.Name
	pr.HoldDuration = Config.OPEN_TIME
	pr.MaxActivationDistance = 7
	pr.RequiresLineOfSight = true -- no looting through walls
	pr.Parent = main
	m.Parent = parent

	local rec: ContainerRec = { kind = kind, main = main, baseColor = def.Color, prompt = pr, opened = false, single = single == true }
	table.insert(containers, rec)
	pr.Triggered:Connect(function(player: Player)
		openContainer(rec, player)
	end)
	return rec, m
end

-- =====================================================================
-- BREAKABLES (furniture, barrels, cars) -> materials
-- =====================================================================
export type BreakableRec = { kind: string, model: Model, position: Vector3, radius: number, hp: number, alive: boolean }
local breakables: { BreakableRec } = {}

local function setVisible(model: Model, visible: boolean)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Transparency = if visible then (d:GetAttribute("BaseTransparency") or 0) :: number else 1
			d.CanCollide = visible
			d.CanQuery = visible
		elseif d:IsA("Fire") or d:IsA("Smoke") then
			d.Enabled = visible
		end
	end
end

local function makeBreakable(kind: string, cf: CFrame, parent: Instance)
	local def = Config.Breakables[kind]
	local m = Instance.new("Model")
	m.Name = def.Name
	local s = def.Size
	if kind == "Car" then
		local carColors = { def.Color, Color3.fromRGB(60, 60, 65), Color3.fromRGB(150, 140, 120), Color3.fromRGB(40, 60, 90) }
		local body = part({
			Name = "Body",
			Size = Vector3.new(s.X, s.Y * 0.5, s.Z),
			CFrame = cf * CFrame.new(0, s.Y * 0.35, 0),
			Color = carColors[math.random(#carColors)]:Lerp(Color3.fromRGB(50, 40, 35), 0.35),
			Material = def.Material,
		}, m)
		if math.random() < 0.3 then
			-- still burning
			local fire = Instance.new("Fire")
			fire.Size = 6
			fire.Heat = 9
			fire.Parent = body
			local smoke = Instance.new("Smoke")
			smoke.Color = Color3.fromRGB(40, 40, 40)
			smoke.Opacity = 0.35
			smoke.RiseVelocity = 6
			smoke.Size = 3
			smoke.Parent = body
		end
		part({
			Name = "Cabin",
			Size = Vector3.new(s.X * 0.9, s.Y * 0.4, s.Z * 0.5),
			CFrame = cf * CFrame.new(0, s.Y * 0.8, s.Z * 0.05),
			Color = Color3.fromRGB(60, 70, 80),
			Material = Enum.Material.Glass,
			Transparency = 0.3,
		}, m):SetAttribute("BaseTransparency", 0.3)
		for _, x in ipairs({ -s.X / 2, s.X / 2 }) do
			for _, z in ipairs({ -s.Z * 0.32, s.Z * 0.32 }) do
				part({
					Name = "Wheel",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.8, 2, 2),
					CFrame = cf * CFrame.new(x, 1, z),
					Color = Color3.fromRGB(25, 25, 25),
				}, m)
			end
		end
	elseif kind == "Barrel" then
		part({
			Name = "Body",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(s.Y, s.X, s.Z),
			CFrame = cf * CFrame.new(0, s.Y / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = def.Color,
			Material = def.Material,
		}, m)
	elseif kind == "Table" then
		part({ Name = "Top", Size = Vector3.new(s.X, 0.4, s.Z), CFrame = cf * CFrame.new(0, s.Y - 0.2, 0), Color = def.Color, Material = def.Material }, m)
		for _, x in ipairs({ -s.X / 2 + 0.3, s.X / 2 - 0.3 }) do
			for _, z in ipairs({ -s.Z / 2 + 0.3, s.Z / 2 - 0.3 }) do
				part({ Name = "Leg", Size = Vector3.new(0.4, s.Y - 0.4, 0.4), CFrame = cf * CFrame.new(x, (s.Y - 0.4) / 2, z), Color = def.Color, Material = def.Material }, m)
			end
		end
	elseif kind == "Chair" then
		part({ Name = "Seat", Size = Vector3.new(s.X, 0.4, s.Z), CFrame = cf * CFrame.new(0, 1.6, 0), Color = def.Color, Material = def.Material }, m)
		part({ Name = "Back", Size = Vector3.new(s.X, 1.8, 0.3), CFrame = cf * CFrame.new(0, 2.6, s.Z / 2 - 0.15), Color = def.Color, Material = def.Material }, m)
		part({ Name = "Legs", Size = Vector3.new(s.X - 0.4, 1.4, s.Z - 0.4), CFrame = cf * CFrame.new(0, 0.7, 0), Color = def.Color, Material = def.Material, Transparency = 0.6 }, m):SetAttribute("BaseTransparency", 0.6)
	else
		part({ Name = "Body", Size = s, CFrame = cf * CFrame.new(0, s.Y / 2, 0), Color = def.Color, Material = def.Material }, m)
	end
	m.Parent = parent
	table.insert(breakables, {
		kind = kind,
		model = m,
		position = cf.Position,
		radius = math.max(s.X, s.Z) / 2,
		hp = def.Hits,
		alive = true,
	})
end

-- Nearest intact breakable the player is facing, within reach
function City.findBreakable(pos: Vector3, look: Vector3, range: number): BreakableRec?
	local best: BreakableRec? = nil
	local bestDist = math.huge
	for _, b in ipairs(breakables) do
		if b.alive then
			local offset = Vector3.new(b.position.X - pos.X, 0, b.position.Z - pos.Z)
			local dist = offset.Magnitude - b.radius
			if dist < range and dist < bestDist then
				local facing = offset.Magnitude < 0.1 or offset.Unit:Dot(Vector3.new(look.X, 0, look.Z).Unit) > 0.1
				if facing or dist < 1.5 then
					best, bestDist = b, dist
				end
			end
		end
	end
	return best
end

-- One hit. Returns the drops when it breaks (nil while it still holds) and the hits left.
function City.smash(b: BreakableRec, power: number): ({ [string]: number }?, number)
	if not b.alive then
		return nil, 0
	end
	b.hp -= power
	if b.hp > 0 then
		return nil, b.hp
	end
	b.alive = false
	setVisible(b.model, false)
	local def = Config.Breakables[b.kind]
	local drops = { [def.Drop] = math.random(def.Min, def.Max) }
	if def.FuelChance and math.random() < def.FuelChance then
		drops.Fuel = 1
	end
	return drops, 0
end

-- =====================================================================
-- CITY LAYOUT
-- =====================================================================
local ASPHALT = Color3.fromRGB(45, 45, 50)
local CONCRETE = Color3.fromRGB(150, 150, 150)

local function blockCenter(i: number, j: number): Vector3
	return Vector3.new(i * PITCH, 0, j * PITCH)
end

local function makeBuilding(c: Vector3, typeId: string, doorDir: Vector3, parent: Instance)
	local t = Config.BuildingTypes[typeId]
	local W = math.random(30, Config.BLOCK_SIZE - 8)
	local D = math.random(28, Config.BLOCK_SIZE - 8)
	local H = Config.BUILDING_HEIGHT
	local DW, DH = Config.DOOR_WIDTH, Config.DOOR_HEIGHT
	local T = 1
	local y0 = c.Y
	local m = Instance.new("Model")
	m.Name = t.Sign
	local wallColor = t.Color:Lerp(Color3.new(math.random(), math.random(), math.random()), 0.08)

	-- doors: one facing the base, sometimes one at the back
	local doors: { Vector3 } = { doorDir }
	if math.random() < 0.4 then
		table.insert(doors, -doorDir)
	end
	local function hasDoor(dir: Vector3): boolean
		for _, d in ipairs(doors) do
			if d:FuzzyEq(dir) then
				return true
			end
		end
		return false
	end

	local x0, x1 = c.X - W / 2, c.X + W / 2
	local z0, z1 = c.Z - D / 2, c.Z + D / 2

	-- walls along X (north/south)
	for _, side in ipairs({ { z = z0, dir = Vector3.new(0, 0, -1) }, { z = z1 - T, dir = Vector3.new(0, 0, 1) } }) do
		local za, zb = side.z, side.z + T
		if hasDoor(side.dir) then
			box(Vector3.new(x0, y0, za), Vector3.new(c.X - DW / 2, y0 + H, zb), wallColor, Enum.Material.Brick, m, "Wall")
			box(Vector3.new(c.X + DW / 2, y0, za), Vector3.new(x1, y0 + H, zb), wallColor, Enum.Material.Brick, m, "Wall")
			box(Vector3.new(c.X - DW / 2, y0 + DH, za), Vector3.new(c.X + DW / 2, y0 + H, zb), wallColor, Enum.Material.Brick, m, "Wall")
		else
			box(Vector3.new(x0, y0, za), Vector3.new(x1, y0 + H, zb), wallColor, Enum.Material.Brick, m, "Wall")
		end
	end
	-- walls along Z (east/west)
	for _, side in ipairs({ { x = x0, dir = Vector3.new(-1, 0, 0) }, { x = x1 - T, dir = Vector3.new(1, 0, 0) } }) do
		local xa, xb = side.x, side.x + T
		if hasDoor(side.dir) then
			box(Vector3.new(xa, y0, z0), Vector3.new(xb, y0 + H, c.Z - DW / 2), wallColor, Enum.Material.Brick, m, "Wall")
			box(Vector3.new(xa, y0, c.Z + DW / 2), Vector3.new(xb, y0 + H, z1), wallColor, Enum.Material.Brick, m, "Wall")
			box(Vector3.new(xa, y0 + DH, c.Z - DW / 2), Vector3.new(xb, y0 + H, c.Z + DW / 2), wallColor, Enum.Material.Brick, m, "Wall")
		else
			box(Vector3.new(xa, y0, z0), Vector3.new(xb, y0 + H, z1), wallColor, Enum.Material.Brick, m, "Wall")
		end
	end
	-- boarded-up windows
	local function window(pos: Vector3, normal: Vector3)
		local cf = CFrame.lookAt(pos, pos + normal)
		part({ Name = "Window", Size = Vector3.new(4, 3.4, 0.15), CFrame = cf, Color = Color3.fromRGB(20, 22, 25), Material = Enum.Material.Glass, CanCollide = false, CanQuery = false }, m)
		for _, a in ipairs({ 0.45, -0.4 }) do
			part({
				Name = "Plank",
				Size = Vector3.new(4.8, 0.5, 0.2),
				CFrame = cf * CFrame.new(0, 0, -0.12) * CFrame.Angles(0, 0, a + (math.random() - 0.5) * 0.2),
				Color = Color3.fromRGB(120, 90, 60),
				Material = Enum.Material.Wood,
				CanCollide = false,
				CanQuery = false,
			}, m)
		end
	end
	for _, k in ipairs({ -1, 1 }) do
		window(Vector3.new(c.X + k * W / 3, y0 + 5.5, z0 - 0.05), Vector3.new(0, 0, -1))
		window(Vector3.new(c.X + k * W / 3, y0 + 5.5, z1 + 0.05), Vector3.new(0, 0, 1))
		window(Vector3.new(x0 - 0.05, y0 + 5.5, c.Z + k * D / 3), Vector3.new(-1, 0, 0))
		window(Vector3.new(x1 + 0.05, y0 + 5.5, c.Z + k * D / 3), Vector3.new(1, 0, 0))
	end

	box(Vector3.new(x0 - 0.5, y0 + H, z0 - 0.5), Vector3.new(x1 + 0.5, y0 + H + 1, z1 + 0.5), wallColor:Lerp(Color3.new(), 0.4), Enum.Material.Concrete, m, "Roof")
	box(Vector3.new(x0 + T, y0, z0 + T), Vector3.new(x1 - T, y0 + 0.2, z1 - T), Color3.fromRGB(110, 100, 90), Enum.Material.WoodPlanks, m, "Floor")

	-- dim light inside
	local lamp = part({
		Name = "Lamp",
		Size = Vector3.new(1, 0.3, 1),
		CFrame = CFrame.new(c.X, y0 + H - 0.2, c.Z),
		Color = Color3.fromRGB(255, 240, 200),
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, m)
	local light = Instance.new("PointLight")
	light.Range = math.max(W, D) * 0.7
	light.Brightness = 0.9
	light.Color = Color3.fromRGB(255, 230, 190)
	light.Parent = lamp

	-- sign above the main door
	local doorOut = Vector3.new(c.X + doorDir.X * (W / 2 + 0.3), y0 + DH + 2, c.Z + doorDir.Z * (D / 2 + 0.3))
	local sign = part({
		Name = "Sign",
		Size = Vector3.new(12, 2.4, 0.4),
		CFrame = CFrame.lookAt(doorOut, doorOut + doorDir),
		Color = Color3.fromRGB(30, 30, 30),
		CanCollide = false,
	}, m)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.Parent = sign
	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.fromScale(1, 1)
	txt.BackgroundTransparency = 1
	txt.Font = Enum.Font.GothamBlack
	txt.TextScaled = true
	txt.TextColor3 = Color3.fromRGB(255, 220, 120)
	txt.Text = t.Sign
	txt.Parent = sg

	m.Parent = parent

	-- ===== interior =====
	local placed: { Vector3 } = {}
	local doorSpots: { Vector3 } = {}
	for _, d in ipairs(doors) do
		table.insert(doorSpots, Vector3.new(c.X + d.X * W / 2, y0, c.Z + d.Z * D / 2))
	end
	local function free(pos: Vector3, gap: number): boolean
		for _, p in ipairs(placed) do
			if (p - pos).Magnitude < gap then
				return false
			end
		end
		for _, d in ipairs(doorSpots) do
			if (d - pos).Magnitude < 7 then
				return false
			end
		end
		return true
	end

	-- containers stand against a wall, facing into the room
	local walls = {
		{ normal = Vector3.new(0, 0, 1), along = Vector3.new(1, 0, 0), base = Vector3.new(c.X, y0, z0 + T), half = W / 2 },
		{ normal = Vector3.new(0, 0, -1), along = Vector3.new(1, 0, 0), base = Vector3.new(c.X, y0, z1 - T), half = W / 2 },
		{ normal = Vector3.new(1, 0, 0), along = Vector3.new(0, 0, 1), base = Vector3.new(x0 + T, y0, c.Z), half = D / 2 },
		{ normal = Vector3.new(-1, 0, 0), along = Vector3.new(0, 0, 1), base = Vector3.new(x1 - T, y0, c.Z), half = D / 2 },
	}
	for _ = 1, randRange(t.ContainerCount) do
		local kind = t.Containers[math.random(#t.Containers)]
		local size = Config.Containers[kind].Size
		for _ = 1, 12 do
			local w = walls[math.random(#walls)]
			local along = (math.random() * 2 - 1) * (w.half - size.X / 2 - 1.5)
			local pos = w.base + w.along * along + w.normal * (size.Z / 2 + 0.2) + Vector3.new(0, 0.2, 0)
			if free(pos, math.max(size.X, 3) + 1) then
				table.insert(placed, pos)
				-- front (-Z) faces into the room
				makeContainer(kind, CFrame.lookAt(pos, pos + w.normal), m)
				break
			end
		end
	end
	for _ = 1, randRange(t.FurnitureCount) do
		local kind = t.Furniture[math.random(#t.Furniture)]
		local size = Config.Breakables[kind].Size
		for _ = 1, 12 do
			local pos = Vector3.new(
				c.X + (math.random() * 2 - 1) * (W / 2 - size.X / 2 - 3),
				y0 + 0.2,
				c.Z + (math.random() * 2 - 1) * (D / 2 - size.Z / 2 - 3)
			)
			if free(pos, math.max(size.X, size.Z) + 1.5) then
				table.insert(placed, pos)
				makeBreakable(kind, CFrame.new(pos) * CFrame.Angles(0, math.random(0, 3) * math.pi / 2, 0), m)
				break
			end
		end
	end
end

-- A random point on a street, at least minDist from the base
function City.randomStreetPoint(minDist: number): Vector3
	for _ = 1, 20 do
		local line = (math.random(-R - 1, R) + 0.5) * PITCH
		local along = (math.random() * 2 - 1) * R * PITCH
		local pos = if math.random() < 0.5 then Vector3.new(line, 1, along) else Vector3.new(along, 1, line)
		if pos.Magnitude >= minDist then
			return pos
		end
	end
	return Vector3.new(City.EXTENT, 1, 0)
end

local function build()
	local streets = Instance.new("Folder")
	streets.Name = "Streets"
	streets.Parent = root
	local size = (2 * R + 1) * PITCH

	-- asphalt under everything, then raised sidewalks per block
	part({
		Name = "Asphalt",
		Size = Vector3.new(size + PITCH, 0.2, size + PITCH),
		CFrame = CFrame.new(0, 0.1, 0),
		Color = ASPHALT,
		Material = Enum.Material.Asphalt,
	}, streets)
	-- lane markings
	for k = -R - 1, R do
		local line = (k + 0.5) * PITCH
		for _, horizontal in ipairs({ true, false }) do
			part({
				Name = "Lane",
				Size = if horizontal then Vector3.new(size, 0.05, 0.4) else Vector3.new(0.4, 0.05, size),
				CFrame = if horizontal then CFrame.new(0, 0.22, line) else CFrame.new(line, 0.22, 0),
				Color = Color3.fromRGB(220, 200, 90),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				CanQuery = false,
			}, streets)
		end
	end

	for i = -R, R do
		for j = -R, R do
			local c = blockCenter(i, j)
			part({
				Name = "Sidewalk",
				Size = Vector3.new(Config.BLOCK_SIZE, 0.4, Config.BLOCK_SIZE),
				CFrame = CFrame.new(c + Vector3.new(0, 0.2, 0)),
				Color = CONCRETE,
				Material = Enum.Material.Concrete,
			}, streets)
			if i ~= 0 or j ~= 0 then
				-- door faces the base so it's easy to find your way back
				local doorDir = if math.abs(i) >= math.abs(j)
					then Vector3.new(-math.sign(i), 0, 0)
					else Vector3.new(0, 0, -math.sign(j))
				makeBuilding(c + Vector3.new(0, 0.4, 0), weightedPick(Config.BuildingTypes), doorDir, root)
			end
		end
	end

	-- wrecked cars along the streets
	local carCount = math.floor((2 * R + 2) * (2 * R + 1) * 2 * Config.CARS_PER_ROAD)
	for _ = 1, carCount do
		local roadLine = (math.random(-R - 1, R) + 0.5) * PITCH
		local along = math.random(-R, R) * PITCH + (math.random() * 2 - 1) * (Config.BLOCK_SIZE / 2 - 8)
		local lane = if math.random() < 0.5 then -4.5 else 4.5
		local alongZ = math.random() < 0.5
		local pos = if alongZ then Vector3.new(roadLine + lane, 0.2, along) else Vector3.new(along, 0.2, roadLine + lane)
		if pos.Magnitude > Config.BLOCK_SIZE then -- keep the base streets clear
			local yaw = (if alongZ then 0 else math.pi / 2) + math.rad(math.random(-20, 20))
			makeBreakable("Car", CFrame.new(pos) * CFrame.Angles(0, yaw, 0), streets)
		end
	end

	-- rubble piles in the streets
	local rubbleColors = { Color3.fromRGB(120, 115, 110), Color3.fromRGB(95, 90, 85), Color3.fromRGB(140, 120, 100) }
	for _ = 1, 45 do
		local center = City.randomStreetPoint(Config.BLOCK_SIZE)
		for _ = 1, math.random(4, 7) do
			local sz = Vector3.new(math.random(10, 30) / 10, math.random(6, 18) / 10, math.random(10, 30) / 10)
			part({
				Name = "Rubble",
				Size = sz,
				CFrame = CFrame.new(center + Vector3.new(math.random(-25, 25) / 10, sz.Y / 2 - 0.6, math.random(-25, 25) / 10))
					* CFrame.Angles(math.random() * 0.8, math.random() * math.pi, math.random() * 0.8),
				Color = rubbleColors[math.random(#rubbleColors)],
				Material = Enum.Material.Concrete,
			}, streets)
		end
	end

	-- abandoned sandbag barricades at some intersections
	for _ = 1, 10 do
		local ix = (math.random(-R - 1, R) + 0.5) * PITCH
		local iz = (math.random(-R - 1, R) + 0.5) * PITCH
		local pos = Vector3.new(ix, 0.2, iz) + Vector3.new(math.random(-5, 5), 0, math.random(-5, 5))
		if pos.Magnitude > Config.BLOCK_SIZE then
			local yaw = math.random() * math.pi
			for k = -2, 2 do
				part({
					Name = "Sandbag",
					Size = Vector3.new(2.2, 1.2, 1.4),
					CFrame = CFrame.new(pos) * CFrame.Angles(0, yaw, 0) * CFrame.new(k * 2.2, 0.6, 0),
					Color = Color3.fromRGB(150, 135, 95),
					Material = Enum.Material.Fabric,
				}, streets)
				if k > -2 then
					part({
						Name = "Sandbag",
						Size = Vector3.new(2.2, 1.2, 1.4),
						CFrame = CFrame.new(pos) * CFrame.Angles(0, yaw, 0) * CFrame.new(k * 2.2 - 1.1, 1.8, 0),
						Color = Color3.fromRGB(140, 125, 90),
						Material = Enum.Material.Fabric,
					}, streets)
				end
			end
		end
	end
end

build()

-- Dawn: some opened containers fill up again, smashed furniture comes back
function City.restock(all: boolean)
	for _, rec in ipairs(containers) do
		if rec.opened and not rec.single and (all or math.random() < Config.RESTOCK_CHANCE) then
			rec.opened = false
			rec.prompt.Enabled = true
			rec.main.Color = rec.baseColor
		end
	end
	for _, b in ipairs(breakables) do
		if not b.alive then
			b.alive = true
			b.hp = Config.Breakables[b.kind].Hits
			setVisible(b.model, true)
		end
	end
end

-- =====================================================================
-- SUPPLY DROP
-- =====================================================================
local currentDrop: Model? = nil

function City.spawnAirdrop(): Vector3
	if currentDrop then
		currentDrop:Destroy()
		currentDrop = nil
	end
	local ground = City.randomStreetPoint(Config.AIRDROP_MIN_DISTANCE)
	ground = Vector3.new(ground.X, 0.2, ground.Z)
	local startHeight = 140
	local rec, model = makeContainer("AirDrop", CFrame.new(ground + Vector3.new(0, startHeight, 0)), root, true)
	currentDrop = model
	model.PrimaryPart = rec.main -- pivot = crate body
	local halfY = rec.main.Size.Y / 2
	rec.prompt.Enabled = false

	local chute = part({
		Name = "Parachute",
		Size = Vector3.new(14, 6, 14),
		CFrame = rec.main.CFrame * CFrame.new(0, 9, 0),
		Color = Color3.fromRGB(230, 230, 220),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CanQuery = false,
	}, model)
	local dome = Instance.new("SpecialMesh")
	dome.MeshType = Enum.MeshType.Sphere -- flattened canopy
	dome.Parent = chute

	-- red smoke + a marker visible across the city
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(220, 40, 40)
	smoke.Opacity = 0.5
	smoke.RiseVelocity = 12
	smoke.Size = 5
	smoke.Parent = rec.main
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(180, 40)
	bb.StudsOffset = Vector3.new(0, 6, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 2000
	bb.Parent = rec.main
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 90, 90)
	text.TextStrokeTransparency = 0.3
	text.Text = "📦 HÀNG TIẾP TẾ"
	text.Parent = bb

	task.spawn(function()
		local duration = 8
		local t = 0
		while t < duration and model.Parent do
			local dt = task.wait()
			t += dt
			local h = startHeight * (1 - math.min(t / duration, 1))
			model:PivotTo(CFrame.new(ground + Vector3.new(0, h + halfY, 0)) * CFrame.Angles(0, t * 0.3, 0))
		end
		if model.Parent then
			chute:Destroy()
			model:PivotTo(CFrame.new(ground + Vector3.new(0, halfY, 0)))
			rec.prompt.Enabled = true
		end
	end)
	return ground
end

return City
