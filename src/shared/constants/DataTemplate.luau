--!strict
--[[
	Schema + defaults for persisted player data (DataService / ProfileStore).

	The exported `PlayerData` type is derived from the table with `typeof`, so just
	add a field and the type updates itself. Follow JSON rules — no Instances,
	Vector3, CFrame, functions, or mixed array/dictionary tables. New keys reconcile
	onto existing profiles automatically on join.
]]

local DataTemplate = {
	-- Add persisted fields here, e.g. coins = 0.
}

export type PlayerData = typeof(DataTemplate)

return DataTemplate
