local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local DEFAULT_CONFIG_PATH = "assets/autotile.json"
local DEFAULT_OUTPUT_PATH = "src/shared/constants/AutotileAtlas.luau"

local DEFAULT_LAYOUT = {
	{ "isolated", "n", "e", "ne" },
	{ "s", "ns", "es", "nes" },
	{ "w", "nw", "ew", "new" },
	{ "sw", "nsw", "esw", "nesw" },
}

local MASK_NAMES = {
	[0] = "isolated",
	[1] = "n",
	[2] = "e",
	[3] = "ne",
	[4] = "s",
	[5] = "ns",
	[6] = "es",
	[7] = "nes",
	[8] = "w",
	[9] = "nw",
	[10] = "ew",
	[11] = "new",
	[12] = "sw",
	[13] = "nsw",
	[14] = "esw",
	[15] = "nesw",
}

local NAME_TO_MASK = {
	isolated = 0,
	empty = 0,
	none = 0,
	single = 0,

	n = 1,
	north = 1,
	top = 1,
	up = 1,

	e = 2,
	east = 2,
	right = 2,

	ne = 3,
	en = 3,

	s = 4,
	south = 4,
	bottom = 4,
	down = 4,

	ns = 5,
	sn = 5,
	vertical = 5,

	es = 6,
	se = 6,

	nes = 7,
	nse = 7,
	ens = 7,
	esn = 7,
	sne = 7,
	sen = 7,

	w = 8,
	west = 8,
	left = 8,

	nw = 9,
	wn = 9,

	ew = 10,
	we = 10,
	horizontal = 10,

	new = 11,
	nwe = 11,
	enw = 11,
	ewn = 11,
	wne = 11,
	wen = 11,

	sw = 12,
	ws = 12,

	nsw = 13,
	nws = 13,
	snw = 13,
	swn = 13,
	wns = 13,
	wsn = 13,

	esw = 14,
	ews = 14,
	sew = 14,
	swe = 14,
	wes = 14,
	wse = 14,

	nesw = 15,
	news = 15,
	nsew = 15,
	nswe = 15,
	nwes = 15,
	nwse = 15,
	ensw = 15,
	enws = 15,
	esnw = 15,
	eswn = 15,
	ewns = 15,
	ewsn = 15,
	snew = 15,
	snwe = 15,
	senw = 15,
	sewn = 15,
	swne = 15,
	swen = 15,
	wnes = 15,
	wnse = 15,
	wens = 15,
	wesn = 15,
	wsne = 15,
	wsen = 15,
	full = 15,
	all = 15,
	center = 15,
	middle = 15,
}

local function quote(value)
	return string.format("%q", tostring(value))
end

local function formatNumber(value)
	if math.floor(value) == value then
		return tostring(value)
	end

	local formatted = string.format("%.6f", value):gsub("0+$", ""):gsub("%.$", "")
	return formatted
end

local function normalizeName(name)
	return string.lower(tostring(name)):gsub("[%s_%-%./]", "")
end

local function maskForName(name)
	local normalized = normalizeName(name)
	local direct = NAME_TO_MASK[normalized]

	if direct ~= nil then
		return direct
	end

	if normalized == "" then
		return nil
	end

	local bits = {
		n = 1,
		e = 2,
		s = 4,
		w = 8,
	}

	local mask = 0
	for index = 1, #normalized do
		local char = string.sub(normalized, index, index)
		local bit = bits[char]

		if bit == nil then
			return nil
		end

		if math.floor(mask / bit) % 2 == 0 then
			mask += bit
		end
	end

	return mask
end

local function readPair(value, fallbackX, fallbackY, label)
	if type(value) == "number" then
		return value, value
	end

	if type(value) == "table" then
		local x = value[1] or value.x or value.X or value.width or value.Width
		local y = value[2] or value.y or value.Y or value.height or value.Height or x

		if type(x) ~= "number" or type(y) ~= "number" then
			error(label .. " must be a number, [x, y], or { x, y }")
		end

		return x, y
	end

	return fallbackX, fallbackY
end

local function readNumber(value, fallback, label)
	if value == nil then
		return fallback
	end

	if type(value) ~= "number" then
		error(label .. " must be a number")
	end

	return value
end

local function readMask(value, label)
	if type(value) == "string" then
		local mask = maskForName(value)

		if mask ~= nil then
			return mask
		end
	end

	if type(value) ~= "number" or math.floor(value) ~= value or value < 0 or value > 15 then
		error(label .. " must be an integer from 0 to 15")
	end

	return value
end

local function readRect(value, label)
	if type(value) ~= "table" then
		error(label .. " must be [x, y, width, height] or { x, y, width, height }")
	end

	local x = value[1] or value.x or value.X
	local y = value[2] or value.y or value.Y
	local width = value[3] or value.width or value.Width or value.w or value.W
	local height = value[4] or value.height or value.Height or value.h or value.H

	if type(x) ~= "number" or type(y) ~= "number" or type(width) ~= "number" or type(height) ~= "number" then
		error(label .. " must contain numeric x, y, width, and height")
	end

	return x, y, width, height
end

local function normalizeUvOrigin(value, label)
	local origin = value or "topLeft"

	if type(origin) ~= "string" then
		error(label .. " must be 'topLeft' or 'bottomLeft'")
	end

	origin = origin:gsub("[%s_%-%./]", ""):lower()
	if origin == "topleft" or origin == "top" then
		return "topLeft"
	elseif origin == "bottomleft" or origin == "bottom" then
		return "bottomLeft"
	end

	error(label .. " must be 'topLeft' or 'bottomLeft'")
end

local function getInherited(setConfig, config, key)
	if setConfig[key] ~= nil then
		return setConfig[key]
	end

	return config[key]
end

local function isGridLayout(layout)
	return type(layout[1]) == "table" and layout[1][1] ~= nil
end

local function normalizeLayout(rawLayout, columns)
	if rawLayout == nil then
		return DEFAULT_LAYOUT
	end

	if type(rawLayout) ~= "table" then
		error("Autotile layout must be an array")
	end

	if isGridLayout(rawLayout) then
		return rawLayout
	end

	local resolvedColumns = columns or #rawLayout
	if type(resolvedColumns) ~= "number" or resolvedColumns < 1 then
		error("Flat autotile layouts need columns >= 1")
	end

	local layout = {}
	for index, tile in ipairs(rawLayout) do
		local row = math.floor((index - 1) / resolvedColumns) + 1
		local column = ((index - 1) % resolvedColumns) + 1

		layout[row] = layout[row] or {}
		layout[row][column] = tile
	end

	return layout
end

local function readTileSpec(spec, fallbackIndex)
	if spec == nil or spec == false then
		return nil
	end

	local name = nil
	local mask = nil

	if type(spec) == "string" then
		name = spec
		mask = maskForName(spec)
	elseif type(spec) == "number" then
		mask = readMask(spec, "tile mask")
		name = MASK_NAMES[mask]
	elseif type(spec) == "table" then
		if spec.skip == true then
			return nil
		end

		if spec.mask ~= nil then
			mask = readMask(spec.mask, "tile mask")
		elseif spec.bitmask ~= nil then
			mask = readMask(spec.bitmask, "tile bitmask")
		end

		if spec.name ~= nil then
			name = tostring(spec.name)
		elseif spec.id ~= nil then
			name = tostring(spec.id)
		elseif spec[1] ~= nil then
			name = tostring(spec[1])
		elseif mask ~= nil then
			name = MASK_NAMES[mask]
		end

		if mask == nil and name ~= nil then
			mask = maskForName(name)
		end
	else
		error("Tile entries must be strings, numbers, objects, false, or null")
	end

	if name == nil then
		name = "tile_" .. tostring(fallbackIndex)
	end

	return {
		name = name,
		mask = mask,
	}
end

local function readRegionSpec(
	spec,
	fallbackName,
	fallbackIndex,
	tileWidth,
	tileHeight,
	spacingX,
	spacingY,
	marginX,
	marginY
)
	if spec == nil or spec == false then
		return nil
	end

	if type(spec) ~= "table" then
		error("Region entries must be objects, [x, y, width, height], false, or null")
	end

	if spec.skip == true then
		return nil
	end

	local name = tostring(spec.name or spec.id or fallbackName)
	local mask = nil
	if spec.mask ~= nil then
		mask = readMask(spec.mask, name .. ".mask")
	elseif spec.bitmask ~= nil then
		mask = readMask(spec.bitmask, name .. ".bitmask")
	end

	local x, y, width, height
	local column = nil
	local row = nil

	if spec.rect ~= nil then
		x, y, width, height = readRect(spec.rect, name .. ".rect")
	elseif spec.pixels ~= nil then
		x, y, width, height = readRect(spec.pixels, name .. ".pixels")
	elseif
		(spec[1] ~= nil and spec[2] ~= nil and spec[3] ~= nil and spec[4] ~= nil)
		or spec.x ~= nil
		or spec.y ~= nil
		or spec.width ~= nil
		or spec.height ~= nil
	then
		x, y, width, height = readRect(spec, name)
	else
		local cellValue = spec.cell or spec.origin
		if cellValue == nil then
			error(name .. " needs rect/pixels/[x,y,w,h] or cell/origin")
		end

		local cellX, cellY = readPair(cellValue, 0, 0, name .. ".cell")
		local cellsX, cellsY = readPair(spec.cells or spec.size, 1, 1, name .. ".size")

		column = cellX
		row = cellY
		x = marginX + cellX * (tileWidth + spacingX)
		y = marginY + cellY * (tileHeight + spacingY)
		width = cellsX * tileWidth + math.max(cellsX - 1, 0) * spacingX
		height = cellsY * tileHeight + math.max(cellsY - 1, 0) * spacingY
	end

	if column == nil then
		column = (x - marginX) / (tileWidth + spacingX)
	end
	if row == nil then
		row = (y - marginY) / (tileHeight + spacingY)
	end

	local uvInsetX, uvInsetY = readPair(spec.uvInset, nil, nil, name .. ".uvInset")

	return {
		name = name,
		mask = mask,
		index = fallbackIndex,
		column = column,
		row = row,
		x = x,
		y = y,
		width = width,
		height = height,
		uvInsetX = uvInsetX,
		uvInsetY = uvInsetY,
	}
end

local function sortedKeys(map)
	local keys = {}
	for key in pairs(map) do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		if type(a) == "number" and type(b) == "number" then
			return a < b
		end

		return tostring(a) < tostring(b)
	end)
	return keys
end

local function addLine(lines, indent, text)
	table.insert(lines, string.rep("\t", indent) .. text)
end

local function vectorLiteral(x, y)
	return "Vector2.new(" .. formatNumber(x) .. ", " .. formatNumber(y) .. ")"
end

local function computeUv(record)
	if record.atlasWidth == nil or record.atlasHeight == nil then
		return nil
	end

	local insetX = math.max(0, math.min(record.uvInsetX or 0, record.width * 0.5))
	local insetY = math.max(0, math.min(record.uvInsetY or 0, record.height * 0.5))
	local x0 = record.x + insetX
	local x1 = record.x + record.width - insetX
	local y0 = record.y + insetY
	local y1 = record.y + record.height - insetY
	local u0 = x0 / record.atlasWidth
	local u1 = x1 / record.atlasWidth
	local topV = y0 / record.atlasHeight
	local bottomV = y1 / record.atlasHeight

	if record.uvOrigin == "bottomLeft" then
		topV = 1 - y0 / record.atlasHeight
		bottomV = 1 - y1 / record.atlasHeight
	end

	return {
		min = { math.min(u0, u1), math.min(topV, bottomV) },
		max = { math.max(u0, u1), math.max(topV, bottomV) },
		topLeft = { u0, topV },
		topRight = { u1, topV },
		bottomRight = { u1, bottomV },
		bottomLeft = { u0, bottomV },
	}
end

local function writeUvRecord(lines, indent, record)
	local uv = computeUv(record)
	if uv == nil then
		return
	end

	addLine(lines, indent, "atlasSize = " .. vectorLiteral(record.atlasWidth, record.atlasHeight) .. ",")
	addLine(lines, indent, "uvOrigin = " .. quote(record.uvOrigin or "topLeft") .. ",")
	addLine(lines, indent, "uv = {")
	addLine(lines, indent + 1, "min = " .. vectorLiteral(uv.min[1], uv.min[2]) .. ",")
	addLine(lines, indent + 1, "max = " .. vectorLiteral(uv.max[1], uv.max[2]) .. ",")
	addLine(lines, indent + 1, "topLeft = " .. vectorLiteral(uv.topLeft[1], uv.topLeft[2]) .. ",")
	addLine(lines, indent + 1, "topRight = " .. vectorLiteral(uv.topRight[1], uv.topRight[2]) .. ",")
	addLine(lines, indent + 1, "bottomRight = " .. vectorLiteral(uv.bottomRight[1], uv.bottomRight[2]) .. ",")
	addLine(lines, indent + 1, "bottomLeft = " .. vectorLiteral(uv.bottomLeft[1], uv.bottomLeft[2]) .. ",")
	addLine(lines, indent, "},")
end

local function writeRectRecord(lines, indent, record)
	addLine(lines, indent, "[" .. quote(record.name) .. "] = {")
	addLine(lines, indent + 1, "name = " .. quote(record.name) .. ",")
	addLine(lines, indent + 1, "set = " .. quote(record.set) .. ",")
	addLine(lines, indent + 1, "texture = " .. quote(record.texture or "") .. ",")
	if record.mask ~= nil then
		addLine(lines, indent + 1, "mask = " .. tostring(record.mask) .. ",")
	end
	addLine(lines, indent + 1, "index = " .. tostring(record.index) .. ",")
	addLine(lines, indent + 1, "column = " .. formatNumber(record.column) .. ",")
	addLine(lines, indent + 1, "row = " .. formatNumber(record.row) .. ",")
	addLine(lines, indent + 1, "x = " .. formatNumber(record.x) .. ",")
	addLine(lines, indent + 1, "y = " .. formatNumber(record.y) .. ",")
	addLine(lines, indent + 1, "width = " .. formatNumber(record.width) .. ",")
	addLine(lines, indent + 1, "height = " .. formatNumber(record.height) .. ",")
	addLine(lines, indent + 1, "offset = " .. vectorLiteral(record.x, record.y) .. ",")
	addLine(lines, indent + 1, "size = " .. vectorLiteral(record.width, record.height) .. ",")
	if (record.uvInsetX or 0) ~= 0 or (record.uvInsetY or 0) ~= 0 then
		addLine(lines, indent + 1, "uvInset = " .. vectorLiteral(record.uvInsetX or 0, record.uvInsetY or 0) .. ",")
	end
	writeUvRecord(lines, indent + 1, record)
	addLine(lines, indent, "},")
end

local function writeRectRecordMap(lines, indent, fieldName, records)
	if #records == 0 then
		addLine(lines, indent, fieldName .. " = {},")
		return
	end

	addLine(lines, indent, fieldName .. " = {")

	for _, record in ipairs(records) do
		writeRectRecord(lines, indent + 1, record)
	end

	addLine(lines, indent, "},")
end

local function writeMaskMap(lines, indent, masks)
	local keys = sortedKeys(masks)

	if #keys == 0 then
		addLine(lines, indent, "masks = {},")
		return
	end

	addLine(lines, indent, "masks = {")

	for _, mask in ipairs(keys) do
		addLine(lines, indent + 1, "[" .. tostring(mask) .. "] = " .. quote(masks[mask]) .. ",")
	end

	addLine(lines, indent, "},")
end

local function ensureParentDir(path)
	local normalized = path:gsub("\\", "/")
	local parent = normalized:match("^(.*)/[^/]+$")

	if parent == nil or parent == "" or fs.isDir(parent) then
		return
	end

	local current = ""
	for part in parent:gmatch("[^/]+") do
		current = if current == "" then part else current .. "/" .. part

		if not fs.isDir(current) then
			fs.writeDir(current)
		end
	end
end

local function buildSet(config, setName, setConfig)
	local texture = getInherited(setConfig, config, "texture") or ""
	local tileWidth, tileHeight = readPair(getInherited(setConfig, config, "tileSize"), 16, 16, setName .. ".tileSize")
	local atlasWidth, atlasHeight = readPair(
		getInherited(setConfig, config, "atlasSize") or getInherited(setConfig, config, "imageSize"),
		nil,
		nil,
		setName .. ".atlasSize"
	)
	local uvOrigin = normalizeUvOrigin(getInherited(setConfig, config, "uvOrigin"), setName .. ".uvOrigin")
	local spacingX, spacingY = readPair(getInherited(setConfig, config, "spacing"), 0, 0, setName .. ".spacing")
	local marginX, marginY = readPair(getInherited(setConfig, config, "margin"), 0, 0, setName .. ".margin")
	local uvInsetX, uvInsetY = readPair(getInherited(setConfig, config, "uvInset"), 0, 0, setName .. ".uvInset")
	local originCellX, originCellY = readPair(setConfig.origin, 0, 0, setName .. ".origin")
	local originPixelX, originPixelY = readPair(setConfig.originPixels, nil, nil, setName .. ".originPixels")
	local columns = readNumber(getInherited(setConfig, config, "columns"), nil, setName .. ".columns")
	local rawRegions = setConfig.regions or config.regions
	local rawLayout = setConfig.layout or setConfig.tiles or config.layout or config.tiles
	local layout = nil

	if rawLayout ~= nil or rawRegions == nil then
		layout = normalizeLayout(rawLayout, columns)
	end

	if originPixelX == nil then
		originPixelX = marginX + originCellX * (tileWidth + spacingX)
	end
	if originPixelY == nil then
		originPixelY = marginY + originCellY * (tileHeight + spacingY)
	end

	local records = {}
	local regionRecords = {}
	local names = {}
	local masks = {}
	local order = 0

	if layout ~= nil then
		for rowIndex, row in ipairs(layout) do
			for columnIndex, spec in ipairs(row) do
				order += 1

				local tileSpec = readTileSpec(spec, order - 1)
				if tileSpec ~= nil then
					if names[tileSpec.name] ~= nil then
						error("Duplicate autotile name in set " .. setName .. ": " .. tileSpec.name)
					end

					if tileSpec.mask ~= nil and masks[tileSpec.mask] ~= nil then
						error("Duplicate autotile mask in set " .. setName .. ": " .. tostring(tileSpec.mask))
					end

					local localColumn = columnIndex - 1
					local localRow = rowIndex - 1
					local sourceColumn = originCellX + localColumn
					local sourceRow = originCellY + localRow
					local x = originPixelX + localColumn * (tileWidth + spacingX)
					local y = originPixelY + localRow * (tileHeight + spacingY)

					local record = {
						name = tileSpec.name,
						set = setName,
						texture = texture,
						atlasWidth = atlasWidth,
						atlasHeight = atlasHeight,
						uvOrigin = uvOrigin,
						uvInsetX = uvInsetX,
						uvInsetY = uvInsetY,
						mask = tileSpec.mask,
						index = order - 1,
						column = sourceColumn,
						row = sourceRow,
						x = x,
						y = y,
						width = tileWidth,
						height = tileHeight,
					}

					names[tileSpec.name] = record
					table.insert(records, record)

					if tileSpec.mask ~= nil then
						masks[tileSpec.mask] = tileSpec.name
					end
				end
			end
		end
	end

	if rawRegions ~= nil then
		if type(rawRegions) ~= "table" then
			error(setName .. ".regions must be an object or array")
		end

		local regionOrder = 0
		for _, key in ipairs(sortedKeys(rawRegions)) do
			local spec = rawRegions[key]
			regionOrder += 1
			local fallbackName = if type(key) == "number" then "region_" .. tostring(key) else tostring(key)
			local region = readRegionSpec(
				spec,
				fallbackName,
				regionOrder - 1,
				tileWidth,
				tileHeight,
				spacingX,
				spacingY,
				marginX,
				marginY
			)

			if region ~= nil then
				if names[region.name] ~= nil then
					error("Duplicate autotile region name in set " .. setName .. ": " .. region.name)
				end

				region.set = setName
				region.texture = texture
				region.atlasWidth = atlasWidth
				region.atlasHeight = atlasHeight
				region.uvOrigin = uvOrigin
				region.uvInsetX = region.uvInsetX or uvInsetX
				region.uvInsetY = region.uvInsetY or uvInsetY
				names[region.name] = region
				table.insert(regionRecords, region)

				if region.mask ~= nil then
					if masks[region.mask] ~= nil then
						error("Duplicate autotile mask in set " .. setName .. ": " .. tostring(region.mask))
					end

					masks[region.mask] = region.name
				end
			end
		end
	end

	table.sort(records, function(a, b)
		return a.index < b.index
	end)
	table.sort(regionRecords, function(a, b)
		return a.name < b.name
	end)

	return {
		name = setName,
		texture = texture,
		tileWidth = tileWidth,
		tileHeight = tileHeight,
		atlasWidth = atlasWidth,
		atlasHeight = atlasHeight,
		uvOrigin = uvOrigin,
		spacingX = spacingX,
		spacingY = spacingY,
		marginX = marginX,
		marginY = marginY,
		uvInsetX = uvInsetX,
		uvInsetY = uvInsetY,
		records = records,
		regionRecords = regionRecords,
		masks = masks,
	}
end

local function collectGlobalRegions(sets)
	local globalRecords = {}
	local seenNames = {}

	for _, setData in ipairs(sets) do
		for _, record in ipairs(setData.records) do
			if seenNames[record.name] ~= nil then
				error(
					"Duplicate global autotile region name '"
						.. record.name
						.. "' in sets "
						.. seenNames[record.name]
						.. " and "
						.. setData.name
						.. ". Use unique region names."
				)
			end

			seenNames[record.name] = setData.name
			table.insert(globalRecords, record)
		end

		for _, record in ipairs(setData.regionRecords) do
			if seenNames[record.name] ~= nil then
				error(
					"Duplicate global autotile region name '"
						.. record.name
						.. "' in sets "
						.. seenNames[record.name]
						.. " and "
						.. setData.name
						.. ". Use unique region names."
				)
			end

			seenNames[record.name] = setData.name
			table.insert(globalRecords, record)
		end
	end

	table.sort(globalRecords, function(a, b)
		return a.name < b.name
	end)

	return globalRecords
end

local function writeAtlas(configPath, outputPath, config, sets)
	local rootTexture = config.texture or ""
	local rootTileWidth, rootTileHeight = readPair(config.tileSize, 16, 16, "tileSize")
	local globalRegions = collectGlobalRegions(sets)
	local lines = {}

	addLine(lines, 0, "--!strict")
	addLine(lines, 0, "-- Generated by scripts/build_autotile.luau from " .. configPath .. ".")
	addLine(lines, 0, "-- Edit the JSON source instead of this file.")
	addLine(lines, 0, "")
	addLine(lines, 0, "local AutotileAtlas = {")
	addLine(lines, 1, "texture = " .. quote(rootTexture) .. ",")
	addLine(lines, 1, "tileSize = " .. vectorLiteral(rootTileWidth, rootTileHeight) .. ",")
	writeRectRecordMap(lines, 1, "regions", globalRegions)
	addLine(lines, 1, "sets = {")

	table.sort(sets, function(a, b)
		return a.name < b.name
	end)

	for _, setData in ipairs(sets) do
		addLine(lines, 2, "[" .. quote(setData.name) .. "] = {")
		addLine(lines, 3, "texture = " .. quote(setData.texture) .. ",")
		addLine(lines, 3, "tileSize = " .. vectorLiteral(setData.tileWidth, setData.tileHeight) .. ",")
		if setData.atlasWidth ~= nil and setData.atlasHeight ~= nil then
			addLine(lines, 3, "atlasSize = " .. vectorLiteral(setData.atlasWidth, setData.atlasHeight) .. ",")
		end
		addLine(lines, 3, "uvOrigin = " .. quote(setData.uvOrigin or "topLeft") .. ",")
		addLine(lines, 3, "spacing = " .. vectorLiteral(setData.spacingX, setData.spacingY) .. ",")
		addLine(lines, 3, "margin = " .. vectorLiteral(setData.marginX, setData.marginY) .. ",")
		if setData.uvInsetX ~= 0 or setData.uvInsetY ~= 0 then
			addLine(lines, 3, "uvInset = " .. vectorLiteral(setData.uvInsetX, setData.uvInsetY) .. ",")
		end
		writeRectRecordMap(lines, 3, "tiles", setData.records)
		writeRectRecordMap(lines, 3, "regions", setData.regionRecords)
		writeMaskMap(lines, 3, setData.masks)
		addLine(lines, 2, "},")
	end

	addLine(lines, 1, "},")
	addLine(lines, 0, "}")
	addLine(lines, 0, "")
	addLine(lines, 0, "return AutotileAtlas")

	ensureParentDir(outputPath)
	fs.writeFile(outputPath, table.concat(lines, "\n") .. "\n")
end

local args = process.args
local configPath = args[1] or DEFAULT_CONFIG_PATH
local outputPath = args[2]

if not fs.isFile(configPath) then
	if configPath == DEFAULT_CONFIG_PATH then
		print("Skipping autotile atlas build: '" .. DEFAULT_CONFIG_PATH .. "' not found.")
		return
	end

	error("Autotile config not found: " .. configPath)
end

local config = serde.decode("json", fs.readFile(configPath))
outputPath = outputPath or config.output or DEFAULT_OUTPUT_PATH

local rawSets = config.sets or {
	default = config,
}

local sets = {}
for key, setConfig in pairs(rawSets) do
	if type(setConfig) ~= "table" then
		error("Autotile set '" .. tostring(key) .. "' must be an object")
	end

	local setName = tostring(setConfig.name or key)
	table.insert(sets, buildSet(config, setName, setConfig))
end

writeAtlas(configPath, outputPath, config, sets)

print("Autotile atlas generated: " .. outputPath)
