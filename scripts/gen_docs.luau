local fs = require("@lune/fs")
local stdio = require("@lune/stdio")

local SOURCE_DIRS = { "src/client", "src/server", "src/shared" }
local OUTPUT_DIR = "docs"

local homeContent =
	"# 🏠 Project Wiki Home\n\nWelcome to the game documentation. Select a category below to explore the API.\n\n"
local categories = {
	client = {},
	server = {},
	shared = {},
}

local function ensure_dir(path: string)
	if not fs.isDir(path) then
		fs.writeDir(path)
	end
end

local function parse_and_save(sourcePath: string, fileName: string, category: string)
	local content = fs.readFile(sourcePath)
	local fileHasData = false

	-- Clean up filename for the title and the output file
	local cleanName = fileName:gsub("%.client", ""):gsub("%.server", ""):gsub("%.luau", ""):gsub("%.lua", "")
	local wikiFileName = category:sub(1, 1):upper() .. category:sub(2) .. "-" .. cleanName

	local mdContent = `# 📄 {wikiFileName}\n\n`
	mdContent ..= `> **Source Path:** \`{sourcePath}\`\n\n---\n\n`

	local currentBlock = nil

	for line in content:gmatch("([^\r\n]*)\r?\n?") do
		local cleanLine = line:gsub("^%s%s", "")

		if cleanLine:find("%-%-%[%[") then
			currentBlock = { type = nil, name = nil, lines = {} }
		elseif cleanLine:find("%]%]") and currentBlock then
			if currentBlock.type and currentBlock.name then
				fileHasData = true
				local description = table.concat(currentBlock.lines, "\n")

				if currentBlock.type == "class" then
					mdContent ..= `# 🏷 Class: {currentBlock.name}\n\n{description}\n\n`
				else
					mdContent ..= `## 🔧 Function: \`{currentBlock.name}\`\n\n{description}\n\n---\n`
				end
			end
			currentBlock = nil
		elseif currentBlock then
			local class = cleanLine:match("@class%s+([%w_]+)")
			local func = cleanLine:match("@function%s+([%w_%.%:]+)")

			if class then
				currentBlock.type = "class"
				currentBlock.name = class
			elseif func then
				currentBlock.type = "function"
				currentBlock.name = func
			else
				local formattedLine = cleanLine:gsub("Dependencies:", "### 📦 Dependencies")
				formattedLine = formattedLine:gsub("Usage:", "### 💡 Usage")
				formattedLine = formattedLine:gsub("@(%w+)", "**@%1**")
				table.insert(currentBlock.lines, formattedLine)
			end
		end
	end

	if fileHasData then
		-- Add to our home page index
		table.insert(categories[category], { name = cleanName, file = wikiFileName })

		fs.writeFile(`{OUTPUT_DIR}/{wikiFileName}.md`, mdContent)
		return true
	end
	return false
end

-- Execution
print(stdio.color("purple") .. "🚀 Generating Wiki Files & Home Page..." .. stdio.color("reset"))

ensure_dir(OUTPUT_DIR)

for _, dir in SOURCE_DIRS do
	local category = dir:match("src/(.*)") or "other"
	for _, item in fs.readDir(dir) do
		local fullPath = `{dir}/{item}`
		if not fs.isDir(fullPath) and (item:match("%.luau$") or item:match("%.lua$")) then
			parse_and_save(fullPath, item, category)
		end
	end
end

-- Generate Home.md content
for catName, files in pairs(categories) do
	if #files > 0 then
		homeContent ..= `### 📂 {catName:sub(1, 1):upper() .. catName:sub(2)}\n`
		for _, fileInfo in ipairs(files) do
			homeContent ..= `- [[{catName:upper()}: {fileInfo.name}|{fileInfo.file}]]\n`
		end
		homeContent ..= "\n"
	end
end

fs.writeFile(`{OUTPUT_DIR}/Home.md`, homeContent)

print(stdio.color("green") .. "✅ Done! Home.md and all pages are in /docs" .. stdio.color("reset"))
