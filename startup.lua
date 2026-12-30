-- MCNet supervised startup entry
-- Version 0.9.0

local BOOT_PATH = "kernel/boot.lua"
local LOG_PATH = ".mcnet/supervisor.log"

local function appendLog(message)
    if fs.exists(LOG_PATH) and fs.getSize(LOG_PATH) >= 8192 then
        local old = LOG_PATH .. ".old"
        if fs.exists(old) then fs.delete(old) end
        fs.move(LOG_PATH, old)
    end
    if not fs.exists(".mcnet") then fs.makeDir(".mcnet") end
    local file = fs.open(LOG_PATH, "a")
    if file then
        file.writeLine("Day " .. tostring(os.day and os.day() or 0)
            .. " " .. tostring(os.time and os.time() or 0)
            .. " | " .. tostring(message))
        file.close()
    end
end

local failures = 0

while true do
    if fs.exists(".mcnet-update/active") then
        print("Interrupted MCNet update.")
        print(fs.exists(".mcnet-update/recover") and ".mcnet-update/recover rollback"
            or "Run kit bootstrap with rollback.")
        return
    end
    print("MCNet - press R for CraftOS recovery")
    local timer = os.startTimer(1.5)
    while true do
        local e, v = os.pullEventRaw()
        if e == "terminate" or (e == "char" and v:lower() == "r") then return end
        if e == "timer" and v == timer then break end
    end
    if not fs.exists(BOOT_PATH) then
        term.clear()
        term.setCursorPos(1, 1)
        print("MCNet boot kernel is missing.")
        print("Run bootstrap to repair the installation.")
        return
    end

    -- CraftOS os.run prints the error and returns only a boolean.
    -- Keep its environment and protected call, retaining the original error.
    local kernel, reason = loadfile(BOOT_PATH, getfenv())
    local completed = false
    if kernel then completed, reason = pcall(kernel, appendLog) end
    failures = failures + 1

    if completed then
        appendLog("Kernel exited; supervisor restarting it")
    else
        appendLog("Kernel failed: " .. tostring(reason))
    end

    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.white)
    term.clear()
    term.setCursorPos(1, 1)
    print("MCNet supervisor")
    print("Restarting MCNet after an unexpected stop...")
    if failures >= 3 then
        print("Repeated kernel exit. Recovery shell. See " .. LOG_PATH)
        return
    end
    sleep(math.min(10, 2 + failures))
end
