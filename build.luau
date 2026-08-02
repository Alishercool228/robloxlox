local process = require("@lune/process")
local fs = require("@lune/fs")

local REQUIRED_DIST_DIRS = {
	"dist/client",
	"dist/server",
	"dist/shared",
}

local function runStep(label, executable, args)
	print("> " .. label)

	local result = process.exec(executable, args)

	if #result.stdout > 0 then
		print(result.stdout)
	end

	if result.code ~= 0 then
		if #result.stderr > 0 then
			print(result.stderr)
		end

		error(label .. " failed with exit code " .. result.code)
	end
end

local function ensureRequiredDistDirs()
	for _, path in REQUIRED_DIST_DIRS do
		if not fs.isDir(path) then
			error("Required build output missing: " .. path)
		end
	end
end

print("--- Starting Build ---")

if fs.isDir("dist") then
	print("Cleaning up old 'dist' folder...")
	fs.removeDir("dist")
end

fs.writeDir("dist")
print("Created fresh 'dist' directory.")

runStep("Running build_static.luau", "lune", { "run", "scripts/build_static.luau" })
runStep("Running build_templates.luau", "lune", { "run", "scripts/build_templates.luau" })
runStep("Running build_lighting.luau", "lune", { "run", "scripts/build_lighting.luau" })
runStep("Running build_autotile.luau", "lune", { "run", "scripts/build_autotile.luau" })

if fs.isFile("network.zap") then
	runStep("Generating network (zap)", "zap", { "network.zap" })
end

runStep("Running convert.luau", "lune", { "run", "scripts/convert.luau" })
runStep("Generating sourcemap", "rojo", { "sourcemap", "base.project.json", "--output", "sourcemap.json" })
runStep("Processing src into dist with darklua", "darklua", { "process", "src", "dist" })

ensureRequiredDistDirs()

if fs.isDir("bin") then
	print("Cleaning up old 'bin' folder...")
	fs.removeDir("bin")
end

fs.writeDir("bin")
print("Created fresh 'bin' directory.")

runStep("Building Game.rbxl", "rojo", {
	"build",
	"default.project.json",
	"--output",
	"bin/Game.rbxl",
})

print("Build complete. File saved to: bin/Game.rbxl")
