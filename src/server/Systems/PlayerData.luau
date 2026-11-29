--!strict
-- PlayerData: per-player session state (upgrades, owned weapons, rate limits) + leaderstats.
-- Other systems call PlayerData.get(player); it creates the data on demand so
-- the order systems are initialised in does not matter.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

export type Data = {
	DamageLevel: number,
	FireRateLevel: number,
	LastShot: number,
	LastShop: number,
	LastReload: number,
	Owned: { [string]: boolean },
}

local PlayerData = {}

PlayerData.POINTS = "Điểm"
PlayerData.KILLS = "Hạ gục"

local store: { [Player]: Data } = {}

local function setOwnedAttributes(player: Player, owned: { [string]: boolean })
	for _, id in ipairs(Config.WEAPON_ORDER) do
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

	data = {
		DamageLevel = 0,
		FireRateLevel = 0,
		LastShot = 0,
		LastShop = 0,
		LastReload = 0,
		Owned = { Pistol = true },
	}
	store[player] = data

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local points = Instance.new("IntValue")
	points.Name = PlayerData.POINTS
	points.Parent = ls
	local kills = Instance.new("IntValue")
	kills.Name = PlayerData.KILLS
	kills.Parent = ls
	ls.Parent = player

	player:SetAttribute("DamageLevel", 0)
	player:SetAttribute("FireRateLevel", 0)
	setOwnedAttributes(player, data.Owned)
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

function PlayerData.addPoints(player: Player, amount: number)
	local stat = PlayerData.getStat(player, PlayerData.POINTS)
	if stat then
		stat.Value += amount
	end
end

function PlayerData.addKill(player: Player)
	local stat = PlayerData.getStat(player, PlayerData.KILLS)
	if stat then
		stat.Value += 1
	end
end

function PlayerData.getAliveHumanoid(player: Player): Humanoid?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		return hum
	end
	return nil
end

function PlayerData.setOwned(player: Player, weaponId: string)
	local data = PlayerData.get(player)
	if data then
		data.Owned[weaponId] = true
		setOwnedAttributes(player, data.Owned)
	end
end

-- Game over: everyone starts again with a pistol and 0 points
function PlayerData.reset(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	data.DamageLevel = 0
	data.FireRateLevel = 0
	data.Owned = { Pistol = true }
	player:SetAttribute("DamageLevel", 0)
	player:SetAttribute("FireRateLevel", 0)
	setOwnedAttributes(player, data.Owned)
	for _, name in ipairs({ PlayerData.POINTS, PlayerData.KILLS }) do
		local stat = PlayerData.getStat(player, name)
		if stat then
			stat.Value = 0
		end
	end
end

function PlayerData.init()
	Players.PlayerAdded:Connect(function(player)
		PlayerData.get(player)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		PlayerData.get(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		store[player] = nil
	end)
end

return PlayerData
