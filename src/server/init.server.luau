--!strict
--[[
	Server entry point.

	Brings data online, then auto-loads every ModuleScript under `services/` and
	runs its lifecycle (see @shared/framework/Loader). To add a service, just drop
	a file in `services/` that returns a table with `:Start()` — no wiring here.
]]

local Loader = require("@shared/framework/Loader")
local Logger = require("@shared/utils/Logger")
local DataTemplate = require("@shared/constants/DataTemplate")

local DataService = require("@pkg/DataService").server

local log = Logger.new("Server")

local function main()
	log:info("Server starting...")
	Loader.setServerLoadComplete(false)

	-- Data must be ready before services that read player profiles start.
	DataService:init({ template = DataTemplate })

	-- Auto-load every service (the folder only exists once you add one).
	local serviceRegistry = {}
	local services = script:FindFirstChild("services")
	if services then
		serviceRegistry = Loader.load({ services })
	end
	Loader.waitForLoad(serviceRegistry)
	Loader.setServerLoadComplete(true)

	log:info("Server ready.")
end

main()
