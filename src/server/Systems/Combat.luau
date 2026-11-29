--!strict
-- Combat: tools (crowbar & other melee, guns), server-authoritative swinging and shooting,
-- magazines + shared ammo reserve, using items, and crafting / base upgrades at the workbench.
-- The client only says "I swung" / "I fired toward this point"; everything else is decided here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Net = require(script.Parent:WaitForChild("Net"))
local City = require(script.Parent:WaitForChild("City"))
local Base = require(script.Parent:WaitForChild("Base"))
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local Combat = {}

-- =====================================================================
-- TOOLS
-- =====================================================================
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

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function makeMeleeTool(id: string): Tool
	local melee = Config.Melee[id]
	local tool = Instance.new("Tool")
	tool.Name = melee.Name
	tool.ToolTip = "Click để đánh zombie / đập đồ lấy vật liệu"
	tool.CanBeDropped = false
	tool:SetAttribute("MeleeId", id)
	-- default grip keeps a Y-long handle upright; shift so the hand is near the bottom
	tool.Grip = CFrame.new(0, -melee.Length / 2 + 0.6, 0)

	local handle = basePart("Handle", Vector3.new(0.35, melee.Length, 0.35), melee.Color, tool)
	handle.Material = if id == "Bat" then Enum.Material.Wood else Enum.Material.Metal
	if id == "Crowbar" then
		local hook = basePart("Hook", Vector3.new(0.3, 0.3, 0.9), melee.Color, tool)
		hook.Material = Enum.Material.Metal
		hook.CFrame = handle.CFrame * CFrame.new(0, melee.Length / 2 - 0.15, 0.35)
		weld(handle, hook)
	elseif id == "FireAxe" then
		local blade = basePart("Blade", Vector3.new(0.25, 1.1, 1.5), Color3.fromRGB(190, 190, 195), tool)
		blade.Material = Enum.Material.Metal
		blade.CFrame = handle.CFrame * CFrame.new(0, melee.Length / 2 - 0.5, 0.65)
		weld(handle, blade)
	elseif id == "Bat" then
		handle.Size = Vector3.new(0.55, melee.Length, 0.55)
	end
	return tool
end

local function makeGunTool(id: string): Tool
	local weapon = Config.Weapons[id]
	local tool = Instance.new("Tool")
	tool.Name = weapon.Name
	tool.ToolTip = "Giữ chuột trái để bắn · R để nạp đạn"
	tool.CanBeDropped = false
	tool:SetAttribute("WeaponId", id)
	tool:SetAttribute("Ammo", 0) -- starts empty; reloading pulls from your ammo reserve
	tool:SetAttribute("MaxAmmo", weapon.MagSize)
	tool:SetAttribute("Reloading", false)

	local handle = basePart("Handle", Vector3.new(0.4, 0.8, weapon.Length), weapon.Color, tool)
	handle.Material = Enum.Material.Metal
	local barrel = basePart("Barrel", Vector3.new(0.25, 0.25, 0.8), Color3.fromRGB(20, 20, 20), tool)
	barrel.CFrame = handle.CFrame * CFrame.new(0, 0.2, -weapon.Length / 2 - 0.3)
	weld(handle, barrel)
	return tool
end

local function makeTool(id: string): Tool
	return if Config.Melee[id] then makeMeleeTool(id) else makeGunTool(id)
end

local function hasTool(player: Player, id: string): boolean
	for _, container in ipairs({ player.Character or false, player:FindFirstChildOfClass("Backpack") or false }) do
		if container then
			for _, child in ipairs(container:GetChildren()) do
				if child:IsA("Tool") and (child:GetAttribute("MeleeId") == id or child:GetAttribute("WeaponId") == id) then
					return true
				end
			end
		end
	end
	return false
end

local function giveLoadout(player: Player, char: Model)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	if not hasTool(player, "Crowbar") then
		makeTool("Crowbar").Parent = char -- the crowbar goes straight into the hand
	end
	local backpack = player:WaitForChild("Backpack", 5)
	if not backpack then
		return
	end
	for _, list in ipairs({ Config.MELEE_ORDER, Config.WEAPON_ORDER }) do
		for _, id in ipairs(list) do
			if id ~= "Crowbar" and data.Owned[id] and not hasTool(player, id) then
				makeTool(id).Parent = backpack
			end
		end
	end
end

-- Looted a new weapon: hand it over right away
City.onWeaponFound = function(player: Player, id: string)
	if PlayerData.getAliveHumanoid(player) and not hasTool(player, id) then
		local backpack = player:FindFirstChildOfClass("Backpack")
		if backpack then
			makeTool(id).Parent = backpack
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

local function creditKill(player: Player, model: Model, hum: Humanoid): boolean
	if hum.Health <= 0 and not model:GetAttribute("Dead") then
		model:SetAttribute("Dead", true)
		PlayerData.addKill(player)
		return true
	end
	return false
end

-- =====================================================================
-- MELEE: hit a zombie in front, otherwise smash the furniture you face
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

	local anim = Instance.new("StringValue")
	anim.Name = "toolanim"
	anim.Value = "Slash"
	anim.Parent = tool
	Debris:AddItem(anim, 1)

	-- 1) zombies in front
	local look = root.CFrame.LookVector
	local bestModel: Model? = nil
	local bestHum: Humanoid? = nil
	local bestDist = math.huge
	for _, child in ipairs(Zombies.folder:GetChildren()) do
		local hum = child:FindFirstChildOfClass("Humanoid")
		local zRoot = child:FindFirstChild("HumanoidRootPart")
		if child:IsA("Model") and hum and hum.Health > 0 and zRoot and zRoot:IsA("BasePart") then
			local offset = zRoot.Position - root.Position
			local reach = melee.Range + (if child:GetAttribute("IsBoss") then 3 else 0)
			if offset.Magnitude < reach and offset.Magnitude < bestDist and offset.Unit:Dot(look) > 0.2 then
				bestModel, bestHum, bestDist = child, hum, offset.Magnitude
			end
		end
	end
	if bestModel and bestHum then
		bestHum:TakeDamage(melee.Damage)
		Net.Hit:FireClient(player, false, creditKill(player, bestModel, bestHum))
		return
	end

	-- 2) furniture / barrels / cars
	local b = City.findBreakable(root.Position, look, melee.Range - 4)
	if b then
		local drops, left = City.smash(b, melee.Smash)
		if drops then
			local parts = {}
			for item, n in pairs(drops) do
				PlayerData.addItem(player, item, n)
				table.insert(parts, "+" .. n .. " " .. Config.ITEM_ICONS[item])
			end
			Net.notify(player, Config.Breakables[b.kind].Name .. " vỡ! " .. table.concat(parts, "  "), true)
		else
			Net.notify(player, Config.Breakables[b.kind].Name .. ": còn " .. left .. " nhát", true)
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

-- Fill the magazine from the player's ammo reserve
local function startReload(player: Player, tool: Tool, weaponId: string)
	local weapon = Config.Weapons[weaponId]
	local mag = (tool:GetAttribute("Ammo") or 0) :: number
	if tool:GetAttribute("Reloading") or mag >= weapon.MagSize then
		return
	end
	if PlayerData.getItem(player, "Ammo") <= 0 then
		Net.notify(player, "Hết đạn! Lục tủ súng, rương hoặc tự chế ở bàn", false)
		return
	end
	tool:SetAttribute("Reloading", true)
	task.delay(weapon.ReloadTime, function()
		if not tool.Parent then
			return
		end
		local current = (tool:GetAttribute("Ammo") or 0) :: number
		local take = math.min(weapon.MagSize - current, PlayerData.getItem(player, "Ammo"))
		PlayerData.addItem(player, "Ammo", -take)
		tool:SetAttribute("Ammo", current + take)
		tool:SetAttribute("Reloading", false)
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
	local mag = (tool:GetAttribute("Ammo") or 0) :: number
	if mag <= 0 then
		startReload(player, tool, weaponId)
		return
	end
	local char = player.Character :: Model
	local head = char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	data.LastShot = now
	tool:SetAttribute("Ammo", mag - 1)
	Zombies.alert(player, head.Position) -- gunshots are loud

	local origin = head.Position
	if (targetPos - origin).Magnitude < 0.1 then
		return
	end
	local aimCF = CFrame.lookAt(origin, targetPos)

	-- bullets pass through players (no friendly fire) and the base's own fence/props
	local exclude: { Instance } = {}
	local baseFolder = workspace:FindFirstChild("Base")
	if baseFolder then
		table.insert(exclude, baseFolder)
	end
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
		Net.Hit:FireClient(player, anyHeadshot, anyKill)
	end
	if mag - 1 <= 0 then
		startReload(player, tool, weaponId)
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
		startReload(player, tool, weaponId)
	end
end

-- =====================================================================
-- USING ITEMS
-- =====================================================================
local function onUse(player: Player, item: any)
	local data = PlayerData.get(player)
	local hum = PlayerData.getAliveHumanoid(player)
	if not data or not hum or typeof(item) ~= "string" then
		return
	end
	local now = os.clock()
	if now - data.LastUse < 0.5 then
		return
	end
	data.LastUse = now
	if item ~= "Food" and item ~= "Water" and item ~= "Bandage" and item ~= "Medicine" then
		return
	end
	if PlayerData.getItem(player, item) <= 0 then
		Net.notify(player, "Bạn không có " .. Config.ITEM_NAMES[item] .. "!", false)
		return
	end

	if item == "Food" then
		local hunger = (player:GetAttribute("Hunger") or 0) :: number
		if hunger >= Config.HUNGER_MAX then
			Net.notify(player, "Bạn đang no", false)
			return
		end
		player:SetAttribute("Hunger", math.min(Config.HUNGER_MAX, hunger + Config.FOOD_HUNGER))
		Net.notify(player, "Măm măm! 🥫", true)
	elseif item == "Water" then
		local thirst = (player:GetAttribute("Thirst") or 0) :: number
		if thirst >= Config.THIRST_MAX then
			Net.notify(player, "Bạn chưa khát", false)
			return
		end
		player:SetAttribute("Thirst", math.min(Config.THIRST_MAX, thirst + Config.WATER_THIRST))
		Net.notify(player, "Ực ực! 💧", true)
	elseif item == "Medicine" then
		if ((player:GetAttribute("Infection") or 0) :: number) <= 0 then
			Net.notify(player, "Bạn không bị nhiễm trùng", false)
			return
		end
		player:SetAttribute("Infection", 0)
		Net.notify(player, "Đã uống kháng sinh 💊 – hết nhiễm trùng!", true)
	else
		if hum.Health >= hum.MaxHealth then
			Net.notify(player, "Máu đã đầy", false)
			return
		end
		hum.Health = math.min(hum.MaxHealth, hum.Health + Config.BANDAGE_HEAL)
		Net.notify(player, "Đã băng bó 🩹", true)
	end
	PlayerData.addItem(player, item, -1)
end

-- =====================================================================
-- CRAFTING / BASE UPGRADES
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
	if not Base.isNearBench(root.Position) then
		return false, "Phải đứng gần bàn chế tạo"
	end

	local recipe = Config.Recipes[recipeId]
	local cost = Config.getRecipeCost(recipeId, Base.getLevel(recipeId))
	if not cost then
		return false, recipe.Title .. " đã đạt cấp tối đa"
	end
	if not PlayerData.canAfford(player, cost) then
		return false, "Thiếu vật liệu (cần " .. Config.formatCost(cost) .. ")"
	end
	PlayerData.spend(player, cost)

	if recipe.Kind == "Item" then
		for item, n in pairs((Config.RECIPE_GIVES :: any)[recipeId]) do
			PlayerData.addItem(player, item, n)
		end
		return true, "Đã chế tạo " .. recipe.Title
	end
	Base.upgrade(recipeId)
	return true, recipe.Title .. " lên cấp " .. Base.getLevel(recipeId) .. "!"
end

-- =====================================================================
function Combat.init()
	Net.Shoot.OnServerEvent:Connect(onShoot)
	Net.Reload.OnServerEvent:Connect(onReload)
	Net.Swing.OnServerEvent:Connect(onSwing)
	Net.Use.OnServerEvent:Connect(onUse)
	Net.Craft.OnServerInvoke = onCraft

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
