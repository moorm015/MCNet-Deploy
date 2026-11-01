-- MCNet Rail infrastructure tests
-- Version 0.10.0
--
-- Run from the MCNet root:
--   tests/trains/infrastructure_test.lua
--
-- These tests verify the surveyed physical railway model only.
-- They do not require redstone, bundled cable, modems or real trains.

local infrastructurePath =
    "services/trains/infrastructure.lua"

if not fs.exists(infrastructurePath) then
    error(
        "Missing "
        .. infrastructurePath
        .. ". Update the TEST computer first.",
        0
    )
end

local infrastructure =
    dofile(
        infrastructurePath
    )

local passed = 0
local failed = 0

local function fail(message)
    error(
        tostring(message),
        0
    )
end

local function assertEqual(
    actual,
    expected,
    message
)
    if actual ~= expected then
        fail(
            (message or "Values differ")
            .. "\nExpected: "
            .. tostring(expected)
            .. "\nActual:   "
            .. tostring(actual)
        )
    end
end

local function assertTrue(
    value,
    message
)
    if value ~= true then
        fail(
            (message or "Expected true")
            .. "\nActual: "
            .. tostring(value)
        )
    end
end

local function assertFalse(
    value,
    message
)
    if value ~= false then
        fail(
            (message or "Expected false")
            .. "\nActual: "
            .. tostring(value)
        )
    end
end

local function assertNotNil(
    value,
    message
)
    if value == nil then
        fail(
            message
            or "Expected a value, got nil"
        )
    end
end

local function assertCoordinate(
    node,
    x,
    y,
    z
)
    assertNotNil(
        node,
        "Node is missing"
    )

    assertNotNil(
        node.coordinate,
        tostring(node.id)
        .. " has no coordinate"
    )

    assertEqual(
        node.coordinate.x,
        x,
        tostring(node.id)
        .. " X coordinate"
    )

    assertEqual(
        node.coordinate.y,
        y,
        tostring(node.id)
        .. " Y coordinate"
    )

    assertEqual(
        node.coordinate.z,
        z,
        tostring(node.id)
        .. " Z coordinate"
    )
end

local function contains(
    list,
    value
)
    for _, item in ipairs(
        list or {}
    ) do
        if item == value then
            return true
        end
    end

    return false
end

local function runTest(
    name,
    fn
)
    local ok,
        reason =
        pcall(
            fn
        )

    if ok then
        passed =
            passed + 1

        print(
            "[PASS] "
            .. tostring(name)
        )
    else
        failed =
            failed + 1

        print(
            "[FAIL] "
            .. tostring(name)
        )

        print(
            "       "
            .. tostring(reason)
        )
    end
end

runTest(
    "infrastructure module version",
    function()
        assertEqual(
            infrastructure.getVersion(),
            "0.10.0"
        )
    end
)

runTest(
    "physical model validates",
    function()
        local ok,
            errors =
            infrastructure.validate()

        assertTrue(
            ok,
            "Infrastructure validation failed"
        )

        assertEqual(
            #errors,
            0,
            "Validation returned errors"
        )
    end
)

runTest(
    "survey warnings remain visible",
    function()
        local ok,
            errors,
            warnings =
            infrastructure.validate()

        assertTrue(ok)
        assertEqual(#errors, 0)

        assertTrue(
            #warnings >= 4,
            "Expected unresolved survey warnings"
        )

        assertTrue(
            contains(
                warnings,
                "CIR-002 requires physical elevation/track survey"
            ),
            "CIR-002 survey warning missing"
        )

        assertTrue(
            contains(
                warnings,
                "CIR-003 requires physical elevation/track survey"
            ),
            "CIR-003 survey warning missing"
        )

        assertTrue(
            contains(
                warnings,
                "CIR-009 requires physical elevation/track survey"
            ),
            "CIR-009 survey warning missing"
        )

        assertTrue(
            contains(
                warnings,
                "DEPOT coordinates are still TBC"
            ),
            "Depot TBC warning missing"
        )
    end
)

runTest(
    "seven surveyed passenger stations",
    function()
        assertEqual(
            #infrastructure.getStations(),
            7
        )
    end
)

runTest(
    "three surveyed junctions",
    function()
        assertEqual(
            #infrastructure.getJunctions(),
            3
        )
    end
)

runTest(
    "JCT-01 is top-right Circle junction",
    function()
        local node =
            infrastructure.getNode(
                "JCT-01"
            )

        assertEqual(
            node.type,
            "JUNCTION"
        )

        assertTrue(
            node.roundabout
        )

        assertCoordinate(
            node,
            -376,
            -1092,
            53
        )
    end
)

runTest(
    "JCT-02 coordinate",
    function()
        assertCoordinate(
            infrastructure.getNode(
                "JCT-02"
            ),
            -376,
            -891,
            53
        )
    end
)

runTest(
    "JCT-03 coordinate",
    function()
        assertCoordinate(
            infrastructure.getNode(
                "JCT-03"
            ),
            17,
            -891,
            53
        )
    end
)

runTest(
    "Spa station coordinate",
    function()
        assertCoordinate(
            infrastructure.getNode(
                "STA-SPA"
            ),
            -376,
            -1494,
            53
        )
    end
)

runTest(
    "Half Wall coordinate",
    function()
        assertCoordinate(
            infrastructure.getNode(
                "STA-HALF"
            ),
            -348,
            -891,
            53
        )
    end
)

runTest(
    "Eastern Village coordinate",
    function()
        assertCoordinate(
            infrastructure.getNode(
                "STA-EAST"
            ),
            260,
            -891,
            53
        )
    end
)

runTest(
    "Main Base coordinate",
    function()
        assertCoordinate(
            infrastructure.getNode(
                "STA-BASE"
            ),
            -678,
            -1065,
            44
        )
    end
)

runTest(
    "Bee coordinate",
    function()
        assertCoordinate(
            infrastructure.getNode(
                "STA-BEE"
            ),
            -928,
            -1065,
            44
        )
    end
)

runTest(
    "Island Atoll coordinate",
    function()
        assertCoordinate(
            infrastructure.getNode(
                "STA-ATOLL"
            ),
            -1479,
            -799,
            44
        )
    end
)

runTest(
    "Laboratories coordinate",
    function()
        assertCoordinate(
            infrastructure.getNode(
                "STA-LABS"
            ),
            -1213,
            -779,
            44
        )
    end
)

runTest(
    "high-speed south end is not a station",
    function()
        local node =
            infrastructure.getNode(
                "HS-END"
            )

        assertNotNil(node)

        assertEqual(
            node.type,
            "ENDPOINT"
        )

        assertCoordinate(
            node,
            260,
            317,
            53
        )

        assertEqual(
            #infrastructure.getStations(),
            7
        )
    end
)

runTest(
    "depot exists but coordinates are TBC",
    function()
        local depot =
            infrastructure.getNode(
                "DEPOT"
            )

        assertNotNil(depot)

        assertEqual(
            depot.type,
            "DEPOT"
        )

        assertEqual(
            depot.coordinate,
            nil
        )
    end
)

runTest(
    "legacy Central alias resolves to Main Base",
    function()
        assertEqual(
            infrastructure.resolveNodeId(
                "CENTRAL"
            ),
            "STA-BASE"
        )
    end
)

runTest(
    "Circle length is 2832 blocks",
    function()
        local length,
            complete =
            infrastructure.getCorridorLength(
                "CIR"
            )

        assertEqual(
            length,
            2832
        )

        assertTrue(
            complete
        )
    end
)

runTest(
    "Spa branch length is 402 blocks",
    function()
        local length,
            complete =
            infrastructure.getCorridorLength(
                "SPA"
            )

        assertEqual(
            length,
            402
        )

        assertTrue(
            complete
        )
    end
)

runTest(
    "Eastern branch length is 636 blocks",
    function()
        local length,
            complete =
            infrastructure.getCorridorLength(
                "EAST"
            )

        assertEqual(
            length,
            636
        )

        assertTrue(
            complete
        )
    end
)

runTest(
    "high-speed surveyed length is 1208 blocks",
    function()
        local length,
            complete =
            infrastructure.getCorridorLength(
                "HS"
            )

        assertEqual(
            length,
            1208
        )

        assertTrue(
            complete
        )
    end
)

runTest(
    "depot corridor remains incomplete",
    function()
        local length,
            complete =
            infrastructure.getCorridorLength(
                "DEP"
            )

        assertEqual(
            length,
            0
        )

        assertFalse(
            complete
        )
    end
)

runTest(
    "Circle direction convention is fixed",
    function()
        local direction =
            infrastructure.getDirectionConvention(
                "CIR"
            )

        assertEqual(
            direction.A,
            "CLOCKWISE"
        )

        assertEqual(
            direction.B,
            "ANTICLOCKWISE"
        )
    end
)

runTest(
    "branch A means away from parent junction",
    function()
        local direction =
            infrastructure.getDirectionConvention(
                "EAST"
            )

        assertEqual(
            direction.A,
            "AWAY_FROM_JUNCTION"
        )

        assertEqual(
            direction.B,
            "TOWARD_JUNCTION"
        )
    end
)

runTest(
    "Circle route contains Main Base dog-leg",
    function()
        local route =
            infrastructure.getCircleRoute()

        local expected = {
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

        assertEqual(
            #route,
            #expected
        )

        for index = 1, #expected do
            assertEqual(
                route[index],
                expected[index],
                "Circle route mismatch at position "
                .. tostring(index)
            )
        end
    end
)

runTest(
    "Main Base east rise is represented",
    function()
        assertCoordinate(
            infrastructure.getNode(
                "CIR-RISE-E"
            ),
            -611,
            -1065,
            53
        )

        assertEqual(
            infrastructure.getSegment(
                "CIR-009"
            ).length,
            67
        )
    end
)

runTest(
    "north dog-leg is 27 blocks",
    function()
        assertCoordinate(
            infrastructure.getNode(
                "CIR-DOGLEG-N"
            ),
            -611,
            -1092,
            53
        )

        assertEqual(
            infrastructure.getSegment(
                "CIR-010"
            ).length,
            27
        )
    end
)

runTest(
    "dog-leg east return to JCT-01 is 235 blocks",
    function()
        local segment =
            infrastructure.getSegment(
                "CIR-011"
            )

        assertEqual(
            segment.from,
            "CIR-DOGLEG-N"
        )

        assertEqual(
            segment.to,
            "JCT-01"
        )

        assertEqual(
            segment.length,
            235
        )
    end
)

runTest(
    "Laboratories splits the south Circle leg correctly",
    function()
        local eastPart =
            infrastructure.getSegment(
                "CIR-003"
            )

        local westPart =
            infrastructure.getSegment(
                "CIR-004"
            )

        assertEqual(
            eastPart.to,
            "STA-LABS"
        )

        assertEqual(
            eastPart.length,
            837
        )

        assertEqual(
            westPart.from,
            "STA-LABS"
        )

        assertEqual(
            westPart.length,
            266
        )

        assertEqual(
            eastPart.length
            + westPart.length,
            1103
        )
    end
)

runTest(
    "JCT-01 to JCT-02 is 201 blocks",
    function()
        assertEqual(
            infrastructure.planarDistance(
                "JCT-01",
                "JCT-02"
            ),
            201
        )
    end
)

runTest(
    "JCT-02 to Half Wall is 28 blocks",
    function()
        assertEqual(
            infrastructure.planarDistance(
                "JCT-02",
                "STA-HALF"
            ),
            28
        )
    end
)

runTest(
    "Half Wall to JCT-03 is 365 blocks",
    function()
        assertEqual(
            infrastructure.planarDistance(
                "STA-HALF",
                "JCT-03"
            ),
            365
        )
    end
)

runTest(
    "JCT-03 to Eastern Village is 243 blocks",
    function()
        assertEqual(
            infrastructure.planarDistance(
                "JCT-03",
                "STA-EAST"
            ),
            243
        )
    end
)

print("")
print(
    tostring(passed)
    .. " passed, "
    .. tostring(failed)
    .. " failed"
)

if failed > 0 then
    error(
        tostring(failed)
        .. " infrastructure test(s) failed",
        0
    )
end
