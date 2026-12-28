-- Runs the mod against stand-in game objects: lua5.4 tools/ping-test.lua
local out, key, frame, hook, nextAddress = {}, nil, nil, nil, 100
print = function(text) out[#out + 1] = text end
local byPath = {}
local function object(name, fields)
    nextAddress = nextAddress + 1
    local o, a = fields or {}, nextAddress
    o.IsValid = function() return not o.gone end
    o.GetAddress = function() return a end
    o.GetFullName = function() return "Class /Game/Map.Map:PersistentLevel." .. name end
    return o
end
local function near(x, y) return math.abs(x - y) < 1e-6 end
local paused, raid, time, all, built = false, nil, 1000, {}, 0
local pawn = object("Player_1", { K2_GetActorLocation = function() return { X = 0, Y = 0, Z = 0 } end })
local controller = object("PC_1", { Pawn = pawn })
package.loaded.UEHelpers = { GetPlayerController = function() return controller end }
local statics = object("Statics", { GetTimeSeconds = function() return time end,
    GetRealTimeSeconds = function() return time + 30 end, IsGamePaused = function() return paused end })
local loot = object("T_Loot")
local library = object("WidgetLibrary", { Create = function()
    built = built + 1
    return object("Icon", { WidgetTree = {}, SetVisibility = function(self, v) self.visibility = v end,
        SetRenderOpacity = function(self, v) self.opacity = v end })
end })
StaticFindObject = function(path)
    if byPath[path] then return byPath[path] end
    if path:find("PersistentLevel") then return nil end
    if path:find("GameplayStatics") then return statics end
    if path:find("WidgetBlueprintLibrary") then return library end
    return object(path)
end
StaticConstructObject = function(class)
    if class.GetFullName():find("Overlay") then
        return object("Overlay", { images = {}, GetChildAt = function(self, i) return self.images[i + 1] end, AddChildToOverlay = function(self, image)
            image.image.size = image.size
            self.images[#self.images + 1] = image.image
            return { SetHorizontalAlignment = function() end, SetVerticalAlignment = function() end }
        end })
    end
    if class.GetFullName():find("SizeBox") then
        return object("Box", { SetWidthOverride = function(self, v) self.size = v end, SetHeightOverride = function() end,
            AddChild = function(self, image) self.image = image end })
    end
    return object("Image", { SetBrushFromTexture = function(self, t) self.picture = t end,
        SetBrushFromMaterial = function(self, m) self.ring = true; self.material = m end,
        SetVisibility = function(self, v) self.visibility = v end,
        SetColorAndOpacity = function(self, c) self.color = c end })
end
FindFirstOf = function() return raid end
local marker
FindAllOf = function(name) return name == "W_InteractionTargetMarker_C" and { marker } or all end
Key = { ADD = 1 }
RegisterKeyBind = function(_, fn) key = fn end
RegisterHook = function(_, fn) hook = fn end
LoopInGameThreadAfterFrames = function(_, fn) frame = fn end
local function enemy(name, x, killer, died)
    local holder = object("Marker", { visible = false, ticks = false, bDrawAtDesiredSize = true,
        GetUserWidgetObject = function(self) return self.widget end, SetWidget = function(self, w) self.widget = w end,
        IsVisible = function(self) return self.visible end, SetVisibility = function(self, v) self.visible = v end,
        IsComponentTickEnabled = function(self) return self.ticks end,
        SetComponentTickEnabled = function(self, v) self.ticks = v end })
    local body = object(name, { IsA = function() return true end, holder = holder,
        K2_GetActorLocation = function() return { X = x, Y = 0, Z = 0 } end,
        BP_InteractionTarget = object("Target", { WidgetComponent = holder, InteractionOptions = { {
            DefaultDisplaySetting = { MarkerSetting = { Texture = loot, MarkerSize = 60, MarginPadding = { Left = 5 } } } } } }) })
    byPath["/Game/Map.Map:PersistentLevel." .. name] = body
    return object("Health", { body = body, bIsDead = died ~= nil, GetOuter = function() return body end,
        DeathData = { DamageInstigator = killer, DamageTime = died } })
end
dofile("Test_C/Binaries/Win64/ue4ss/Mods/PingTheDead/Scripts/main.lua")
local function press() out = {}; key(); for _ = 1, 10 do frame() end; return table.concat(out) end
local lit -- number of red icons
local function open(health, finished)
    hook(nil, { get = function() return object("Target", { GetOuter = function() return health.body end }) end },
        { get = function() return finished end })
end
press(); assert(built == 0, "nothing in the hideout")
raid = object("GS")
local a, b, c = enemy("BP_AI_1", 100, pawn, 990), enemy("BP_AI_2", 15000, controller, 900), enemy("BP_AI_3", 300, pawn, 600)
all = { a, b, c, enemy("BP_AI_4", 1, object("Bot"), 990), enemy("BP_AI_5", 1, pawn, nil) }
local enemies = all
function lit()
    local count = 0
    for _, health in ipairs(enemies) do
        local widget = health.body.holder.widget
        if widget and (widget ~= marker or marker.Icon.ColorAndOpacity.G < 0.9) then count = count + 1 end
    end
    return count
end
press()
assert(lit() == 2 and a.body.holder.widget and b.body.holder.widget, "own, fresh kills only")
assert(built == 2, "built once, not every frame")
local A, B = a.body.holder, b.body.holder
local images = A.widget.WidgetTree.RootWidget.images
assert(#images == 2 and images[1].ring and images[1].size == 60 and images[2].picture == loot and images[2].size == 50)
local function layer(holder) return holder.widget.WidgetTree.RootWidget.images[1] end
assert(A.visible and A.ticks and A.widget.opacity == 1)
local red, far = layer(A).color, layer(B).color
assert(near(red.R, 0.753) and near((far.R - far.G) / (red.R - red.G), 0.25), "full red up close, a quarter at 150 m")
-- the player comes close: the game puts its own marker into the holder
local function part(r, a, tint)
    return object("Part", { ColorAndOpacity = { R = r, G = r, B = r, A = a },
        Brush = { TintColor = { SpecifiedColor = { R = tint, G = tint, B = tint, A = 1 } } },
        SetColorAndOpacity = function(self, c) self.ColorAndOpacity = c end })
end
marker = object("GameMarker", { visibility = 4, OpacityAlpha = 0.2, OpacityInterpSpeed = 10,
    Background = part(1, 0.7, 0.5), Background_Fade = part(1, 0, 1), Icon = part(1, 1, 1),
    ProgressCircle = part(1, 1, 1), GetVisibility = function(self) return self.visibility end,
    GetRenderOpacity = function() return 1 end })
marker.ContentBox = object("Content", { opacity = 0.2, GetRenderOpacity = function(self) return self.opacity end,
    SetRenderOpacity = function(self, v) self.opacity = v end })
local material = { thickness = 0.07, K2_GetScalarParameterValue = function(self) return self.thickness end,
    SetScalarParameterValue = function(self, _, v) self.thickness = v end }
marker.ProgressCircle.GetDynamicMaterial = function() return material end
FName = function(name) return name end
local function icon() return marker.Icon.ColorAndOpacity end
a.body.BP_InteractionTarget.TargetMarker = marker
A.widget = marker
frame()
assert(A.widget == marker and marker.OpacityAlpha == 1, "the game's marker stays, in full strength")
assert(near(icon().R, red.R) and near(icon().G, red.G), "in our red")
assert(near(marker.Background.ColorAndOpacity.R, red.R * 2) and marker.Background.ColorAndOpacity.A == 0.7, "tint evened out")
assert(near(marker.ProgressCircle.ColorAndOpacity.G, 0.16) and near(material.thickness, 0.1), "loot progress: light red, thicker")
assert(marker.OpacityInterpSpeed < 0.001 and marker.ContentBox.opacity == 1, "bright, and the game does not dim it meanwhile")
marker.OpacityAlpha = 0.2; marker.ContentBox.opacity = 0.2; frame()
assert(marker.OpacityAlpha == 1 and marker.OpacityInterpSpeed == 30, "low again: the game raises it itself")
marker.ContentBox.opacity = 1; frame()
assert(marker.OpacityInterpSpeed < 0.001, "and then stops")
time = time + 2.4; frame()
assert(B.widget.opacity > 0.3 and B.widget.opacity < 0.4, "far away: fading")
assert(icon().G > 0.6 and icon().G < 0.7, "close by: turning white")
time = time + 0.7; frame()
assert(B.widget == nil and not B.visible and not B.ticks, "holder empty and as before")
assert(A.widget == marker and icon().G == 1 and marker.Background.ColorAndOpacity.R == 1, "as the game had it")
assert(marker.ProgressCircle.ColorAndOpacity.G == 1 and near(material.thickness, 0.07) and marker.OpacityInterpSpeed == 10,
    "progress ring and dimming as before")
-- the player leaves: our icon, and the marker is white for its next target
press()
assert(near(icon().G, red.G))
marker.visibility = 1; A.widget = nil; frame()
assert(A.widget and A.widget ~= marker and icon().G == 1 and marker.OpacityInterpSpeed == 10, "own icon instead, marker restored")
time = time + 3.1; frame()
assert(A.widget == nil, "the game had emptied the holder")
A.widget = marker; press()
assert(A.widget ~= marker, "own icon in place of the collapsed marker")
time = time + 3.1; frame()
assert(A.widget == marker, "the collapsed marker is put back")
press(); marker.visibility = 4; frame()
assert(A.ticks and A.widget == marker and near(icon().G, red.G), "and back")
paused = true; frame()
assert(B.widget == nil and A.widget == marker and icon().G == 1, "the pause menu hides the icons")
press(); assert(lit() == 0, "no ping in the pause menu")
paused = false; controller.bShowMouseCursor = true
press(); assert(lit() == 0, "no ping in the inventory")
controller.bShowMouseCursor = false
open(a, false); press(); assert(lit() == 2, "a cancelled opening does not count")
open(a, true); press(); assert(lit() == 1 and B.widget, "opened body")
-- a body unloaded during the ping
byPath["/Game/Map.Map:PersistentLevel.BP_AI_2"] = nil
frame(); all = { a }
local text = press()
assert(text == "", "no messages without an error: " .. text)

------------------------------------------------------------------------------
-- The key as an action of the game, and its row on the page KEYBINDINGS
------------------------------------------------------------------------------
raid = nil -- no ping needed here
local made, subsystem, adds = {}, nil, 0
local instances = {}
local oldFind, oldAll = StaticFindObject, FindAllOf
subsystem = object("Input", { AddMappingContext = function(_, context, _, options)
    assert(options.bNotifyUserSettings and not options.bIgnoreAllPressedKeysUntilRelease)
    adds = adds + 1
    instances[context.action] = { LastTriggeredWorldTime = 0 }
end })
StaticFindObject = function(path)
    if made[path] then return made[path] end
    if path:find("SubsystemBlueprintLibrary") then
        return object("Library", { GetLocalPlayerSubSystemFromPlayerController = function() return subsystem end })
    end
    if path:find("PersistentLevel.Input.") then return nil end
    if path:find("GeneralFunctionLibrary") then
        return object("General", { GetGameLanguage = function() return { ToString = function() return "German" end } end })
    end
    return oldFind(path)
end
local function name(text) return { ToString = function() return text end } end
FName, FText = name, name
StaticConstructObject = function(class, outer, named)
    local o = object(named and outer.path:match("PersistentLevel%.(.+)$") .. "." .. named:ToString() or "X")
    o.path = o.GetFullName():match("^%S+ (.+)$")
    if named then made[o.path] = o end
    if class.GetFullName():find("InputMappingContext") then
        o.MapKey = function(self, action, key) self.action, self.key = action, key.KeyName:ToString() end
    end
    return o
end
subsystem.path = subsystem.GetFullName():match("^%S+ (.+)$")
byPath[subsystem.path] = nil
local ACTION = "InputAction_41_F0CC631D427AFF1C0FB2849BA41B6025"
local MAPPED = "PlayerMappedName_60_D667E47C4761808F2AAD738F1F328FEA"
local SHARED = "SharedMapNames_36_5CBDF9164EB56DD12D6284A790DF7005"
local function player(n)
    local c = object("PC_" .. n, { PlayerInput = object("PlayerInput", { EnhancedActionMappings = {},
        ActionInstanceData = { Contains = function(_, a) return instances[a] ~= nil end,
            Find = function(_, a) return { get = function() return instances[a] end } end } }) })
    byPath[c.GetFullName():match("^%S+ (.+)$")] = c
    return c
end
local pressed = 0
raid = nil
local ready = {}
local function helperTable()
    local function try(fn) local ok, v = pcall(fn); if ok then return v end end
    local function valid(x) return x ~= nil and try(function() return x:IsValid() end) == true end
    return { try = try, valid = valid, field = function(x, k) return x and try(function() return x[k] end) end,
        shortName = function(x) return valid(x) and x:GetFullName():match("([^%.:/ ]+)$") or nil end,
        address = function(x) return valid(x) and x:GetAddress() or nil end, log = function(t) ready[#ready + 1] = t end }
end
local dir = "Test_C/Binaries/Win64/ue4ss/Mods/PingTheDead/Scripts/"
local input = dofile(dir .. "input.lua")(helperTable())
local watch
local watchers = {}
NotifyOnNewObject = function(path, fn) watchers[path:match("(%w+)Settings_C")] = fn; watch = watchers.Keybinds end
local ini = os.tmpname()
local shared = helperTable()
shared.path = ini
shared.settings = dofile(dir .. "settings.lua")(shared)
local menu = dofile(dir .. "menu.lua")(shared)
assert(menu.label() == "Tote anpingen")
local first = player(1)
input.check(first, "Ping"); assert(not input.ready() and adds == 1)
input.check(first, "Ping"); assert(input.ready() and adds == 1, "ready once the game has the action")
local action = input.action()
assert(action.PlayerMappableKeySettings.Name:ToString() == "PingTheDead" and action.bConsumeInput == false)
assert(not input.pressed()); assert(not input.pressed())
do -- a game that takes the action late, after all attempts
    local slow = player(9)
    local real = instances[action]; instances[action] = nil
    local add = subsystem.AddMappingContext
    subsystem.AddMappingContext = function() adds = adds + 1 end
    for _ = 1, 100 do input.check(slow, "Ping") end
    assert(adds == 4 and not input.ready(), "three attempts only")
    instances[action] = real; input.check(slow, "Ping")
    assert(input.ready(), "still noticed later")
    subsystem.AddMappingContext, adds = add, 1
    input.check(first, "Ping"); input.check(first, "Ping"); adds = 1
    assert(input.ready() and not input.pressed())
end
instances[action].LastTriggeredWorldTime = 12
assert(input.pressed() and not input.pressed(), "one press, one ping")
local second = player(2)
input.check(second, "Ping"); assert(not input.ready() and adds == 2, "added again on the next map")
input.check(second, "Ping"); assert(input.ready() and input.action() == action, "the same action")
assert(not input.pressed(), "an old press does not count")
-- the row
local function row(actionObject)
    local r = object("Row", { BarType = 4, GetClass = function()
        return object("RowClass", { GetFName = function() return name("WB_SingleSettingBar_C") end }) end,
        TypeSwitcher = { GetActiveWidgetIndex = function() return 0 end, SetActiveWidgetIndex = function() end },
        SettingBar = { LabelSettings_17_C0FB3CF442EE50582D14F7910343E95C = {} },
        On_WidgetConstructed = function(self) self.built = #self.KeyBindings; self.Container.opacity = 0 end,
        Container = { SetRenderOpacity = function(self, v) self.opacity = v end },
        LabelText = { SetText = function(self, t) self.text = t:ToString() end }, Slot = object("Slot", { Padding = 1 }) })
    if actionObject then r.KeyBindings = { { [ACTION] = actionObject, [MAPPED] = name("x"), [SHARED] = {} } } end
    return r
end
local children = { row(object("IA_LowReady")), row(object("IA_Chat")) }
local page = object("Page", { SettingsContainer = object("Container", {
    GetChildrenCount = function() return #children end, GetChildAt = function(_, i) return children[i + 1] end,
    AddChild = function(_, child) children[#children + 1] = child
        return object("Slot", { SetPadding = function() end, SetSize = function() end,
            SetHorizontalAlignment = function() end, SetVerticalAlignment = function() end }) end }) })
library.Create = function()
    -- like UE4SS: assigning a list copies its elements
    local r = row()
    return setmetatable(r, { __newindex = function(t, k, v)
        if k == "KeyBindings" then v = { { [ACTION] = v[1][ACTION], [MAPPED] = v[1][MAPPED], [SHARED] = {} } } end
        rawset(t, k, v)
    end })
end
FindAllOf = function(n) return n == "WB_KeybindsSettings_C" and { page } or oldAll(n) end
watch()
for _ = 1, 5 do menu.frame(input, function() return second end) end
assert(#children == 3, "one row added: " .. table.concat(ready, " | "))
assert(children[3].KeyBindings[1][ACTION] == action and children[3].KeyBindings[1][MAPPED]:ToString() == "PingTheDead")
assert(children[1].KeyBindings[1][ACTION] ~= action and children[3].LabelText.text == "Tote anpingen")
assert(children[3].built == 1 and children[3].Container.opacity == 1, "button made by the game, row visible")
watch()
for _ = 1, 5 do menu.frame(input, function() return second end) end
assert(#children == 3, "not added twice")
do -- the key starts to work after the page was made
    local refreshed = 0
    byPath[children[3]:GetFullName():match("^%S+ (.+)$")] = children[3]
    children[3].Refresh_Keybinding = function() refreshed = refreshed + 1 end
    menu.refreshKey()
    assert(refreshed == 1, "the row shows the key again")
end
-- the sliders
local function class(n) return function() return object(n, { GetFName = function() return name(n) end }) end end
local function gameplay()
    local function heading(n) return object(n, { GetClass = class("W_InventorySection_C"), Slot = object("Slot") }) end
    local model, stamina, other, tongue = row(), row(), row(), row()
    model.BarType = 2
    for i, r in ipairs({ model, stamina, other, tongue }) do
        r.GetFullName = function() return "Class Own" .. i end
        r.Slot = object("Slot")
    end
    -- "Other": the section of EasySightCycle; then the language and the slider that is copied
    local list = { heading("Immersion"), stamina, heading("OtherHead"), other,
        object("Gap", { GetClass = class("Spacer"), Slot = object("Slot") }), heading("LanguageHead"), tongue, model }
    return object("GameplayPage", { ViewmodelFOV = model, ToggleStaminaAndHealth = stamina, list = list,
        before = { table.unpack(list) }, SettingsContainer = object("Box", {
        GetChildrenCount = function() return #list end, GetChildAt = function(_, i) return list[i + 1] end,
        RemoveChild = function(_, child)
            for i, c in ipairs(list) do if c == child then
                -- as in the game: the row has no slot any more, and passing on
                -- anything read from this empty object crashes UE4SS
                child.Slot = setmetatable({}, { __index = function(_, key)
                    if key == "IsValid" then return function() return false end end
                    error("CRASH: " .. key .. " of an empty slot")
                end })
                return table.remove(list, i)
            end end
            error("not in the list")
        end,
        AddChild = function(_, child) list[#list + 1] = child
            return object("Slot", { SetPadding = function() end, SetSize = function() end,
                SetHorizontalAlignment = function() end, SetVerticalAlignment = function() end }) end }) })
end
local rows = 0
library.Create = function(_, _, kind)
    if kind.GetFullName():find("Section") then
        return object("Head2", { GetClass = class("W_InventorySection_C"),
            SectionNameText = { SetText = function(self, t) self.text = t:ToString() end } })
    end
    rows = rows + 1
    local r = row()
    local path = "SliderRow" .. rows
    r.GetFullName = function() return "Class " .. path end
    byPath[path] = r
    r.KeyBindings = {}
    r.SliderWidget = { SetValue = function(_, v) r.DefaultValue = v end }
    return r
end
local one, two = gameplay(), gameplay()
FindAllOf = function(n) return n == "WB_GameplaySettings_C" and { one, two } or oldAll(n) end
local function run(n) for _ = 1, n do menu.frame(input, function() return second end) end end
watchers.Gameplay(); run(5)
watchers.Gameplay(); run(5)
for _, page in ipairs({ one, two }) do
    for i, widget in ipairs(page.before) do
        assert(page.list[i <= 4 and i or i + 3] == widget, "the game's rows keep their order: " .. i)
    end
end
assert(#one.list == 11 and #two.list == 11, "heading and two sliders, once per page: " .. table.concat(ready, " | "))
local seconds, minutes = one.list[6], one.list[7] -- below the other mod, above the language
assert(seconds.DefaultValue == 3 and seconds.MaxSliderRange == 5 and seconds.LabelText.text == "Anzeigedauer (Sekunden)")
assert(minutes.DefaultValue == 5 and minutes.MaxSliderRange == 10 and minutes.built and minutes.Container.opacity == 1)
seconds.DefaultValue = 4.5000001; run(30)
assert(shared.settings.get("ping_seconds") == 4.5 and two.list[6].DefaultValue == 4.5, "taken over and shown on both pages")
run(100)
assert(shared.settings.get("ping_seconds") == 4.5)
local again = dofile(dir .. "settings.lua")(shared)
assert(again.get("ping_seconds") == 4.5 and again.get("kill_minutes") == 5, "saved")
minutes.DefaultValue = 9; run(10); byPath = {}; run(100)
assert(dofile(dir .. "settings.lua")(shared).get("kill_minutes") == 9, "saved when the page closes right after")
os.remove(ini)
io.write("ping-test: ok\n")
