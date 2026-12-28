-- IRR Ping the Dead. GPL-3.0-or-later, with an additional permission for the
-- developers of Incursion: Red River: see LICENSE.txt and LICENSE-EXCEPTION.md.
--[[ One key lets the loot icons of the player's own kills light
up in red, through walls, as long as their bodies have not been opened.

Bodies are looked up on the key press only. One hook notes which bodies were
opened (address and name, never objects). The key is an input action of the
game (input.lua) with a row on its page KEYBINDINGS; how long the icons stay and
how old a kill may be is set on the page GAMEPLAY (menu.lua, settings.lua). ]]

local MOD = "PingTheDead"
local VERSION = "1.0.0"
local UEHelpers = require("UEHelpers")

local RAID_SETTLE = 20      -- seconds; the map still loads cells before

local function log(text) print(string.format("[%s] %s\n", MOD, text)) end
local function try(fn)
    local ok, value = pcall(fn)
    if ok then return value end
    return nil -- explicit: tostring() refuses "no value"
end
local function valid(object)
    return object ~= nil and try(function() return object:IsValid() end) == true
end
local function field(object, key)
    if object == nil then return nil end
    return try(function() return object[key] end)
end
local function shortName(object)
    if not valid(object) then return nil end
    local name = try(function() return object:GetFullName() end)
    return name and name:match("([^%.:/ ]+)$")
end
local function address(object)
    return valid(object) and try(function() return object:GetAddress() end) or nil
end

local scriptDir = debug.getinfo(1, "S").source:match("^@(.*[/\\])") or ""
local helpers = { try = try, valid = valid, field = field, shortName = shortName, address = address, log = log }
local overlay = dofile(scriptDir .. "overlay.lua")(helpers)
local input = dofile(scriptDir .. "input.lua")(helpers)
helpers.path = scriptDir .. "../settings.ini"
local settings = dofile(scriptDir .. "settings.lua")(helpers)
helpers.settings = settings
local menu = dofile(scriptDir .. "menu.lua")(helpers)

local function ownerOf(object)
    local actorClass = StaticFindObject("/Script/Engine.Actor")
    for _ = 1, 6 do
        object = try(function() return object:GetOuter() end)
        if not valid(object) then return nil end
        if try(function() return object:IsA(actorClass) end) then return object end
    end
end

------------------------------------------------------------------------------
-- Opened bodies
------------------------------------------------------------------------------

local opened = {} -- address -> name

-- Runs with `true` once the body's inventory opens
local hooked, hookProblem = pcall(RegisterHook, "/Script/Test_C.InteractionManager:FinishInteractionWithTarget",
    function(_, target, finished)
        pcall(function()
            if finished:get() ~= true then return end
            local actor = ownerOf(target:get())
            local key, name = address(actor), shortName(actor)
            if key and name and name:find("_AI_", 1, true) then opened[key] = name end
        end)
    end)
if not hooked then log("Opened bodies cannot be recognised: " .. tostring(hookProblem)) end

------------------------------------------------------------------------------
-- The ping
------------------------------------------------------------------------------

local function plain(fn)
    return try(function()
        local v = fn()
        local x, y, z = v.X, v.Y, v.Z
        if type(x) == "number" and type(y) == "number" and type(z) == "number" then return { X = x, Y = y, Z = z } end
    end)
end
local function metres(a, b)
    if not a or not b then return -1 end
    return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2) / 100
end

-- the game clock stops in the pause menu, DamageTime uses the same one
local function clock(controller, name)
    return try(function()
        local statics = StaticFindObject("/Script/Engine.Default__GameplayStatics")
        return statics[name](statics, controller)
    end)
end

-- the pause menu, the inventory and every other menu: they show the cursor
local function menuOpen(controller)
    return field(controller, "bShowMouseCursor") == true or clock(controller, "IsGamePaused") == true
end

local function ping()
    local state = FindFirstOf("GS_InGameGamestate_C")
    if not valid(state) then return end
    local controller = try(function() return UEHelpers.GetPlayerController() end)
    local pawn = valid(controller) and field(controller, "Pawn") or nil
    if not valid(pawn) or menuOpen(controller) then return end
    local now, real = clock(controller, "GetTimeSeconds"), clock(controller, "GetRealTimeSeconds")
    if not now or not real or now < RAID_SETTLE then return end

    local mine = { [address(controller)] = true, [address(pawn)] = true }
    local me = plain(function() return pawn:K2_GetActorLocation() end)
    local limit = settings.get("kill_minutes") * 60
    local places = {}
    for _, attribute in ipairs(FindAllOf("SimpleGameplayAttribute_Health") or {}) do
        if valid(attribute) and field(attribute, "bIsDead") == true then
            local death = field(attribute, "DeathData")
            local actor = mine[address(field(death, "DamageInstigator")) or false] and ownerOf(attribute)
            local key, name = address(actor or nil), shortName(actor or nil)
            local age = now - (field(death, "DamageTime") or 0)
            if key and name and key ~= address(pawn) and opened[key] ~= name and age <= limit then
                local at = plain(function() return actor:K2_GetActorLocation() end)
                local path = try(function() return actor:GetFullName():match("^%S+ (.+)$") end)
                if path then places[#places + 1] = { distance = math.max(0, metres(at, me)), path = path } end
            end
        end
    end
    overlay.clear()
    if #places > 0 then overlay.show(places, real, settings.get("ping_seconds")) end
end

------------------------------------------------------------------------------
-- The key only queues; the work is done on the game thread
------------------------------------------------------------------------------

-- Only in case the game does not take our action: "+" on the number pad
local queued = false
if not Key.ADD or not pcall(RegisterKeyBind, Key.ADD, function() queued = not input.ready() end) then
    log("Spare key not available")
end

local function playerController() return try(function() return UEHelpers.GetPlayerController() end) end
local untilCheck = 0

local function frame()
    untilCheck = untilCheck - 1
    if untilCheck <= 0 then
        untilCheck = input.ready() and 60 or 10
        if input.check(playerController(), menu.label()) then menu.refreshKey() end
    end
    menu.frame(input, playerController)
    if input.pressed() or queued then ping() end
    queued = false
    if not overlay.active() then return end
    local controller = playerController()
    local real = valid(controller) and clock(controller, "GetRealTimeSeconds")
    if not real or menuOpen(controller) then return overlay.clear() end
    overlay.frame(controller, real)
end

local lastProblem
if LoopInGameThreadAfterFrames then
    LoopInGameThreadAfterFrames(1, function()
        local ok, problem = pcall(frame)
        if not ok then
            problem = tostring(problem)
            if problem ~= lastProblem then log("Failed: " .. problem) end -- once, not every frame
            lastProblem = problem
            overlay.clear()
        end
        return false
    end)
    log("Version " .. VERSION .. " loaded")
else
    log("LoopInGameThreadAfterFrames missing: this mod needs UE4SS 4.0.0")
end
