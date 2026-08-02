--!strict
--[[
	Client entry point.

	Detects input type, replicates player data, auto-loads every controller under
	`controllers/`, then mounts the Vide UI. To add a controller, drop a file in
	`controllers/` that returns a table with `:Start()` — no wiring here.
]]

local UserInputService = game:GetService("UserInputService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")

local Loader = require("@shared/framework/Loader")
local Logger = require("@shared/utils/Logger")
local Atom = require("@shared/state/Atom")

local DataService = require("@pkg/DataService").client
local mountApp = require("@client/ui/App")

local log = Logger.new("Client")

local function main()
	log:info("Client starting...")

	-- Responsive UI: touch-only devices read as mobile.
	Atom.isMobile(UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)

	-- Replicate player data before controllers/UI read it. `init` yields until
	-- the server sends the initial snapshot.
	local ok, err = pcall(function()
		DataService:init()
	end)
	if not ok then
		log:warn(`DataService init failed: {tostring(err)}`)
	end

	Loader.waitForServerLoad()

	-- Auto-load every controller (the folder only exists once you add one), then
	-- mount the Vide UI tree.
	local controllerRegistry = {}
	local controllers = script:FindFirstChild("controllers")
	if controllers then
		controllerRegistry = Loader.load({ controllers })
	end
	Loader.waitForLoad(controllerRegistry)

	mountApp()

	ReplicatedFirst:SetAttribute("ClientLoadComplete", true)

	log:info("Client ready.")
end

main()
