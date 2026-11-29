--!strict
-- Shared type definitions. Types that cross the client/server boundary
-- (remote payloads, workspace attributes) live here so both sides agree.

-- Value of workspace:GetAttribute("State")
export type GameState = "Waiting" | "Intermission" | "Wave" | "GameOver"

-- Argument sent to the Shop RemoteFunction (server re-validates it)
export type ShopItemId = "Damage" | "FireRate" | "Heal"

return nil
