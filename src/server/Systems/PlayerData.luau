--!strict
-- PlayerData: per-player session state (owned weapons, item counts, hunger/thirst, rate limits)
-- and leaderstats. Items and needs live in player attributes so the client can display them;
-- only the server ever writes them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

export type Data = {
	LastShot: number,
	LastSwing: number,
	LastCraft: number,
	LastReload: number,
	LastUse: number,
	Owned: { [string]: boolean },
}

local PlayerData = {}

PlayerData.KILLS = "Hạ gục"
PlayerData.LOOTED = "Đã lục"

local store: { [Player]: Data } = {}

local function syncOwned(player: Player, owned: { [string]: boolean })
	for _, id in ipairs(Config.MELEE_ORDER) do
		player:SetAttribute("Owns_" .. id, owned[id] == true)
	end
	for _, id in ipairs(Config.WEAPON_ORDER) do
		player:SetAttribute("Owns_" .. id, owned[id] == true)
	end
end

local function resetItems(player: Player)
	for _, item in ipairs(Config.ITEMS) do
		player:SetAttribute(item, (Config.START_ITEMS :: any)[item] or 0)
	end
	player:SetAttribute("Hunger", Config.HUNGER_MAX)
	player:SetAttribute("Thirst", Config.THIRST_MAX)
	player:SetAttribute("Infection", 0)
end

function PlayerData.get(player: Player): Data?
	local data = store[player]
	if data then
		return data
	end
	if player.Parent ~= Players then
		return nil -- player already left
	end

	data = { LastShot = 0, LastSwing = 0, LastCraft = 0, LastReload = 0, LastUse = 0, Owned = { Crowbar = true } }
	store[player] = data

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in ipairs({ PlayerData.KILLS, PlayerData.LOOTED }) do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = ls
	end
	ls.Parent = player

	resetItems(player)
	syncOwned(player, data.Owned)
	return data
end

function PlayerData.getStat(player: Player, name: string): IntValue?
	local ls = player:FindFirstChild("leaderstats")
	local stat = ls and ls:FindFirstChild(name)
	if stat and stat:IsA("IntValue") then
		return stat
	end
	return nil
end

function PlayerData.addStat(player: Player, name: string, amount: number)
	local stat = PlayerData.getStat(player, name)
	if stat then
		stat.Value += amount
	end
end

function PlayerData.addKill(player: Player)
	PlayerData.addStat(player, PlayerData.KILLS, 1)
end

-- ===== Items =====
function PlayerData.getItem(player: Player, item: string): number
	return (player:GetAttribute(item) or 0) :: number
end

function PlayerData.addItem(player: Player, item: string, amount: number)
	player:SetAttribute(item, math.max(0, PlayerData.getItem(player, item) + amount))
end

function PlayerData.canAfford(player: Player, cost: Config.Cost): boolean
	for item, need in pairs(cost) do
		if PlayerData.getItem(player, item) < need then
			return false
		end
	end
	return true
end

function PlayerData.spend(player: Player, cost: Config.Cost)
	for item, need in pairs(cost) do
		PlayerData.addItem(player, item, -need)
	end
end

-- ===== Character helpers =====
function PlayerData.getAliveHumanoid(player: Player): Humanoid?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		return hum
	end
	return nil
end

function PlayerData.getRoot(player: Player): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

function PlayerData.owns(player: Player, id: string): boolean
	local data = PlayerData.get(player)
	return data ~= nil and data.Owned[id] == true
end

function PlayerData.setOwned(player: Player, id: string)
	local data = PlayerData.get(player)
	if data then
		data.Owned[id] = true
		syncOwned(player, data.Owned)
	end
end

-- Game over: everyone starts again with only a crowbar
function PlayerData.reset(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	data.Owned = { Crowbar = true }
	syncOwned(player, data.Owned)
	resetItems(player)
	for _, name in ipairs({ PlayerData.KILLS, PlayerData.LOOTED }) do
		local stat = PlayerData.getStat(player, name)
		if stat then
			stat.Value = 0
		end
	end
end

function PlayerData.init()
	local function onPlayerAdded(player: Player)
		PlayerData.get(player)
		player.CharacterAdded:Connect(function()
			player:SetAttribute("Hunger", Config.HUNGER_MAX)
			player:SetAttribute("Thirst", Config.THIRST_MAX)
			player:SetAttribute("Infection", 0)
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		store[player] = nil
	end)
end

-- Called by Zombies when a zombie lands a hit
function PlayerData.onBitten(player: Player)
	if math.random() < Config.INFECT_CHANCE then
		local infection = (player:GetAttribute("Infection") or 0) :: number
		player:SetAttribute("Infection", math.min(Config.INFECT_MAX, infection + Config.INFECT_ON_BITE))
	end
end

-- Hunger + thirst + infection loop
function PlayerData.start()
	while true do
		task.wait(1)
		for _, player in ipairs(Players:GetPlayers()) do
			local hum = PlayerData.getAliveHumanoid(player)
			if hum then
				local hunger = math.max(0, ((player:GetAttribute("Hunger") or 0) :: number) - Config.HUNGER_DECAY)
				local thirst = math.max(0, ((player:GetAttribute("Thirst") or 0) :: number) - Config.THIRST_DECAY)
				player:SetAttribute("Hunger", hunger)
				player:SetAttribute("Thirst", thirst)
				if hunger <= 0 or thirst <= 0 then
					hum:TakeDamage(Config.STARVE_DAMAGE)
				end
				local infection = (player:GetAttribute("Infection") or 0) :: number
				if infection > 0 then
					infection = math.min(Config.INFECT_MAX, infection + Config.INFECT_RATE)
					player:SetAttribute("Infection", infection)
					if infection >= Config.INFECT_MAX then
						hum:TakeDamage(Config.INFECT_DAMAGE)
					end
				end
			end
		end
	end
end

return PlayerData
