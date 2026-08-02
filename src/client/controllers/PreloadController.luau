--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logger = require("@shared/utils/Logger")
local Preload = require("@client/preload/Preload")

local log = Logger.new("PreloadController")

local PreloadController = {
	Name = "PreloadController",
	Priority = -1000,
	WaitForLoad = true,
}

local function addGeneratedImageAssets(assets: { string })
	local shared = ReplicatedStorage:WaitForChild("Shared")
	local assetsFolder = shared:FindFirstChild("assets")
	local imagesModule = assetsFolder and assetsFolder:FindFirstChild("images")

	if not imagesModule or not imagesModule:IsA("ModuleScript") then
		return
	end

	local ok, images = pcall(require, imagesModule)
	if not ok or typeof(images) ~= "table" then
		log:warn("Generated image asset list failed to load.")
		return
	end

	for _, assetId in images do
		if typeof(assetId) == "string" then
			table.insert(assets, assetId)
		end
	end
end

function PreloadController:Start()
	local assets: { string } = {}
	addGeneratedImageAssets(assets)

	local ok, err = pcall(function()
		Preload.preload(assets)
	end)
	if not ok then
		log:warn(`Client asset preload failed: {tostring(err)}`)
	end
end

return PreloadController
