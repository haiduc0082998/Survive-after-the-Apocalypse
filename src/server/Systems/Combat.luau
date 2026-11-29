--!strict
-- Combat: tools (axes + guns), server-authoritative shooting and swinging, ammo/reload,
-- gathering with the axe, eating, and crafting at the bench.
-- The client only says "I swung" / "I fired toward this point"; everything else is decided here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local World = require(script.Parent:WaitForChild("World"))
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local Combat = {}

-- ===== Remotes (created at require time so clients can WaitForChild them) =====
local remotes = Instance.new("Folder")
remotes.Name = "ForestRemotes"

local function remote(className: string, name: string): any
	local r = Instance.new(className)
	r.Name = name
	r.Parent = remotes
	return r
end

local shootEvent = remote("RemoteEvent", "Shoot") :: RemoteEvent
local reloadEvent = remote("RemoteEvent", "Reload") :: RemoteEvent
local swingEvent = remote("RemoteEvent", "Swing") :: RemoteEvent
local eatEvent = remote("RemoteEvent", "Eat") :: RemoteEvent
local craftFunction = remote("RemoteFunction", "Craft") :: RemoteFunction
local hitEvent = remote("RemoteEvent", "Hit") :: RemoteEvent
local notifyEvent = remote("RemoteEvent", "Notify") :: RemoteEvent
remotes.Parent = ReplicatedStorage

local function notify(player: Player, message: string, good: boolean)
	notifyEvent:FireClient(player, message, good)
end

-- =====================================================================
-- TOOLS
-- =====================================================================
local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function basePart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.CanCollide = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function makeAxeTool(id: string): Tool
	local melee = Config.Melee[id]
	local tool = Instance.new("Tool")
	tool.Name = melee.Name
	tool.ToolTip = "Click để chặt cây, đập đá, đánh quái"
	tool.CanBeDropped = false
	tool:SetAttribute("MeleeId", id)
	-- default grip keeps a Y-long handle upright; shift it so the hand is near the bottom
	tool.Grip = CFrame.new(0, -1.1, 0)

	local handle = basePart("Handle", Vector3.new(0.35, 3.2, 0.35), Color3.fromRGB(110, 80, 50), tool)
	handle.Material = Enum.Material.Wood
	local blade = basePart("Blade", Vector3.new(0.25, 1, 1.4), melee.Color, tool)
	blade.Material = if id == "StoneAxe" then Enum.Material.Slate else Enum.Material.Metal
	blade.CFrame = handle.CFrame * CFrame.new(0, 1.2, 0.6)
	weld(handle, blade)
	return tool
end

local function makeGunTool(id: string): Tool
	local weapon = Config.Weapons[id]
	local tool = Instance.new("Tool")
	tool.Name = weapon.Name
	tool.ToolTip = "Giữ chuột trái để bắn · R để nạp đạn"
	tool.CanBeDropped = false
	tool:SetAttribute("WeaponId", id)
	tool:SetAttribute("Ammo", weapon.MagSize)
	tool:SetAttribute("MaxAmmo", weapon.MagSize)
	tool:SetAttribute("Reloading", false)

	local handle = basePart("Handle", Vector3.new(0.4, 0.8, weapon.Length), weapon.Color, tool)
	handle.Material = Enum.Material.Metal
	local barrel = basePart("Barrel", Vector3.new(0.25, 0.25, 0.8), Color3.fromRGB(20, 20, 20), tool)
	barrel.CFrame = handle.CFrame * CFrame.new(0, 0.2, -weapon.Length / 2 - 0.3)
	weld(handle, barrel)
	return tool
end

local function findTool(player: Player, attr: string, id: string): Tool?
	for _, container in ipairs({ player.Character, player:FindFirstChildOfClass("Backpack") }) do
		if container then
			for _, child in ipairs(container:GetChildren()) do
				if child:IsA("Tool") and child:GetAttribute(attr) == id then
					return child
				end
			end
		end
	end
	return nil
end

local function bestAxe(data: PlayerData.Data): string
	return if data.Owned.StoneAxe then "StoneAxe" else "Axe"
end

local function giveLoadout(player: Player, char: Model)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local axeId = bestAxe(data)
	if not findTool(player, "MeleeId", axeId) then
		makeAxeTool(axeId).Parent = char -- axe straight into the hand
	end
	local backpack = player:WaitForChild("Backpack", 5)
	if backpack then
		for _, id in ipairs(Config.WEAPON_ORDER) do
			if data.Owned[id] and not findTool(player, "WeaponId", id) then
				makeGunTool(id).Parent = backpack
			end
		end
	end
end

local function getEquipped(player: Player, attr: string): (Tool?, string?)
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	if not tool then
		return nil, nil
	end
	local id = tool:GetAttribute(attr)
	if typeof(id) ~= "string" then
		return nil, nil
	end
	return tool, id
end

local function creditKill(player: Player, model: Model, hum: Humanoid)
	if hum.Health <= 0 and not model:GetAttribute("Dead") then
		model:SetAttribute("Dead", true)
		PlayerData.addKill(player)
		return true
	end
	return false
end

-- =====================================================================
-- AXE: hit a creature in front, otherwise chop/mine the nearest tree/rock
-- =====================================================================
local function onSwing(player: Player)
	local data = PlayerData.get(player)
	local root = PlayerData.getRoot(player)
	if not data or not root or not PlayerData.getAliveHumanoid(player) then
		return
	end
	local tool, meleeId = getEquipped(player, "MeleeId")
	local melee = meleeId and Config.Melee[meleeId]
	if not tool or not meleeId or not melee or not data.Owned[meleeId] then
		return
	end
	local now = os.clock()
	if now - data.LastSwing < melee.SwingDelay * 0.8 then
		return
	end
	data.LastSwing = now

	-- play the default tool slash animation
	local anim = Instance.new("StringValue")
	anim.Name = "toolanim"
	anim.Value = "Slash"
	anim.Parent = tool
	Debris:AddItem(anim, 1)

	-- 1) creatures in front of the player
	local look = root.CFrame.LookVector
	local bestModel: Model? = nil
	local bestHum: Humanoid? = nil
	local bestDist = melee.Range
	for _, child in ipairs(Zombies.folder:GetChildren()) do
		local hum = child:FindFirstChildOfClass("Humanoid")
		local zRoot = child:FindFirstChild("HumanoidRootPart")
		if child:IsA("Model") and hum and hum.Health > 0 and zRoot and zRoot:IsA("BasePart") then
			local offset = zRoot.Position - root.Position
			local reach = melee.Range + (if child:GetAttribute("IsBoss") then 3 else 0)
			if offset.Magnitude < math.min(bestDist, reach) + 0.01 and offset.Unit:Dot(look) > 0.2 then
				bestModel, bestHum, bestDist = child, hum, offset.Magnitude
			end
		end
	end
	if bestModel and bestHum then
		bestHum:TakeDamage(melee.Damage)
		hitEvent:FireClient(player, false, creditKill(player, bestModel, bestHum))
		return
	end

	-- 2) trees / rocks
	local h = World.findHarvestable(root.Position, melee.Range)
	if h then
		local res, amount = World.hit(h, melee.Harvest)
		if amount > 0 then
			PlayerData.addResource(player, res, amount)
			notify(player, "+" .. amount .. " " .. Config.RESOURCE_ICONS[res] .. " " .. Config.RESOURCE_NAMES[res], true)
		end
	end
end

-- =====================================================================
-- GUNS
-- =====================================================================
local function isFiniteVector(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < 1e6
		and math.abs(v.Y) < 1e6
		and math.abs(v.Z) < 1e6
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

local function startReload(tool: Tool, weaponId: string)
	local weapon = Config.Weapons[weaponId]
	if tool:GetAttribute("Reloading") or tool:GetAttribute("Ammo") == weapon.MagSize then
		return
	end
	tool:SetAttribute("Reloading", true)
	task.delay(weapon.ReloadTime, function()
		if tool.Parent then
			tool:SetAttribute("Ammo", weapon.MagSize)
			tool:SetAttribute("Reloading", false)
		end
	end)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function onShoot(player: Player, targetPos: any)
	if typeof(targetPos) ~= "Vector3" or not isFiniteVector(targetPos) then
		return
	end
	local data = PlayerData.get(player)
	if not data or not PlayerData.getAliveHumanoid(player) then
		return
	end
	local tool, weaponId = getEquipped(player, "WeaponId")
	local weapon = weaponId and Config.Weapons[weaponId]
	if not tool or not weaponId or not weapon or not data.Owned[weaponId] then
		return
	end

	local now = os.clock()
	if now - data.LastShot < weapon.FireDelay * 0.75 or tool:GetAttribute("Reloading") then
		return
	end
	local ammo = (tool:GetAttribute("Ammo") or 0) :: number
	if ammo <= 0 then
		startReload(tool, weaponId)
		return
	end
	local char = player.Character :: Model
	local head = char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	data.LastShot = now
	tool:SetAttribute("Ammo", ammo - 1)

	local origin = head.Position
	if (targetPos - origin).Magnitude < 0.1 then
		return
	end
	local aimCF = CFrame.lookAt(origin, targetPos)

	local exclude = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = exclude

	local handle = tool:FindFirstChild("Handle")
	local muzzle = if handle and handle:IsA("BasePart") then handle.Position else origin
	local spread = math.rad(weapon.Spread)
	local anyHit, anyHeadshot, anyKill = false, false, false

	for _ = 1, weapon.Pellets do
		local dir = (aimCF * CFrame.Angles((math.random() * 2 - 1) * spread, (math.random() * 2 - 1) * spread, 0)).LookVector
			* weapon.Range
		local result = workspace:Raycast(origin, dir, rayParams)
		makeTracer(muzzle, if result then result.Position else origin + dir)

		local model = result and result.Instance:FindFirstAncestorOfClass("Model")
		local hum = model and model.Parent == Zombies.folder and model:FindFirstChildOfClass("Humanoid")
		if result and model and hum and hum.Health > 0 then
			local headshot = result.Instance.Name == "Head"
			hum:TakeDamage(if headshot then weapon.Damage * Config.HEADSHOT_MULTIPLIER else weapon.Damage)
			anyHit = true
			anyHeadshot = anyHeadshot or headshot
			anyKill = creditKill(player, model, hum) or anyKill
		end
	end

	if anyHit then
		hitEvent:FireClient(player, anyHeadshot, anyKill)
	end
	if ammo - 1 <= 0 then
		startReload(tool, weaponId)
	end
end

local function onReload(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local now = os.clock()
	if now - data.LastReload < 0.3 then
		return
	end
	data.LastReload = now
	local tool, weaponId = getEquipped(player, "WeaponId")
	if tool and weaponId and Config.Weapons[weaponId] then
		startReload(tool, weaponId)
	end
end

-- =====================================================================
-- EATING
-- =====================================================================
local function onEat(player: Player)
	local data = PlayerData.get(player)
	local hum = PlayerData.getAliveHumanoid(player)
	if not data or not hum then
		return
	end
	local now = os.clock()
	if now - data.LastEat < 0.5 then
		return
	end
	data.LastEat = now
	if PlayerData.getResource(player, "Food") <= 0 then
		notify(player, "Hết quả rồi! Đi hái ở bụi quả trong rừng", false)
		return
	end
	local hunger = (player:GetAttribute("Hunger") or 0) :: number
	if hunger >= Config.HUNGER_MAX then
		notify(player, "Bạn đang no", false)
		return
	end
	PlayerData.addResource(player, "Food", -1)
	player:SetAttribute("Hunger", math.min(Config.HUNGER_MAX, hunger + Config.FOOD_HUNGER))
	hum.Health = math.min(hum.MaxHealth, hum.Health + Config.FOOD_HEAL)
	notify(player, "Măm măm! +" .. Config.FOOD_HUNGER .. " no", true)
end

-- =====================================================================
-- CRAFTING
-- =====================================================================
local function onCraft(player: Player, recipeId: any): (boolean, string)
	local data = PlayerData.get(player)
	local root = PlayerData.getRoot(player)
	if not data or not root or not PlayerData.getAliveHumanoid(player) then
		return false, "Bạn đang gục"
	end
	if typeof(recipeId) ~= "string" or not Config.Recipes[recipeId] then
		return false, "Công thức không tồn tại"
	end
	local now = os.clock()
	if now - data.LastCraft < 0.25 then
		return false, "Từ từ thôi!"
	end
	data.LastCraft = now
	if not World.isNearBench(root.Position) then
		return false, "Phải đứng gần bàn chế tạo"
	end

	local recipe = Config.Recipes[recipeId]
	local cost = Config.getRecipeCost(recipeId, World.getFireLevel())
	if not cost then
		return false, "Lửa trại đã đạt cấp tối đa"
	end
	if (recipe.Kind == "Melee" or recipe.Kind == "Weapon") and data.Owned[recipeId] then
		return false, "Bạn đã có " .. recipe.Title
	end
	if recipe.Kind == "Heal" then
		local hum = PlayerData.getAliveHumanoid(player) :: Humanoid
		if hum.Health >= hum.MaxHealth then
			return false, "Máu đã đầy"
		end
	end
	if not PlayerData.canAfford(player, cost) then
		return false, "Thiếu nguyên liệu (cần " .. Config.formatCost(cost) .. ")"
	end

	PlayerData.spend(player, cost)

	if recipe.Kind == "Melee" then
		PlayerData.setOwned(player, recipeId)
		local old = findTool(player, "MeleeId", "Axe")
		local wasEquipped = old ~= nil and old.Parent == player.Character
		if old then
			old:Destroy()
		end
		local backpack = player:FindFirstChildOfClass("Backpack")
		makeAxeTool(recipeId).Parent = if wasEquipped then player.Character else backpack
	elseif recipe.Kind == "Weapon" then
		PlayerData.setOwned(player, recipeId)
		local backpack = player:FindFirstChildOfClass("Backpack")
		if backpack then
			makeGunTool(recipeId).Parent = backpack
		end
	elseif recipe.Kind == "Heal" then
		local hum = PlayerData.getAliveHumanoid(player) :: Humanoid
		hum.Health = hum.MaxHealth
	elseif recipe.Kind == "Fire" then
		World.upgradeFire()
		return true, "Lửa trại lên cấp " .. World.getFireLevel() .. "!"
	end
	return true, "Đã chế tạo " .. recipe.Title
end

-- =====================================================================
function Combat.init()
	shootEvent.OnServerEvent:Connect(onShoot)
	reloadEvent.OnServerEvent:Connect(onReload)
	swingEvent.OnServerEvent:Connect(onSwing)
	eatEvent.OnServerEvent:Connect(onEat)
	craftFunction.OnServerInvoke = onCraft

	local function hookPlayer(player: Player)
		player.CharacterAdded:Connect(function(char)
			giveLoadout(player, char)
		end)
		if player.Character then
			giveLoadout(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(hookPlayer)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(hookPlayer, player)
	end
end

return Combat
