--[[ The red icons. Every body carries a holder for the game's loot marker (a
screen space WidgetComponent) at any distance; the game fills it only within
a few metres. One icon per body, always in that holder:
  - far away our own, with the same picture, ring and size;
  - where the game shows its marker, that marker, red and in full strength.
    It must stay in the holder: without it the game does not start looting.
    Its progress ring is a lighter red. At the end all is as the game had it.
No object is kept between frames: bodies are found again by their path, and
the holder itself keeps the icon alive. ]]

-- a small finished widget of the game; its content is replaced by the icon
local HOST = "/Game/Blueprints/InventorySystem/Widgets/NEW_UI/Widgets/W_IRR_Line.W_IRR_Line_C"
local RING = "/Game/ThirdParty/CMG/Textures/ProgressCircle/M_ProgressCircle_Background.M_ProgressCircle_Background"
-- only if a body's loot option cannot be read
local PICTURE = "/Game/ThirdParty/UltimateShooterKit/USK/UserInterface/Textures/Interactables/checked.checked"
-- viewport units, they grow with the resolution (50 = 66 px at 1440p)
local SIZE, MARGIN = 50, 6
-- The red (225, 33, 33 on the screen) in linear values. With the distance it
-- loses up to three quarters of its saturation, at the same brightness.
local RED, REST = 0.753, 0.0152
local NEAR, FAR, LOSS = 5, 150, 0.75 -- metres, metres, share
local FULL = 0.4       -- share of the time at full strength, then it fades
-- The loot progress during a ping: lighter, and as thick as the ring under it
-- (the game draws it with 0.07 on a ring of 0.1)
local PROGRESS = { R = 1, G = 0.16, B = 0.16 }
local THICKNESS = 0.1
local FROZEN, QUICK = 0.0001, 30 -- speeds at which the game changes the opacity of its marker
local COLLAPSED, HIDDEN, HIT_TEST_INVISIBLE = 1, 2, 3 -- ESlateVisibility
local CENTER = 2 -- EHorizontalAlignment, EVerticalAlignment

local function colorAt(distance)
    local loss = LOSS * math.max(0, math.min(1, (distance - NEAR) / (FAR - NEAR)))
    local grey = 0.2126 * RED + 0.7874 * REST
    local rest = REST + (grey - REST) * loss
    return { R = RED + (grey - RED) * loss, G = rest, B = rest, A = 1 }
end

return function(o)
    local try, valid, field, log = o.try, o.valid, o.field, o.log
    local overlay = {}
    local shown -- { marks, started, seconds }

    local function asset(path)
        local found = StaticFindObject(path)
        if not valid(found) then found = try(function() return LoadAsset(path) end) end
        if not valid(found) then found = StaticFindObject(path) end
        return valid(found) and found or nil
    end

    -- What the game shows for this body: picture, whether it is a material,
    -- size of the ring and size of the picture inside it.
    -- target: the body's InteractionTarget, only used during this call
    local function lootMarker(target)
        local count = try(function() return #target.InteractionOptions end) or 0
        for index = 1, math.min(count, 4) do
            local setting = try(function() return target.InteractionOptions[index].DefaultDisplaySetting.MarkerSetting end)
            local isMaterial = try(function() return setting.UseMaterialAsTexture end) == true
            local picture = try(function() return setting[isMaterial and "Material" or "Texture"] end)
            if valid(picture) then
                local size = try(function() return setting.MarkerSize end)
                local margin = try(function() return setting.MarginPadding.Left end)
                if type(size) ~= "number" or type(margin) ~= "number" or size <= 2 * margin or size > 200 then
                    size, margin = SIZE, MARGIN
                end
                return picture, isMaterial, size, size - 2 * margin
            end
        end
        log("Loot option not readable, usual picture taken")
        return asset(PICTURE), false, SIZE, SIZE - 2 * MARGIN
    end

    -- One icon: ring and picture on top of each other, both centred. The size
    -- comes from a box: an image alone falls back to 32 units.
    local function build(controller, look, color)
        local create = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
        local host = create:Create(controller, look.class, controller)
        assert(valid(host), "host widget not created")
        local tree = host.WidgetTree
        local root = StaticConstructObject(StaticFindObject("/Script/UMG.Overlay"), tree)
        local imageClass, boxClass = StaticFindObject("/Script/UMG.Image"), StaticFindObject("/Script/UMG.SizeBox")
        local function layer(size, resource, isMaterial)
            local image = StaticConstructObject(imageClass, tree)
            if isMaterial then image:SetBrushFromMaterial(resource) else image:SetBrushFromTexture(resource, false) end
            image:SetColorAndOpacity(color)
            local box = StaticConstructObject(boxClass, tree)
            box:SetWidthOverride(size)
            box:SetHeightOverride(size)
            box:AddChild(image)
            local slot = root:AddChildToOverlay(box)
            slot:SetHorizontalAlignment(CENTER)
            slot:SetVerticalAlignment(CENTER)
        end
        if look.ring then layer(look.ringSize, look.ring, true) end
        layer(look.pictureSize, look.picture, look.isMaterial)
        tree.RootWidget = root
        host:SetVisibility(HIT_TEST_INVISIBLE)
        return host
    end

    -- The body's holder and, if there is one, the game's marker
    local function parts(mark)
        local actor = StaticFindObject(mark.path)
        local target = valid(actor) and try(function() return actor.BP_InteractionTarget end)
        local holder = valid(target) and try(function() return target.WidgetComponent end)
        if not valid(holder) then return nil end
        local marker = try(function() return target.TargetMarker end)
        return holder, valid(marker) and marker or nil
    end

    local function held(holder)
        local widget = try(function() return holder:GetUserWidgetObject() end)
        if valid(widget) then return widget, widget:GetAddress() end
    end

    -- Is the red icon of this body still in its holder?
    local function ownIcon(mark, holder)
        local widget, at = held(holder)
        return mark.icon ~= nil and at == mark.icon and widget or nil
    end

    local function onScreen(marker)
        local state = marker and try(function() return marker:GetVisibility() end)
        return type(state) == "number" and state ~= COLLAPSED and state ~= HIDDEN
    end

    -- Empties the holder, or hands it to the game's marker
    local function giveBack(mark, holder, marker)
        local icon = ownIcon(mark, holder)
        mark.icon = nil
        if not icon then return end -- the game has already filled or emptied it
        icon:SetVisibility(COLLAPSED)
        -- the game leaves its marker in the holder, collapsed, when the player
        -- walks away; it has to be there again
        local shows = onScreen(marker)
        holder:SetWidget(marker and (shows or marker:GetAddress() == mark.before) and marker or nil)
        if shows then return end -- in use, so the holder stays awake
        if mark.wasHidden then holder:SetVisibility(false, false) end
        if mark.wasAsleep then holder:SetComponentTickEnabled(false) end
    end

    -- The game's markers that are red at the moment: address -> { frame, and
    -- per part the game's own colour and the one set here }. Numbers only.
    local PARTS = { "Background", "Background_Fade", "Icon", "ProgressCircle" }
    local red, frameNumber = {}, 0

    local function numbers(fn)
        return try(function()
            local c = fn()
            local r, g, b, a = c.R, c.G, c.B, c.A
            if type(r) == "number" and type(g) == "number" and type(b) == "number" and type(a) == "number" then
                return { R = r, G = g, B = b, A = a }
            end
        end)
    end
    local function same(a, b)
        return a and b and math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) + math.abs(a.A - b.A) < 0.004
    end

    -- strength 1: our red, 0: as the game has it
    local function paintMarker(mark, marker, strength)
        local at = marker:GetAddress()
        local entry = red[at] or {}
        red[at] = entry
        entry.frame = frameNumber
        for _, name in ipairs(PARTS) do
            local image = field(marker, name)
            local now = valid(image) and numbers(function() return image.ColorAndOpacity end)
            if now then
                local part = entry[name] or {}
                entry[name] = part
                local color = name == "ProgressCircle" and PROGRESS or mark.color
                -- anything we have not set is the game's own colour
                if not part.own or not same(now, part.set) then part.own = now end
                -- the image multiplies it by the tint of its picture
                local tint = numbers(function() return image.Brush.TintColor.SpecifiedColor end)
                local set = { A = part.own.A }
                for _, channel in ipairs({ "R", "G", "B" }) do
                    local by = tint and tint[channel] > 0.05 and tint[channel] or 1
                    set[channel] = part.own[channel] + (color[channel] / by - part.own[channel]) * strength
                end
                part.set = set
                image:SetColorAndOpacity(set)
            end
        end
        -- the progress ring as thick as the ring under it
        pcall(function()
            local material = field(marker, "ProgressCircle"):GetDynamicMaterial()
            local thickness = FName("CircleThickness")
            if not entry.thickness then
                local own = material:K2_GetScalarParameterValue(thickness)
                if type(own) ~= "number" or own <= 0 then return end
                entry.thickness = own
            end
            material:SetScalarParameterValue(thickness, entry.thickness + (THICKNESS - entry.thickness) * strength)
        end)
        -- Without the focus the game keeps setting the wanted opacity
        -- (OpacityAlpha) to 0.2 and moves the real one there. So the real one
        -- is raised and the moving stopped; it goes on at the end of the ping.
        local alpha, speed = field(marker, "OpacityAlpha"), field(marker, "OpacityInterpSpeed")
        if type(alpha) == "number" and type(speed) == "number" then
            local real = 1
            for _, widget in ipairs({ marker, field(marker, "ContentBox") or false }) do
                local opacity = valid(widget) and try(function() return widget:GetRenderOpacity() end)
                if type(opacity) == "number" and opacity < 0.98 then
                    real = math.min(real, opacity)
                    widget:SetRenderOpacity(1)
                end
            end
            if not entry.speed then entry.speed = speed end
            -- raised before and low again: the game has its own count of it,
            -- so it has to do the raising itself
            local wanted = real < 1 and entry.raised and QUICK or FROZEN
            if real < 1 then entry.raised = true end
            marker.OpacityInterpSpeed = wanted
            if alpha < 1 then marker.OpacityAlpha = 1 end
        end
    end

    -- Gives markers their own colours back: all, or those that no body has
    -- used in this frame (the game lends its few markers to other targets)
    local function restore(all)
        local due = false
        for _, entry in pairs(red) do due = due or all or entry.frame ~= frameNumber end
        if not due then return end
        for _, marker in ipairs(FindAllOf("W_InteractionTargetMarker_C") or {}) do
            local entry = valid(marker) and red[marker:GetAddress()]
            if entry and (all or entry.frame ~= frameNumber) then
                for _, name in ipairs(PARTS) do
                    local image, part = field(marker, name), entry[name]
                    if part and valid(image) then pcall(function() image:SetColorAndOpacity(part.own) end) end
                end
                if entry.speed then pcall(function() marker.OpacityInterpSpeed = entry.speed end) end
                if entry.thickness then
                    pcall(function()
                        marker.ProgressCircle:GetDynamicMaterial():SetScalarParameterValue(FName("CircleThickness"),
                            entry.thickness)
                    end)
                end
            end
        end
        for at, entry in pairs(red) do
            if all or entry.frame ~= frameNumber then red[at] = nil end
        end
    end

    function overlay.clear()
        local old = shown
        shown = nil
        if not old then return end
        for _, mark in ipairs(old.marks) do
            local ok, problem = pcall(function()
                local holder, marker = parts(mark)
                if holder then giveBack(mark, holder, marker) end
            end)
            if not ok then log("Icon not removed: " .. tostring(problem)) end
        end
        restore(true)
    end

    function overlay.active() return shown ~= nil end

    -- One body, one frame
    local function update(mark, controller, strength)
        local holder, marker = parts(mark)
        if not holder then return end
        if onScreen(marker) then
            giveBack(mark, holder, marker)
            return paintMarker(mark, marker, strength)
        end
        local icon = ownIcon(mark, holder)
        if not icon then
            icon = build(controller, shown.look(), mark.color)
            local _, before = held(holder)
            mark.before, mark.wasHidden, mark.wasAsleep = before, nil, nil
            holder:SetWidget(icon)
            mark.icon = icon:GetAddress()
        end
        if holder:IsVisible() ~= true then
            mark.wasHidden = true
            holder:SetVisibility(true, false)
        end
        if holder:IsComponentTickEnabled() ~= true then
            mark.wasAsleep = true
            holder:SetComponentTickEnabled(true)
        end
        icon:SetRenderOpacity(strength)
    end

    -- places: list of { distance, path of the body }; now and seconds in real time
    function overlay.show(places, now, seconds)
        overlay.clear()
        local marks = {}
        for index, place in ipairs(places) do
            marks[index] = { path = place.path, color = colorAt(place.distance) }
        end
        -- pictures are looked up when an icon is built, never kept
        local function look()
            local actor = StaticFindObject(marks[1].path)
            local picture, isMaterial, ringSize, pictureSize =
                lootMarker(try(function() return actor.BP_InteractionTarget end))
            local found = { class = asset(HOST), ring = asset(RING), picture = picture, isMaterial = isMaterial,
                ringSize = ringSize, pictureSize = pictureSize }
            assert(found.class and found.picture, "host widget or loot picture not found")
            return found
        end
        shown = { marks = marks, started = now, seconds = seconds, look = look }
    end

    -- Once per frame
    function overlay.frame(controller, now)
        if not shown then return end
        local age = now - shown.started
        if age < 0 or age >= shown.seconds then return overlay.clear() end
        local part = age / shown.seconds
        local strength = part <= FULL and 1 or (1 - part) / (1 - FULL)
        frameNumber = frameNumber + 1
        for _, mark in ipairs(shown.marks) do
            update(mark, controller, strength)
        end
        restore(false)
    end

    return overlay
end
