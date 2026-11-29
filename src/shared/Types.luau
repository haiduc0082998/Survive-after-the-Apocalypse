--!strict
-- Shared type definitions. Types that cross the client/server boundary
-- (remote payloads, workspace attributes) live here so both sides agree.

-- Value of workspace:GetAttribute("State")
export type GameState = "Waiting" | "Intermission" | "Wave" | "GameOver"

-- Key of Config.Weapons
export type WeaponId = "Pistol" | "Shotgun" | "Rifle"

-- Argument sent to the Shop RemoteFunction (server re-validates it).
-- Upgrades or a WeaponId to buy that weapon.
export type ShopItemId = "Damage" | "FireRate" | "Heal" | WeaponId

--[[
Remotes (ReplicatedStorage/ZombieRemotes):
	Shoot  RemoteEvent    client -> server  (targetPos: Vector3)
	Reload RemoteEvent    client -> server  ()
	Shop   RemoteFunction client -> server  (itemId: ShopItemId) -> (ok: boolean, message: string)
	Hit    RemoteEvent    server -> client  (headshot: boolean, kill: boolean)

Weapon Tool attributes (set by server): WeaponId, Ammo, MaxAmmo, Reloading
Player attributes: DamageLevel, FireRateLevel, Owns_<WeaponId>
Workspace attributes: State, Wave, Timer, ZombiesLeft, BestWave, BossHealth, BossMaxHealth
]]

return nil
