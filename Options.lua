-- The Gear Glance window (a Legacy frame, like Petal and Forever Names), the
-- small round buttons on the backpack and the minimap that open it, its key,
-- and its page in the game's AddOns settings.

local _, A = ...

local W, H = 560, 500
local PW = W - 48            -- content width
local GAP = 10
local CW = (PW - GAP) / 2    -- card width
local RIGHT = CW + GAP
local H1, H2 = 260, 134      -- card rows
local TOP = 36               -- first control below a card title
local LABEL_X = 34           -- where a checkbox label starts (box at 10, text at +24)
local NOTE, DIM = { 0.80, 0.77, 0.70 }, { 0.5, 0.5, 0.5 }
local GOLD = { 1, 0.82, 0 }
local BUTTON_ICON = "Interface\\Icons\\INV_Misc_Spyglass_02"
local PREFIX = "|cffffd100Gear Glance|r "
local TOGGLE = "GEARGLANCE_TOGGLE" -- Bindings.xml

-- Made-up items for the preview; painted with the same code as real ones.
local SAMPLES = {
    { name = "Upgrade", icon = "Interface\\Icons\\INV_Sword_39", quality = 3, level = 42, upgrade = true,
        tip = "Item level 42, higher than what you wear in that slot." },
    { name = "BoE", icon = "Interface\\Icons\\INV_Chest_Chain_05", quality = 2, level = 35, bind = "BoE",
        tip = "Binds when equipped. You can still trade or sell it." },
    { name = "BoA", icon = "Interface\\Icons\\INV_Jewelry_Ring_03", quality = 4, level = 60, bind = "BoA",
        tip = "Bound to your account. Your other characters can use it." },
    { name = "Openable", icon = "Interface\\Icons\\INV_Box_02", quality = 1, openable = true,
        tip = "Has loot inside. Right-click it in your bags to open it." },
}

local frame, skin
local checks, updaters = {}, {}

-- Building blocks (same as Petal) ------------------------------------------------------

local function Text(parent, text, x, y, template, width, color)
    local label = parent:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, y)
    label:SetJustifyH("LEFT")
    label:SetText(text or "")
    if width then label:SetWidth(width); label:SetWordWrap(true) end
    if color then label:SetTextColor(unpack(color)) end
    return label
end
local function Note(parent, text, x, y, width)
    return Text(parent, text, x, y, "GameFontHighlightSmall", width, NOTE)
end
local function Line(parent, x, y, width, height, alpha)
    local line = parent:CreateTexture(nil, "BORDER")
    line:SetPoint("TOPLEFT", x, y)
    line:SetSize(width, height)
    line:SetColorTexture(0.68, 0.50, 0.26, alpha or 0.45)
    return line
end
local function Card(parent, title, x, y, width, height)
    local card = CreateFrame("Frame", nil, parent)
    card:SetPoint("TOPLEFT", x, y)
    card:SetSize(width, height)
    local wash = card:CreateTexture(nil, "BACKGROUND", nil, -2)
    wash:SetAllPoints()
    wash:SetColorTexture(0.25, 0.17, 0.085, 0.16)
    Line(card, 0, 0, width, 1, 0.55); Line(card, 0, -height + 1, width, 1, 0.3)
    Line(card, 0, 0, 1, height, 0.3); Line(card, width - 1, 0, 1, height, 0.3)
    card.title = Text(card, title, 12, -10, "GameFontNormal")
    Line(card, 8, -28, width - 16, 1, 0.25)
    return card
end
local function Tooltip(owner, title, body, anchor)
    owner:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, anchor or "ANCHOR_RIGHT")
        GameTooltip:SetText(title, GOLD[1], GOLD[2], GOLD[3])
        if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function Button(parent, text, x, y, width, onClick, height)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetPoint("TOPLEFT", x, y)
    button:SetSize(width, height or 22)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    skin.Button(button)
    return button
end
local function Check(parent, key, text, x, y, width)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetPoint("TOPLEFT", x, y)
    check:SetSize(26, 26)
    local label = check.Text or check.text
    label:SetFontObject("GameFontHighlight")
    label:SetText(text)
    label:SetWidth(width or 200)
    label:SetJustifyH("LEFT")
    check.label = label
    check:SetScript("OnClick", function(self)
        PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        A.SetOption(key, self:GetChecked() == true)
    end)
    checks[#checks + 1] = { key = key, check = check }
    return check
end
local function SetCheckEnabled(check, enabled)
    check:SetEnabled(enabled)
    check.label:SetTextColor(unpack(enabled and { 1, 1, 1 } or DIM))
end
-- [-] value [+]
local function Stepper(parent, x, y, valueWidth, onStep)
    local stepper = {}
    stepper.minus = Button(parent, "-", x, y, 24, function() onStep(-1) end)
    stepper.value = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    stepper.value:SetPoint("TOPLEFT", x + 24, y - 4)
    stepper.value:SetWidth(valueWidth)
    stepper.value:SetJustifyH("CENTER")
    stepper.plus = Button(parent, "+", x + 24 + valueWidth, y, 24, function() onStep(1) end)
    function stepper:SetEnabled(enabled)
        self.minus:SetEnabled(enabled); self.plus:SetEnabled(enabled)
        self.value:SetTextColor(unpack(enabled and { 1, 1, 1 } or DIM))
    end
    return stepper
end
-- One-of-several buttons: the selected one is washed gold.
local function Segmented(parent, x, y, width, choices, get, set)
    local buttons, left = {}, x
    for i, choice in ipairs(choices) do
        local button = Button(parent, choice[1], left, y, width, function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); set(choice[2])
        end)
        left = left + width + 4
        button.wash = button:CreateTexture(nil, "ARTWORK")
        button.wash:SetPoint("TOPLEFT", 4, -4); button.wash:SetPoint("BOTTOMRIGHT", -4, 4)
        button.wash:SetColorTexture(1, 0.72, 0.2, 0.2)
        buttons[i] = button
    end
    function buttons:Update(enabled)
        local current = get()
        for i, choice in ipairs(choices) do
            local selected = choice[2] == current
            self[i]:SetEnabled(enabled)
            self[i].wash:SetShown(selected and enabled)
            self[i]:GetFontString():SetTextColor(unpack(not enabled and DIM or selected and GOLD or { 0.9, 0.9, 0.9 }))
        end
    end
    return buttons
end

-- Keys ----------------------------------------------------------------------------------
-- The window's key, set right here: a keycap; click it and press a key
-- (modifiers combine, Esc cancels), right-click clears. Saved with the
-- game's key bindings.

local MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true,
    LALT = true, RALT = true, LMETA = true, RMETA = true }
local NEVER = { ENTER = true, BACKSPACE = true } -- the chat's
local keySetters, listening = {}, nil

local InCombat = A.InCombat

function A.BoundKey(action)
    local key = GetBindingKey and GetBindingKey(action)
    if not key then return nil end
    return GetBindingText and GetBindingText(key) or key
end

-- The key pressed, with its modifiers, as the bindings write it.
function A.KeyCombo(key)
    return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
        .. (IsShiftKeyDown() and "SHIFT-" or "") .. (IsMetaKeyDown and IsMetaKeyDown() and "META-" or "") .. key
end

function A.RefreshKeys()
    for _, setter in ipairs(keySetters) do setter:Update() end
end

-- Binds `key` to `action` in place of the action's old keys; nil clears.
-- Says what the key did before. Out of combat only.
function A.BindKey(action, key)
    if InCombat() then print(PREFIX .. "Not in combat."); return false end
    if not SetBinding then return false end
    for _, old in ipairs({ GetBindingKey(action) }) do SetBinding(old) end
    if key then
        local before = GetBindingAction and GetBindingAction(key)
        SetBinding(key, action)
        if before and before ~= "" and before ~= action then
            print(PREFIX .. (GetBindingText and GetBindingText(key) or key) .. " no longer: "
                .. (_G["BINDING_NAME_" .. before] or before))
        end
    end
    if SaveBindings then SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1) end
    A.RefreshKeys()
    return true
end

local function StopListening()
    local setter = listening
    listening = nil
    if setter then
        setter:SetScript("OnKeyDown", nil)
        setter:EnableKeyboard(false)
    end
    A.RefreshKeys()
end

local function Listen(setter)
    if InCombat() then print(PREFIX .. "Not in combat."); return end
    if listening then StopListening() end
    listening = setter
    setter:EnableKeyboard(true)
    if setter.SetPropagateKeyboardInput then setter:SetPropagateKeyboardInput(false) end
    setter:SetScript("OnKeyDown", function(self, key)
        if MODIFIER_KEYS[key] then return end
        if key == "ESCAPE" then StopListening(); return end
        if NEVER[key] then print(PREFIX .. "That key stays with the game."); return end
        local combo = A.KeyCombo(key)
        StopListening()
        A.BindKey(self.action, combo)
    end)
    A.RefreshKeys()
end

-- A keycap: a dark key face with a thicker front edge, the key on it.
local KEY_W, KEY_H = 110, 22
local function KeySetter(parent, action)
    local setter = CreateFrame("Button", nil, parent)
    setter.action = action
    setter:SetSize(KEY_W, KEY_H)
    setter:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local face = setter:CreateTexture(nil, "BACKGROUND")
    face:SetAllPoints()
    face:SetColorTexture(0, 0, 0, 0.4)
    Line(setter, 0, 0, KEY_W, 1, 0.4); Line(setter, 0, 0, 1, KEY_H, 0.4); Line(setter, KEY_W - 1, 0, 1, KEY_H, 0.4)
    Line(setter, 0, -KEY_H + 2, KEY_W, 2, 0.7)
    local hover = setter:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 0.72, 0.2, 0.12)
    setter.text = setter:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    setter.text:SetPoint("CENTER", 0, 1)
    function setter:Update()
        if listening == self then
            self.text:SetText("Press a key"); self.text:SetTextColor(unpack(GOLD))
        else
            local key = A.BoundKey(self.action)
            self.text:SetText(key or "Not set"); self.text:SetTextColor(unpack(key and { 1, 1, 1 } or DIM))
        end
    end
    setter:SetScript("OnClick", function(self, mouse)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        if mouse == "RightButton" then
            if listening then StopListening() end
            A.BindKey(self.action, nil)
        elseif listening == self then
            StopListening()
        else
            Listen(self)
        end
    end)
    setter:SetScript("OnHide", function(self) if listening == self then StopListening() end end)
    Tooltip(setter, _G["BINDING_NAME_" .. action] or action, "Click: set\nRight-click: clear")
    keySetters[#keySetters + 1] = setter
    setter:Update()
    return setter
end

-- Combat stops listening; keys changed in Blizzard's list show here.
local keyEvents = CreateFrame("Frame")
keyEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
keyEvents:RegisterEvent("UPDATE_BINDINGS")
keyEvents:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" and listening then StopListening() else A.RefreshKeys() end
end)

-- Cards ---------------------------------------------------------------------------------

local function BuildContent(page)
    local db = A.db

    local items = Card(page, "On bag items", 0, 0, CW, H1)
    local itemChecks = {
        Check(items, "showItemLevel", "Item level", 10, -TOP),
        Check(items, "showArrow", "Upgrade arrow", 10, -TOP - 26),
        Check(items, "showBinding", "Binding (BoE, BoA)", 10, -TOP - 82),
        Check(items, "showOpenable", "Glow on items you can open", 10, -TOP - 108),
        Check(items, "showCheapest", "Coin on cheapest, bags full", 10, -TOP - 134),
    }
    -- Sale marks work with the markings off, so this box is never greyed.
    local sellCheck = Check(items, "sellMarks", "Alt-click: sell at vendor", 10, -TOP - 160)
    Tooltip(sellCheck, "Sell at vendor", "Marked items sell at the next vendor.")
    -- Needs Auctionator's prices: greyed out without it.
    local vendorCheck = Check(items, "vendorWorth", "Vendor beats auction", 10, -TOP - 186)
    Tooltip(vendorCheck, "Vendor beats auction", "At a vendor: vendor price 80% or more of the auction price. Needs Auctionator.")
    Note(items, "Item level higher than what you wear.\nStats are not compared.", LABEL_X, -TOP - 50, CW - LABEL_X - 10)

    -- Four bag slots on a dark tray, centered in the card body, names below.
    local preview = Card(page, "Preview", RIGHT, 0, CW, H1)
    local size, step, pad = 37, 18, 12
    local trayW, trayH = #SAMPLES * size + (#SAMPLES - 1) * step + 2 * pad, size + 2 * pad
    local blockH = trayH + 8 + 10 -- tray, gap, one line of names
    local trayX = math.floor((CW - trayW) / 2)
    local trayY = -29 - math.floor((H1 - 29 - blockH) / 2)
    local tray = preview:CreateTexture(nil, "BACKGROUND", nil, -1)
    tray:SetPoint("TOPLEFT", trayX, trayY)
    tray:SetSize(trayW, trayH)
    tray:SetColorTexture(0, 0, 0, 0.35)
    Line(preview, trayX, trayY, trayW, 1, 0.3); Line(preview, trayX, trayY - trayH + 1, trayW, 1, 0.3)
    Line(preview, trayX, trayY, 1, trayH, 0.3); Line(preview, trayX + trayW - 1, trayY, 1, trayH, 0.3)
    local samples = {}
    for i, sample in ipairs(SAMPLES) do
        local x = trayX + pad + (i - 1) * (size + step)
        local button = CreateFrame("ItemButton", nil, preview)
        button:SetSize(size, size)
        button:SetPoint("TOPLEFT", x, trayY - pad)
        button:SetButtonState("NORMAL", true) -- hover only; no pressed look
        SetItemButtonTexture(button, sample.icon)
        SetItemButtonQuality(button, sample.quality)
        Tooltip(button, sample.name, sample.tip)
        local label = Note(preview, sample.name, x - step / 2, trayY - trayH - 8, size + step)
        label:SetJustifyH("CENTER")
        samples[i] = { button = button, overlay = A.MakeOverlay(button), data = sample }
    end
    updaters[#updaters + 1] = function()
        for _, sample in ipairs(samples) do
            A.Paint(sample.overlay, sample.data)
            if SetItemButtonDesaturated then SetItemButtonDesaturated(sample.button, not db.enabled) end
        end
    end

    local text = Card(page, "Text", 0, -H1 - GAP, CW, H2)
    Text(text, "Size", 12, -TOP - 6)
    local sizeStep = Stepper(text, 70, -TOP - 2, 40, function(delta)
        A.SetOption("textSize", db.textSize + delta)
    end)
    Text(text, "Color", 12, -TOP - 38)
    local colors = Segmented(text, 70, -TOP - 34, 76, { { "Quality", true }, { "White", false } },
        function() return db.qualityColors end,
        function(value) A.SetOption("qualityColors", value) end)
    Tooltip(colors[1], "Quality", "Item level in the item's quality color.")
    Tooltip(colors[2], "White", "Item level in white.")

    local buttons = Card(page, "Buttons", RIGHT, -H1 - GAP, CW, H2)
    local bagCheck = Check(buttons, "bagButton", "On the backpack", 10, -TOP)
    Tooltip(bagCheck, "Backpack button", "Click: this window\nRight-click: on or off")
    Check(buttons, "minimapButton", "Minimap icon", 10, -TOP - 26)
    Text(buttons, "Key", 12, -TOP - 62)
    local key = KeySetter(buttons, TOGGLE)
    key:SetPoint("TOPLEFT", 70, -TOP - 58)
    Note(buttons, "/gg", 70 + KEY_W + 10, -TOP - 63)

    updaters[#updaters + 1] = function()
        local on = db.enabled
        for _, check in ipairs(itemChecks) do SetCheckEnabled(check, on) end
        SetCheckEnabled(vendorCheck, on and A.HasAuctionator())
        sizeStep.value:SetText(db.textSize)
        sizeStep:SetEnabled(on)
        colors:Update(on)
    end
end

-- Window --------------------------------------------------------------------------------

local settingsCheck

function A.RefreshOptions()
    if settingsCheck then settingsCheck:SetChecked(A.db.minimapButton == true) end
    A.RefreshKeys()
    if not (frame and frame:IsShown()) then return end
    for _, entry in ipairs(checks) do entry.check:SetChecked(A.db[entry.key] == true) end
    for _, update in ipairs(updaters) do update() end
end

local function Build()
    skin = A.Skin
    frame = CreateFrame("Frame", "GearGlanceOptions", UIParent, "BackdropTemplate")
    frame:Hide()
    frame:SetSize(W, H)
    local point = A.db.point
    if type(point) == "table" and point[1] then
        frame:SetPoint(point[1], UIParent, point[3] or point[1], point[4] or 0, point[5] or 0)
    else
        frame:SetPoint("CENTER")
    end
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:SetToplevel(true)
    table.insert(UISpecialFrames, "GearGlanceOptions")
    -- Stay visible in Frame Gambit's cinematic modes, like the suite's other windows.
    if FrameGambitAPI and FrameGambitAPI.RegisterCinematicWindow then
        pcall(FrameGambitAPI.RegisterCinematicWindow, frame)
    end
    local heading = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    heading:SetText("Gear Glance")
    skin.Frame(frame, heading)
    hooksecurefunc(frame, "StopMovingOrSizing", function(self)
        local p, _, rel, x, y = self:GetPoint()
        A.db.point = { p, nil, rel, x, y }
    end)

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", 26, -48)
    content:SetPoint("BOTTOMRIGHT", -22, 44)
    BuildContent(content)

    local enable = Check(frame, "enabled", "Show Gear Glance on items", 0, 0, 240)
    enable:ClearAllPoints(); enable:SetPoint("BOTTOMLEFT", 22, 11)
    local close = Button(frame, "Close", 0, 0, 96, function() frame:Hide() end, 22)
    close:ClearAllPoints(); close:SetPoint("BOTTOMRIGHT", -22, 13) -- right edge in line with the cards
    local version = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    version:SetPoint("RIGHT", close, "LEFT", -10, 0)
    version:SetText("v" .. A.version)

    frame:SetScript("OnShow", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
        A.RefreshOptions()
    end)
    frame:SetScript("OnHide", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE) end)
end

function A.ToggleOptions()
    if not A.db then return end
    if not frame then Build() end
    frame:SetShown(not frame:IsShown())
end

function A.ShowOptions()
    if not A.db then return end
    if not frame then Build() end
    frame:Show()
end

-- AddOns settings page ------------------------------------------------------------------
-- Esc > Options > AddOns > Gear Glance: a way to the window, the minimap
-- icon and the key.

-- Blizzard marks some buttons as not clickable through scripted input.
local function Delegable(button)
    if type(button) ~= "table" or type(button.IsForbidden) ~= "function" then return false end
    local ok, forbidden = pcall(button.IsForbidden, button)
    if not ok or forbidden or not button:IsObjectType("Button") then return false end
    local aspect = Enum and Enum.ForbiddenAspect and Enum.ForbiddenAspect.ScriptedInput
    if aspect and type(button.HasAccessConstraints) == "function" and type(button.HasAnyForbiddenAspects) == "function" then
        local okAccess, constrained = pcall(button.HasAccessConstraints, button)
        local okScript, scripted = pcall(button.HasAnyForbiddenAspects, button, aspect)
        if not okAccess or not okScript then return false end
        if issecretvalue and (issecretvalue(constrained) or issecretvalue(scripted)) then return false end
        return constrained == false and scripted == false
    end
    return true
end

local function SettingsCloseButton()
    local panel = SettingsPanel
    if not panel then return end
    for _, button in ipairs({ panel.CloseButton, panel.ClosePanelButton }) do
        if Delegable(button) and button:IsVisible() then return button end
    end
end

function A.RegisterSettings()
    if A.settingsCategory or not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
        return
    end
    local panel = CreateFrame("Frame")
    local heading = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 16, -16)
    heading:SetText("Gear Glance")
    -- Open hands its hardware click to Settings' own close button, then shows
    -- the window. Closing Settings from addon code (HideUIPanel) would leave
    -- Blizzard's gamepad focus state tainted (Forever Windows 1.3.2).
    local open = CreateFrame("Button", nil, panel, "InsecureActionButtonTemplate,UIPanelButtonTemplate")
    open:SetSize(140, 26)
    open:SetPoint("TOPLEFT", 16, -48)
    open:SetText("Open")
    open:RegisterForClicks("LeftButtonUp")
    open:SetAttribute("useOnKeyDown", false)
    local function Arm()
        if InCombat() then return end
        local close = SettingsCloseButton()
        open:SetAttribute("type", close and "click" or nil)
        open:SetAttribute("clickbutton", close)
    end
    open:SetScript("PreClick", Arm)
    open:SetScript("PostClick", function() A.ShowOptions() end)
    Text(panel, "/gg", 168, -54, "GameFontHighlight", nil, NOTE)
    local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    check:SetPoint("TOPLEFT", 14, -86)
    check:SetSize(26, 26)
    local label = check.Text or check.text
    label:SetFontObject("GameFontHighlight")
    label:SetText("Minimap icon")
    check:SetScript("OnClick", function(self)
        PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        A.SetOption("minimapButton", self:GetChecked() == true)
    end)
    settingsCheck = check
    Text(panel, "Key", 16, -126)
    local key = KeySetter(panel, TOGGLE)
    key:SetPoint("TOPLEFT", 70, -122)
    panel:SetScript("OnShow", function() A.RefreshOptions() end)
    local category = Settings.RegisterCanvasLayoutCategory(panel, "Gear Glance")
    Settings.RegisterAddOnCategory(category)
    A.settingsCategory, A.settingsPanel = category, panel
end

-- Bag button ----------------------------------------------------------------------------
-- A small round button in the bag's title bar, next to the portrait, drawn
-- like a minimap addon button. It sits on the combined bag, or on the
-- backpack when bags are separate.
--
-- Drawn as part of the bag: this client raises a clicked window by draw
-- order, not frame level (the bag stays at level 1), so a separate frame
-- ends up either buried under the bag or floating over windows covering it.
-- The button is created at login under UIParent, with the bags closed (the
-- gamepad navigation hooks CreateFrame, not SetParent), then re-parented
-- to the open bag, one level above the bag's highest child frame (border,
-- portrait, title). If levels can't be read (secret values), it falls back
-- to one strata above the bag.

local BUTTON_SCALE = 0.7          -- 31px minimap button -> about 22px, the title bar's height
local STRATA_ABOVE = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG",
    DIALOG = "FULLSCREEN", FULLSCREEN = "FULLSCREEN_DIALOG", FULLSCREEN_DIALOG = "TOOLTIP" }
local BAGS = { "ContainerFrameCombinedBags", "ContainerFrame1" } -- combined, or the backpack

local bagButton

-- One round button, drawn like the usual minimap addon button (LibDBIcon's
-- pieces and offsets): click opens the window, right-click turns the
-- markings on or off.
local function RoundButton(name, parent, anchor, extraLine)
    local button = CreateFrame("Button", name, parent)
    button:SetSize(31, 31)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(24, 24)
    background:SetPoint("CENTER", 0, 1)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(BUTTON_ICON)
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    if button.CreateMaskTexture and icon.AddMaskTexture then
        local mask = button:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    end
    button.icon = icon
    local ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(50, 50)
    ring:SetPoint("TOPLEFT")
    button:SetScript("OnMouseDown", function() icon:SetPoint("CENTER", 1, 0) end)
    button:SetScript("OnMouseUp", function() icon:SetPoint("CENTER", 0, 1) end)
    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            A.SetOption("enabled", not A.db.enabled)
        else
            A.ToggleOptions()
        end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, anchor)
        GameTooltip:SetText("Gear Glance", GOLD[1], GOLD[2], GOLD[3])
        GameTooltip:AddLine("Click: options", 1, 1, 1)
        GameTooltip:AddLine("Right-click: turn " .. (A.db.enabled and "off" or "on"), 1, 1, 1)
        if extraLine then GameTooltip:AddLine(extraLine, 1, 1, 1) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

-- Grey while the markings are off.
local function PaintEnabled(button)
    button.icon:SetDesaturated(not A.db.enabled)
    button.icon:SetAlpha(A.db.enabled and 1 or 0.6)
end

local function BagOwner()
    for _, name in ipairs(BAGS) do
        local bag = _G[name]
        if bag and bag:IsShown() then return bag end
    end
end

local function Secret(value) return issecretvalue and issecretvalue(value) end

-- How far the bag's highest child frame (not the button) sits above the bag
-- itself; nil when a level is secret.
local function TopChildOffset(bag)
    local base = bag:GetFrameLevel()
    if not base or Secret(base) then return nil end
    local top = base
    local function Scan(...)
        for i = 1, select("#", ...) do
            local child = select(i, ...)
            if child ~= bagButton then
                local level = child:GetFrameLevel()
                if Secret(level) then return false end
                if level and level > top then top = level end
            end
        end
        return true
    end
    if bag.GetChildren and not Scan(bag:GetChildren()) then return nil end
    return top - base
end

-- Keep the button one level above the bag's top child as the bag is raised.
local function FollowBagLevel(self)
    local owner, offset = self.owner, self.levelOffset
    if not (owner and offset) then return end
    local level = owner:GetFrameLevel()
    if not level or Secret(level) then return end
    local want = level + offset + 1
    if self:GetFrameLevel() ~= want then self:SetFrameLevel(want) end
end

function A.UpdateBagButton()
    if not bagButton then return end
    -- Made in combat (a /reload mid-fight), it could not be marked then.
    if A.IgnoreForNavigation then A.IgnoreForNavigation(bagButton) end
    local owner = A.db.bagButton and BagOwner()
    bagButton.owner = owner
    if not owner then bagButton:Hide(); return end
    if bagButton:GetParent() ~= owner then bagButton:SetParent(owner) end
    bagButton:ClearAllPoints()
    local title = owner.TitleContainer
    if title then
        -- Title bar starts right of the portrait; sit at its left end, centred.
        bagButton:SetPoint("LEFT", title, "LEFT", 1 / BUTTON_SCALE, 0)
    else
        bagButton:SetPoint("TOPLEFT", owner, "TOPLEFT", 58 / BUTTON_SCALE, 0)
    end
    -- Since build 70338 a frame's strata can be a secret value.
    local strata = owner:GetFrameStrata()
    if Secret(strata) then strata = nil end
    local offset = strata and TopChildOffset(owner)
    bagButton.levelOffset = offset
    if offset then
        bagButton:SetFrameStrata(strata)
        FollowBagLevel(bagButton)
    else
        bagButton:SetFrameStrata(strata and STRATA_ABOVE[strata] or "HIGH")
    end
    PaintEnabled(bagButton)
    bagButton:Show()
end

-- /gg debug: where the button is, for when it can't be seen.
function A.DebugBagButton()
    local lines = {}
    local function Add(text) lines[#lines + 1] = text end
    Add("option bagButton=" .. tostring(A.db.bagButton) .. ", button made=" .. tostring(bagButton ~= nil))
    for _, name in ipairs(BAGS) do
        local bag = _G[name]
        Add(name .. ": " .. (bag and ("shown=" .. tostring(bag:IsShown()) .. " strata=" .. bag:GetFrameStrata()
            .. " level=" .. bag:GetFrameLevel() .. " title=" .. tostring(bag.TitleContainer ~= nil)) or "missing"))
    end
    if bagButton then
        Add("top child offset=" .. tostring(bagButton.levelOffset) .. " (nil: strata above)")
        local x, y = bagButton:GetCenter()
        Add(("button: shown=%s visible=%s strata=%s level=%d scale=%.2f center=%s,%s"):format(
            tostring(bagButton:IsShown()), tostring(bagButton:IsVisible()), bagButton:GetFrameStrata(),
            bagButton:GetFrameLevel(), bagButton:GetEffectiveScale(), tostring(x and math.floor(x)), tostring(y and math.floor(y))))
    end
    return lines
end

function A.CreateBagButton()
    if bagButton then return end
    bagButton = RoundButton("GearGlanceBagButton", UIParent, "ANCHOR_TOPLEFT")
    bagButton:Hide()
    -- Inside the bag it would be a column of Blizzard's gamepad grid.
    if A.IgnoreForNavigation then A.IgnoreForNavigation(bagButton) end
    bagButton:SetScale(BUTTON_SCALE)
    bagButton:SetScript("OnUpdate", FollowBagLevel) -- runs only while shown
    for _, name in ipairs(BAGS) do
        local bag = _G[name]
        if bag then
            bag:HookScript("OnShow", A.UpdateBagButton)
            bag:HookScript("OnHide", A.UpdateBagButton)
        end
    end
    A.UpdateBagButton()
end

-- Minimap button ------------------------------------------------------------------------
-- On the minimap's edge; drag it round. Its angle is saved.

local minimapButton

local function PlaceMinimapButton()
    local angle = math.rad(A.db.minimapAngle or A.defaults.minimapAngle)
    local radius = (Minimap:GetWidth() or 140) / 2 + 10
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

-- Angle (degrees, 0 = east) of a cursor position round the minimap's center.
function A.MinimapAngle(x, y)
    local mx, my = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    return math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
end

function A.UpdateMinimapButton()
    if not minimapButton then return end
    minimapButton:SetShown(A.db.minimapButton == true)
    PaintEnabled(minimapButton)
end

function A.CreateMinimapButton()
    if minimapButton or not Minimap then return end
    minimapButton = RoundButton("GearGlanceMinimapButton", Minimap, "ANCHOR_LEFT", "Drag: move")
    minimapButton:SetFrameStrata("MEDIUM")
    minimapButton:SetFrameLevel(8)
    minimapButton:RegisterForDrag("LeftButton")
    minimapButton:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            A.db.minimapAngle = A.MinimapAngle(GetCursorPosition())
            PlaceMinimapButton()
        end)
    end)
    minimapButton:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    PlaceMinimapButton()
    A.UpdateMinimapButton()
end
