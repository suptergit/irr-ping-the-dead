--[[ The mod's rows in the game's settings, all made from the game's own row:
  - KEYBINDINGS, at the end: "Ping the Dead". Only the action and the name
    behind its button are ours; choosing, showing, saving and resetting the
    key is all the game's.
  - GAMEPLAY, above the language: a section with two sliders (settings.lua).
Rows are found again by their path; no widget is kept. ]]

local PAGES = "/Game/Blueprints/UICore/Widgets/Settings/%s.%s_C"
local TITLE = { en = "Ping the Dead", de = "Tote anpingen" }
-- fields of the game's Struct_SettingBar and Struct_InputKeyInfo
local LABEL, TEXT = "LabelSettings_17_C0FB3CF442EE50582D14F7910343E95C", "Text_3_4CDF99D140A67A062FBAA99D135648EC"
local ACTION = "InputAction_41_F0CC631D427AFF1C0FB2849BA41B6025"
local MAPPED = "PlayerMappedName_60_D667E47C4761808F2AAD738F1F328FEA"
local SHARED = "SharedMapNames_36_5CBDF9164EB56DD12D6284A790DF7005"
local MODEL = "IA_LowReady" -- the key row that is copied: one key, one name
local SLIDER = 2 -- Enum_SettingBarType
local FIRST, AGAIN, TRIES = 3, 20, 60 -- frames until the first look, between looks, looks
local POLL, REST = 10, 6 -- frames between two looks at the sliders; looks without a change before saving

return function(o)
    local try, valid, field, shortName, address = o.try, o.valid, o.field, o.shortName, o.address
    local log, settings = o.log, o.settings
    local menu = {}
    local keyRows, sliders = {}, {} -- paths of rows; { path, option, last }
    local untilPoll, rest = POLL, nil

    local function language()
        local name = try(function()
            return StaticFindObject("/Script/Test_C.Default__GeneralFunctionLibrary"):GetGameLanguage():ToString():lower()
        end) or ""
        return (name:find("^de") or name == "german") and "de" or "en"
    end
    function menu.label() return TITLE[language()] end

    local function className(widget)
        return try(function() return widget:GetClass():GetFName():ToString() end)
    end
    local function pathOf(widget)
        return try(function() return widget:GetFullName():match("^%S+ (.+)$") end)
    end
    local function binding(row)
        return try(function() return #row.KeyBindings > 0 and row.KeyBindings[1] or nil end)
    end
    local function create(page, class, controller)
        local widget = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary"):Create(page, class, controller)
        assert(valid(widget), "widget not created")
        return widget
    end

    -- Adds a widget at the end of the list, laid out like another one. That
    -- one's slot has to be read before it is taken out of the list: the padding
    -- of an empty slot crashes UE4SS, and pcall does not help.
    local function append(container, widget, layout)
        assert(valid(layout), "no slot to copy the layout from")
        local slot = container:AddChild(widget)
        assert(valid(slot), "widget not added")
        slot:SetPadding(layout.Padding)
        slot:SetSize(layout.Size)
        slot:SetHorizontalAlignment(layout.HorizontalAlignment)
        slot:SetVerticalAlignment(layout.VerticalAlignment)
    end

    -- The game's own call for its rows: it makes the button or the slider,
    -- writes the title and hides the row until the page shows it
    local function finish(row, label)
        row:On_WidgetConstructed()
        row.LabelText:SetText(label)
        row.Container:SetRenderOpacity(1)
    end
    local function title(row, model, text)
        local label = FText(text)
        row.BarType = model.BarType
        row.LabelContainerWidth = model.LabelContainerWidth
        row.DescriptionText = FText("")
        row.Title = label
        row.SettingBar[LABEL][TEXT] = label
        return label
    end

    --------------------------------------------------------------------------
    -- Both return true when the page has its rows, false when it is not ready
    --------------------------------------------------------------------------

    local function addKeyRow(page, controller, input)
        local container, action = field(page, "SettingsContainer"), input.action()
        -- without the key in use the button would show "None"
        if not valid(container) or not action or not input.ready() then return false end
        local model, lastRow
        for index = 0, container:GetChildrenCount() - 1 do
            local row = container:GetChildAt(index)
            local used = valid(row) and field(binding(row), ACTION)
            if valid(used) then
                if address(used) == address(action) then return true end
                if shortName(used) == MODEL then model = row end
                lastRow = row
            end
        end
        if not model then return false end

        local row = create(page, model:GetClass(), controller)
        local label = title(row, model, menu.label())
        -- UE4SS copies the game's list properly; one written from Lua may crash
        row.KeyBindings = model.KeyBindings
        assert(#row.KeyBindings == 1, "key list not copied")
        local info = row.KeyBindings[1]
        info[ACTION] = action
        info[MAPPED] = FName(input.name)
        if #info[SHARED] > 0 then info[SHARED]:Empty() end
        assert(address(field(row.KeyBindings[1], ACTION)) == address(action), "action not taken over")
        assert(shortName(field(binding(model), ACTION)) == MODEL, "the copied row has changed")
        append(container, row, lastRow.Slot)
        finish(row, label)
        keyRows[#keyRows + 1] = pathOf(row)
        return true
    end

    local function addSliders(page, controller)
        local container, model = field(page, "SettingsContainer"), field(page, "ViewmodelFOV")
        if not valid(container) or not valid(model) then return false end
        -- The section goes in front of the first spacer after the immersion rows.
        -- EasySightCycle and GrenadeWheel add theirs right after the last of
        -- those rows, so ours stays below them whichever mod comes first.
        local last = address(field(page, "ToggleStaminaAndHealth"))
        local heading, passed
        local tail = {} -- what comes after our section
        for index = 0, container:GetChildrenCount() - 1 do
            local child = container:GetChildAt(index)
            local class, path = className(child), pathOf(child)
            for _, slider in ipairs(sliders) do
                if slider.path == path then return true end
            end
            if class == "W_InventorySection_C" and not passed then heading = child end
            if last and address(child) == last then passed = true end
            if #tail > 0 or (passed and class == "Spacer") then
                tail[#tail + 1] = { widget = child, slot = child.Slot }
            end
        end
        assert(heading and #tail > 0, "place for the section not found")
        local headingSlot, rowSlot = heading.Slot, model.Slot
        assert(valid(headingSlot) and valid(rowSlot), "no slots to copy")
        for _, entry in ipairs(tail) do assert(valid(entry.slot), "a row without a slot") end

        -- made first, so that the list is only touched when all is there
        local de = language()
        local section = create(page, heading:GetClass(), controller)
        local rows = {}
        for i, option in ipairs(settings.list) do
            local row = create(page, model:GetClass(), controller)
            local label = title(row, model, option[de])
            assert(row.BarType == SLIDER, "the copied row is no slider")
            row.MinSliderRange, row.MaxSliderRange = option.least, option.most
            row.FractionalDigits = option.digits
            row.DefaultValue = option.value
            rows[i] = { row = row, label = label, option = option }
        end

        -- UMG can only add at the end: the rest is taken out and put back,
        -- in any case, or the game's own settings would be missing
        for _, entry in ipairs(tail) do container:RemoveChild(entry.widget) end
        local ok, problem = pcall(function()
            append(container, section, headingSlot)
            for _, entry in ipairs(rows) do append(container, entry.row, rowSlot) end
        end)
        for _, entry in ipairs(tail) do
            local back, why = pcall(append, container, entry.widget, entry.slot)
            if not back then log("Row not put back properly: " .. tostring(why)) end
        end
        assert(ok, problem)

        section.SectionNameText:SetText(FText(menu.label()))
        for _, entry in ipairs(rows) do
            local row, option = entry.row, entry.option
            finish(row, entry.label)
            row.SliderWidget:SetValue(option.value)
            sliders[#sliders + 1] = { path = pathOf(row), option = option, last = option.value }
        end
        return true
    end

    --------------------------------------------------------------------------

    local pages = {
        { class = "WB_KeybindsSettings", add = addKeyRow },
        { class = "WB_GameplaySettings", add = addSliders },
    }
    for _, page in ipairs(pages) do
        if NotifyOnNewObject then
            local ok, problem = pcall(NotifyOnNewObject, PAGES:format(page.class, page.class),
                function() page.wait, page.tries = FIRST, 0 end)
            if not ok then log(page.class .. " not watched: " .. tostring(problem)) end
        end
    end

    local function look(page, input, controllerOf)
        page.wait = page.wait - 1
        if page.wait > 0 then return end
        page.wait, page.tries = nil, page.tries + 1
        local controller, done = controllerOf(), true
        if not valid(controller) then
            done = false
        else
            for _, widget in ipairs(FindAllOf(page.class .. "_C") or {}) do
                if valid(widget) and not (shortName(widget) or ""):find("Default__", 1, true) then
                    local ok, result = pcall(page.add, widget, controller, input)
                    if not ok then log(page.class .. ", rows not added: " .. tostring(result))
                    elseif not result then done = false end
                end
            end
        end
        if not done then
            if page.tries < TRIES then page.wait = AGAIN else log(page.class .. ": not ready, no rows added") end
        end
    end

    -- A slider was moved: takes the value over, shows it in other copies of
    -- the page and saves it once it rests
    local function readSliders()
        local changed = false
        for index = #sliders, 1, -1 do
            local slider = sliders[index]
            local row, option = StaticFindObject(slider.path), slider.option
            local value = valid(row) and field(row, "DefaultValue")
            if type(value) ~= "number" then
                table.remove(sliders, index)
            else
                value = settings.round(option, value)
                if value ~= slider.last then
                    slider.last = value
                    if value ~= option.value then option.value, changed = value, true end
                elseif value ~= option.value then
                    row.DefaultValue = option.value
                    row.SliderWidget:SetValue(option.value)
                    slider.last = settings.round(option, field(row, "DefaultValue") or option.value)
                end
            end
        end
        if changed then rest = REST
        elseif rest then
            rest = rest - 1
            if rest <= 0 or #sliders == 0 then
                rest = nil
                settings.save()
            end
        end
    end

    -- The key works on this map: rows made before that still show "None"
    function menu.refreshKey()
        for index = #keyRows, 1, -1 do
            local row = StaticFindObject(keyRows[index])
            if valid(row) then
                local ok, problem = pcall(function() row:Refresh_Keybinding() end)
                if not ok then log("Key row not refreshed: " .. tostring(problem)) end
            else
                table.remove(keyRows, index)
            end
        end
    end

    -- Every frame; works only just after a page was made and while it exists
    function menu.frame(input, controllerOf)
        for _, page in ipairs(pages) do
            if page.wait then look(page, input, controllerOf) end
        end
        if #sliders == 0 and not rest then return end
        untilPoll = untilPoll - 1
        if untilPoll > 0 then return end
        untilPoll = POLL
        readSliders()
    end

    return menu
end
