--[[
	Stamps a fresh game name across the template's metadata, so you don't have to
	hunt for the placeholder "Template" in several files.

	Usage:
		lune run scripts/init_game "My Cool Game"

	Updates:
		default.project.json          -> "name"
		wally.toml                    -> package name ("admin/<slug>")
		src/shared/constants/GameConfig.luau -> GameName

	The example systems (ExampleController/ExampleService/Counter) are left in
	place — delete them once you've copied their shape.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local name = process.args[1]
if not name or name == "" then
	error('Usage: lune run scripts/init_game "<Game Name>"')
end

-- wally package names must be lowercase with hyphens.
local slug = name:lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", "")

local function escapeReplacement(str: string): string
	return (str:gsub("%%", "%%%%"))
end

local function replaceInFile(path: string, pattern: string, replacement: string)
	if not fs.isFile(path) then
		print("skip (missing): " .. path)
		return
	end
	local content = fs.readFile(path)
	local updated, count = content:gsub(pattern, escapeReplacement(replacement))
	if count > 0 then
		fs.writeFile(path, updated)
		print(string.format("updated (%d): %s", count, path))
	else
		print("no match in: " .. path)
	end
end

replaceInFile("default.project.json", '"name":%s*"[^"]*"', '"name": "' .. name .. '"')
replaceInFile("wally.toml", 'name%s*=%s*"[^"]*"', 'name = "admin/' .. slug .. '"')
replaceInFile("src/shared/constants/GameConfig.luau", 'GameName%s*=%s*"[^"]*"', 'GameName = "' .. name .. '"')

print("Done. Template renamed to: " .. name .. "  (slug: " .. slug .. ")")
