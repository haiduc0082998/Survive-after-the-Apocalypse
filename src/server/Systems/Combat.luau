--!strict
-- Combat: weapons (tools), server-authoritative shooting, ammo/reload, and the shop.
-- The client only says "I fired toward this point"; everything else is decided here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local Combat = {}

-- ===== Remotes (created at require time so clients can WaitForChild them) =====
local remotes = Instance.new("Folder")
remotes.Name = "ZombieRemotes"

local function remote(className: string, name: string): any
	local r = Instance.new(className)
	r.Name = name
	r.Parent = remotes
	return r
end

local shootEvent = remote("RemoteEvent", "Shoot") :: RemoteEvent
local reloadEvent = remote("RemoteEvent", "Reload") :: RemoteEvent
local shopFunction = remote("RemoteFunction", "Shop") :: RemoteFunction
local hitEvent = remote("RemoteEvent", "Hit") :: RemoteEvent
remotes.Parent = ReplicatedStorage

-- =====================================================================
-- WEAPON TOOLS
-- =====================================================================
local function makeWeaponTool(weaponId: string): Tool
	local weapon = Config.Weapons[weaponId]
	local tool = Instance.new("Tool")
	tool.Name = weapon.Name
	tool.ToolTip = "Giữ chuột trái để bắn · R để nạp đạn"
	tool.CanBeDropped = false
	tool:SetAttribute("WeaponId", weaponId)
	tool:SetAttribute("Ammo", weapon.MagSize)
	tool:SetAttribute("MaxAmmo", weapon.MagSize)
	tool:SetAttribute("Reloading", false)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.8, weapon.Length)
	handle.Color = weapon.Color
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local barrel = Instance.new("Part")
	barrel.Name = "Barrel"
	barrel.Size = Vector3.new(0.25, 0.25, 0.8)
	barrel.Color = Color3.fromRGB(20, 20, 20)
	barrel.CanCollide = false
	barrel.Massless = true
	barrel.CFrame = handle.CFrame * CFrame.new(0, 0.2, -weapon.Length / 2 - 0.3)
	barrel.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = barrel
	weld.Parent = handle

	return tool
end

local function hasTool(player: Player, weaponId: string): boolean
	for _, container in ipairs({ player.Character, player:FindFirstChildOfClass("Backpack") }) do
		if container then
			for _, child in ipairs(container:GetChildren()) do
				if child:IsA("Tool") and child:GetAttribute("WeaponId") == weaponId then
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
	local backpack = player:WaitForChild("Backpack", 5)
	local first = true
	for _, id in ipairs(Config.WEAPON_ORDER) do
		if data.Owned[id] and not hasTool(player, id) then
			-- first weapon goes straight into the hand, the rest into the backpack
			makeWeaponTool(id).Parent = if first then char else backpack
		end
		first = false
	end
end

-- =====================================================================
-- SHOOTING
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

local function getEquippedWeapon(player: Player): (Tool?, string?)
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	if not tool then
		return nil, nil
	end
	local id = tool:GetAttribute("WeaponId")
	if typeof(id) ~= "string" or not Config.Weapons[id] then
		return nil, nil
	end
	return tool, id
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
	local tool, weaponId = getEquippedWeapon(player)
	if not tool or not weaponId or not data.Owned[weaponId] then
		return
	end
	local weapon = Config.Weapons[weaponId]

	-- fire rate (with some tolerance for network jitter)
	local now = os.clock()
	if now - data.LastShot < Config.getFireDelay(weaponId, data.FireRateLevel) * 0.75 then
		return
	end
	if tool:GetAttribute("Reloading") then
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
	local aim = targetPos - origin
	if aim.Magnitude < 0.1 then
		return
	end
	local aimCF = CFrame.lookAt(origin, targetPos)

	-- bullets pass through players (no friendly fire)
	local exclude = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = exclude

	local handle = tool:FindFirstChild("Handle")
	local muzzle = if handle and handle:IsA("BasePart") then handle.Position else origin
	local damage = weapon.Damage * Config.getDamageMultiplier(data.DamageLevel)
	local anyHit, anyHeadshot, anyKill = false, false, false
	local spread = math.rad(weapon.Spread)

	for _ = 1, weapon.Pellets do
		local dir = (aimCF * CFrame.Angles(
			(math.random() * 2 - 1) * spread,
			(math.random() * 2 - 1) * spread,
			0
		)).LookVector * weapon.Range
		local result = workspace:Raycast(origin, dir, rayParams)
		makeTracer(muzzle, if result then result.Position else origin + dir)

		local model = result and result.Instance:FindFirstAncestorOfClass("Model")
		local hum = model and model.Parent == Zombies.folder and model:FindFirstChildOfClass("Humanoid")
		if result and model and hum and hum.Health > 0 then
			local headshot = result.Instance.Name == "Head"
			hum:TakeDamage(if headshot then damage * Config.HEADSHOT_MULTIPLIER else damage)
			anyHit = true
			anyHeadshot = anyHeadshot or headshot
			if hum.Health <= 0 and not model:GetAttribute("Dead") then
				model:SetAttribute("Dead", true)
				anyKill = true
				PlayerData.addKill(player)
				PlayerData.addPoints(
					player,
					if model:GetAttribute("IsBoss") then Config.BOSS_KILL_POINTS else Config.POINTS_PER_KILL
				)
			end
		end
	end

	if anyHit then
		PlayerData.addPoints(player, Config.POINTS_PER_HIT)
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
	local tool, weaponId = getEquippedWeapon(player)
	if tool and weaponId then
		startReload(tool, weaponId)
	end
end

-- =====================================================================
-- SHOP
-- =====================================================================
local function onShop(player: Player, itemId: any): (boolean, string)
	local data = PlayerData.get(player)
	local points = PlayerData.getStat(player, PlayerData.POINTS)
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

	-- Buy a weapon
	local weapon = Config.Weapons[itemId]
	if weapon then
		if data.Owned[itemId] then
			return false, "Bạn đã có " .. weapon.Name
		end
		if points.Value < weapon.Cost then
			return false, "Không đủ điểm (cần " .. weapon.Cost .. ")"
		end
		points.Value -= weapon.Cost
		PlayerData.setOwned(player, itemId)
		if PlayerData.getAliveHumanoid(player) then
			local backpack = player:FindFirstChildOfClass("Backpack")
			if backpack then
				makeWeaponTool(itemId).Parent = backpack
			end
		end
		return true, "Đã mua " .. weapon.Name .. "! Bấm số để đổi súng"
	end

	-- Upgrades
	if itemId == "Damage" or itemId == "FireRate" then
		local item = (Config.Shop :: any)[itemId]
		local level = if itemId == "Damage" then data.DamageLevel else data.FireRateLevel
		if level >= item.MaxLevel then
			return false, "Đã đạt cấp tối đa"
		end
		local cost = Config.getUpgradeCost(itemId, level)
		if points.Value < cost then
			return false, "Không đủ điểm (cần " .. cost .. ")"
		end
		points.Value -= cost
		if itemId == "Damage" then
			data.DamageLevel = level + 1
		else
			data.FireRateLevel = level + 1
		end
		player:SetAttribute(itemId .. "Level", level + 1)
		return true, item.Title .. " lên cấp " .. (level + 1)
	end

	if itemId == "Heal" then
		local hum = PlayerData.getAliveHumanoid(player)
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
function Combat.init()
	shootEvent.OnServerEvent:Connect(onShoot)
	reloadEvent.OnServerEvent:Connect(onReload)
	shopFunction.OnServerInvoke = onShop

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
