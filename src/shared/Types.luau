--!strict
-- Shared type definitions. Types that cross the client/server boundary
-- (remote payloads, workspace attributes) live here so both sides agree.

-- Value of workspace:GetAttribute("State")
export type GameState = "Waiting" | "Day" | "Night" | "GameOver" | "Victory"

export type ResourceId = "Wood" | "Stone" | "Food"
export type MeleeId = "Axe" | "StoneAxe"
export type WeaponId = "Pistol" | "Shotgun" | "Rifle"
export type RecipeId = "StoneAxe" | "Bandage" | "Pistol" | "FireUpgrade" | "Shotgun" | "Rifle"

--[[
Remotes (ReplicatedStorage/ForestRemotes):
	Shoot   RemoteEvent    client -> server  (targetPos: Vector3)
	Reload  RemoteEvent    client -> server  ()
	Swing   RemoteEvent    client -> server  ()           -- axe: hit creature / chop tree / mine rock
	Eat     RemoteEvent    client -> server  ()
	Craft   RemoteFunction client -> server  (recipeId: RecipeId) -> (ok: boolean, message: string)
	Hit     RemoteEvent    server -> client  (headshot: boolean, kill: boolean)
	Notify  RemoteEvent    server -> client  (message: string, good: boolean)

Tool attributes: WeaponId | MeleeId, Ammo, MaxAmmo, Reloading
Player attributes: Wood, Stone, Food, Hunger, Owns_<Id>
Workspace attributes: State, Day, Timer, Creatures, BestNight, BossHealth, BossMaxHealth,
	FireFuel, FireMaxFuel, FireLevel, FireRadius
]]

return nil
