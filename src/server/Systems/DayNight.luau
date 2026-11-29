--!strict
-- DayNight: the main loop. Day (loot buildings, smash furniture, fuel the generator; a few zombies
-- roam) -> Night (hordes come from the city edge, stay in the floodlight) -> dawn burns every zombie,
-- restocks some containers and revives fallen players. Survive NIGHTS_TO_WIN nights to win;
-- if everyone falls it's game over and the city resets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local City = require(script.Parent:WaitForChild("City"))
local Base = require(script.Parent:WaitForChild("Base"))
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local DayNight = {}

-- Fallen players wait for dawn to come back
Players.CharacterAutoLoads = false

for name, value in pairs({
	State = "Waiting",
	Day = 0,
	Timer = 0,
	Zombies = 0,
	BestNight = 0,
	BossHealth = 0,
	BossMaxHealth = 0,
}) do
	workspace:SetAttribute(name, value)
end

local TICK = 0.5

local function setDayLighting(progress: number)
	Lighting.ClockTime = 7 + progress * 11 -- 7:00 -> 18:00
	Lighting.Brightness = 2
	Lighting.OutdoorAmbient = Color3.fromRGB(128, 128, 128)
	Lighting.FogColor = Color3.fromRGB(150, 170, 160)
	Lighting.FogStart = 60
	Lighting.FogEnd = 450
end

local function setNightLighting(progress: number)
	Lighting.ClockTime = (18.5 + progress * 11) % 24 -- 18:30 -> 05:30
	Lighting.Brightness = 0.6
	Lighting.OutdoorAmbient = Color3.fromRGB(35, 35, 55)
	Lighting.FogColor = Color3.fromRGB(10, 12, 20)
	Lighting.FogStart = 20
	Lighting.FogEnd = 160
end

local loading: { [Player]: boolean } = {}

local function spawnPlayer(p: Player)
	if loading[p] then
		return
	end
	loading[p] = true
	task.spawn(function()
		pcall(function()
			p:LoadCharacter()
		end)
		loading[p] = nil
	end)
end

-- Everyone is down only if nobody is alive AND nobody is still loading in
local function everyoneDown(): boolean
	for _, p in ipairs(Players:GetPlayers()) do
		if loading[p] or PlayerData.getAliveHumanoid(p) then
			return false
		end
	end
	return true
end

local function respawnDeadPlayers()
	for _, p in ipairs(Players:GetPlayers()) do
		if not PlayerData.getAliveHumanoid(p) then
			spawnPlayer(p)
		end
	end
end

-- Returns false if everyone fell
local function runDay(day: number): boolean
	workspace:SetAttribute("Day", day)
	workspace:SetAttribute("State", "Day")
	workspace:SetAttribute("Zombies", 0)
	respawnDeadPlayers()
	-- a few zombies wander the streets by day
	for _ = 1, Config.DAY_ZOMBIES_BASE + (day - 1) * Config.DAY_ZOMBIES_PER_DAY do
		Zombies.spawn(day, false, City.randomStreetPoint(Config.BLOCK_SIZE * 1.5))
	end
	task.wait(1) -- let characters load before checking

	local elapsed = 0
	while elapsed < Config.DAY_LENGTH do
		setDayLighting(elapsed / Config.DAY_LENGTH)
		workspace:SetAttribute("Timer", math.ceil(Config.DAY_LENGTH - elapsed))
		Base.tick(TICK, false)
		workspace:SetAttribute("Zombies", Zombies.countAlive())
		if everyoneDown() and #Players:GetPlayers() > 0 then
			return false
		end
		task.wait(TICK)
		elapsed += TICK
	end
	return true
end

local function runNight(night: number): boolean
	workspace:SetAttribute("State", "Night")

	local total = Config.NIGHT_BASE_CREATURES + (night - 1) * Config.CREATURES_PER_NIGHT
	local spawnEvery = (Config.NIGHT_LENGTH * Config.SPAWN_WINDOW) / total
	local spawned = 0
	local nextSpawn = 2
	local bossSpawned = not Config.isBossNight(night)

	local elapsed = 0
	while elapsed < Config.NIGHT_LENGTH do
		setNightLighting(elapsed / Config.NIGHT_LENGTH)
		workspace:SetAttribute("Timer", math.ceil(Config.NIGHT_LENGTH - elapsed))
		Base.tick(TICK, true)

		if not bossSpawned and elapsed >= Config.NIGHT_LENGTH * 0.25 then
			Zombies.spawn(night, true)
			bossSpawned = true
		end
		if spawned < total and elapsed >= nextSpawn and Zombies.countAlive() < Config.MAX_ALIVE then
			Zombies.spawn(night, false)
			spawned += 1
			nextSpawn += spawnEvery
		end
		workspace:SetAttribute("Zombies", Zombies.countAlive())

		if everyoneDown() then
			return false
		end
		task.wait(TICK)
		elapsed += TICK
	end

	-- Dawn
	Zombies.burnAll()
	City.restock(false)
	local best = (workspace:GetAttribute("BestNight") or 0) :: number
	if night > best then
		workspace:SetAttribute("BestNight", night)
	end
	return true
end

local function resetWorld(state: string)
	workspace:SetAttribute("State", state)
	task.wait(if state == "Victory" then 12 else 7)
	Zombies.clear()
	Base.reset()
	City.restock(true)
	for _, p in ipairs(Players:GetPlayers()) do
		PlayerData.reset(p)
		if p.Character then
			p.Character:Destroy() -- respawn with only a basic axe
		end
	end
end

function DayNight.init()
	local function onPlayerAdded(player: Player)
		-- small delay so every system has hooked CharacterAdded first
		task.delay(0.5, function()
			if player.Parent == Players and workspace:GetAttribute("State") ~= "Night" and not player.Character then
				spawnPlayer(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		loading[player] = nil
	end)
end

function DayNight.start()
	setDayLighting(0)
	task.spawn(Base.runTurret, Zombies.folder)
	while true do
		while #Players:GetPlayers() == 0 do
			task.wait(1)
		end

		local day = 1
		while true do
			if not runDay(day) or not runNight(day) then
				resetWorld("GameOver")
				break
			end
			if day >= Config.NIGHTS_TO_WIN then
				resetWorld("Victory")
				break
			end
			day += 1
		end
	end
end

return DayNight
