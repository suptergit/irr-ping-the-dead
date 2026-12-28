--[[ The key, as an input action of the game's own system (Enhanced Input). It
is registered with the player's input settings, so the game stores the key the
player chooses, finds conflicts and resets it like any other. Only paths are
kept: the settings hold the objects, and they are found again every time. ]]

local KEY = "Add" -- "+" on the number pad: the same name on every keyboard
local NAME = "PingTheDead" -- under this name the game stores the key
local CONTEXT, ACTION = "PingTheDeadContext", "IA_PingTheDead"
local PRIORITY = 10
local ATTEMPTS = 3 -- per player controller
local PATIENCE = 12 -- checks until the next attempt; the game takes a moment

return function(o)
    local try, valid, field, address, log = o.try, o.valid, o.field, o.address, o.log
    local input = { name = NAME }
    local options = { bIgnoreAllPressedKeysUntilRelease = false, bForceImmediately = false, bNotifyUserSettings = true }
    local actionPath, playerPath, player -- path of the action, path and address of the controller
    local attempts, waited, last, working = 0, 0, nil, false

    local function pathOf(object)
        return try(function() return object:GetFullName():match("^%S+ (.+)$") end)
    end
    local function class(path) return StaticFindObject("/Script/EnhancedInput." .. path) end

    -- The action of this session, made on the first call
    function input.action()
        local action = actionPath and StaticFindObject(actionPath)
        return valid(action) and action or nil
    end

    local function connect(controller, label)
        local library = StaticFindObject("/Script/Engine.Default__SubsystemBlueprintLibrary")
        local subsystem = library:GetLocalPlayerSubSystemFromPlayerController(controller,
            class("EnhancedInputLocalPlayerSubsystem"))
        assert(valid(subsystem), "input subsystem not found")
        local contextPath = assert(pathOf(subsystem), "input subsystem without a path") .. "." .. CONTEXT
        local context = StaticFindObject(contextPath)
        if not valid(context) then
            context = StaticConstructObject(class("InputMappingContext"), subsystem, FName(CONTEXT))
            assert(valid(context), "input context not created")
            local action = StaticConstructObject(class("InputAction"), context, FName(ACTION))
            local settings = StaticConstructObject(class("PlayerMappableKeySettings"), action)
            settings.Name = FName(NAME)
            settings.DisplayName = FText(label)
            action.PlayerMappableKeySettings = settings
            action.bConsumeInput = false
            action.bTriggerWhenPaused = false
            action.Triggers = { StaticConstructObject(class("InputTriggerPressed"), action) }
            context:MapKey(action, { KeyName = FName(KEY) })
        end
        actionPath = pathOf(context) .. "." .. ACTION
        assert(input.action(), "input action not found again")
        subsystem:AddMappingContext(context, PRIORITY, options)
    end

    -- Called regularly, more often until the key works: every map has a new
    -- player controller. Returns true when the key has just started to work.
    function input.check(controller, label)
        if not valid(controller) or not valid(field(controller, "PlayerInput")) then return end
        local at = address(controller)
        if at ~= player then
            player, playerPath = at, pathOf(controller)
            attempts, waited, last, working = 0, 0, nil, false
        end
        if working then return end
        local action = input.action()
        if action and attempts > 0 then
            working = try(function() return controller.PlayerInput.ActionInstanceData:Contains(action) end) == true
            if working then return true end
        end
        waited = waited - 1
        if waited > 0 or attempts >= ATTEMPTS then return end
        attempts, waited = attempts + 1, PATIENCE
        local ok, problem = pcall(connect, controller, label)
        if not ok then log("Key not registered: " .. tostring(problem)) end
    end

    function input.ready() return working end

    -- Every frame: was the key pressed?
    function input.pressed()
        if not working then return false end
        local controller, action = StaticFindObject(playerPath), input.action()
        if not valid(controller) or not action then return false end
        local time = try(function()
            return controller.PlayerInput.ActionInstanceData:Find(action):get().LastTriggeredWorldTime
        end)
        if type(time) ~= "number" then return false end
        local before = last
        last = time
        return before ~= nil and time > 0 and time ~= before
    end

    return input
end
