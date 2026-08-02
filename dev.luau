local process = require("@lune/process")
local fs = require("@lune/fs")
local task = require("@lune/task")

-- ANSI Colors
local GREEN = "\27[32m"
local YELLOW = "\27[33m"
local RED = "\27[31m"
local CYAN = "\27[36m"
local RESET = "\27[0m"
local BOLD = "\27[1m"

local REQUIRED_DIST_DIRS = {
	"dist/client",
	"dist/server",
	"dist/shared",
}

local POLL_INTERVAL = 2

local function ensureRequiredDistDirs()
	for _, path in REQUIRED_DIST_DIRS do
		if not fs.isDir(path) then
			error("Required build output missing: " .. path)
		end
	end
end

local function run(label, executable, args)
	local res = process.exec(executable, args)
	if #res.stdout > 0 then
		print(res.stdout)
	end
	if res.code ~= 0 then
		if #res.stderr > 0 then
			print(RED .. "[" .. label .. "] " .. res.stderr .. RESET)
		else
			print(RED .. "[" .. label .. "] exit " .. res.code .. RESET)
		end
		return false
	end
	return true
end

local function runQuiet(label, executable, args)
	local res = process.exec(executable, args)
	if res.code ~= 0 then
		if #res.stderr > 0 then
			print(RED .. "[" .. label .. "] " .. res.stderr .. RESET)
		else
			print(RED .. "[" .. label .. "] exit " .. res.code .. RESET)
		end
		return false
	end
	return true
end

local function getMtime(path)
	if not fs.isFile(path) and not fs.isDir(path) then
		return nil
	end
	local ok, meta = pcall(fs.metadata, path)
	if not ok or not meta or meta.modifiedAt == nil then
		return nil
	end
	return tostring(meta.modifiedAt)
end

local function collectSrcSignature()
	local files = {}
	local function walk(dir)
		if not fs.isDir(dir) then
			return
		end
		for _, entry in fs.readDir(dir) do
			local p = dir .. "/" .. entry
			if fs.isDir(p) then
				walk(p)
			else
				table.insert(files, p)
			end
		end
	end
	walk("src")
	table.sort(files)
	return table.concat(files, "\n")
end

local function collectScreensSignature()
	local dir = "src/client/ui/screens"
	local files = {}
	if fs.isDir(dir) then
		for _, entry in fs.readDir(dir) do
			table.insert(files, entry)
		end
	end
	table.sort(files)
	return table.concat(files, "\n")
end

local function regenBaseProject()
	return runQuiet("convert", "lune", { "run", "scripts/convert.luau" })
end

local function regenSourcemap()
	return runQuiet("sourcemap", "rojo", { "sourcemap", "base.project.json", "--output", "sourcemap.json" })
end

print(CYAN .. "Preparing dist..." .. RESET)

if fs.isDir("dist") then
	fs.removeDir("dist")
end
fs.writeDir("dist")

print(CYAN .. "Slicing assets..." .. RESET)

print(YELLOW .. "> Running build_static.luau" .. RESET)
run("build_static", "lune", { "run", "scripts/build_static.luau" })

print(YELLOW .. "> Running build_templates.luau" .. RESET)
run("build_templates", "lune", { "run", "scripts/build_templates.luau" })

print(YELLOW .. "> Running build_lighting.luau" .. RESET)
run("build_lighting", "lune", { "run", "scripts/build_lighting.luau" })

print(YELLOW .. "> Running build_autotile.luau" .. RESET)
run("build_autotile", "lune", { "run", "scripts/build_autotile.luau" })

if fs.isFile("network.zap") then
	print(YELLOW .. "> Generating network (zap)" .. RESET)
	runQuiet("zap", "zap", { "network.zap" })
end

print(YELLOW .. "> Scaffolding stories (gen_stories)" .. RESET)
run("gen_stories", "lune", { "run", "scripts/gen_stories.luau" })

print(CYAN .. "Generating base.project.json + sourcemap..." .. RESET)
regenBaseProject()
regenSourcemap()

print(YELLOW .. "> Running initial darklua build" .. RESET)
if not run("darklua initial", "darklua", { "process", "src", "dist" }) then
	error("Initial darklua build failed.")
end

ensureRequiredDistDirs()

-- darklua --watch picks up content changes in src/ automatically
task.spawn(function()
	local res = process.exec("darklua", { "process", "src", "dist", "--watch" })
	if res.code ~= 0 then
		print(RED .. "[darklua watch] " .. res.stderr .. RESET)
	end
end)

-- Background watcher: rebuilds assets, base.project.json and sourcemap on save.
-- Silent on success; only errors surface in the console.
task.spawn(function()
	local assetWatches = {
		{ path = "assets/static.rbxm", script = "scripts/build_static.luau", label = "static" },
		{ path = "assets/templates.rbxm", script = "scripts/build_templates.luau", label = "templates" },
		{ path = "assets/lighting.rbxm", script = "scripts/build_lighting.luau", label = "lighting" },
		{ path = "assets/autotile.json", script = "scripts/build_autotile.luau", label = "autotile" },
	}

	local mtimes = {}
	for _, w in assetWatches do
		mtimes[w.path] = getMtime(w.path)
	end
	local lastProjectMtime = getMtime("default.project.json")
	local lastZapMtime = getMtime("network.zap")
	local lastSrcSig = collectSrcSignature()
	local lastScreensSig = collectScreensSignature()

	while true do
		task.wait(POLL_INTERVAL)
		local needSourcemap = false

		for _, w in assetWatches do
			local current = getMtime(w.path)
			if current ~= nil and current ~= mtimes[w.path] then
				runQuiet("rebuild " .. w.label, "lune", { "run", w.script })
				mtimes[w.path] = current
			end
		end

		-- Regenerate the typed Network modules when the Zap schema changes.
		-- darklua --watch then re-emits them into dist/ automatically.
		local zmt = getMtime("network.zap")
		if zmt ~= nil and zmt ~= lastZapMtime then
			runQuiet("zap", "zap", { "network.zap" })
			needSourcemap = true
			lastZapMtime = zmt
		end

		local pmt = getMtime("default.project.json")
		if pmt ~= nil and pmt ~= lastProjectMtime then
			runQuiet("convert", "lune", { "run", "scripts/convert.luau" })
			needSourcemap = true
			lastProjectMtime = pmt
		end

		-- New/removed screen → scaffold any missing stories (idempotent).
		local screensSig = collectScreensSignature()
		if screensSig ~= lastScreensSig then
			runQuiet("gen_stories", "lune", { "run", "scripts/gen_stories.luau" })
			lastScreensSig = screensSig
		end

		local sig = collectSrcSignature()
		if sig ~= lastSrcSig then
			needSourcemap = true
			lastSrcSig = sig
		end

		if needSourcemap then
			runQuiet("sourcemap", "rojo", { "sourcemap", "base.project.json", "--output", "sourcemap.json" })
		end
	end
end)

print(GREEN .. BOLD .. "Assets ready!\n" .. RESET)
print(CYAN .. "Running Rojo..." .. RESET)

process.exec("rojo", { "serve" }, {
	stdio = "inherit",
})
