--!strict

local LogService = game:GetService("LogService")
local RunService = game:GetService("RunService")

local Logger = {}
Logger.__index = Logger

local LogLevels = {
	DEBUG = 1,
	INFO = 2,
	WARN = 3,
	ERROR = 4,
}

local isStudio = RunService:IsStudio()
local CURRENT_LOG_LEVEL = isStudio and LogLevels.DEBUG or LogLevels.INFO

function Logger.new(category: string?)
	local self = setmetatable({}, Logger)
	self.category = category or "Global"
	return self
end

-- Emits one record through Roblox's structured LogService methods. `message` is
-- a template that may contain {placeholder} tokens; the optional `context`
-- supplies their values plus any extra structured data. Creator Analytics
-- aggregates by the template, so prefer log:info("{coins} earned", { coins = n })
-- over baking the value into the string.
--
-- We no longer hand-format the level or a timestamp: LogService tags each record
-- with its Enum.MessageType (keeping warn/error colouring) and timestamps it for
-- us. The source category travels as a structured {category} field.
function Logger:_log(levelName: string, message: string, context: { [string]: any }?)
	if LogLevels[levelName] < CURRENT_LOG_LEVEL then
		return
	end

	local payload: { [string]: any } = if context then table.clone(context) else {}
	payload.category = self.category

	local template = "[{category}] " .. message

	if levelName == "WARN" then
		LogService:Warn(template, payload)
	elseif levelName == "ERROR" then
		-- LogService:Error always throws; pcall keeps a logged error from
		-- aborting the caller. Raise with Luau's error() when you want it fatal.
		pcall(function()
			LogService:Error(template, payload)
		end)
	elseif levelName == "INFO" then
		LogService:Info(template, payload)
	else
		LogService:Output(template, payload)
	end
end

function Logger:debug(message: string, context: { [string]: any }?)
	self:_log("DEBUG", message, context)
end
function Logger:info(message: string, context: { [string]: any }?)
	self:_log("INFO", message, context)
end
function Logger:warn(message: string, context: { [string]: any }?)
	self:_log("WARN", message, context)
end
function Logger:error(message: string, context: { [string]: any }?)
	self:_log("ERROR", message, context)
end

return Logger
