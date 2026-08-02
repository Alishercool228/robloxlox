--!strict
local Logger = require("@shared/utils/Logger")
local log = Logger.new("TaskUtil")

local TaskUtil = {}

type Task = RBXScriptConnection | Instance | (() -> ()) | { [any]: any }

function TaskUtil.SafeInit(name: string, initFunc: () -> ())
	task.spawn(function()
		log:debug(string.format("Initializing system: [%s]...", name))

		local success, error: any = pcall(initFunc)

		if not success then
			log:warn(string.format("System [%s] failed to load: %s", name, tostring(error)))
		else
			log:info(string.format("System [%s] started successfully", name))
		end
	end)
end

function TaskUtil.Cleanup(taskItem: Task)
	if not taskItem then
		return
	end

	if typeof(taskItem) == "RBXScriptConnection" then
		if taskItem.Connected then
			taskItem:Disconnect()
		end
	elseif typeof(taskItem) == "Instance" then
		taskItem:Destroy()
	elseif typeof(taskItem) == "function" then
		taskItem()
	elseif typeof(taskItem) == "table" then
		for key, subTask in pairs(taskItem) do
			TaskUtil.Cleanup(subTask)
			taskItem[key] = nil
		end
	end
end

return TaskUtil
