--!strict
-- Net: creates every RemoteEvent/RemoteFunction once (at require time) so any system can use them
-- and clients can WaitForChild them. Payload shapes are documented in Shared/Types.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = Instance.new("Folder")
folder.Name = "CityRemotes"

local function remote(className: string, name: string): any
	local r = Instance.new(className)
	r.Name = name
	r.Parent = folder
	return r
end

local Net = {
	Shoot = remote("RemoteEvent", "Shoot") :: RemoteEvent,
	Reload = remote("RemoteEvent", "Reload") :: RemoteEvent,
	Swing = remote("RemoteEvent", "Swing") :: RemoteEvent,
	Use = remote("RemoteEvent", "Use") :: RemoteEvent,
	Craft = remote("RemoteFunction", "Craft") :: RemoteFunction,
	Hit = remote("RemoteEvent", "Hit") :: RemoteEvent,
	Notify = remote("RemoteEvent", "Notify") :: RemoteEvent,
}

folder.Parent = ReplicatedStorage

function Net.notify(player: Player, message: string, good: boolean)
	Net.Notify:FireClient(player, message, good)
end

return Net
