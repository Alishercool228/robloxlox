--!strict

export type NeighborSet = {
	north: boolean?,
	east: boolean?,
	south: boolean?,
	west: boolean?,
	n: boolean?,
	e: boolean?,
	s: boolean?,
	w: boolean?,
	top: boolean?,
	right: boolean?,
	bottom: boolean?,
	left: boolean?,
	up: boolean?,
	down: boolean?,
}

export type Grid = { [number]: { [number]: any } }
export type MatchPredicate = (
	center: any,
	neighbor: any,
	x: number,
	y: number,
	neighborX: number,
	neighborY: number
) -> boolean

export type UVRect = {
	min: Vector2,
	max: Vector2,
	topLeft: Vector2,
	topRight: Vector2,
	bottomRight: Vector2,
	bottomLeft: Vector2,
}

export type TileRect = {
	name: string,
	set: string?,
	texture: string?,
	atlasSize: Vector2?,
	uvOrigin: string?,
	uv: UVRect?,
	mask: number?,
	index: number?,
	column: number,
	row: number,
	x: number,
	y: number,
	width: number,
	height: number,
	offset: Vector2,
	size: Vector2,
	uvInset: Vector2?,
}

export type AtlasSet = {
	texture: string?,
	tileSize: Vector2,
	atlasSize: Vector2?,
	uvOrigin: string?,
	tiles: { [string]: TileRect },
	regions: { [string]: TileRect }?,
	masks: { [number]: string },
}

export type Atlas = {
	texture: string?,
	tileSize: Vector2?,
	regions: { [string]: TileRect }?,
	sets: { [string]: AtlasSet },
}

type ImageObject = ImageLabel | ImageButton
type EditableMeshLike = any

local NORTH = 1
local EAST = 2
local SOUTH = 4
local WEST = 8

local DEFAULT_MASK_NAMES: { [number]: string } = {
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

local DEFAULT_TRIANGLE_CORNERS = { "topLeft", "topRight", "bottomRight" }
local DEFAULT_QUAD_CORNERS = { "topLeft", "topRight", "bottomRight", "bottomLeft" }

local DIRECTION_BITS: { [string]: number } = {
	n = NORTH,
	north = NORTH,
	top = NORTH,
	up = NORTH,

	e = EAST,
	east = EAST,
	right = EAST,

	s = SOUTH,
	south = SOUTH,
	bottom = SOUTH,
	down = SOUTH,

	w = WEST,
	west = WEST,
	left = WEST,
}

local NAME_TO_MASK: { [string]: number } = {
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

local Autotile = {}

Autotile.Mask = table.freeze({
	North = NORTH,
	East = EAST,
	South = SOUTH,
	West = WEST,
})

Autotile.DefaultMaskNames = table.freeze(table.clone(DEFAULT_MASK_NAMES))

local function hasBit(mask: number, bit: number): boolean
	return math.floor(mask / bit) % 2 == 1
end

local function normalizeMask(mask: number): number
	if mask < 0 or mask > 15 or math.floor(mask) ~= mask then
		error(`Autotile mask must be an integer from 0 to 15, got {mask}`)
	end

	return mask
end

local function normalizeName(name: string): string
	local normalized = string.lower(name):gsub("[%s_%-%./]", "")
	return normalized
end

local function normalizeUVOrigin(origin: string?): string
	local normalized = normalizeName(origin or "topLeft")

	if normalized == "topleft" or normalized == "top" then
		return "topLeft"
	elseif normalized == "bottomleft" or normalized == "bottom" then
		return "bottomLeft"
	end

	error(`Unknown autotile UV origin "{origin}"`)
end

local function normalizeDirection(direction: string): number
	local bit = DIRECTION_BITS[normalizeName(direction)]
	if bit == nil then
		error(`Unknown autotile direction "{direction}"`)
	end

	return bit
end

function Autotile.mask(neighbors: NeighborSet): number
	local result = 0

	if neighbors.north == true or neighbors.n == true or neighbors.top == true or neighbors.up == true then
		result += NORTH
	end

	if neighbors.east == true or neighbors.e == true or neighbors.right == true then
		result += EAST
	end

	if neighbors.south == true or neighbors.s == true or neighbors.bottom == true or neighbors.down == true then
		result += SOUTH
	end

	if neighbors.west == true or neighbors.w == true or neighbors.left == true then
		result += WEST
	end

	return result
end

function Autotile.maskFromGrid(grid: Grid, x: number, y: number, matches: MatchPredicate?): number
	local row = grid[y]
	if row == nil then
		return 0
	end

	local center = row[x]
	if center == nil or center == false then
		return 0
	end

	local function isMatch(neighborX: number, neighborY: number): boolean
		local neighborRow = grid[neighborY]
		local neighbor = if neighborRow ~= nil then neighborRow[neighborX] else nil

		if matches ~= nil then
			return matches(center, neighbor, x, y, neighborX, neighborY)
		end

		return neighbor == center
	end

	return Autotile.mask({
		north = isMatch(x, y - 1),
		east = isMatch(x + 1, y),
		south = isMatch(x, y + 1),
		west = isMatch(x - 1, y),
	})
end

function Autotile.has(mask: number, direction: string): boolean
	return hasBit(normalizeMask(mask), normalizeDirection(direction))
end

function Autotile.nameForMask(mask: number): string
	return DEFAULT_MASK_NAMES[normalizeMask(mask)]
end

function Autotile.maskForName(name: string): number?
	local normalized = normalizeName(name)
	local direct = NAME_TO_MASK[normalized]

	if direct ~= nil then
		return direct
	end

	if normalized == "" then
		return nil
	end

	local result = 0
	for index = 1, #normalized do
		local char = string.sub(normalized, index, index)
		local bit = DIRECTION_BITS[char]

		if bit == nil then
			return nil
		end

		if not hasBit(result, bit) then
			result += bit
		end
	end

	return result
end

function Autotile.rectFromCell(
	column: number,
	row: number,
	tileSize: Vector2,
	spacing: Vector2?,
	margin: Vector2?
): TileRect
	local resolvedSpacing = spacing or Vector2.new(0, 0)
	local resolvedMargin = margin or Vector2.new(0, 0)
	local x = resolvedMargin.X + column * (tileSize.X + resolvedSpacing.X)
	local y = resolvedMargin.Y + row * (tileSize.Y + resolvedSpacing.Y)

	return {
		name = "",
		column = column,
		row = row,
		x = x,
		y = y,
		width = tileSize.X,
		height = tileSize.Y,
		offset = Vector2.new(x, y),
		size = tileSize,
	}
end

function Autotile.uvFromRect(rect: TileRect, atlasSize: Vector2?, uvOrigin: string?): UVRect?
	local resolvedAtlasSize = atlasSize or rect.atlasSize
	if resolvedAtlasSize == nil then
		return nil
	end

	local atlasWidth = resolvedAtlasSize.X
	local atlasHeight = resolvedAtlasSize.Y
	if atlasWidth <= 0 or atlasHeight <= 0 then
		error("Autotile atlasSize must be greater than zero")
	end

	local uvInset = rect.uvInset or Vector2.zero
	local insetX = math.max(0, math.min(uvInset.X, rect.width * 0.5))
	local insetY = math.max(0, math.min(uvInset.Y, rect.height * 0.5))
	local x0 = rect.x + insetX
	local x1 = rect.x + rect.width - insetX
	local y0 = rect.y + insetY
	local y1 = rect.y + rect.height - insetY
	local u0 = x0 / atlasWidth
	local u1 = x1 / atlasWidth
	local topV = y0 / atlasHeight
	local bottomV = y1 / atlasHeight

	if normalizeUVOrigin(uvOrigin or rect.uvOrigin) == "bottomLeft" then
		topV = 1 - y0 / atlasHeight
		bottomV = 1 - y1 / atlasHeight
	end

	return {
		min = Vector2.new(math.min(u0, u1), math.min(topV, bottomV)),
		max = Vector2.new(math.max(u0, u1), math.max(topV, bottomV)),
		topLeft = Vector2.new(u0, topV),
		topRight = Vector2.new(u1, topV),
		bottomRight = Vector2.new(u1, bottomV),
		bottomLeft = Vector2.new(u0, bottomV),
	}
end

function Autotile.getUV(rect: TileRect, atlasSize: Vector2?, uvOrigin: string?): UVRect?
	if rect.uv ~= nil and atlasSize == nil and uvOrigin == nil and rect.uvInset == nil then
		return rect.uv
	end

	return Autotile.uvFromRect(rect, atlasSize, uvOrigin)
end

function Autotile.getCornerUV(rect: TileRect, cornerName: string, atlasSize: Vector2?, uvOrigin: string?): Vector2?
	local uv = Autotile.getUV(rect, atlasSize, uvOrigin)
	if uv == nil then
		return nil
	end

	if cornerName == "topLeft" then
		return uv.topLeft
	elseif cornerName == "topRight" then
		return uv.topRight
	elseif cornerName == "bottomRight" then
		return uv.bottomRight
	elseif cornerName == "bottomLeft" then
		return uv.bottomLeft
	elseif cornerName == "min" then
		return uv.min
	elseif cornerName == "max" then
		return uv.max
	end

	error(`Unknown autotile UV corner "{cornerName}"`)
end

function Autotile.getSet(atlas: Atlas, setName: string?): AtlasSet?
	if setName ~= nil then
		return atlas.sets[setName]
	end

	local selected: AtlasSet? = nil
	for _, atlasSet in pairs(atlas.sets) do
		if selected ~= nil then
			error("Autotile atlas has multiple sets; pass a set name explicitly")
		end

		selected = atlasSet
	end

	return selected
end

function Autotile.getTileForMask(atlasSet: AtlasSet, mask: number): TileRect?
	local resolvedMask = normalizeMask(mask)
	local tileName = atlasSet.masks[resolvedMask] or DEFAULT_MASK_NAMES[resolvedMask]

	local tile = atlasSet.tiles[tileName]
	if tile ~= nil then
		return tile
	end

	local regions = atlasSet.regions
	if regions ~= nil then
		return regions[tileName]
	end

	return nil
end

function Autotile.getTile(atlas: Atlas, setName: string, mask: number): TileRect?
	local atlasSet = Autotile.getSet(atlas, setName)
	if atlasSet == nil then
		return nil
	end

	return Autotile.getTileForMask(atlasSet, mask)
end

function Autotile.getRegionFromSet(atlasSet: AtlasSet, regionName: string): TileRect?
	local regions = atlasSet.regions
	if regions ~= nil then
		return regions[regionName]
	end

	return atlasSet.tiles[regionName]
end

function Autotile.getGlobalRegion(atlas: Atlas, regionName: string): TileRect?
	local regions = atlas.regions
	if regions == nil then
		return nil
	end

	return regions[regionName]
end

function Autotile.getRegion(atlas: Atlas, setNameOrRegionName: string, regionName: string?): TileRect?
	if regionName == nil then
		return Autotile.getGlobalRegion(atlas, setNameOrRegionName)
	end

	local setName = setNameOrRegionName
	local atlasSet = Autotile.getSet(atlas, setName)
	if atlasSet == nil then
		return nil
	end

	return Autotile.getRegionFromSet(atlasSet, regionName)
end

function Autotile.addRegionUVs(
	editableMesh: EditableMeshLike,
	rect: TileRect,
	atlasSize: Vector2?,
	uvOrigin: string?
): { [string]: number }?
	local uv = Autotile.getUV(rect, atlasSize, uvOrigin)
	if uv == nil then
		return nil
	end

	return {
		topLeft = editableMesh:AddUV(uv.topLeft),
		topRight = editableMesh:AddUV(uv.topRight),
		bottomRight = editableMesh:AddUV(uv.bottomRight),
		bottomLeft = editableMesh:AddUV(uv.bottomLeft),
	}
end

function Autotile.applyUVsToFace(
	editableMesh: EditableMeshLike,
	faceId: number,
	vertexIds: { number },
	uvIds: { [string]: number },
	cornerOrder: { string }?
)
	local resolvedCornerOrder = cornerOrder
	if resolvedCornerOrder == nil then
		resolvedCornerOrder = if #vertexIds == 3 then DEFAULT_TRIANGLE_CORNERS else DEFAULT_QUAD_CORNERS
	end

	if #vertexIds ~= #resolvedCornerOrder then
		error("Autotile vertexIds and cornerOrder must have the same length")
	end

	for index, vertexId in ipairs(vertexIds) do
		local cornerName = resolvedCornerOrder[index]
		local uvId = uvIds[cornerName]

		if uvId == nil then
			error(`Unknown autotile UV corner "{cornerName}"`)
		end

		editableMesh:SetVertexFaceUV(vertexId, faceId, uvId)
	end
end

function Autotile.applyRectToFace(
	editableMesh: EditableMeshLike,
	rect: TileRect,
	faceId: number,
	vertexIds: { number },
	cornerOrder: { string }?,
	atlasSize: Vector2?,
	uvOrigin: string?
): boolean
	local uvIds = Autotile.addRegionUVs(editableMesh, rect, atlasSize, uvOrigin)
	if uvIds == nil then
		return false
	end

	Autotile.applyUVsToFace(editableMesh, faceId, vertexIds, uvIds, cornerOrder)
	return true
end

function Autotile.applyRegionToFace(
	editableMesh: EditableMeshLike,
	atlas: Atlas,
	regionName: string,
	faceId: number,
	vertexIds: { number },
	cornerOrder: { string }?,
	setName: string?
): boolean
	local region = if setName ~= nil
		then Autotile.getRegion(atlas, setName, regionName)
		else Autotile.getRegion(atlas, regionName)
	if region == nil then
		return false
	end

	return Autotile.applyRectToFace(editableMesh, region, faceId, vertexIds, cornerOrder)
end

function Autotile.applyImageRect(image: ImageObject, tile: TileRect, texture: string?)
	image.ImageRectOffset = tile.offset
	image.ImageRectSize = tile.size

	local resolvedTexture = texture or tile.texture
	if resolvedTexture ~= nil and resolvedTexture ~= "" then
		image.Image = resolvedTexture
	end
end

function Autotile.applyRegion(image: ImageObject, atlas: Atlas, regionName: string, setName: string?): boolean
	local region = if setName ~= nil
		then Autotile.getRegion(atlas, setName, regionName)
		else Autotile.getRegion(atlas, regionName)
	if region == nil then
		return false
	end

	Autotile.applyImageRect(image, region)
	return true
end

return table.freeze(Autotile)
