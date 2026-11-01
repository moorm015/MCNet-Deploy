-- MCNet Rail physical infrastructure definition
-- Version 0.10.0
--
-- Authoritative physical/topological description of the railway as currently
-- surveyed in-world.
--
-- IMPORTANT:
--   * This is NOT the passenger Tube-map definition.
--   * This file does NOT read redstone or move trains.
--   * This file deliberately does NOT invent detector/hold-track coordinates.
--     Those will be added only after the physical track positions are surveyed.
--
-- Minecraft coordinate convention used by this file:
--   X increases east
--   X decreases west
--   Y decreases north
--   Y increases south
--   Z is elevation
--
-- Direction convention:
--   Circle A = clockwise from JCT-01:
--       JCT-01 -> JCT-02 -> Laboratories -> Atoll -> Bee -> Base -> JCT-01
--   Circle B = the reverse direction.
--
--   On branches:
--       A = away from the parent junction
--       B = toward the parent junction
--
-- This module is written for the old ComputerCraft / Lua 5.1 environment.

local module = {}

local VERSION = "0.10.0"

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

local function deepCopy(value, seen)
    if type(value) ~= "table" then
        return value
    end

    seen = seen or {}

    if seen[value] then
        return seen[value]
    end

    local result = {}
    seen[value] = result

    for key, item in pairs(value) do
        result[deepCopy(key, seen)] =
            deepCopy(item, seen)
    end

    return result
end

local function cleanIdentifier(value)
    value =
        string.upper(
            tostring(value or "")
        )

    value =
        string.gsub(
            value,
            "%s+",
            "_"
        )

    value =
        string.gsub(
            value,
            "[^A-Z0-9_%-]",
            ""
        )

    return value
end

local function coord(x, y, z)
    return {
        x = x,
        y = y,
        z = z
    }
end

local function planarDistance(a, b)
    if type(a) ~= "table"
        or type(b) ~= "table"
        or tonumber(a.x) == nil
        or tonumber(a.y) == nil
        or tonumber(b.x) == nil
        or tonumber(b.y) == nil then

        return nil
    end

    return math.abs(a.x - b.x)
        + math.abs(a.y - b.y)
end

local function append(result, value)
    result[#result + 1] = value
end

-- ---------------------------------------------------------------------------
-- Nodes
--
-- Nodes are significant physical points in the railway:
--   STATION   = passenger station reference point
--   JUNCTION  = roundabout/junction reference point
--   WAYPOINT  = corner/grade-change/topology reference point
--   ENDPOINT  = surveyed line end, not necessarily a passenger station
--   DEPOT     = depot reference point; coordinates may be TBC
--
-- Station coordinates are reference points supplied from the world survey.
-- They are NOT yet detector coordinates.
-- ---------------------------------------------------------------------------

local nodes = {
    ["JCT-01"] = {
        id = "JCT-01",
        type = "JUNCTION",
        name = "Junction 1",
        coordinate = coord(-376, -1092, 53),
        roundabout = true,
        notes = "Top-right corner of the main Circle. Spa branch leaves north."
    },

    ["JCT-02"] = {
        id = "JCT-02",
        type = "JUNCTION",
        name = "Junction 2",
        coordinate = coord(-376, -891, 53),
        roundabout = true,
        notes = "Right/east side of the Circle. Eastern branch leaves east."
    },

    ["JCT-03"] = {
        id = "JCT-03",
        type = "JUNCTION",
        name = "Junction 3",
        coordinate = coord(17, -891, 53),
        roundabout = true,
        notes = "On the Eastern branch. Depot branch leaves north."
    },

    ["STA-SPA"] = {
        id = "STA-SPA",
        type = "STATION",
        name = "Spa Station",
        shortName = "Spa",
        coordinate = coord(-376, -1494, 53),
        public = true
    },

    ["STA-HALF"] = {
        id = "STA-HALF",
        type = "STATION",
        name = "Half Wall",
        shortName = "Half Wall",
        coordinate = coord(-348, -891, 53),
        public = true
    },

    ["STA-EAST"] = {
        id = "STA-EAST",
        type = "STATION",
        name = "Eastern Village",
        shortName = "Eastern",
        coordinate = coord(260, -891, 53),
        public = true
    },

    ["STA-BASE"] = {
        id = "STA-BASE",
        type = "STATION",
        name = "Main Base Station",
        shortName = "Main Base",
        coordinate = coord(-678, -1065, 44),
        public = true,
        notes = "Main-base passenger station on the north side of the Circle."
    },

    ["STA-BEE"] = {
        id = "STA-BEE",
        type = "STATION",
        name = "Bee Station",
        shortName = "Bee",
        coordinate = coord(-928, -1065, 44),
        public = true
    },

    ["STA-ATOLL"] = {
        id = "STA-ATOLL",
        type = "STATION",
        name = "Island Atoll",
        shortName = "Atoll",
        coordinate = coord(-1479, -799, 44),
        public = true
    },

    ["STA-LABS"] = {
        id = "STA-LABS",
        type = "STATION",
        name = "Laboratories",
        shortName = "Labs",
        coordinate = coord(-1213, -779, 44),
        public = true
    },

    -- The user supplied this as the current end of the separate high-speed
    -- railway. It is NOT assumed to be a named passenger station yet.
    ["HS-END"] = {
        id = "HS-END",
        type = "ENDPOINT",
        name = "High-Speed Line South End",
        coordinate = coord(260, 317, 53),
        provisional = true,
        public = false,
        notes = "Current surveyed end of the separate high-speed railway."
    },

    ["DEPOT"] = {
        id = "DEPOT",
        type = "DEPOT",
        name = "Main Train Depot",
        coordinate = nil,
        provisional = true,
        notes = "North of JCT-03. Exact position depends on final depot layout."
    },

    -- Main Circle survey waypoints.
    ["CIR-SE"] = {
        id = "CIR-SE",
        type = "WAYPOINT",
        name = "Circle south-east corner",
        coordinate = coord(-376, -779, 38),
        notes = "Surveyed corner coordinate. Exact grade transitions nearby still require physical survey."
    },

    ["CIR-SW"] = {
        id = "CIR-SW",
        type = "WAYPOINT",
        name = "Circle south-west corner",
        coordinate = coord(-1479, -779, 44)
    },

    ["CIR-NW"] = {
        id = "CIR-NW",
        type = "WAYPOINT",
        name = "Circle north-west corner",
        coordinate = coord(-1479, -1065, 44)
    },

    ["CIR-RISE-E"] = {
        id = "CIR-RISE-E",
        type = "WAYPOINT",
        name = "Main Base east rise",
        coordinate = coord(-611, -1065, 53),
        notes = "Track leaving Main Base east rises from Z44 to Z53 before/at this point."
    },

    ["CIR-DOGLEG-N"] = {
        id = "CIR-DOGLEG-N",
        type = "WAYPOINT",
        name = "Circle north dog-leg",
        coordinate = coord(-611, -1092, 53),
        notes = "Track turns north from CIR-RISE-E, then turns east toward JCT-01."
    }
}

-- Aliases allow older/public names to resolve to the physical infrastructure
-- IDs without forcing displays or older config files to change immediately.
local aliases = {
    CENTRAL = "STA-BASE",
    MAIN_BASE = "STA-BASE",
    BEE_GARDENS = "STA-BEE",
    BEE = "STA-BEE",
    ATOLL_REEF = "STA-ATOLL",
    ATOLL_ISLAND = "STA-ATOLL",
    ISLAND_ATOLL = "STA-ATOLL",
    LABORATORIES = "STA-LABS",
    LABS = "STA-LABS",
    THE_SPA = "STA-SPA",
    SPA = "STA-SPA",
    HALF_WALL = "STA-HALF",
    EASTERN_VILLAGE = "STA-EAST",
    J1 = "JCT-01",
    J2 = "JCT-02",
    J3 = "JCT-03"
}

-- ---------------------------------------------------------------------------
-- Corridors
--
-- A corridor is a two-track route family. The physical track is intended to
-- be double-track throughout the currently surveyed network.
-- ---------------------------------------------------------------------------

local corridors = {
    CIR = {
        id = "CIR",
        name = "Main Circle",
        doubleTrack = true,
        electrified = true,
        circular = true,
        directionA = "CLOCKWISE",
        directionB = "ANTICLOCKWISE",
        notes = "Main passenger loop. Existing passenger stock is primarily steam."
    },

    SPA = {
        id = "SPA",
        name = "Spa Branch",
        doubleTrack = true,
        electrified = true,
        circular = false,
        parentJunction = "JCT-01",
        directionA = "AWAY_FROM_JUNCTION",
        directionB = "TOWARD_JUNCTION"
    },

    EAST = {
        id = "EAST",
        name = "Eastern Branch",
        doubleTrack = true,
        electrified = true,
        circular = false,
        parentJunction = "JCT-02",
        directionA = "AWAY_FROM_JUNCTION",
        directionB = "TOWARD_JUNCTION"
    },

    DEP = {
        id = "DEP",
        name = "Depot Branch",
        doubleTrack = true,
        electrified = true,
        circular = false,
        parentJunction = "JCT-03",
        directionA = "AWAY_FROM_JUNCTION",
        directionB = "TOWARD_JUNCTION",
        provisional = true
    },

    HS = {
        id = "HS",
        name = "High-Speed Railway",
        doubleTrack = true,
        electrified = true,
        circular = false,
        parentJunction = "STA-EAST",
        directionA = "SOUTHBOUND",
        directionB = "NORTHBOUND",
        provisional = true,
        notes = "Currently separate from the original passenger network beyond Eastern Village."
    }
}

-- ---------------------------------------------------------------------------
-- Segments
--
-- These are surveyed topology segments between significant nodes.
-- They are NOT signalling blocks.
--
-- length is the horizontal X/Y route length in Minecraft blocks for the
-- supplied axis-aligned coordinates. Actual signalling boundaries will be
-- inserted later at approximately 28-32 block spacing on plain track.
-- ---------------------------------------------------------------------------

local segments = {
    -- Main Circle, Direction A / clockwise order.
    {
        id = "CIR-001",
        corridor = "CIR",
        from = "JCT-01",
        to = "JCT-02",
        length = 201
    },
    {
        id = "CIR-002",
        corridor = "CIR",
        from = "JCT-02",
        to = "CIR-SE",
        length = 112,
        surveyRequired = true,
        notes = "User reports a drop from Z53 toward Z44 about 100 blocks south of JCT-02; corner itself was reported at Z38."
    },
    {
        id = "CIR-003",
        corridor = "CIR",
        from = "CIR-SE",
        to = "STA-LABS",
        length = 837,
        surveyRequired = true,
        notes = "South leg. CIR-SE reported at Z38 while Laboratories is Z44; exact grade transition still needs survey."
    },
    {
        id = "CIR-004",
        corridor = "CIR",
        from = "STA-LABS",
        to = "CIR-SW",
        length = 266
    },
    {
        id = "CIR-005",
        corridor = "CIR",
        from = "CIR-SW",
        to = "STA-ATOLL",
        length = 20
    },
    {
        id = "CIR-006",
        corridor = "CIR",
        from = "STA-ATOLL",
        to = "CIR-NW",
        length = 266
    },
    {
        id = "CIR-007",
        corridor = "CIR",
        from = "CIR-NW",
        to = "STA-BEE",
        length = 551
    },
    {
        id = "CIR-008",
        corridor = "CIR",
        from = "STA-BEE",
        to = "STA-BASE",
        length = 250
    },
    {
        id = "CIR-009",
        corridor = "CIR",
        from = "STA-BASE",
        to = "CIR-RISE-E",
        length = 67,
        surveyRequired = true,
        notes = "Elevation changes from Z44 to Z53 while travelling east from Main Base."
    },
    {
        id = "CIR-010",
        corridor = "CIR",
        from = "CIR-RISE-E",
        to = "CIR-DOGLEG-N",
        length = 27
    },
    {
        id = "CIR-011",
        corridor = "CIR",
        from = "CIR-DOGLEG-N",
        to = "JCT-01",
        length = 235
    },

    -- Spa branch.
    {
        id = "SPA-001",
        corridor = "SPA",
        from = "JCT-01",
        to = "STA-SPA",
        length = 402
    },

    -- Eastern branch.
    {
        id = "EAST-001",
        corridor = "EAST",
        from = "JCT-02",
        to = "STA-HALF",
        length = 28
    },
    {
        id = "EAST-002",
        corridor = "EAST",
        from = "STA-HALF",
        to = "JCT-03",
        length = 365
    },
    {
        id = "EAST-003",
        corridor = "EAST",
        from = "JCT-03",
        to = "STA-EAST",
        length = 243
    },

    -- Depot branch. Length remains unknown until the depot is fixed.
    {
        id = "DEP-001",
        corridor = "DEP",
        from = "JCT-03",
        to = "DEPOT",
        length = nil,
        provisional = true
    },

    -- Separate high-speed railway.
    {
        id = "HS-001",
        corridor = "HS",
        from = "STA-EAST",
        to = "HS-END",
        length = 1208,
        provisional = true
    }
}

-- Ordered Circle route. This is useful for future block-generation and map
-- code and also makes the intended dog-leg explicit.
local circleRoute = {
    "JCT-01",
    "JCT-02",
    "CIR-SE",
    "STA-LABS",
    "CIR-SW",
    "STA-ATOLL",
    "CIR-NW",
    "STA-BEE",
    "STA-BASE",
    "CIR-RISE-E",
    "CIR-DOGLEG-N",
    "JCT-01"
}

-- ---------------------------------------------------------------------------
-- Indexes
-- ---------------------------------------------------------------------------

local segmentIndex = {}

for _, segment in ipairs(segments) do
    segmentIndex[segment.id] = segment
end

-- ---------------------------------------------------------------------------
-- Validation
--
-- Validation intentionally checks only facts this file can know safely.
-- It does not try to validate signalling hardware that has not been surveyed.
-- ---------------------------------------------------------------------------

function module.validate()
    local errors = {}
    local warnings = {}

    local seenSegments = {}

    for _, segment in ipairs(segments) do
        if seenSegments[segment.id] then
            append(
                errors,
                "Duplicate segment ID: "
                .. tostring(segment.id)
            )
        end

        seenSegments[segment.id] = true

        if not corridors[segment.corridor] then
            append(
                errors,
                tostring(segment.id)
                .. " refers to unknown corridor "
                .. tostring(segment.corridor)
            )
        end

        if not nodes[segment.from] then
            append(
                errors,
                tostring(segment.id)
                .. " refers to unknown FROM node "
                .. tostring(segment.from)
            )
        end

        if not nodes[segment.to] then
            append(
                errors,
                tostring(segment.id)
                .. " refers to unknown TO node "
                .. tostring(segment.to)
            )
        end

        local fromNode = nodes[segment.from]
        local toNode = nodes[segment.to]

        if fromNode
            and toNode
            and fromNode.coordinate
            and toNode.coordinate
            and segment.length then

            local calculated =
                planarDistance(
                    fromNode.coordinate,
                    toNode.coordinate
                )

            if calculated ~= segment.length then
                append(
                    errors,
                    tostring(segment.id)
                    .. " length mismatch: configured "
                    .. tostring(segment.length)
                    .. ", coordinate distance "
                    .. tostring(calculated)
                )
            end
        end

        if segment.surveyRequired then
            append(
                warnings,
                tostring(segment.id)
                .. " requires physical elevation/track survey"
            )
        end
    end

    if not nodes.DEPOT.coordinate then
        append(
            warnings,
            "DEPOT coordinates are still TBC"
        )
    end

    return #errors == 0,
        deepCopy(errors),
        deepCopy(warnings)
end

-- ---------------------------------------------------------------------------
-- Public API
-- ---------------------------------------------------------------------------

function module.getVersion()
    return VERSION
end

function module.resolveNodeId(id)
    id = cleanIdentifier(id)

    if nodes[id] then
        return id
    end

    return aliases[id]
end

function module.getNode(id)
    id =
        module.resolveNodeId(
            id
        )

    if not id
        or not nodes[id] then

        return nil
    end

    return deepCopy(
        nodes[id]
    )
end

function module.getNodes(nodeType)
    local result = {}

    nodeType =
        nodeType
        and string.upper(
            tostring(nodeType)
        )
        or nil

    for _, node in pairs(nodes) do
        if not nodeType
            or node.type == nodeType then

            append(
                result,
                deepCopy(node)
            )
        end
    end

    table.sort(
        result,
        function(a, b)
            return tostring(a.id)
                < tostring(b.id)
        end
    )

    return result
end

function module.getStations()
    return module.getNodes(
        "STATION"
    )
end

function module.getJunctions()
    return module.getNodes(
        "JUNCTION"
    )
end

function module.getCorridor(id)
    id = cleanIdentifier(id)

    if not corridors[id] then
        return nil
    end

    return deepCopy(
        corridors[id]
    )
end

function module.getCorridors()
    local result = {}

    for _, corridor in pairs(corridors) do
        append(
            result,
            deepCopy(corridor)
        )
    end

    table.sort(
        result,
        function(a, b)
            return tostring(a.id)
                < tostring(b.id)
        end
    )

    return result
end

function module.getSegment(id)
    id = cleanIdentifier(id)

    if not segmentIndex[id] then
        return nil
    end

    return deepCopy(
        segmentIndex[id]
    )
end

function module.getSegments(corridorId)
    local result = {}

    corridorId =
        corridorId
        and cleanIdentifier(
            corridorId
        )
        or nil

    for _, segment in ipairs(segments) do
        if not corridorId
            or segment.corridor == corridorId then

            append(
                result,
                deepCopy(segment)
            )
        end
    end

    return result
end

function module.getCorridorLength(corridorId)
    corridorId =
        cleanIdentifier(
            corridorId
        )

    local total = 0
    local complete = true
    local found = false

    for _, segment in ipairs(segments) do
        if segment.corridor == corridorId then
            found = true

            if segment.length then
                total =
                    total
                    + segment.length
            else
                complete = false
            end
        end
    end

    if not found then
        return nil,
            false
    end

    return total,
        complete
end

function module.getCircleRoute()
    return deepCopy(
        circleRoute
    )
end

function module.getDirectionConvention(corridorId)
    local corridor =
        module.getCorridor(
            corridorId
        )

    if not corridor then
        return nil
    end

    return {
        A = corridor.directionA,
        B = corridor.directionB
    }
end

function module.getCoordinate(id)
    local node =
        module.getNode(
            id
        )

    if not node
        or not node.coordinate then

        return nil
    end

    return deepCopy(
        node.coordinate
    )
end

function module.planarDistance(fromId, toId)
    local fromNode =
        module.getNode(
            fromId
        )

    local toNode =
        module.getNode(
            toId
        )

    if not fromNode
        or not toNode then

        return nil
    end

    return planarDistance(
        fromNode.coordinate,
        toNode.coordinate
    )
end

function module.getRaw()
    return {
        version = VERSION,
        nodes = deepCopy(nodes),
        aliases = deepCopy(aliases),
        corridors = deepCopy(corridors),
        segments = deepCopy(segments),
        circleRoute = deepCopy(circleRoute)
    }
end

return module
