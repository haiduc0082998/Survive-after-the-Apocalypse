--!strict
-- Shared type definitions. Types that cross the client/server boundary
-- (remote payloads, workspace attributes) live here so both sides agree.

-- Value of workspace:GetAttribute("State")
export type GameState = "Waiting" | "Day" | "Night" | "GameOver" | "Victory"

export type ItemId = "Food" | "Water" | "Bandage" | "Medicine" | "Ammo" | "Wood" | "Scrap" | "Fuel"
export type MeleeId = "Crowbar" | "Bat" | "FireAxe"
export type WeaponId = "Pistol" | "Shotgun" | "Rifle"
export type RecipeId = "Light" | "Fence" | "Turret" | "Bandage" | "Ammo"

--[[
Remotes (ReplicatedStorage/CityRemotes):
	Shoot   RemoteEvent    client -> server  (targetPos: Vector3)
	Reload  RemoteEvent    client -> server  ()
	Swing   RemoteEvent    client -> server  ()                 -- melee: hit zombie or smash furniture
	Use     RemoteEvent    client -> server  ("Food" | "Water" | "Bandage" | "Medicine")
	Craft   RemoteFunction client -> server  (recipeId: RecipeId) -> (ok: boolean, message: string)
	Hit     RemoteEvent    server -> client  (headshot: boolean, kill: boolean)
	Notify  RemoteEvent    server -> client  (message: string, good: boolean)

Tool attributes: MeleeId | WeaponId, Ammo (magazine), MaxAmmo, Reloading
Player attributes: <ItemId> counts, Hunger, Thirst, Infection, Owns_<MeleeId|WeaponId>
Workspace attributes: State, Day, Timer, Zombies, BestNight, BossHealth, BossMaxHealth,
	Fuel, MaxFuel, LightLevel, LightRadius, FenceLevel, TurretLevel, Radio, Airdrop
]]

return nil
