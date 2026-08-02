--!strict
--[[
	Tiny helper for ad-hoc RemoteEvents/RemoteFunctions — for the rare case Zap
	doesn't fit (e.g. remotes defined at runtime). Prefer the typed schema in
	network.zap for everything else.

	Lazily creates a `ReplicatedStorage.Remotes` folder on the server and waits
	for it on the client.

		local bump = Net.remoteEvent("Bump")   -- same call works on both sides
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local Net = {}

local function getFolder(): Instance
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = ReplicatedStorage
		end
		return folder
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

local function get(className: string, name: string): Instance
	local folder = getFolder()
	if RunService:IsServer() then
		local existing = folder:FindFirstChild(name)
		if existing then
			return existing
		end
		local remote = Instance.new(className)
		remote.Name = name
		remote.Parent = folder
		return remote
	end
	return folder:WaitForChild(name)
end

function Net.remoteEvent(name: string): RemoteEvent
	return get("RemoteEvent", name) :: RemoteEvent
end

function Net.remoteFunction(name: string): RemoteFunction
	return get("RemoteFunction", name) :: RemoteFunction
end

function Net.unreliableRemoteEvent(name: string): UnreliableRemoteEvent
	return get("UnreliableRemoteEvent", name) :: UnreliableRemoteEvent
end

return Net
