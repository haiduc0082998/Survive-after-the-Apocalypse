--!strict
-- PlayerData: per-player session state (owned tools, resources, hunger, rate limits) + leaderstats.
-- Resources and hunger live in player attributes so the client can display them;
-- only the server ever writes them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

export type Data = {
	LastShot: number,
	LastSwing: number,
	LastCraft: number,
	LastReload: number,
	LastEat: number,
	Owned: { [string]: boolean },
}

local PlayerData = {}

PlayerData.KILLS = "Hạ gục"
PlayerData.WOOD_GIVEN = "Củi góp"

local store: { [Player]: Data } = {}

local ALL_ITEMS = { "Axe", "StoneAxe", "Pistol", "Shotgun", "Rifle" }

local function syncOwned(player: Player, owned: { [string]: boolean })
	for _, id in ipairs(ALL_ITEMS) do
		player:SetAttribute("Owns_" .. id, owned[id] == true)
	end
end

function PlayerData.get(player: Player): Data?
	local data = store[player]
	if data then
		return data
	end
	if player.Parent ~= Players then
		return nil -- player already left
	end

	data = { LastShot = 0, LastSwing = 0, LastCraft = 0, LastReload = 0, LastEat = 0, Owned = { Axe = true } }
	store[player] = data

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in ipairs({ PlayerData.KILLS, PlayerData.WOOD_GIVEN }) do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = ls
	end
	ls.Parent = player

	for _, res in ipairs(Config.RESOURCES) do
		player:SetAttribute(res, 0)
	end
	player:SetAttribute("Hunger", Config.HUNGER_MAX)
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

-- ===== Resources =====
function PlayerData.getResource(player: Player, res: string): number
	return (player:GetAttribute(res) or 0) :: number
end

function PlayerData.addResource(player: Player, res: string, amount: number)
	player:SetAttribute(res, math.max(0, PlayerData.getResource(player, res) + amount))
end

function PlayerData.canAfford(player: Player, cost: Config.Cost): boolean
	for _, res in ipairs(Config.RESOURCES) do
		local need = (cost :: any)[res]
		if need and PlayerData.getResource(player, res) < need then
			return false
		end
	end
	return true
end

function PlayerData.spend(player: Player, cost: Config.Cost)
	for _, res in ipairs(Config.RESOURCES) do
		local need = (cost :: any)[res]
		if need then
			PlayerData.addResource(player, res, -need)
		end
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

function PlayerData.setOwned(player: Player, id: string)
	local data = PlayerData.get(player)
	if data then
		data.Owned[id] = true
		syncOwned(player, data.Owned)
	end
end

-- Game over: everyone starts again with a plain axe and nothing else
function PlayerData.reset(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	data.Owned = { Axe = true }
	syncOwned(player, data.Owned)
	for _, res in ipairs(Config.RESOURCES) do
		player:SetAttribute(res, 0)
	end
	player:SetAttribute("Hunger", Config.HUNGER_MAX)
	for _, name in ipairs({ PlayerData.KILLS, PlayerData.WOOD_GIVEN }) do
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

-- Hunger loop
function PlayerData.start()
	while true do
		task.wait(1)
		for _, player in ipairs(Players:GetPlayers()) do
			local hum = PlayerData.getAliveHumanoid(player)
			if hum then
				local hunger = math.max(0, ((player:GetAttribute("Hunger") or 0) :: number) - Config.HUNGER_DECAY)
				player:SetAttribute("Hunger", hunger)
				if hunger <= 0 then
					hum:TakeDamage(Config.STARVE_DAMAGE)
				end
			end
		end
	end
end

return PlayerData
