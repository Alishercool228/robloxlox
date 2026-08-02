--!strict
--[[
	@class Loader

	Discovers singleton "system" modules inside one or more containers and runs
	their lifecycle. A system is any ModuleScript that returns a table and may
	implement:

		Name        string?          -- defaults to the ModuleScript name
		Priority    number?          -- lower runs first (default 0)
		WaitForLoad boolean?         -- loading waits for this system when true
		LoadTimeout number?          -- optional per-system documentation/tuning
		IsLoaded    (self) -> boolean? -- optional custom readiness check
		Init        (self) -> ()?     -- synchronous setup before any Start runs
		Start       (self) -> ()?     -- spawned + pcall-guarded by default
		Stop        (self) -> ()?     -- optional teardown contract

	Use WaitForLoad on controllers/services that must be ready before the loading
	screen disappears. If Start returns only after the system is ready, no
	IsLoaded is needed. If readiness is async, expose IsLoaded.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Logger = require("@shared/utils/Logger")

local log = Logger.new("Loader")

local SERVER_LOAD_COMPLETE_ATTRIBUTE = "LoaderServerLoadComplete"
local DEFAULT_LOAD_TIMEOUT_SECONDS = 60
local START_COMPLETE_KEY = "__loaderStartComplete"
local START_FAILED_KEY = "__loaderStartFailed"

export type System = {
	Name: string?,
	Priority: number?,
	WaitForLoad: boolean?,
	LoadTimeout: number?,
	IsLoaded: ((any) -> boolean)?,
	Init: ((any) -> ())?,
	Start: ((any) -> ())?,
	Stop: ((any) -> ())?,
	[any]: any,
}

export type LoadOptions = {
	recursive: boolean?,
	immediateStart: boolean?,
}

export type WaitOptions = {
	timeout: number?,
}

type Entry = { name: string, system: System }

local Loader = {}

Loader.ServerLoadCompleteAttribute = SERVER_LOAD_COMPLETE_ATTRIBUTE

local function collect(containers: { Instance }, recursive: boolean): { ModuleScript }
	local modules: { ModuleScript } = {}
	for _, container in containers do
		local children = if recursive then container:GetDescendants() else container:GetChildren()
		for _, child in children do
			if child:IsA("ModuleScript") then
				table.insert(modules, child)
			end
		end
	end
	return modules
end

local function runStart(entry: Entry)
	local start = entry.system.Start
	if type(start) ~= "function" then
		entry.system[START_COMPLETE_KEY] = true
		return
	end

	log:debug(`Starting [{entry.name}]`)

	local ok, err = pcall(start, entry.system)
	entry.system[START_COMPLETE_KEY] = true
	entry.system[START_FAILED_KEY] = not ok

	if ok then
		log:info(`System [{entry.name}] started successfully`)
	else
		log:warn(`Start [{entry.name}] failed: {tostring(err)}`)
	end
end

local function systemReady(name: string, system: System): boolean
	if system[START_FAILED_KEY] == true then
		return true
	end

	local isLoaded = system.IsLoaded
	if type(isLoaded) == "function" then
		local ok, result = pcall(isLoaded, system)
		if not ok then
			log:warn(`IsLoaded [{name}] failed: {tostring(result)}`)
			return true
		end

		return result == true
	end

	return system[START_COMPLETE_KEY] == true
end

local function getWaitTimeout(registry: { [string]: System }, options: WaitOptions?): number
	local timeout = if options and options.timeout then options.timeout else DEFAULT_LOAD_TIMEOUT_SECONDS

	for _, system in registry do
		if system.WaitForLoad == true and type(system.LoadTimeout) == "number" then
			timeout = math.max(timeout, system.LoadTimeout)
		end
	end

	return timeout
end

function Loader.load(containers: { Instance }, options: LoadOptions?): { [string]: System }
	local opts: LoadOptions = options or {}
	local registry: { [string]: System } = {}
	local entries: { Entry } = {}

	for _, moduleScript in collect(containers, opts.recursive == true) do
		local ok, result = pcall(require, moduleScript)
		if not ok then
			log:warn(`Failed to require [{moduleScript.Name}]: {tostring(result)}`)
			continue
		end
		if type(result) ~= "table" then
			continue
		end

		local system: System = result
		local name = system.Name or moduleScript.Name
		if registry[name] then
			log:warn(`Duplicate system name [{name}] - overwriting`)
		end
		registry[name] = system
		table.insert(entries, { name = name, system = system })
	end

	table.sort(entries, function(a, b)
		return (a.system.Priority or 0) < (b.system.Priority or 0)
	end)

	for _, entry in entries do
		local init = entry.system.Init
		if type(init) == "function" then
			local ok, err = pcall(init, entry.system)
			if ok then
				log:debug(`Init [{entry.name}]`)
			else
				log:warn(`Init [{entry.name}] failed: {tostring(err)}`)
			end
		end
	end

	for _, entry in entries do
		if opts.immediateStart then
			runStart(entry)
		else
			task.spawn(runStart, entry)
		end
	end

	log:info(`Loaded {#entries} system(s)`)
	return registry
end

function Loader.waitForLoad(registry: { [string]: System }, options: WaitOptions?): boolean
	local timeout = getWaitTimeout(registry, options)
	local startTime = os.clock()

	while os.clock() - startTime < timeout do
		local allReady = true

		for name, system in registry do
			if system.WaitForLoad == true and not systemReady(name, system) then
				allReady = false
				break
			end
		end

		if allReady then
			return true
		end

		task.wait(0.1)
	end

	for name, system in registry do
		if system.WaitForLoad == true and not systemReady(name, system) then
			log:warn(`Loading system [{name}] did not finish before timeout.`)
		end
	end

	return false
end

function Loader.setServerLoadComplete(isComplete: boolean)
	if RunService:IsServer() then
		ReplicatedStorage:SetAttribute(SERVER_LOAD_COMPLETE_ATTRIBUTE, isComplete)
	end
end

function Loader.waitForServerLoad(options: WaitOptions?): boolean
	if RunService:IsServer() then
		return true
	end

	local timeout = if options and options.timeout then options.timeout else DEFAULT_LOAD_TIMEOUT_SECONDS
	local startTime = os.clock()

	while ReplicatedStorage:GetAttribute(SERVER_LOAD_COMPLETE_ATTRIBUTE) ~= true do
		if os.clock() - startTime >= timeout then
			log:warn("Server loading systems did not finish before timeout.")
			return false
		end

		task.wait(0.1)
	end

	return true
end

return Loader
