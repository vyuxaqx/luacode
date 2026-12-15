--Note: dont use notes
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local FontKit = {}
do
    -- Wbudowana czcionka Robloxa (bez pobierania): Roboto. Zapasowa: Builder Sans.
    -- Zeby zmienic font, podmien Enum.Font.Roboto (np. Enum.Font.Gotham, Enum.Font.Montserrat, Enum.Font.Nunito).
    local family = "rbxasset://fonts/families/BuilderSans.json"
    local okBase, base = pcall(Font.fromEnum, Enum.Font.Roboto)
    if okBase and base and base.Family then
        family = base.Family
    end
    FontKit.Regular = Font.new(family, Enum.FontWeight.Regular, Enum.FontStyle.Normal)
    FontKit.Medium = Font.new(family, Enum.FontWeight.Medium, Enum.FontStyle.Normal)
    FontKit.SemiBold = Font.new(family, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
    FontKit.Bold = Font.new(family, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
        function FontKit.measure(text, size, face, bounds)
        local ok, result = pcall(function()
            local params = Instance.new("GetTextBoundsParams")
            params.Text = text
            params.Font = face
            params.Size = size
            params.Width = bounds.X
            return game:GetService("TextService"):GetTextBoundsAsync(params)
        end)
        if ok and result then
            return result
        end
        return game:GetService("TextService"):GetTextSize(
            text, size, Enum.Font.BuilderSansMedium, bounds
        )
    end
end
local DEBUG_HOTKEY = Enum.UserInputType.MouseButton2
local RENDER_BIND_NAME = "DUELS_LockOnCamera"
local hotkeyEnabled = false
local lockActive = false
local lockedTarget = nil
local lockedHumanoid = nil
local selectedPlayer = nil
local autoClickEnabled = false
local targetVisibleNow = false
local showRank = false
local showWins = false
local notificationsEnabled = true
local inventoryEnabled = false
local scrapEnabled = false
local SCRAP_COLOR = Color3.fromRGB(255, 230, 80)
local SCRAP_NAMES = {
    ["clothpile"] = "Cloth",
    ["scrappile"] = "Metal",
    ["woodpile"] = "Wood",
}
local simonEnabled = true
local wardenTextEnabled = true
local objectNamesEnabled = false
local OBJECT_NAMES_RADIUS = 100 local OBJECT_NAMES_MAX = 40     local OBJECT_NAMES_COLOR = Color3.fromRGB(170, 215, 255)
local minesEnabled = false
local MINE_ZONE_TRANSPARENCY = 0.8
local autoSplitSecondEnabled = false
local SPLIT_CLICK_LEAD = 0.005
local setSplitCommandTarget
local clearSplitCommandTarget
local refreshRoleHighlights
local clearScrapHighlights
local uiState = {
    uiOpacity = 1,     beartrapHighlight = false,     bombTimerEnabled = true,     bombTimerColor = Color3.fromRGB(170, 90, 255),     sidebarCollapsed = false,     highlightBlacklist = true,     uiSoundsEnabled = true,     blockSpectatePov = true,     blacklistColor = Color3.fromRGB(255, 220, 0),     hlFillTransparency = 0.4,     hlOutlineTransparency = 0,     nameSize = 11,     nameMatchColor = true,     nameColor = Color3.fromRGB(255, 255, 255),     fovRadius = 120,     aimPart = "Upper",     aimShootDelay = 0,     uiKey = Enum.KeyCode.Backquote,
    unlockKey = Enum.KeyCode.R,
    aimKey = Enum.UserInputType.MouseButton2,     spawnKey = Enum.KeyCode.Z,                            emoteKey = Enum.KeyCode.LeftAlt,                                                   mouseBindFields = { aimKey = true, spawnKey = true, hlKey = true, emoteKey = true },
            clearableKeys = { hlKey = true },
}
uiState.uiKey = Enum.KeyCode.RightShift
-- Globalny mnoznik rozmiaru UI. Zamiast skalowac cala zawartosc przez UIScale
-- (rozmyty tekst), rozmiary wierszy i czcionek sa liczone realnie przez uiState.sz().
uiState.scale = 0.95
function uiState.sz(n)
    return math.floor(n * (uiState.scale or 1) + 0.5)
end
local roleEnabled = true
local highlightAllEnabled = false
local ALL_COLOR = Color3.fromRGB(235, 235, 255)
local FORCEFIELD_COLOR = Color3.fromRGB(60, 150, 255)
local SEEKER_COLOR = Color3.fromRGB(255, 150, 0)
local WEAPON_COLORS = {
    ["knife"] = Color3.fromRGB(255, 60, 60),       ["gun"] = Color3.fromRGB(255, 80, 200),        ["hotpotatobomb"] = Color3.fromRGB(170, 90, 255), }
local WEAPON_PRIORITY = { "hotpotatobomb", "pistol", "knife", "gun" }
local function hasForceField(character)
    return character ~= nil
        and character:FindFirstChild("ForceField", true) ~= nil
end
local HP_IGNORE_ABOVE = 200
local function hasIgnoredHealth(humanoid)
    return humanoid ~= nil and humanoid.Health > HP_IGNORE_ABOVE
end
local blacklist = {}
local useBlacklist = true
uiState.teamMode = false
uiState.rootSizeOn = false
uiState.rootSize = 12 -- adjustable hitbox size, matching main.lua's default
uiState.rootShow = true -- Show Rootpart: when false the enlarged rootpart stays invisible
local BLACKLIST_FILE = "duels_debug_blacklist.txt"
uiState.yardColor = uiState.yardColor or Color3.fromRGB(0, 230, 140)
local COLOR_KEYS = { "knife", "gun", "bomb", "seeker", "yard", "forcefield", "scrap", "all", "blacklist", "bombtimer" }
local function getColorForKey(key)
    if key == "knife" then
        return WEAPON_COLORS["knife"]
    elseif key == "gun" then
        return WEAPON_COLORS["gun"]
    elseif key == "bomb" then
        return WEAPON_COLORS["hotpotatobomb"]
    elseif key == "seeker" then
        return SEEKER_COLOR
    elseif key == "yard" then
        return uiState.yardColor
    elseif key == "forcefield" then
        return FORCEFIELD_COLOR
    elseif key == "scrap" then
        return SCRAP_COLOR
    elseif key == "all" then
        return ALL_COLOR
    elseif key == "blacklist" then
        return uiState.blacklistColor
    elseif key == "bombtimer" then
        return uiState.bombTimerColor
    end
    return nil
end
local function setColorForKey(key, color)
    if key == "knife" then
        WEAPON_COLORS["knife"] = color
    elseif key == "gun" then
        WEAPON_COLORS["gun"] = color
    elseif key == "bomb" then
        WEAPON_COLORS["hotpotatobomb"] = color
    elseif key == "seeker" then
        SEEKER_COLOR = color
    elseif key == "yard" then
        uiState.yardColor = color
    elseif key == "forcefield" then
        FORCEFIELD_COLOR = color
    elseif key == "scrap" then
        SCRAP_COLOR = color
    elseif key == "all" then
        ALL_COLOR = color
    elseif key == "blacklist" then
        uiState.blacklistColor = color
    elseif key == "bombtimer" then
        uiState.bombTimerColor = color
        if uiState.bombTimerSwatch then
            uiState.bombTimerSwatch.BackgroundColor3 = color
        end
    end
end
local function colorToString(color)
    return math.floor(color.R * 255 + 0.5)
        .. "," .. math.floor(color.G * 255 + 0.5)
        .. "," .. math.floor(color.B * 255 + 0.5)
end
local function stringToColor(text)
    local r, g, b = text:match("^(%d+)%s*,%s*(%d+)%s*,%s*(%d+)$")
    if r and g and b then
        return Color3.fromRGB(tonumber(r), tonumber(g), tonumber(b))
    end
    return nil
end
function uiState.parseBind(value)
    local ok, keyCode = pcall(function()
        return Enum.KeyCode[value]
    end)
    if ok and keyCode then
        return keyCode
    end
    if value == "MouseButton2" or value == "MouseButton3" then
        return Enum.UserInputType[value]
    end
    return nil
end
function uiState.matchesBind(input, bind)
    return bind ~= nil
        and (input.KeyCode == bind or input.UserInputType == bind)
end
do
    local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local DEC = {}
    for i = 1, 64 do
        DEC[B64:byte(i)] = i - 1
    end
    function uiState.b64enc(data)
        local out, n = {}, 0
        for i = 1, #data, 3 do
            local a, b, c = data:byte(i, i + 2)
            local v = a * 65536 + (b or 0) * 256 + (c or 0)
            local i1, i2, i3, i4 = v // 262144 % 64, v // 4096 % 64, v // 64 % 64, v % 64
            n += 1
            out[n] = B64:sub(i1 + 1, i1 + 1) .. B64:sub(i2 + 1, i2 + 1)
                .. (b and B64:sub(i3 + 1, i3 + 1) or "=")
                .. (c and B64:sub(i4 + 1, i4 + 1) or "=")
        end
        return table.concat(out)
    end
    function uiState.b64dec(text)
        text = text:gsub("[^%w%+/=]", "")
        local out, n = {}, 0
        for i = 1, #text, 4 do
            local a, b, c, d = text:byte(i, i + 3)
            local v1, v2, v3, v4 = DEC[a], DEC[b], DEC[c], DEC[d]
            if not (v1 and v2) then
                break
            end
            local v = v1 * 262144 + v2 * 4096 + (v3 or 0) * 64 + (v4 or 0)
            local chunk = string.char(v // 65536 % 256)
            if v3 then
                chunk ..= string.char(v // 256 % 256)
            end
            if v4 then
                chunk ..= string.char(v % 256)
            end
            n += 1
            out[n] = chunk
        end
        return table.concat(out)
    end
    function uiState.clipSet(text)
        local fn = setclipboard or toclipboard or (syn and syn.write_clipboard)
            or (Clipboard and Clipboard.set)
        if type(fn) ~= "function" then
            return false
        end
        return (pcall(fn, text))
    end
    function uiState.clipGet()
        local fn = getclipboard or readclipboard or (syn and syn.get_clipboard)
            or (Clipboard and Clipboard.get)
        if type(fn) ~= "function" then
            return nil
        end
        local ok, text = pcall(fn)
        if ok and type(text) == "string" then
            return text
        end
        return nil
    end
    uiState.IMPORT_DIR = "SJN7_Import"
    uiState.EXPORT_DIR = "SJN7_Exports"
    function uiState.ensureDir(dir)
        if type(isfolder) == "function" and type(makefolder) == "function" then
            pcall(function()
                if not isfolder(dir) then
                    makefolder(dir)
                end
            end)
        end
    end
    -- .txt files from the import folder whose content starts with one of the prefixes
    function uiState.readImportFiles(prefixes)
        local found = {}
        if type(listfiles) ~= "function" or type(readfile) ~= "function"
            or type(isfolder) ~= "function"
        then
            return found
        end
        local okDir, dirExists = pcall(isfolder, uiState.IMPORT_DIR)
        if not (okDir and dirExists) then
            return found
        end
        local ok, files = pcall(listfiles, uiState.IMPORT_DIR)
        if not ok or type(files) ~= "table" then
            return found
        end
        for _, path in ipairs(files) do
            if tostring(path):lower():match("%.txt$") then
                local okRead, text = pcall(readfile, path)
                if okRead and type(text) == "string" then
                    text = text:match("^%s*(.-)%s*$")
                    for _, prefix in ipairs(prefixes) do
                        if text:sub(1, #prefix) == prefix then
                            found[#found + 1] = { text = text, path = path }
                            break
                        end
                    end
                end
            end
        end
        return found
    end
end
function uiState.buildConfigText(withToggles)
    local lines = { "[color]" }
    for _, key in ipairs(COLOR_KEYS) do
        local color = getColorForKey(key)
        if color then
            table.insert(lines, key .. "=" .. colorToString(color))
        end
    end
    table.insert(lines, "[ui]")
    table.insert(lines, "fov=" .. tostring(uiState.fovRadius))
    table.insert(lines, "aimpart=" .. tostring(uiState.aimPart))
    table.insert(lines, "aimdelay=" .. tostring(uiState.aimShootDelay))
    table.insert(lines, "hlfill=" .. tostring(uiState.hlFillTransparency))
    table.insert(lines, "hloutline=" .. tostring(uiState.hlOutlineTransparency))
    table.insert(lines, "namesize=" .. tostring(uiState.nameSize))
    table.insert(lines, "namematch=" .. (uiState.nameMatchColor and "1" or "0"))
    table.insert(lines, "namecolor=" .. colorToString(uiState.nameColor))
    if uiState.themeName then
        table.insert(lines, "theme=" .. uiState.themeName)
    end
    table.insert(lines, "sidebar=" .. (uiState.sidebarCollapsed and "1" or "0"))
    table.insert(lines, "uiopacity=" .. tostring(uiState.uiOpacity or 1))
    table.insert(lines, "uisize=" .. tostring(uiState.uiSize or 1))
    table.insert(lines, "beartraphl=" .. (uiState.beartrapHighlight and "1" or "0"))
    table.insert(lines, "bombtimer=" .. (uiState.bombTimerEnabled and "1" or "0"))
    table.insert(lines, "hlbl=" .. (uiState.highlightBlacklist and "1" or "0"))
    do
        local hlShow = uiState.hlShow or uiState.hlShowSaved
        if hlShow then
            local keys = {}
            for key in pairs(hlShow) do
                keys[#keys + 1] = key
            end
            table.sort(keys)
            local parts = {}
            for _, key in ipairs(keys) do
                parts[#parts + 1] = key .. ":" .. (hlShow[key] and "1" or "0")
            end
            if #parts > 0 then
                table.insert(lines, "hlshow=" .. table.concat(parts, ","))
            end
        end
    end
    do
        local opts = uiState.simonOpts or uiState.simonOptsSaved
        if opts then
            local keys = {}
            for key in pairs(opts) do
                keys[#keys + 1] = key
            end
            table.sort(keys)
            local parts = {}
            for _, key in ipairs(keys) do
                parts[#parts + 1] = key .. ":" .. (opts[key] and "1" or "0")
            end
            if #parts > 0 then
                table.insert(lines, "simonopts=" .. table.concat(parts, ","))
            end
        end
    end
    table.insert(lines, "teammode=" .. (uiState.teamMode and "1" or "0"))
    table.insert(lines, "uisound=" .. (uiState.uiSoundsEnabled and "1" or "0"))
    table.insert(lines, "autoprompt=" .. (uiState.autoPrompt and "1" or "0"))
    table.insert(lines, "emotewheel=" .. (uiState.emoteWheel and "1" or "0"))
    table.insert(lines, "wardentext=" .. (uiState.wardenText and "1" or "0"))
    table.insert(lines, "ragdolltimeon2=" .. (uiState.ragdollTimeOn and "1" or "0"))
    table.insert(lines, "rootsizeon=" .. (uiState.rootSizeOn and "1" or "0"))
    table.insert(lines, "rootsize=" .. tostring(uiState.rootSize or 12))
    table.insert(lines, "rootshow=" .. (uiState.rootShow ~= false and "1" or "0"))
    table.insert(lines, "pushcd=" .. (uiState.pushCd and "1" or "0"))
    table.insert(lines, "ragdolltime2=" .. tostring(uiState.ragdollTime or 0.5))
    table.insert(lines, "knockbackreduce=" .. tostring(uiState.knockbackReduce or 1))
    table.insert(lines, "autopit=" .. (uiState.autoPitOn and "1" or "0"))
    do
        local lbShow = uiState.lbShow or uiState.lbShowSaved
        if lbShow then
            local keys = {}
            for key in pairs(lbShow) do
                keys[#keys + 1] = key
            end
            table.sort(keys)
            local parts = {}
            for _, key in ipairs(keys) do
                parts[#parts + 1] = key .. ":" .. (lbShow[key] and "1" or "0")
            end
            table.insert(lines, "lbshow=" .. table.concat(parts, ","))
        end
        local lbOn = uiState.lbEnabled
        if lbOn == nil then
            lbOn = uiState.lbEnabledSaved
        end
        if lbOn ~= nil then
            table.insert(lines, "lbenabled=" .. (lbOn and "1" or "0"))
        end
        if uiState.lbPriority then
            table.insert(lines, "lbpriority=" .. uiState.lbPriority)
        end
    end
    table.insert(lines, "uikey=" .. uiState.uiKey.Name)
    table.insert(lines, "unlockkey=" .. uiState.unlockKey.Name)
    table.insert(lines, "aimkey=" .. uiState.aimKey.Name)
    table.insert(lines, "spawnkey=" .. uiState.spawnKey.Name)
    table.insert(lines, "emotekey=" .. (uiState.emoteKey and uiState.emoteKey.Name or "LeftAlt"))
    table.insert(lines, "hlkey=" .. (uiState.hlKey and uiState.hlKey.Name or "none"))
    if uiState.panelX and uiState.panelY then
        table.insert(lines, "panel="
            .. math.floor(uiState.panelX + 0.5)
            .. "," .. math.floor(uiState.panelY + 0.5))
    end
    if withToggles and uiState.captureToggles then
        table.insert(lines, "[toggles]")
        local snapshot = uiState.captureToggles()
        local keys = {}
        for key in pairs(snapshot) do
            keys[#keys + 1] = key
        end
        table.sort(keys)
        for _, key in ipairs(keys) do
            table.insert(lines, key .. "=" .. (snapshot[key] and "1" or "0"))
        end
    end
    table.insert(lines, "[names]")
    local names = {}
    for name in pairs(blacklist) do
        table.insert(names, name)
    end
    table.sort(names)
    for _, name in ipairs(names) do
        table.insert(lines, name)
    end
    return table.concat(lines, "\n")
end
local function saveBlacklist()
    if type(writefile) ~= "function" then
        return
    end
    pcall(writefile, BLACKLIST_FILE, uiState.buildConfigText())
end
function uiState.parseConfigText(content)
    table.clear(blacklist)
    uiState.pendingToggles = nil
    local section = "names"
    for line in content:gmatch("[^\r\n]+") do
        local trimmed = line:match("^%s*(%S+)%s*$")
        if trimmed == "[color]" then
            section = "color"
        elseif trimmed == "[ui]" then
            section = "ui"
        elseif trimmed == "[names]" then
            section = "names"
        elseif trimmed == "[toggles]" then
            section = "toggles"
        elseif trimmed then
            if section == "color" then
                                local key, colorText = trimmed:match("^(%w+)=(.+)$")
                local color = colorText and stringToColor(colorText)
                if color and getColorForKey(key) then
                    setColorForKey(key, color)
                end
            elseif section == "ui" then
                local key, value = trimmed:match("^(%w+)=(.+)$")
                if key == "fov" then
                    local fov = tonumber(value)
                    if fov then
                        uiState.fovRadius = math.clamp(
                            math.floor(fov + 0.5), 20, 400
                        )
                        if uiState.applyFovSize then
                            uiState.applyFovSize()
                        end
                    end
                elseif key == "aimpart" then
                    if value == "Head" or value == "Upper" or value == "Torso" or value == "Legs" then
                        uiState.aimPart = value
                    end
                elseif key == "aimdelay" then
                    local delay = tonumber(value)
                    if delay then
                        uiState.aimShootDelay = math.clamp(math.floor(delay + 0.5), 0, 500)
                    end
                elseif key == "hlfill" then
                    local v = tonumber(value)
                    if v then
                        uiState.hlFillTransparency = math.clamp(v, 0, 1)
                    end
                elseif key == "hloutline" then
                    local v = tonumber(value)
                    if v then
                        uiState.hlOutlineTransparency = math.clamp(v, 0, 1)
                    end
                elseif key == "namesize" then
                    local v = tonumber(value)
                    if v then
                        uiState.nameSize = math.clamp(math.floor(v + 0.5), 8, 20)
                    end
                elseif key == "namematch" then
                    uiState.nameMatchColor = value ~= "0"
                elseif key == "namecolor" then
                    local c = stringToColor(value)
                    if c then
                        uiState.nameColor = c
                    end
                elseif key == "theme" then
                                        uiState.themeName = value
                elseif key == "sidebar" then
                    uiState.sidebarCollapsed = value == "1"
                elseif key == "uiopacity" then
                    local v = tonumber(value)
                    if v then
                        uiState.uiOpacity = math.clamp(v, 0.2, 1)
                    end
                elseif key == "uisize" then
                    local v = tonumber(value)
                    if v then
                        uiState.uiSize = math.clamp(v, 0.7, 1.2)
                        if uiState.updateBaseScale then
                            uiState.updateBaseScale()
                        end
                    end
                elseif key == "beartraphl" then
                    uiState.beartrapHighlight = value == "1"
                elseif key == "bombtimer" then
                    uiState.bombTimerEnabled = value == "1"
                elseif key == "hlbl" then
                    uiState.highlightBlacklist = value ~= "0"
                elseif key == "hlshow" then
                    uiState.hlShowSaved = uiState.hlShowSaved or {}
                    for name, flag in value:gmatch("(%w+):([01])") do
                        uiState.hlShowSaved[name] = flag == "1"
                    end
                elseif key == "simonopts" then
                    uiState.simonOptsSaved = uiState.simonOptsSaved or {}
                    for name, flag in value:gmatch("(%w+):([01])") do
                        uiState.simonOptsSaved[name] = flag == "1"
                    end
                elseif key == "teammode" then
                    uiState.teamMode = value == "1"
                elseif key == "uisound" then
                    uiState.uiSoundsEnabled = value ~= "0"
                elseif key == "autoprompt" then
                    uiState.autoPrompt = value == "1"
                elseif key == "emotewheel" then
                    uiState.emoteWheel = value == "1"
                elseif key == "emotekey" then
                    local bind = uiState.parseBind(value)
                    if bind then
                        uiState.emoteKey = bind
                    end
                elseif key == "wardentext" then
                    uiState.wardenText = value ~= "0"
                elseif key == "ragdolltimeon2" then
                    uiState.ragdollTimeOn = value == "1"
                elseif key == "rootsizeon" then
                    uiState.rootSizeOn = value == "1"
                elseif key == "rootshow" then
                    uiState.rootShow = value ~= "0"
                elseif key == "rootsize" then
                    local num = tonumber(value)
                    if num then
                        uiState.rootSize = math.clamp(num, 4, 30)
                    end
                elseif key == "pushcd" then
                    uiState.pushCd = value == "1"
                elseif key == "knockbackreduce" then
                    local num = tonumber(value)
                    if num then
                        uiState.knockbackReduce = math.clamp(num, 0, 1)
                    end
                elseif key == "autopit" then
                    uiState.autoPitOn = value == "1"
                elseif key == "ragdolltime2" then
                    local num = tonumber(value)
                    if num then
                        uiState.ragdollTime = math.clamp(num, 0, 3)
                    end
                elseif key == "lbshow" then
                    uiState.lbShowSaved = uiState.lbShowSaved or {}
                    for name, flag in value:gmatch("(%w+):([01])") do
                        uiState.lbShowSaved[name] = flag == "1"
                    end
                elseif key == "lbenabled" then
                    uiState.lbEnabledSaved = value == "1"
                elseif key == "lbpriority" then
                    if value == "rp" or value == "wins" or value == "cell"
                        or value == "level" or value == "cash" or value == "inventory"
                    then
                        uiState.lbPriority = value
                    end
                elseif key == "panel" then
                    local x, y = value:match("^(-?%d+),(-?%d+)$")
                    if x then
                        uiState.panelX = tonumber(x)
                        uiState.panelY = tonumber(y)
                    end
                elseif key == "hlkey" then
                    uiState.hlKey = uiState.parseBind(value)
                                elseif key == "uikey"
                    or key == "unlockkey"
                    or key == "aimkey"
                    or key == "spawnkey"
                then
                    local bind = uiState.parseBind(value)
                    local allowMouse = key == "aimkey"
                        or key == "spawnkey"
                    if bind and (allowMouse or bind.EnumType == Enum.KeyCode) then
                        if key == "uikey" then
                            uiState.uiKey = bind
                        elseif key == "unlockkey" then
                            uiState.unlockKey = bind
                        elseif key == "aimkey" then
                            uiState.aimKey = bind
                        else
                            uiState.spawnKey = bind
                        end
                    end
                end
            elseif section == "toggles" then
                local key, value = trimmed:match("^(%w+)=(.+)$")
                if key then
                    uiState.pendingToggles = uiState.pendingToggles or {}
                    uiState.pendingToggles[key] = value == "1"
                end
            else
                blacklist[trimmed:lower()] = true
            end
        end
    end
end
local function loadBlacklist()
    table.clear(blacklist)
    if type(readfile) ~= "function" then
        return
    end
    local okExists, exists = pcall(isfile, BLACKLIST_FILE)
    if not (okExists and exists) then
        return
    end
    local okRead, content = pcall(readfile, BLACKLIST_FILE)
    if not okRead or type(content) ~= "string" then
        return
    end
    uiState.parseConfigText(content)
end
loadBlacklist()
function uiState.isTeammate(targetPlayer)
    if not uiState.teamMode or not targetPlayer or targetPlayer == player then
        return false
    end
    local myTeam = player.Team
    local theirTeam = targetPlayer.Team
    if myTeam and theirTeam then
        return myTeam == theirTeam
    end
    if player.Neutral or targetPlayer.Neutral then
        return false
    end
    return targetPlayer.TeamColor == player.TeamColor
end
local function isBlacklisted(targetPlayer, ignoreUseToggle)
    if not targetPlayer then
        return false
    end
    if not ignoreUseToggle and uiState.isTeammate(targetPlayer) then
        return true
    end
    if not useBlacklist and not ignoreUseToggle then
        return false
    end
    return blacklist[targetPlayer.Name:lower()] == true
        or blacklist[(targetPlayer.DisplayName or targetPlayer.Name):lower()] == true
end
local SEEKER_OBJECT_NAMES = {                        ["seekerhiglight"] = true,
    ["seekerhighlight"] = true,
}
local IGNORED_TOOLS = {
    ["fists"] = true,
    ["push"] = true,
}
local UI_DISPLAY_ORDER = 999999999
local VISIBLE_COLOR = Color3.fromRGB(0, 255, 80)
local HIDDEN_COLOR = Color3.fromRGB(255, 0, 0)
local LOCK_LEFT_OFFSET = 1.75
local LOCK_DOWN_OFFSET = 0.5

local gui = Instance.new("ScreenGui")
gui.Name = "LockOnDebugUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = UI_DISPLAY_ORDER
gui.IgnoreGuiInset = true
local uiContainer = nil
if type(gethui) == "function" then
    local ok, container = pcall(gethui)
    if ok and container then
        uiContainer = container
    end
end
if not uiContainer then
    local ok, coreGui = pcall(function()
        return game:GetService("CoreGui")
    end)
    if ok and coreGui then
        uiContainer = coreGui
    end
end
local parentedToContainer = false
if uiContainer then
    local ok = pcall(function()
        gui.Parent = uiContainer
    end)
    parentedToContainer = ok and gui.Parent == uiContainer
end
if not parentedToContainer then
    gui.Parent = playerGui
end
pcall(function()
    gui:SetAttribute("Author", "dice")
    gui:SetAttribute("Credit", "made by dice")
    local credit = Instance.new("TextLabel")
    credit.Name = "MadeByDice"
    credit.Text = "made by dice"
    credit.Visible = false
    credit.Active = false
    credit.BackgroundTransparency = 1
    credit.TextTransparency = 1
    credit.Size = UDim2.fromOffset(1, 1)
    credit:SetAttribute("NoTheme", true)
    credit:SetAttribute("NoSound", true)
    credit.Parent = gui
end)
uiState.fovStyles = {
        idle = { Color3.fromRGB(255, 255, 255), 0.55, 0.97 },
    visible = { VISIBLE_COLOR, 0.05, 0.88 },
    hidden = { HIDDEN_COLOR, 0.25, 0.92 },
}
uiState.fovCircle = Instance.new("Frame")
uiState.fovCircle.Name = "AimFov"
uiState.fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
uiState.fovCircle.Position = UDim2.fromScale(0.5, 0.5)
uiState.fovCircle.Size = UDim2.fromOffset(uiState.fovRadius * 2, uiState.fovRadius * 2)
uiState.fovCircle.BackgroundColor3 = uiState.fovStyles.idle[1]
uiState.fovCircle.BackgroundTransparency = uiState.fovStyles.idle[3]
uiState.fovCircle.BorderSizePixel = 0
uiState.fovCircle.Visible = false
uiState.fovCircle.Active = false
uiState.fovCircle.Selectable = false
uiState.fovCircle.ZIndex = 1
uiState.fovCircle.Parent = gui
do
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = uiState.fovCircle
    uiState.fovStroke = Instance.new("UIStroke")
    uiState.fovStroke.Thickness = 2
    uiState.fovStroke.Color = uiState.fovStyles.idle[1]
    uiState.fovStroke.Transparency = uiState.fovStyles.idle[2]
    uiState.fovStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    uiState.fovStroke.Parent = uiState.fovCircle
end
function uiState.applyFovSize()
    local diameter = uiState.fovRadius * 2
    uiState.fovCircle.Size = UDim2.fromOffset(diameter, diameter)
end
-- Gdy lock-on faktycznie celuje kamera w cel (takze czerwone kolko + aim behind walls / wybrany gracz)
-- reczna rotacja kamery jest zablokowana. Zdejmuje sie sama, gdy lock-on przestaje celowac.
uiState.camBlockActive = false
function uiState.setCameraInputBlock(on)
    on = on and true or false
    if on == uiState.camBlockActive then
        return
    end
    uiState.camBlockActive = on
    if on then
        -- glowna blokada: czulosc myszy = 0 (dziala niezaleznie od tego, jak skrypt kamery czyta mysz)
        pcall(function()
            uiState.camSavedSens = UserInputService.MouseDeltaSensitivity
            UserInputService.MouseDeltaSensitivity = 0
        end)
        pcall(function()
            ContextActionService:BindActionAtPriority(
                "DUELS_LockOnCamBlock",
                function()
                    return Enum.ContextActionResult.Sink
                end,
                false,
                Enum.ContextActionPriority.High.Value + 200,
                Enum.UserInputType.MouseMovement,
                Enum.KeyCode.Thumbstick2
            )
        end)
    else
        pcall(function()
            if uiState.camSavedSens ~= nil then
                UserInputService.MouseDeltaSensitivity = uiState.camSavedSens
                uiState.camSavedSens = nil
            end
        end)
        pcall(function()
            ContextActionService:UnbindAction("DUELS_LockOnCamBlock")
        end)
    end
end
function uiState.setFovState(name)
    if uiState.fovStateName == name then
        return
    end
    uiState.fovStateName = name
    local style = uiState.fovStyles[name]
    uiState.fovCircle.BackgroundColor3 = style[1]
    uiState.fovStroke.Color = style[1]
    uiState.fovStroke.Transparency = style[2]
    uiState.fovCircle.BackgroundTransparency = style[3]
end
local COLORS = {
    panel = Color3.fromRGB(6, 6, 8),
    row = Color3.fromRGB(14, 14, 17),
    rowHover = Color3.fromRGB(23, 23, 27),
    border = Color3.fromRGB(30, 30, 36),
    accent = Color3.fromRGB(126, 128, 140), switchOff = Color3.fromRGB(38, 38, 44),
    text = Color3.fromRGB(238, 238, 242),
    muted = Color3.fromRGB(112, 112, 122),
    selected = Color3.fromRGB(60, 61, 72),
    option = Color3.fromRGB(17, 17, 21),
}
local THEME_REPAINTS = {}
local function onRepaint(fn)
    table.insert(THEME_REPAINTS, fn)
end
uiState.themeOrder = {
    "Graphite", "Blurple", "Mauve",
    "Midnight", "Ocean", "Emerald",
    "Crimson", "Amber", "Violet", "Rose",
}
-- Per-element colors. A theme that omits one falls back to its accent.
uiState.themeRoles = { "toggle", "slider", "section", "pill" }
function uiState.fillThemeRoles(palette)
    for _, role in ipairs(uiState.themeRoles) do
        palette[role] = palette[role] or palette.accent
    end
    return palette
end
uiState.themes = {
    -- Najciemniejszy motyw: prawie czarne tlo z chlodnym, grafitowym akcentem.
    Graphite = {
        panel = Color3.fromRGB(6, 6, 8), row = Color3.fromRGB(14, 14, 17),
        rowHover = Color3.fromRGB(23, 23, 27), border = Color3.fromRGB(30, 30, 36),
        accent = Color3.fromRGB(126, 128, 140), switchOff = Color3.fromRGB(38, 38, 44),
        text = Color3.fromRGB(238, 238, 242), muted = Color3.fromRGB(112, 112, 122),
        selected = Color3.fromRGB(60, 61, 72), option = Color3.fromRGB(17, 17, 21),
    },
    -- Discord-style: neutral dark grey with a blurple accent.
    Blurple = {
        panel = Color3.fromRGB(30, 31, 34),
        row = Color3.fromRGB(40, 42, 46),
        rowHover = Color3.fromRGB(51, 53, 58),
        border = Color3.fromRGB(58, 60, 67),
        switchOff = Color3.fromRGB(76, 79, 87),
        text = Color3.fromRGB(242, 243, 245),
        muted = Color3.fromRGB(148, 155, 164),
        selected = Color3.fromRGB(76, 80, 138),
        option = Color3.fromRGB(36, 37, 41),
        accent = Color3.fromRGB(88, 101, 242),
    },
}
-- Luminancja wg WCAG (sRGB -> linear): 0 = czarny, 1 = bialy.
function uiState.luminance(color)
    local function channel(c)
        if c <= 0.04045 then
            return c / 12.92
        end
        return ((c + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * channel(color.R)
        + 0.7152 * channel(color.G)
        + 0.0722 * channel(color.B)
end
function uiState.contrastRatio(a, b)
    local la, lb = uiState.luminance(a), uiState.luminance(b)
    if la < lb then
        la, lb = lb, la
    end
    return (la + 0.05) / (lb + 0.05)
end
-- Automatyczny kontrast: wybieramy ten z dwoch tekstow (jasny/ciemny),
-- ktory ma realnie lepszy wspolczynnik kontrastu z tlem.
function uiState.contrastText(background)
    local light = Color3.fromRGB(245, 245, 248)
    local dark = Color3.fromRGB(24, 24, 28)
    if uiState.contrastRatio(background, light)
        >= uiState.contrastRatio(background, dark)
    then
        return light
    end
    return dark
end
uiState.themes.Mauve = uiState.fillThemeRoles({
    panel = Color3.fromRGB(25, 22, 25),
    row = Color3.fromRGB(41, 37, 41),
    rowHover = Color3.fromRGB(59, 53, 59),
    border = Color3.fromRGB(75, 67, 74),
    accent = Color3.fromRGB(193, 134, 186),
    switchOff = Color3.fromRGB(83, 74, 82),
    text = Color3.fromRGB(236, 232, 236),
    muted = Color3.fromRGB(158, 146, 156),
    selected = Color3.fromRGB(122, 54, 107),
    option = Color3.fromRGB(48, 43, 47),
})
-- Midnight: granatowe tlo + błękitny akcent.
uiState.themes.Midnight = uiState.fillThemeRoles({
    panel = Color3.fromRGB(10, 14, 28),
    row = Color3.fromRGB(18, 24, 44),
    rowHover = Color3.fromRGB(27, 36, 63),
    border = Color3.fromRGB(36, 48, 84),
    accent = Color3.fromRGB(86, 156, 255),
    toggle = Color3.fromRGB(86, 156, 255),
    slider = Color3.fromRGB(122, 124, 255),
    section = Color3.fromRGB(110, 190, 255),
    pill = Color3.fromRGB(86, 156, 255),
    switchOff = Color3.fromRGB(44, 56, 92),
    text = Color3.fromRGB(232, 239, 255),
    muted = Color3.fromRGB(128, 148, 190),
    selected = Color3.fromRGB(36, 66, 124),
    option = Color3.fromRGB(22, 29, 52),
})
-- Ocean: morska zielen i turkus.
uiState.themes.Ocean = uiState.fillThemeRoles({
    panel = Color3.fromRGB(8, 20, 22),
    row = Color3.fromRGB(15, 34, 37),
    rowHover = Color3.fromRGB(22, 49, 53),
    border = Color3.fromRGB(32, 66, 70),
    accent = Color3.fromRGB(56, 200, 190),
    toggle = Color3.fromRGB(56, 200, 190),
    slider = Color3.fromRGB(70, 150, 240),
    section = Color3.fromRGB(80, 220, 200),
    pill = Color3.fromRGB(56, 200, 190),
    switchOff = Color3.fromRGB(40, 74, 78),
    text = Color3.fromRGB(228, 246, 244),
    muted = Color3.fromRGB(124, 164, 164),
    selected = Color3.fromRGB(24, 88, 86),
    option = Color3.fromRGB(18, 41, 44),
})
-- Emerald: szmaragdowa zielen.
uiState.themes.Emerald = uiState.fillThemeRoles({
    panel = Color3.fromRGB(8, 18, 13),
    row = Color3.fromRGB(15, 33, 24),
    rowHover = Color3.fromRGB(22, 48, 35),
    border = Color3.fromRGB(32, 68, 50),
    accent = Color3.fromRGB(64, 200, 120),
    toggle = Color3.fromRGB(64, 200, 120),
    slider = Color3.fromRGB(150, 210, 80),
    section = Color3.fromRGB(90, 220, 160),
    pill = Color3.fromRGB(64, 200, 120),
    switchOff = Color3.fromRGB(42, 78, 58),
    text = Color3.fromRGB(230, 247, 238),
    muted = Color3.fromRGB(124, 160, 140),
    selected = Color3.fromRGB(24, 92, 56),
    option = Color3.fromRGB(17, 40, 28),
})
-- Crimson: czerwien i roz.
uiState.themes.Crimson = uiState.fillThemeRoles({
    panel = Color3.fromRGB(22, 9, 12),
    row = Color3.fromRGB(40, 16, 20),
    rowHover = Color3.fromRGB(58, 24, 30),
    border = Color3.fromRGB(84, 36, 44),
    accent = Color3.fromRGB(240, 72, 92),
    toggle = Color3.fromRGB(240, 72, 92),
    slider = Color3.fromRGB(255, 130, 90),
    section = Color3.fromRGB(250, 100, 120),
    pill = Color3.fromRGB(240, 72, 92),
    switchOff = Color3.fromRGB(95, 48, 55),
    text = Color3.fromRGB(250, 233, 235),
    muted = Color3.fromRGB(180, 124, 134),
    selected = Color3.fromRGB(128, 32, 48),
    option = Color3.fromRGB(50, 20, 25),
})
-- Amber: cieply bursztyn i zloto.
uiState.themes.Amber = uiState.fillThemeRoles({
    panel = Color3.fromRGB(22, 16, 9),
    row = Color3.fromRGB(40, 29, 16),
    rowHover = Color3.fromRGB(58, 42, 24),
    border = Color3.fromRGB(84, 62, 35),
    accent = Color3.fromRGB(245, 166, 66),
    toggle = Color3.fromRGB(245, 166, 66),
    slider = Color3.fromRGB(250, 110, 70),
    section = Color3.fromRGB(250, 200, 90),
    pill = Color3.fromRGB(245, 166, 66),
    switchOff = Color3.fromRGB(96, 72, 46),
    text = Color3.fromRGB(252, 240, 226),
    muted = Color3.fromRGB(186, 156, 120),
    selected = Color3.fromRGB(130, 82, 28),
    option = Color3.fromRGB(50, 36, 20),
})
-- Violet: gleboki fiolet.
uiState.themes.Violet = uiState.fillThemeRoles({
    panel = Color3.fromRGB(15, 11, 26),
    row = Color3.fromRGB(28, 21, 47),
    rowHover = Color3.fromRGB(40, 30, 67),
    border = Color3.fromRGB(62, 48, 98),
    accent = Color3.fromRGB(155, 116, 255),
    toggle = Color3.fromRGB(155, 116, 255),
    slider = Color3.fromRGB(105, 160, 255),
    section = Color3.fromRGB(180, 140, 255),
    pill = Color3.fromRGB(155, 116, 255),
    switchOff = Color3.fromRGB(74, 58, 112),
    text = Color3.fromRGB(240, 235, 255),
    muted = Color3.fromRGB(154, 140, 190),
    selected = Color3.fromRGB(86, 58, 160),
    option = Color3.fromRGB(34, 26, 58),
})
-- Rose: roz i pudrowy roz.
uiState.themes.Rose = uiState.fillThemeRoles({
    panel = Color3.fromRGB(22, 10, 18),
    row = Color3.fromRGB(40, 18, 32),
    rowHover = Color3.fromRGB(58, 27, 46),
    border = Color3.fromRGB(84, 40, 66),
    accent = Color3.fromRGB(245, 110, 170),
    toggle = Color3.fromRGB(245, 110, 170),
    slider = Color3.fromRGB(255, 150, 120),
    section = Color3.fromRGB(250, 140, 190),
    pill = Color3.fromRGB(245, 110, 170),
    switchOff = Color3.fromRGB(95, 52, 76),
    text = Color3.fromRGB(252, 234, 243),
    muted = Color3.fromRGB(184, 134, 160),
    selected = Color3.fromRGB(130, 42, 86),
    option = Color3.fromRGB(50, 23, 40),
})
uiState.textSoften = 0
for _, palette in pairs(uiState.themes) do
    local textLum = uiState.luminance(palette.text)
    local panelLum = uiState.luminance(palette.panel)
    if math.abs(textLum - panelLum) < 0.35 then
        palette.text = uiState.contrastText(palette.panel)
    end
    palette.text = palette.text:Lerp(palette.muted, uiState.textSoften)
end
if not uiState.themes[uiState.themeName] then
uiState.themeName = "Graphite"
end
-- Gradient tla glownego panelu (na skos: lewy gorny rog -> prawy dolny,
-- dzieki czemu kolory roznia sie takze na bokach panelu). Klucz = nazwa motywu.
-- Motyw bez wlasnego wpisu dostaje gradient wyliczony z panelu i akcentu.
uiState.panelGradientAngle = 135
uiState.panelGradients = {
    Graphite = {
        top = Color3.fromRGB(20, 20, 25),
        mid = Color3.fromRGB(8, 8, 11),
        bottom = Color3.fromRGB(3, 3, 5),
    },
    Blurple = {
        top = Color3.fromRGB(44, 46, 62),
        mid = Color3.fromRGB(29, 30, 38),
        bottom = Color3.fromRGB(17, 18, 28),
    },
    Mauve = {
        top = Color3.fromRGB(42, 33, 43),
        mid = Color3.fromRGB(24, 21, 25),
        bottom = Color3.fromRGB(16, 13, 18),
    },
    Midnight = {
        top = Color3.fromRGB(24, 38, 74),
        mid = Color3.fromRGB(10, 14, 30),
        bottom = Color3.fromRGB(4, 6, 15),
    },
    Ocean = {
        top = Color3.fromRGB(18, 52, 52),
        mid = Color3.fromRGB(8, 21, 24),
        bottom = Color3.fromRGB(3, 9, 11),
    },
    Emerald = {
        top = Color3.fromRGB(17, 50, 31),
        mid = Color3.fromRGB(8, 19, 14),
        bottom = Color3.fromRGB(3, 8, 6),
    },
    Crimson = {
        top = Color3.fromRGB(68, 22, 32),
        mid = Color3.fromRGB(24, 10, 14),
        bottom = Color3.fromRGB(11, 4, 7),
    },
    Amber = {
        top = Color3.fromRGB(66, 42, 18),
        mid = Color3.fromRGB(24, 17, 10),
        bottom = Color3.fromRGB(11, 8, 4),
    },
    Violet = {
        top = Color3.fromRGB(46, 33, 86),
        mid = Color3.fromRGB(16, 11, 29),
        bottom = Color3.fromRGB(7, 5, 14),
    },
    Rose = {
        top = Color3.fromRGB(68, 26, 50),
        mid = Color3.fromRGB(24, 11, 19),
        bottom = Color3.fromRGB(11, 5, 9),
    },
}
function uiState.getPanelGradient(name)
    name = name or uiState.themeName
    local g = uiState.panelGradients[name]
    if g then
        return g
    end
    local palette = uiState.themes[name] or uiState.themes[uiState.themeName] or COLORS
    local base = palette.panel or COLORS.panel
    local accent = palette.accent or COLORS.accent
    return {
        top = base:Lerp(accent, 0.18):Lerp(Color3.new(1, 1, 1), 0.06),
        mid = base,
        bottom = base:Lerp(Color3.new(0, 0, 0), 0.45):Lerp(accent, 0.06),
    }
end
for _, palette in pairs(uiState.themes) do
    uiState.fillThemeRoles(palette)
end
for key, color in pairs(uiState.themes[uiState.themeName]) do
    COLORS[key] = color
end
function uiState.applyTheme(name, force)
    local palette = uiState.themes[name]
    if not palette or (name == uiState.themeName and not force) then
        return
    end
        local map = {}
    for key, newColor in pairs(palette) do
        local oldColor = COLORS[key]
        if table.find(uiState.themeRoles, key) then
            oldColor = nil
        end
        if oldColor and oldColor ~= newColor then
            table.insert(map, { oldColor, newColor })
        end
    end
    for key, newColor in pairs(palette) do
        COLORS[key] = newColor
    end
    uiState.themeName = name
    -- Tekst aktywnej zakladki lezy na ciemnym pillu, nie na akcencie,
    -- wiec kontrast liczymy od tla panelu (nie od jaskrawego accentu).
    uiState.tabActiveText = uiState.contrastText(COLORS.panel)
    local function remap(color)
        for i = 1, #map do
            local old = map[i][1]
            if math.abs(color.R - old.R) < 0.004
                and math.abs(color.G - old.G) < 0.004
                and math.abs(color.B - old.B) < 0.004
            then
                return map[i][2]
            end
        end
        return nil
    end
    local function fix(inst, prop)
        local ok, color = pcall(function()
            return inst[prop]
        end)
        if ok and typeof(color) == "Color3" then
            local replacement = remap(color)
            if replacement then
                inst[prop] = replacement
            end
        end
    end
    for _, inst in ipairs(gui:GetDescendants()) do
        if inst:IsA("GuiObject") then
            if not inst:GetAttribute("NoTheme") then
                fix(inst, "BackgroundColor3")
                if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
                    fix(inst, "TextColor3")
                end
                if inst:IsA("TextBox") then
                    fix(inst, "PlaceholderColor3")
                end
                if inst:IsA("ScrollingFrame") then
                    fix(inst, "ScrollBarImageColor3")
                end
                if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
                    fix(inst, "ImageColor3")
                end
            end
        elseif inst:IsA("UIStroke") then
            if not (inst.Parent and inst.Parent:GetAttribute("NoTheme")) then
                fix(inst, "Color")
            end
        end
    end
        for _, fn in ipairs(THEME_REPAINTS) do
        pcall(fn)
    end
end
uiState.uiSounds = {
    hover = {
        ids = {
            "rbxassetid://10066931761",
            "rbxassetid://10066942189",
            "rbxassetid://408524543",
            "rbxasset://sounds/clickfast.wav",
            "rbxasset://sounds/switch.wav",
            "rbxasset://sounds/snap.mp3",
        },
        volume = 0.12, speed = 1,
    },
    click = {
        ids = {
            "rbxassetid://6895079853",
            "rbxassetid://15675059323",
            "rbxassetid://552900451",
            "rbxasset://sounds/switch.wav",
            "rbxasset://sounds/button.wav",
            "rbxasset://sounds/snap.mp3",
        },
        volume = 0.3, speed = 1,
    },
    on = {
        ids = {
            "rbxassetid://15675059323",
            "rbxassetid://6895079853",
            "rbxasset://sounds/electronicpingshort.wav",
            "rbxasset://sounds/switch.wav",
            "rbxasset://sounds/snap.mp3",
        },
        volume = 0.3, speed = 1.2,
    },
    off = {
        ids = {
            "rbxassetid://15675059323",
            "rbxassetid://6895079853",
            "rbxasset://sounds/electronicpingshort.wav",
            "rbxasset://sounds/switch.wav",
            "rbxasset://sounds/snap.mp3",
        },
        volume = 0.28, speed = 0.8,
    },
    -- Popup notification sounds (played only while the UI is minimized/hidden).
    -- Soft, low "thock" style: built-in Roblox clicks, pitched down, quiet,
    -- with highs filtered out (soft = true). IDs are tried in order.
    notify = {
        ids = {
            "rbxasset://sounds/switch.wav",
            "rbxasset://sounds/button.wav",
            "rbxasset://sounds/clickfast.wav",
            "rbxasset://sounds/snap.mp3",
        },
        volume = 0.22, speed = 0.7, soft = true,
    },
    notifyOn = {
        ids = {
            "rbxasset://sounds/switch.wav",
            "rbxasset://sounds/button.wav",
            "rbxasset://sounds/clickfast.wav",
            "rbxasset://sounds/snap.mp3",
        },
        volume = 0.22, speed = 0.8, soft = true,
    },
    notifyOff = {
        ids = {
            "rbxasset://sounds/switch.wav",
            "rbxasset://sounds/button.wav",
            "rbxasset://sounds/clickfast.wav",
            "rbxasset://sounds/snap.mp3",
        },
        volume = 0.2, speed = 0.6, soft = true,
    },
    notifyError = {
        ids = {
            "rbxasset://sounds/button.wav",
            "rbxasset://sounds/switch.wav",
            "rbxasset://sounds/snap.mp3",
        },
        volume = 0.22, speed = 0.5, soft = true,
    },
}
do
    local ContentProvider = game:GetService("ContentProvider")
    local soundObjects = {}     local resolving = {}
    local lastHover = 0
        local function resolveSound(kind)
        if soundObjects[kind] or resolving[kind] then
            return
        end
        resolving[kind] = true
        task.spawn(function()
            local config = uiState.uiSounds[kind]
            for _, id in ipairs(config.ids) do
                local ok, sound = pcall(function()
                    local candidate = Instance.new("Sound")
                    candidate.Name = "UiSound_" .. kind
                    candidate.SoundId = id
                    candidate.Volume = config.volume
                    candidate.PlaybackSpeed = config.speed
                    if config.soft then
                        pcall(function()
                            local eq = Instance.new("EqualizerSoundEffect")
                            eq.LowGain = 2
                            eq.MidGain = -6
                            eq.HighGain = -30
                            eq.Parent = candidate
                        end)
                    end
                    candidate.Parent = gui
                    pcall(function()
                        ContentProvider:PreloadAsync({ candidate })
                    end)
                    if candidate.TimeLength > 0 then
                        return candidate
                    end
                    candidate:Destroy()
                    return nil
                end)
                if ok and sound then
                    soundObjects[kind] = sound
                    break
                end
            end
            resolving[kind] = nil
        end)
    end
    function uiState.playUiSound(kind)
        if not uiState.uiSoundsEnabled then
            return
        end
        if not uiState.uiSounds[kind] then
            return
        end
        if kind == "hover" then
            local now = os.clock()
            if now - lastHover < 0.06 then
                return
            end
            lastHover = now
        end
        local sound = soundObjects[kind]
        if not sound or not sound.Parent then
            soundObjects[kind] = nil
            resolveSound(kind)             return
        end
        pcall(function()
            sound.TimePosition = 0
            sound:Play()
        end)
    end
        for kind in pairs(uiState.uiSounds) do
        resolveSound(kind)
    end
            local function bindButtonSounds(inst)
        if not (inst:IsA("TextButton") or inst:IsA("ImageButton")) then
            return
        end
        if inst:GetAttribute("NoSound") then
            return
        end
        inst.MouseEnter:Connect(function()
            uiState.playUiSound("hover")
        end)
        inst.Activated:Connect(function()
            if not inst:GetAttribute("UiToggle") then
                uiState.playUiSound("click")
            end
        end)
    end
    gui.DescendantAdded:Connect(bindButtonSounds)
    for _, inst in ipairs(gui:GetDescendants()) do
        bindButtonSounds(inst)
    end
end
local TWEEN_FAST = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
uiState.cornerScale = 0.8
local function addCorner(parent, radius, exact)
    if not exact and radius >= 5 then
        radius = math.floor(radius * uiState.cornerScale + 0.5)
    end
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = parent
    return c
end
-- sila gradientu na wierszach/panelach: 0 = plasko (bez gradientu), 1 = stary mocny wyglad
uiState.depthStrength = 0.2
local function addDepth(parent)
    local k = uiState.depthStrength
    if k <= 0 then
        return
    end
    local function shade(loss, blue)
        local v = 255 - loss * k
        return Color3.fromRGB(v, v, v - (blue or 0) * k)
    end
    local gradient = Instance.new("UIGradient")
    gradient.Rotation = 90
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, shade(0)),
        ColorSequenceKeypoint.new(0.45, shade(23, -6)),
        ColorSequenceKeypoint.new(1, shade(79, -14)),
    })
    gradient.Parent = parent
end
local function addStroke(parent, transparency)
    local s = Instance.new("UIStroke")
    s.Color = COLORS.border
    s.Thickness = 1
    s.Transparency = transparency or 0
    s.Parent = parent
    onRepaint(function()
        s.Color = COLORS.border
    end)
    return s
end
local function addHover(button)
    button.MouseEnter:Connect(function()
        if button:GetAttribute("Flat") then
            TweenService:Create(button, TWEEN_FAST, {
                BackgroundColor3 = COLORS.rowHover,
                BackgroundTransparency = 0.55,
            }):Play()
        else
            TweenService:Create(button, TWEEN_FAST, { BackgroundColor3 = COLORS.rowHover }):Play()
        end
    end)
    button.MouseLeave:Connect(function()
        if button:GetAttribute("Flat") then
            TweenService:Create(button, TWEEN_FAST, {
                BackgroundColor3 = COLORS.row,
                BackgroundTransparency = 1,
            }):Play()
        else
            TweenService:Create(button, TWEEN_FAST, { BackgroundColor3 = COLORS.row }):Play()
        end
    end)
end
local function addPressEffect(button)
    local scale = Instance.new("UIScale")
    scale.Parent = button
    button.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            TweenService:Create(scale, TWEEN_FAST, { Scale = 0.97 }):Play()
        end
    end)
    button.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            TweenService:Create(scale, TWEEN_FAST, { Scale = 1 }):Play()
        end
    end)
end
uiState.contentWidth = 440
uiState.sidebarW = 190
uiState.sidebarColW = 56
uiState.panelWidth = uiState.contentWidth + uiState.sidebarW
function uiState.frameWidth()
    return uiState.contentWidth
        + (uiState.sidebarCollapsed and uiState.sidebarColW or uiState.sidebarW)
end
uiState.panelH = (function()
    local camera = workspace.CurrentCamera
    local viewportH = camera and camera.ViewportSize.Y or 1080
    return math.clamp(math.floor(viewportH - 280), 420, 505)
end)()
uiState.statsH = 26
uiState.panelH += uiState.statsH
local frame = Instance.new("Frame")
frame.Name = "Panel"
frame.Size = UDim2.fromOffset(uiState.frameWidth(), uiState.panelH)
if uiState.panelX and uiState.panelY then
    local viewport = workspace.CurrentCamera
        and workspace.CurrentCamera.ViewportSize
        or Vector2.new(1920, 1080)
    frame.Position = UDim2.fromOffset(
        math.clamp(uiState.panelX, 0, math.max(0, viewport.X - uiState.frameWidth())),
        math.clamp(uiState.panelY, 0, math.max(0, viewport.Y - uiState.panelH))
    )
else
    frame.Position = UDim2.new(0, 12, 0.5, -math.floor(uiState.panelH / 2))
end
-- Tlo panelu jest biale, a wlasciwe barwy nadaje mu UIGradient (PanelGradient).
-- Dzieki temu gradient dziala z kazdym motywem, a uiOpacity dalej dziala bez zmian.
frame.BackgroundColor3 = Color3.new(1, 1, 1)
frame.BorderSizePixel = 0
frame.ZIndex = 2
frame:SetAttribute("NoTheme", true)
frame.Parent = gui
addCorner(frame, 12)
do
    local panelGradient = Instance.new("UIGradient")
    panelGradient.Name = "PanelGradient"
    panelGradient.Rotation = uiState.panelGradientAngle
    panelGradient.Parent = frame
    uiState.panelGradient = panelGradient
end
pcall(function()
    frame:SetAttribute("Author", "dice")
    local mark = Instance.new("StringValue")
    mark.Name = "MadeByDice"
    mark.Value = "made by dice"
    mark.Parent = frame
end)
do
        local shadowLayers = {}
    for i = 1, 3 do
        local layer = Instance.new("Frame")
        layer.Name = "Shadow" .. i
        layer.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
        layer.BackgroundTransparency = 0.5 + i * 0.12
        layer.BorderSizePixel = 0
        layer.ZIndex = 1
        layer.Parent = gui
        local layerCorner = Instance.new("UICorner")
        layerCorner.CornerRadius = UDim.new(0, math.floor(12 * uiState.cornerScale + 0.5) + i * 2)
        layerCorner.Parent = layer
        shadowLayers[i] = layer
    end
    local function syncShadow()
        for i, layer in ipairs(shadowLayers) do
            local grow = i * 2
            layer.Visible = frame.Visible
            layer.Size = UDim2.new(
                frame.Size.X.Scale, frame.Size.X.Offset + grow * 2,
                frame.Size.Y.Scale, frame.Size.Y.Offset + grow * 2
            )
            layer.Position = UDim2.new(
                frame.Position.X.Scale, frame.Position.X.Offset - grow,
                frame.Position.Y.Scale, frame.Position.Y.Offset - grow + 3
            )
        end
    end
    frame:GetPropertyChangedSignal("Position"):Connect(syncShadow)
    frame:GetPropertyChangedSignal("Size"):Connect(syncShadow)
    frame:GetPropertyChangedSignal("Visible"):Connect(syncShadow)
    syncShadow()
        local logoRing = Instance.new("Frame")
    logoRing.Name = "LogoRing"
    logoRing.AnchorPoint = Vector2.new(0.5, 0.5)
    logoRing.Position = UDim2.new(0, 20, 0, 16)
    logoRing.Size = UDim2.fromOffset(22, 22)
    logoRing.BackgroundTransparency = 1
    logoRing.BorderSizePixel = 0
    logoRing.ZIndex = 4
    logoRing:SetAttribute("NoTheme", true)
    logoRing.Parent = frame
    local logoImage = Instance.new("ImageLabel")
    logoImage.Name = "LogoImage"
    logoImage.AnchorPoint = Vector2.new(0.5, 0.5)
    logoImage.Position = UDim2.fromScale(0.5, 0.5)
    logoImage.Size = UDim2.fromScale(1, 1)
    logoImage.BackgroundTransparency = 1
    logoImage.BorderSizePixel = 0
    logoImage.Image = "rbxthumb://type=Asset&id=92838785687682&w=150&h=150"
    logoImage.ScaleType = Enum.ScaleType.Fit
    logoImage.ZIndex = 5
    logoImage:SetAttribute("NoTheme", true)
    logoImage.Parent = logoRing
    local logoCorner = Instance.new("UICorner")
    logoCorner.CornerRadius = UDim.new(0, 6)
    logoCorner.Parent = logoImage
    uiState.logoImage = logoImage
end
local stroke = Instance.new("UIStroke")
stroke.Name = "PanelOutline"
stroke.Color = Color3.new(1, 1, 1)
stroke.Thickness = 1
-- Przezroczystosc zalatwia gradient outline'u (mnozy sie przez te wartosc).
stroke.Transparency = 0
stroke.Parent = frame
do
    -- Outline podaza za gradientem tla: jest tylko troche jasniejszy od panelu
    -- i polprzezroczysty, wiec nie odcina sie tak mocno jak stary COLORS.border.
    local outlineGradient = Instance.new("UIGradient")
    outlineGradient.Name = "OutlineGradient"
    outlineGradient.Rotation = uiState.panelGradientAngle
    outlineGradient.Parent = stroke
    uiState.panelOutlineGradient = outlineGradient
    function uiState.paintPanelGradient()
        local g = uiState.getPanelGradient()
        local white = Color3.new(1, 1, 1)
        local function lift(c)
            return c:Lerp(white, 0.16)
        end
        uiState.panelGradient.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, g.top),
            ColorSequenceKeypoint.new(0.5, g.mid),
            ColorSequenceKeypoint.new(1, g.bottom),
        })
        outlineGradient.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, lift(g.top)),
            ColorSequenceKeypoint.new(0.5, lift(g.mid)),
            ColorSequenceKeypoint.new(1, lift(g.bottom)),
        })
        outlineGradient.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.40),
            NumberSequenceKeypoint.new(0.5, 0.50),
            NumberSequenceKeypoint.new(1, 0.60),
        })
        stroke.Color = white
    end
    uiState.paintPanelGradient()
end
onRepaint(function()
    uiState.paintPanelGradient()
end)
do
    -- UI OPACITY (Settings > Theme)
    local function near(a, b)
        return math.abs(a.R - b.R) < 0.004
            and math.abs(a.G - b.G) < 0.004
            and math.abs(a.B - b.B) < 0.004
    end
    -- only "surfaces" get see-through; toggles, fills, knobs, text stay solid
    local function isSurface(inst)
        if not inst:IsA("GuiObject") then
            return false
        end
        if inst == frame then
            return true
        end
        local c = inst.BackgroundColor3
        return near(c, COLORS.panel) or near(c, COLORS.row)
            or near(c, COLORS.rowHover) or near(c, COLORS.option)
    end
    -- OpBase = transparency before scaling, OpApplied = what we wrote.
    -- If something else changed it since (hover tween, fade), take that as the new base.
    local function process(inst, opacity)
        local cur = inst.BackgroundTransparency
        local base = inst:GetAttribute("OpBase")
        local applied = inst:GetAttribute("OpApplied")
        if base == nil or applied == nil or math.abs(cur - applied) > 0.001 then
            base = cur
        end
        local new = base >= 1 and 1 or (1 - (1 - base) * opacity)
        inst:SetAttribute("OpBase", base)
        inst:SetAttribute("OpApplied", new)
        inst.BackgroundTransparency = new
    end
    local function handle(inst, opacity)
        if inst:IsA("GuiObject")
            and (inst:GetAttribute("OpBase") ~= nil or isSurface(inst))
        then
            pcall(process, inst, opacity)
        end
    end
    function uiState.applyUiOpacityTree(root)
        if not root or not root.Parent then
            return
        end
        local opacity = uiState.uiOpacity or 1
        handle(root, opacity)
        for _, inst in ipairs(root:GetDescendants()) do
            handle(inst, opacity)
        end
    end
    function uiState.applyUiOpacityElement(inst)
        if inst then
            handle(inst, uiState.uiOpacity or 1)
        end
    end
    local function applyAll()
        local opacity = uiState.uiOpacity or 1
        handle(frame, opacity)
        for _, inst in ipairs(frame:GetDescendants()) do
            handle(inst, opacity)
        end
        for _, child in ipairs(gui:GetChildren()) do
            if child.Name:match("^Shadow[123]$") then
                handle(child, opacity)
            elseif child.Name:match("SettingsWindow$") then
                -- popup panels ustawien (Aim, Highlight, Simon, POV, Leaderboard)
                handle(child, opacity)
                for _, inst in ipairs(child:GetDescendants()) do
                    handle(inst, opacity)
                end
            end
        end
        uiState.applyUiOpacityTree(uiState.lbPanel)
    end
    local pending = false
    function uiState.applyUiOpacity()
        if pending then
            return
        end
        pending = true
        task.defer(function()
            pending = false
            applyAll()
        end)
    end
    -- elements created later (lists, rows built on demand)
    frame.DescendantAdded:Connect(function(inst)
        if (uiState.uiOpacity or 1) < 1 then
            task.defer(function()
                if inst.Parent then
                    handle(inst, uiState.uiOpacity or 1)
                end
            end)
        end
    end)
    applyAll()
end
local titleBar = Instance.new("Frame")
titleBar.Name = "TitleBar"
titleBar.Size = UDim2.new(1, 0, 0, 33)
titleBar.BackgroundTransparency = 1
titleBar.Active = true
titleBar.ZIndex = 3
titleBar.Parent = frame
uiState.titleText = "Atropine"
local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -125, 1, 0)
titleLabel.Position = UDim2.fromOffset(40, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Text = uiState.titleText
titleLabel.FontFace = FontKit.Bold
titleLabel.TextSize = 14
titleLabel.TextColor3 = COLORS.text
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.ZIndex = 4
titleLabel.Parent = titleBar
local discordLabel = Instance.new("TextLabel")
discordLabel.Name = "DiscordLabel"
discordLabel.AnchorPoint = Vector2.new(0, 0.5)
discordLabel.Position = UDim2.new(0, 40 + math.max(titleLabel.TextBounds.X, 70) + 10, 0.5, 0)
discordLabel.Size = UDim2.fromOffset(150, 16)
discordLabel.BackgroundTransparency = 1
discordLabel.Text = ""
discordLabel.Visible = false
discordLabel.FontFace = FontKit.Medium
discordLabel.TextSize = 12
discordLabel.TextColor3 = COLORS.muted
discordLabel.TextXAlignment = Enum.TextXAlignment.Left
discordLabel.ZIndex = 4
discordLabel.Parent = titleBar
local divider = Instance.new("Frame")
divider.Size = UDim2.new(1, -24, 0, 1)
divider.Position = UDim2.fromOffset(12, 33)
divider.BackgroundColor3 = COLORS.border
divider.BorderSizePixel = 0
divider.ZIndex = 3
divider.Parent = frame
onRepaint(function()
    divider.BackgroundColor3 = COLORS.border
    titleLabel.TextColor3 = COLORS.text
    discordLabel.TextColor3 = COLORS.muted
end)
local activeTab = "Home"
uiState.content = Instance.new("Frame")
uiState.content.Name = "Content"
uiState.content.AnchorPoint = Vector2.new(1, 0)
uiState.content.Position = UDim2.new(1, 0, 0, 34)
uiState.content.Size = UDim2.new(0, uiState.contentWidth, 1, -34 - uiState.statsH)
uiState.content.BackgroundTransparency = 1
uiState.content.ZIndex = 3
uiState.content.Parent = frame
local tabsRow = Instance.new("Frame")
tabsRow.Name = "Sidebar"
tabsRow.Position = UDim2.fromOffset(0, 34)
tabsRow.Size = UDim2.new(0, uiState.sidebarCollapsed and uiState.sidebarColW or uiState.sidebarW, 1, -34 - uiState.statsH)
tabsRow.BackgroundTransparency = 1
tabsRow.ClipsDescendants = true
tabsRow.ZIndex = 3
tabsRow.Parent = frame
uiState.tabActiveText = uiState.contrastText(COLORS.panel)
-- Bottom status bar: time to next day (left) and match server (right).
;(function()
    local Workspace = game:GetService("Workspace")
    local bar = Instance.new("Frame")
    bar.Name = "StatsBar"
    bar.AnchorPoint = Vector2.new(0, 1)
    bar.Position = UDim2.new(0, 0, 1, 0)
    bar.Size = UDim2.new(1, 0, 0, uiState.statsH)
    bar.BackgroundTransparency = 1
    bar.ZIndex = 3
    bar.Parent = frame
    uiState.statsBar = bar
    local function makeLabel(x, width, alignment)
        local label = Instance.new("TextLabel")
        label.Position = x
        label.Size = width
        label.BackgroundTransparency = 1
        label.FontFace = FontKit.Medium
        label.TextSize = 12
        label.TextColor3 = COLORS.muted
        label.TextXAlignment = alignment
        label.TextTruncate = Enum.TextTruncate.AtEnd
        label.RichText = true
        label.ZIndex = 4
        label.Parent = bar
        return label
    end
    local dayLabel = makeLabel(UDim2.fromOffset(12, 1), UDim2.new(0.35, -12, 1, -1), Enum.TextXAlignment.Left)
    local timeLabel = makeLabel(UDim2.new(0.35, 0, 0, 1), UDim2.new(0.3, 0, 1, -1), Enum.TextXAlignment.Center)
    local serverLabel = makeLabel(UDim2.new(0.65, 0, 0, 1), UDim2.new(0.35, -12, 1, -1), Enum.TextXAlignment.Right)
    dayLabel.Text = ""
    timeLabel.Text = "Time: —"
    serverLabel.Text = "Server: —"

    local function colored(title, value)
        return title .. ' <font color="#' .. COLORS.accent:ToHex() .. '"><b>' .. value .. '</b></font>'
    end

    -- Seconds left until the next day, or nil if the attributes are not set yet.
    local function getTimeToNextDay()
        local dayStartedAt = Workspace:GetAttribute("DayStartedAt")
        local dayLength = Workspace:GetAttribute("DayLengthSeconds")
        if type(dayStartedAt) ~= "number" or type(dayLength) ~= "number" then
            return nil
        end
        local remaining = dayLength - (Workspace:GetServerTimeNow() - dayStartedAt)
        return math.max(remaining, 0)
    end
    local function formatTime(seconds)
        seconds = math.ceil(seconds)
        return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
    end

    -- Workspace.<name> can be an attribute or a ValueBase child.
    local function getWorkspaceValue(name)
        local value = Workspace:GetAttribute(name)
        if value == nil then
            local child = Workspace:FindFirstChild(name)
            if child then
                local ok, v = pcall(function() return child.Value end)
                value = ok and v or nil
            end
        end
        if value == nil or tostring(value) == "" then
            return nil
        end
        return tostring(value)
    end

    local lastDayText, lastTimeText
    -- Next Day: refreshed every second.
    local function renderMain()
        local remaining = getTimeToNextDay()
        local matchDay = tonumber(getWorkspaceValue("MatchDay"))
        local dayText
        if not matchDay and not remaining then
            -- brak danych o dniu: nie pokazujemy "Next Day (-)"
            dayText = ""
        else
            local nextDay = matchDay and tostring(matchDay + 1) or "—"
            dayText = colored("Next Day (" .. nextDay .. ")",
                remaining and formatTime(remaining) or "—")
        end
        if dayText ~= lastDayText then
            lastDayText = dayText
            dayLabel.Text = dayText
        end
    end
    -- Server: Workspace.MatchServerGeo is read only once; later repaints reuse the cached value.
    local serverGeo = getWorkspaceValue("MatchServerGeo")
    local function renderServer()
        serverLabel.Text = colored("Server:", serverGeo or "—")
    end
    -- Time: refreshed every 5 seconds. DistributedGameTime is in seconds; show whole minutes.
    local function renderTime()
        local minutes = math.floor(Workspace.DistributedGameTime / 60)
        local timeText = colored("Time:", minutes .. " min")
        if timeText ~= lastTimeText then
            lastTimeText = timeText
            timeLabel.Text = timeText
        end
    end
    onRepaint(function()
        dayLabel.TextColor3 = COLORS.muted
        timeLabel.TextColor3 = COLORS.muted
        serverLabel.TextColor3 = COLORS.muted
        lastDayText, lastTimeText = nil, nil
        renderMain()
        renderTime()
        renderServer()
    end)
    renderMain()
    renderTime()
    renderServer()

    local running = true
    task.spawn(function()
        while running do
            renderMain()
            task.wait(1)
        end
    end)
    task.spawn(function()
        while running do
            renderTime()
            task.wait(5)
        end
    end)
    function uiState.statsUnload()
        running = false
    end
end)()
do
    local PILL_SLIDE = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local TAB_STEP = 32 + 4           local TAB_TOP = 7
    local pill = Instance.new("Frame")
    pill.Name = "TabPill"
    pill.Position = UDim2.new(0, 6, 0, TAB_TOP)
pill.Size = UDim2.new(1, -12, 0, 32)     pill.BackgroundColor3 = Color3.new(1, 1, 1)     pill.BorderSizePixel = 0
    pill.Active = false
    pill.ZIndex = 3
    pill:SetAttribute("NoTheme", true)
    pill.Parent = tabsRow
    addCorner(pill, 10)
    -- identyczny wyglad jak panele (Config Manager, grupy): COLORS.row + addDepth
    pill.BackgroundTransparency = 0
    addDepth(pill)
    local function paintPill()
        pill.BackgroundColor3 = COLORS.row
    end
    paintPill()
    onRepaint(paintPill)
        function uiState.movePill(index, instant)
        local target = UDim2.new(0, 6, 0, TAB_TOP + index * TAB_STEP)
        if instant then
            pill.Position = target
        else
            TweenService:Create(pill, PILL_SLIDE, { Position = target }):Play()
        end
    end
end
uiState.sidebarFade = {}
uiState.sidebarTabs = Instance.new("Frame")
uiState.sidebarTabs.Name = "TabList"
uiState.sidebarTabs.Position = UDim2.fromOffset(6, 8)
uiState.sidebarTabs.Size = UDim2.new(1, -12, 0, 380)
uiState.sidebarTabs.BackgroundTransparency = 1
uiState.sidebarTabs.ZIndex = 3
uiState.sidebarTabs.Parent = tabsRow
do
    local tabLayout = Instance.new("UIListLayout")
    tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
    tabLayout.Padding = UDim.new(0, 4)
    tabLayout.Parent = uiState.sidebarTabs
end
function uiState.makeTab(name, text, index, isActive)
    local tab = Instance.new("TextButton")
    tab.Name = name
    tab.LayoutOrder = index
    tab.Size = UDim2.new(1, 0, 0, 32)
    tab.BackgroundColor3 = COLORS.accent
    tab.BackgroundTransparency = 1     tab.BorderSizePixel = 0
    tab.AutoButtonColor = false
    tab.FontFace = FontKit.SemiBold
    tab.TextSize = 12
    tab.Text = text
    tab.TextColor3 = isActive and uiState.tabActiveText or COLORS.muted
    tab.ZIndex = 3
    tab.Parent = uiState.sidebarTabs
    addCorner(tab, 6)
    addPressEffect(tab)
        tab.MouseEnter:Connect(function()
        if activeTab ~= text then
            TweenService:Create(tab, TWEEN_FAST, {
                TextColor3 = COLORS.text,
                BackgroundTransparency = 0.94,
            }):Play()
        end
    end)
    tab.MouseLeave:Connect(function()
        if activeTab ~= text then
            TweenService:Create(tab, TWEEN_FAST, {
                TextColor3 = COLORS.muted,
                BackgroundTransparency = 1,
            }):Play()
        end
    end)
    return tab
end
uiState.homeTab = uiState.makeTab("HomeTab", "Home", 0, true)
local mainTab = uiState.makeTab("CombatTab", "Combat", 1, false)
uiState.visualsTab = uiState.makeTab("VisualsTab", "Visuals", 2, false)
local gameTab = uiState.makeTab("GameTab", "Events", 3, false)
uiState.blacklistTab = uiState.makeTab("BlacklistTab", "Blacklist", 4, false)
local settingsTab = uiState.makeTab("SettingsTab", "Settings", 5, false)
do
    local TextService = game:GetService("TextService")
    local ICON = 20      local GAP = 12               local ICON_X = math.floor((uiState.sidebarColW - 12 - ICON) / 2 + 0.5)
        local function shape(parent, parts, x, y, w, h, round, ring, rotation)
        local f = Instance.new("Frame")
        f.Position = UDim2.fromOffset(x, y)
        f.Size = UDim2.fromOffset(w, h)
        f.BorderSizePixel = 0
        f.ZIndex = 4
        f.Active = false
        f.BackgroundTransparency = ring and 1 or 0
        f.Rotation = rotation or 0
        f.Parent = parent
        if round then
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(1, 0)
            corner.Parent = f
        end
        if ring then
            local stroke = Instance.new("UIStroke")
            stroke.Thickness = 2
            stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            stroke.Parent = f
            table.insert(parts, { stroke, "Color" })
        else
            table.insert(parts, { f, "BackgroundColor3" })
        end
        return f
    end
local SEAL_BASE64 = table.concat({
        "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",
        "EZkECpnboIq1macuuVkMoQxDsyoQlsnaxpWNxbmFQwcPNu0U3DcuX86p27d+wAFGuyM3HQwXtnd2xuOxgzdNY1a2rMe633Rp38rK",
        "v/in/2xhMLe0tJxz3hnvPP74Y5/4vd9/4oknL1++2LTTV197zRymTds0LSAUTHj/+v4//f0/sL5/31/9q3/lr//1HxGik3eefO97",
        "3zse7549f/GNN04/8dhjt9xyCzh++jOfdQfe+83UlAiQqD/s/5kf+IGf+Il/9f4PfHMQtqzMZU6jdV3FGAABsAwWrTy9n/vZX/zx",
        "H/+Jra1tIs5qbdMKzJBOI2K1hKgwE9mYOzgqohuoo5ojuai6AXnuEIyoqqSv7p1OmVAkCAEaEgckzpqZWC2ZqubM6I4GhIiccnaz",
        "KEG7NiWvY/XwIw8vLcwfPXhk5+pWXFl69dXXtkbTutdbWJzf3r46HMZbb7kBPY8nzcLc/MLC/ObOzptn3kSA/rD32puv/sxP/5sf",
        "+xf/smkarsKXHvnyf/il/7iztRMCA/r997/t2JFjJ47KaDR+/fVTu+Nds0Rsd9976wc/9CeISC0trSy8/8Pvt+SpSb06tpqfePIJ",
        "tarNXX9xvu5Xo9EouwNy3e+zQcrtgf1r//Af/O/f+73fy8w5J0IgIdOMxDEGJAQHRzdwNw8UgPDf/rtf+Mmf+EkzcxAiNDNkZyYW",
        "FiYxL0IcI5qJBvZojYXHgEyBWRChcLyo6M+YiUGCIHhVRTfPqurogGpqrjnrnlyN3D3lHEPw0lW4IUEIIiLj8fjcufOLS4uD4WB3",
        "d7eZTmKIx44fGY9HG1evKqiDA+ADD7zru7/nu48ePTK/uHD5yqXtrS1306zrq/u+69s/8uwzX/3k73/iM5/5zHg0Pnrs2MLifEop",
        "BAkBEfHQoQMhxhBi00y/53u+8x/8w/99ZWVftjwY9KoYC6ZkZnVVHz58+NyZsxuXLt152+1ra+sf/93fbdvWzEKMiE4Eb7nvnp/4",
        "yR//1g99qDD7iTDndPnSpaZtB/3+DD6e6S+YSba3dn/q3//Mj/+rn3Q1kdBMG0Sv6wrMWIoOxJmwkIJmbXcRoTCju4EjEjGyQJlO",
        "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",
        "pTdPvdmb62mXp7uNUBCK027aX5y7+bZbx5NR7NfTafPcCy922adturxxae3g+tLqErGo6E03HAdHxOBgVa+67fZbi1bxpRdf/b0/",
        "+ER/fvhbv/0xBvm7f+d/PXjg0OnTb07H48H8nAMWtQ8C2Oymg67rXj916vOf/dyVixtPPPbEhfMXCxev0BeRSD0HZsvZ3URC1lSE",
        "sgBQhMuz8wsxMEmRs1rxSAAC5JkImZmIANBUczJzJ3L1ZNYhuZmaOREy00x3X1ARcEQxBaEZGIeMEmNKBSSmwhTLDkSE7nP9/tHD",
        "h9o2MVfDueW617v7npOHDh04ffqUdilnc4dkeWd3Z9pNMnnTtW6QVduUSULV621uX731jtuX962GSl7+2mtffeaF5aWVM2ffNND3",
        "vPedHGgyna6vLQ+HNSIQsqMDgKq52rlzF//BP/pHDz74YK+um3aaND3w7netru3r1VVKqT8cJMvNtG2nrakV4RCgFd3SO975znve",
        "+tZPf/azb545jQRqmlW7lIiIRdzRHIHQ3MwUALnIl8ytqKWZhVDcHWGv1HF0AARyh4L2qc5gPwAUESsksdkdhAVjKMgPIu9VBShS",
        "CQcE0WSFSJGLK5Hb3qzTrHAezRaGc/vX9gUJdVUvzi32B72qjogwnoyb6bi0ME0zubp19cLVK5l8MDeMItPJqGmbLndLywuvn3o5",
        "5e7t73wrs5x58+xod9Lv1cvLC1UlvX41nTZEvLS0sDAYAMD29k7KXYyViFy5vPEHn/zUL//yL08mEyLKufvmb37v93/f9127uoGO",
        "o9EkpTwaj65d2+zariiWCvAgEubn5ybTyb/4P//5b//Obzpks5xyo5oIUUQkCCOblTPENCdEEOYATuYZEJilqOYR2R01O7OUospM",
        "iVjVRUAEzTIRIVOhTRMJc0x5JtLsuo4ZENkNsuYYIxMBeJAgHFpvu24EpIAMhauJzIHBQAjBVVgW5wfDwXA6aer5OBxU2fL83HwI",
        "oaqraW7qflxanOualaadPvf6a03u2mZ664kbFhbnzpw5Y5ZffvXFXr+67bZb+v0+AAFCjAHA1PJ4d+e1V17et74/dWYpPTfafec7",
        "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",
        "0IO/9we/22hC5um0vXjx8nx//gtfePiX/tMvd9qdeePME19+4uzp05cvXWqmaf+BQyIy3tmdmxscPnLk85//3ObWFjOrJkQvDCtE",
        "cXBVZw5oznuJE7PgHjAGoEKsK6U/zIADuH6Oz4JQ9t7v/o2ZHV5VFSC5eQgBidTUbc+0GgHQivkcIZf+MEggEpGgptnyjE7mnnMG",
        "sMKYLi2hqgIBIBWctoq1O951110Liwu/9hu/+tKrL12+ejnUMWuXcofk/X7Vq+Li0tKVi1cvXrh8+Pixb/rm933wg+8/dPBgARy/",
        "+MiXnn3uq3/ivQ8sLS3ccsuNN950ol/3VldXDh4+uLK8Enu93/7N3/r9P/j9fWv71tbWzGxnezdNu1Ovnf3473zyytUtZkH0nZ3t",
        "r371qw89+PAnP/XJU6dev+nGmzSnpumO33Bsc3P7c5/7XAhh7xn5LDTGHaEAMlhiBIpeuaTQMGJxEpHrXM4SNHM9HWIv7seue/HO",
        "6L8Ie751hn79LjcHg2KYbGpYfGkjATtQCHWMtRm0uS09nbqCJyQQYXMDU81d0UbZLAUCig9dl/LCwuLBA0ce/uLDp958nWPoNFd1",
        "OHTk4MLC8ND+9aoWtUzIoPT4k08v79/3fX/qe1IZQRMB4tFjx97ylvuqSJpz8e4fzg1efeXVF5594fHHnviDT3zi9Jk3l1eWbr39",
        "1mM3nIihOrR2aGdz+zOf/uzLr77eppQ9maWU2hhrBN7Z2f3ilx5+9CtfSSXKBfHkXSeffOrJV15+uURvERExMiICETA4GBRwAdQy",
        "gBMJIjMRI4FwLNK1kgBUjCz3+L6+l8NRxrzFhbfsBRIpomIARBbWnJmpqusyI2AhYREScKh7PURo267wKAkpxqqQ8qiYcCNqCR1B",
        "JOIY6xk12IElmuP6+vp0Or5y5VKQ0KWOiGMVFpcW9q+vHT9+9NjRI72q2t7acSdi/p7v+97bbru5uDgUI4aqqnt1De4zo3AHZkpt",
        "vnLxcgxhcXnx8OFDZVwVQwwSbrrh5q888pWHH3l449pGqIKjFS1ozorA5sqMp8++8cwzz77wwotffOSL99//jj/xvm/+zGc+OxqN",
        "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"
    })
local function decodeBase64(data)
    local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local out, buffer, bits = {}, 0, 0
    for i = 1, #data do
        local c = data:sub(i, i)
        if c ~= "=" then
            local value = alphabet:find(c, 1, true)
            if value then
                buffer = buffer * 64 + (value - 1)
                bits += 6
                while bits >= 8 do
                    bits -= 8
                    out[#out + 1] = string.char(math.floor(buffer / (2 ^ bits)) % 256)
                    buffer = buffer % (2 ^ bits)
                end
            end
        end
    end
    return table.concat(out)
end
local ICON_PNGS = {
    Home = table.concat({
        "\137\080\078\071\013\010\026\010\000\000\000\013\073\072\068\082\000\000\000\096\000\000\000\096\008\006\000\000\000\226\152\119\056\000\000\006\165\073\068\065",
        "\084\120\218\237\157\093\168\021\085\020\199\127\051\231\220\155\248\145\010\134\040\145\149\244\241\016\164\021\037\081\009\061\020\006\061\021\004\069\080\212",
        "\155\024\212\131\061\212\075\216\075\016\246\160\079\033\249\100\148\230\075\041\130\069\031\098\018\033\246\082\096\118\053\011\044\042\075\178\212\244\158\059",
        "\171\135\189\054\119\059\158\057\095\051\231\156\153\115\214\130\205\185\115\206\220\249\248\255\247\094\095\123\237\153\072\068\048\025\158\196\006\129\017\096",
        "\004\152\024\001\070\128\137\017\096\004\084\080\034\109\149\149\122\133\059\078\004\204\164\058\082\098\004\244\095\106\001\240\243\021\252\179\077\126\051\021",
        "\212\167\014\051\003\172\004\222\003\190\007\142\001\123\128\059\244\183\074\117\170\168\066\169\136\058\208\000\214\002\239\003\075\083\191\159\003\158\005\118",
        "\005\068\137\141\128\098\012\109\077\193\127\006\216\175\224\055\020\096\209\191\231\001\059\129\141\186\029\085\225\254\226\010\092\159\104\111\222\004\108\007",
        "\038\213\216\214\003\047\168\174\251\037\192\027\192\182\192\040\215\076\005\229\051\182\115\020\208\167\116\059\110\225\122\074\096\007\246\235\255\156\014\212",
        "\087\187\145\214\074\100\156\008\240\128\045\007\118\003\107\116\187\083\003\235\247\061\006\060\006\124\219\134\132\184\003\023\182\047\030\086\025\009\240\064",
        "\221\005\124\000\172\232\018\252\052\009\103\116\036\236\203\048\206\145\110\215\128\171\051\142\117\030\184\024\236\059\146\054\032\010\192\127\028\248\092\193",
        "\239\213\181\244\096\047\006\246\002\235\003\227\028\165\108\204\195\058\074\126\000\166\128\227\218\166\244\187\163\192\211\186\111\060\138\035\032\140\100\055",
        "\170\033\245\219\121\111\056\009\206\241\022\240\082\160\082\018\096\066\085\213\138\054\199\249\015\184\014\248\163\200\145\080\134\017\080\011\064\218\166\224",
        "\039\005\246\182\048\109\241\034\240\161\070\208\051\250\253\124\096\145\158\051\009\092\091\009\060\171\068\157\129\037\029\026\236\202\016\224\213\196\018\213",
        "\209\207\053\081\019\069\199\018\143\002\007\052\154\078\130\107\136\131\243\166\091\232\014\143\076\028\224\245\253\109\192\151\192\067\129\225\140\250\124\206",
        "\213\122\206\251\128\223\059\140\021\250\146\121\029\006\001\161\177\093\167\189\241\230\030\061\157\060\163\110\041\240\049\176\001\184\048\046\129\152\239\069",
        "\137\122\037\091\002\253\060\232\136\053\073\025\255\184\069\000\230\123\254\173\184\004\096\039\113\067\233\070\064\045\048\106\155\129\173\193\246\048\210\005",
        "\113\112\254\161\169\226\250\000\207\211\080\143\227\093\053\132\237\210\010\131\028\145\140\050\001\030\252\027\053\178\093\061\064\125\095\122\137\007\004\254",
        "\090\224\144\129\063\056\002\178\114\248\051\006\126\255\009\104\149\195\175\085\028\175\168\031\042\162\104\079\039\043\135\063\010\053\072\151\002\111\174\116",
        "\035\192\007\056\203\129\207\020\252\134\094\112\084\113\224\061\224\215\022\029\179\196\005\130\239\115\248\135\232\126\002\165\010\106\039\193\077\014\173\003",
        "\166\139\074\153\196\005\092\092\145\057\252\050\147\016\225\146\134\089\115\011\003\039\192\007\081\013\092\014\127\023\174\050\097\020\140\109\022\009\062\093",
        "\189\085\163\121\191\221\243\253\246\154\011\170\005\198\245\109\092\026\057\097\004\106\053\059\180\007\190\147\125\004\060\009\252\075\103\019\255\133\016\224",
        "\079\180\004\216\193\108\026\185\054\006\224\135\226\109\220\055\170\126\079\244\066\066\183\004\132\057\252\221\012\054\141\092\102\018\126\003\158\000\190\232",
        "\150\132\078\109\192\176\115\248\101\149\112\110\097\191\070\253\093\105\131\184\067\240\189\177\093\175\094\192\098\075\043\092\102\015\019\141\246\183\107\244",
        "\239\075\095\226\188\042\040\044\070\218\140\155\212\078\250\152\198\024\021\227\188\003\120\030\087\073\209\178\160\171\021\001\254\031\203\150\195\175\138\093",
        "\248\010\087\149\247\075\043\018\178\008\240\083\110\150\195\207\071\194\079\234\033\029\038\099\026\179\025\001\062\155\121\003\112\016\088\102\224\231\034\225",
        "\028\240\032\240\117\179\145\016\103\024\093\193\021\072\045\195\101\000\013\252\222\060\164\105\205\014\108\033\163\154\046\061\002\252\078\243\113\181\145\215",
        "\004\223\155\244\102\152\209\094\127\019\112\050\173\138\226\022\238\105\205\240\043\076\226\044\045\018\055\097\204\175\058\060\172\061\127\058\248\045\171\141",
        "\115\015\111\133\137\207\152\030\005\126\108\166\134\090\025\225\085\106\132\231\090\007\206\045\143\224\106\095\175\048\194\237\220\208\053\192\155\184\137\150",
        "\024\151\245\107\102\180\023\142\169\157\248\155\230\021\114\115\021\175\239\128\087\053\123\208\177\027\154\038\001\224\122\101\239\175\038\006\123\017\112\068",
        "\063\133\241\072\071\251\123\188\007\183\128\195\099\229\049\089\168\120\029\111\130\229\021\174\082\150\036\129\058\058\217\198\223\029\087\059\240\039\110\009",
        "\084\090\206\100\164\115\186\034\128\038\121\159\102\107\171\038\198\088\183\079\048\187\126\032\073\097\227\241\154\105\023\044\116\034\073\027\047\192\188\160",
        "\203\113\232\024\019\203\104\150\032\092\174\082\068\217\173\068\070\064\062\201\091\117\080\250\185\139\122\201\193\247\192\157\195\037\005\187\189\183\005\077",
        "\142\101\004\116\168\114\098\245\163\095\209\136\252\066\023\234\040\194\077\017\222\009\188\166\159\165\036\161\094\210\158\031\225\202\060\238\007\126\205\113",
        "\172\189\184\106\189\079\129\187\025\206\090\180\202\121\065\062\210\124\089\193\191\138\236\245\187\237\218\164\170\175\013\101\141\210\227\018\130\095\083\208",
        "\014\040\096\151\104\157\117\108\213\166\245\024\071\128\159\041\112\117\227\040\143\000\112\079\038\153\046\040\200\243\079\212\058\095\198\027\045\043\001\209",
        "\184\220\171\069\194\070\128\017\096\098\004\024\001\038\070\128\017\096\098\004\024\001\038\070\128\017\096\098\004\024\001\038\070\128\017\096\082\017\002\198",
        "\181\058\174\020\015\239\142\112\037\218\167\198\144\136\211\122\223\185\200\136\115\246\000\255\248\174\079\152\125\156\075\105\122\087\159\142\233\087\193\031",
        "\196\173\151\168\013\139\000\002\192\183\226\086\133\023\069\194\004\197\061\125\197\087\047\079\022\072\098\132\091\184\050\116\021\228\151\230\159\000\094\008",
        "\064\011\095\049\213\077\243\061\108\001\238\197\108\121\203\223\125\239\188\005\247\242\133\112\017\069\183\173\193\236\227\238\095\199\061\154\045\255\123\101",
        "\068\164\136\086\211\207\245\034\114\081\242\201\140\126\030\017\145\121\005\093\223\190\212\177\243\200\166\212\061\231\106\069\017\016\094\208\042\017\121\071",
        "\068\078\138\200\180\136\036\218\122\033\225\144\136\220\043\034\115\068\036\234\226\090\034\017\153\020\145\219\069\100\079\143\224\251\235\110\136\200\041\017",
        "\217\041\034\015\232\241\227\162\112\043\250\241\245\225\144\156\131\123\204\099\158\202\230\121\058\244\167\212\198\116\107\071\086\234\049\206\230\080\183\130",
        "\171\208\251\167\201\061\230\055\080\125\120\127\064\250\085\179\163\034\181\192\070\081\102\002\066\239\163\168\002\171\036\071\103\040\202\133\029\171\055\233",
        "\089\042\194\196\008\048\002\076\140\000\035\192\196\008\024\105\249\031\164\032\155\062\209\230\235\217\000\000\000\000\073\069\078\068\174\066\096\130"
    }),
    Blacklist = table.concat({
        "\137\080\078\071\013\010\026\010\000\000\000\013\073\072\068\082\000\000\000\096\000\000\000\096\008\006\000\000\000\226\152\119\056\000\000\012\073\073\068\065",
        "\084\120\218\237\157\107\172\029\085\021\199\127\103\206\045\182\165\180\165\149\000\002\090\229\017\161\010\034\020\141\010\150\103\021\171\060\108\085\018\141",
        "\169\143\072\080\019\037\129\196\072\120\004\065\163\006\053\017\053\081\009\062\248\160\128\160\072\020\041\052\144\034\182\084\141\165\183\104\107\027\075\213",
        "\002\034\146\075\091\177\061\231\110\063\236\181\114\023\195\153\115\102\239\153\185\103\166\220\157\076\218\156\059\103\206\236\255\122\175\189\246\218\045\231",
        "\028\083\099\120\035\153\130\096\138\000\047\233\049\210\208\247\110\101\124\238\166\008\080\046\200\246\002\024\151\203\013\144\106\043\217\122\127\045\137\211",
        "\170\153\017\086\240\028\208\237\115\223\052\096\086\234\179\221\192\255\250\124\167\045\132\084\034\078\073\128\225\244\182\001\070\193\217\015\088\000\028\007",
        "\028\011\028\003\028\014\028\010\204\000\014\052\106\167\005\140\009\017\158\004\254\014\252\021\024\005\030\003\182\002\255\237\243\155\047\073\009\072\004\008",
        "\203\233\175\004\206\000\206\006\078\017\002\020\101\018\007\060\014\252\030\088\041\215\230\148\100\184\097\017\098\024\004\072\140\110\006\056\008\056\031\088",
        "\006\188\165\135\106\233\026\253\109\237\065\043\195\000\187\212\253\237\212\125\123\128\071\128\219\128\219\129\237\230\222\100\128\234\107\052\001\210\019\124",
        "\003\112\049\112\161\016\033\013\120\146\002\188\136\004\216\203\074\212\024\112\023\240\029\096\245\048\036\098\178\008\208\054\192\191\009\184\012\184\192\072",
        "\067\055\165\150\170\028\206\120\070\150\024\247\002\095\022\021\133\177\017\174\201\004\176\234\230\008\224\042\096\133\249\188\099\188\147\097\012\037\134\037",
        "\252\237\242\158\163\102\014\227\077\036\192\136\000\012\240\041\224\026\096\158\153\116\187\102\046\121\215\168\201\221\192\087\128\235\128\189\169\185\052\130",
        "\000\250\194\071\001\223\004\150\024\142\175\123\244\221\053\204\177\022\248\036\176\174\042\149\084\118\046\072\057\168\003\044\007\214\008\248\157\030\058\183",
        "\174\067\141\112\071\092\225\213\192\037\041\231\160\150\004\072\140\122\185\014\248\169\168\156\174\000\223\162\057\163\037\239\220\005\094\006\220\008\124\087",
        "\130\195\241\050\113\043\075\005\169\161\154\014\220\012\188\095\094\062\105\024\240\089\134\090\153\104\021\240\062\224\233\148\103\055\084\002\040\248\051\129",
        "\187\129\197\098\184\166\085\012\074\022\231\086\053\116\078\163\192\089\192\019\101\016\161\040\001\084\237\204\168\016\124\151\050\126\073\031\021\096\051\159",
        "\173\010\036\080\157\136\141\192\153\066\132\066\110\106\017\002\104\148\058\013\248\181\128\095\150\151\099\035\209\044\119\245\057\227\026\038\192\156\062\094",
        "\141\043\049\222\208\057\142\202\156\159\046\066\132\088\002\104\142\165\035\198\118\121\073\156\111\245\173\077\023\172\023\087\112\061\176\005\159\241\124\086",
        "\242\058\234\246\206\151\107\001\112\060\112\146\164\059\230\103\248\250\101\016\097\053\062\113\184\055\214\069\141\037\128\250\249\215\003\159\043\001\252\052",
        "\240\187\069\170\126\006\220\015\236\136\124\238\124\224\237\146\111\058\151\137\020\118\025\014\130\206\249\199\192\135\162\131\053\231\092\232\213\150\127\047",
        "\116\126\236\113\206\141\187\248\209\049\255\127\210\057\119\149\115\238\213\169\223\108\057\231\070\228\106\059\231\018\249\204\094\137\252\077\239\075\082\207",
        "\056\212\057\119\169\115\110\171\043\111\236\145\127\063\035\191\049\018\138\103\168\004\168\209\125\021\240\071\096\118\129\120\194\166\036\118\002\055\136\191",
        "\253\084\074\247\023\137\062\091\061\018\126\179\129\143\074\066\240\096\138\101\092\237\202\221\091\037\114\014\242\140\066\009\160\015\191\015\191\112\210\141",
        "\204\233\140\155\137\255\028\184\028\216\100\212\091\021\043\085\233\116\248\209\018\169\207\041\072\004\197\224\207\098\115\058\033\076\147\068\128\127\137\128",
        "\223\137\004\191\107\128\184\020\191\024\179\201\068\203\157\138\178\143\118\161\102\182\228\168\230\150\016\063\168\051\242\090\224\090\051\191\082\037\064\031",
        "\120\008\126\141\117\086\036\215\040\183\236\000\062\000\060\200\228\045\128\244\010\024\203\074\043\216\247\063\073\188\181\092\171\107\073\128\248\106\142\103",
        "\182\081\033\049\224\111\020\207\228\065\241\034\186\067\002\191\083\098\078\167\101\164\225\107\033\054\043\143\004\168\234\057\017\191\150\074\132\011\103\245",
        "\228\233\018\065\086\150\099\207\009\126\021\153\089\157\231\187\129\095\230\049\200\033\028\112\149\209\249\033\224\171\152\063\041\047\182\175\130\111\199\053",
        "\198\099\044\036\001\058\129\133\192\163\038\199\146\151\000\054\143\179\024\120\168\097\224\187\002\170\246\029\192\061\131\164\032\201\169\219\062\109\236\064",
        "\140\234\185\076\192\159\214\064\240\099\098\016\007\124\118\064\230\118\160\004\232\143\207\195\087\153\029\024\200\017\010\254\221\192\210\134\113\126\017\239",
        "\200\153\249\191\014\248\075\191\100\093\050\192\248\182\240\229\035\007\154\068\086\008\247\236\194\047\200\183\152\156\058\155\050\192\087\063\126\135\036\218",
        "\182\005\186\201\045\147\215\250\224\032\156\147\001\092\224\128\139\034\196\080\039\113\003\240\055\038\022\180\155\000\190\198\041\075\240\053\066\215\070\168",
        "\034\197\117\057\019\075\155\173\016\021\164\147\057\076\212\207\244\000\245\163\015\124\006\095\080\251\044\213\151\135\151\009\254\019\248\197\150\141\038\058",
        "\223\032\169\139\144\069\121\197\107\017\019\085\021\221\188\018\160\159\159\035\224\119\002\117\127\075\066\253\103\242\186\099\053\005\031\124\218\249\250\008",
        "\041\080\176\151\246\115\221\147\001\092\124\078\132\001\106\227\075\193\191\055\009\186\191\074\240\059\134\153\110\021\181\020\162\074\021\240\179\140\074\207",
        "\069\000\053\034\211\240\117\156\033\001\155\190\240\061\248\026\253\042\203\250\170\006\223\050\212\110\252\202\031\001\243\081\204\078\192\023\031\247\116\225",
        "\147\062\148\091\128\175\215\015\137\124\245\190\091\041\167\178\121\152\224\167\117\249\109\145\249\179\089\018\200\246\252\110\210\135\114\011\141\225\104\005",
        "\168\159\157\226\061\012\218\102\212\004\240\173\055\184\070\092\210\016\169\030\055\082\064\094\009\192\016\096\096\036\215\227\199\254\132\095\213\170\194\248",
        "\078\054\248\150\177\246\002\191\013\084\067\105\044\131\226\128\163\035\035\192\181\017\137\190\186\130\159\086\173\107\002\223\089\191\119\084\022\225\146\062",
        "\156\124\088\160\254\199\072\000\251\016\248\150\185\214\071\216\001\240\027\011\233\101\136\147\012\195\001\126\245\043\132\000\250\172\173\129\170\171\238\224",
        "\219\185\060\110\162\124\023\064\128\249\192\001\033\042\104\004\216\063\080\253\232\179\254\085\034\001\234\000\190\157\203\127\240\021\121\161\099\134\204\033",
        "\055\001\102\051\081\196\020\162\130\158\147\151\044\131\000\117\001\223\142\177\200\249\205\202\194\179\095\036\028\003\224\094\250\239\086\111\050\248\200\119",
        "\099\231\231\066\189\160\152\209\218\135\193\175\044\162\204\002\050\006\204\054\197\106\068\235\014\126\145\249\005\037\227\118\138\190\011\213\117\177\182\163",
        "\041\156\127\064\228\252\118\103\225\153\069\128\061\066\132\016\234\234\131\095\030\241\130\117\007\095\231\050\151\137\122\088\002\009\176\051\143\004\088\119",
        "\242\169\064\009\232\154\036\094\104\252\080\119\206\215\185\028\193\068\237\106\200\226\084\166\251\218\047\025\247\143\072\119\242\248\125\208\224\182\082\057",
        "\157\188\185\032\197\110\135\097\238\092\042\008\252\082\100\204\075\046\202\249\146\077\244\118\078\137\116\061\183\102\225\221\143\000\027\035\083\017\111\020",
        "\093\217\079\076\155\004\190\086\108\039\248\061\000\049\238\251\104\136\027\170\156\187\129\137\084\108\222\188\071\087\192\095\076\239\094\061\077\228\124\197",
        "\232\068\194\023\230\147\084\018\207\229\033\128\021\155\080\059\160\247\045\203\136\166\155\168\118\084\138\047\224\197\029\190\242\228\199\158\023\102\014\034",
        "\064\091\190\248\072\160\209\081\142\095\042\238\168\085\067\077\005\095\215\199\047\010\084\063\206\104\146\127\146\081\160\144\012\160\250\202\072\125\057\007",
        "\191\115\080\137\217\212\244\130\170\223\165\192\107\008\219\253\162\096\223\159\098\206\020\153\122\239\222\211\029\134\071\154\157\128\121\119\066\118\229\222",
        "\237\206\185\153\102\087\229\076\231\220\042\185\103\111\228\078\202\029\206\185\227\098\119\036\070\092\186\027\115\093\143\029\157\121\112\112\206\185\083\083",
        "\187\075\095\112\245\219\242\159\224\055\069\175\011\084\067\202\237\135\003\159\016\174\057\160\129\137\053\173\001\122\015\126\219\081\200\134\068\197\111\027",
        "\019\075\180\193\197\185\250\183\159\068\004\100\026\112\124\030\095\033\124\071\195\192\087\021\188\031\190\143\092\232\062\001\005\251\014\124\250\122\036\011",
        "\191\126\229\233\202\201\135\226\251\108\238\079\220\134\133\093\242\221\208\146\239\097\166\148\245\119\174\001\174\036\124\059\174\122\128\039\227\247\083\103",
        "\110\210\024\084\029\173\149\194\191\072\229\123\066\094\164\105\224\235\182\211\211\128\043\002\013\175\197\232\097\001\191\239\110\201\188\015\254\070\100\004",
        "\216\034\188\205\215\048\193\087\176\014\002\110\225\197\205\195\067\230\253\245\060\152\229\217\037\169\170\104\149\232\241\216\221\241\077\000\031\241\249\087",
        "\002\111\139\152\171\198\061\155\129\215\227\151\104\251\218\207\036\039\053\001\174\174\024\128\097\131\175\237\017\126\036\224\199\116\002\080\027\249\005\252",
        "\154\202\192\052\078\222\157\242\106\068\238\004\206\171\064\010\234\096\112\167\003\063\192\247\132\139\217\202\170\115\248\067\064\070\056\168\085\129\147\100",
        "\212\122\121\185\178\218\129\169\129\030\134\171\169\006\247\016\113\183\079\035\126\031\177\018\096\049\240\000\057\187\166\036\129\032\109\194\239\022\041\165",
        "\099\160\017\217\237\248\061\089\147\025\100\105\111\208\211\197\099\041\002\190\170\171\155\067\192\015\145\000\229\024\229\250\181\146\158\045\162\138\156\001",
        "\225\076\124\251\175\050\122\004\013\122\127\125\246\012\124\155\156\043\141\247\083\164\245\206\014\252\138\217\088\072\230\032\009\004\076\169\189\130\137\126",
        "\109\069\154\041\105\131\212\155\128\143\027\206\209\046\187\069\027\237\041\232\026\137\234\179\223\043\153\222\171\077\150\178\029\201\068\074\128\143\225\055",
        "\036\134\109\203\042\208\178\236\226\084\219\174\050\198\163\206\185\021\206\185\217\061\126\179\095\187\178\094\109\203\210\201\175\233\206\185\101\206\185\135",
        "\051\218\165\021\105\089\246\197\201\106\089\150\246\028\190\015\124\132\114\154\246\089\046\220\142\111\035\127\039\240\059\226\203\001\219\146\072\059\015\191",
        "\072\116\076\074\061\020\169\012\084\123\241\027\124\095\008\043\189\249\069\180\064\219\202\068\126\244\222\130\006\044\173\079\093\074\029\108\017\155\179\022",
        "\223\048\100\027\240\111\124\157\077\199\220\063\007\191\028\122\152\004\065\139\240\155\012\143\237\145\036\043\090\146\169\246\226\049\224\084\252\118\220\168",
        "\029\161\069\026\183\170\065\155\135\111\190\180\144\242\090\193\140\027\137\104\245\152\252\024\047\236\027\218\198\215\224\207\202\144\068\093\084\047\163\022",
        "\214\198\044\167\226\171\071\162\189\194\050\090\023\143\139\031\125\031\254\200\169\178\251\241\140\167\056\055\041\249\254\024\181\099\099\150\066\046\121\025",
        "\205\187\245\005\014\145\028\202\066\170\109\222\237\050\188\175\172\211\149\170\004\191\112\204\082\182\072\158\193\068\047\184\189\084\211\162\160\101\108\144",
        "\189\170\220\151\172\199\152\140\138\189\043\045\096\044\075\060\149\008\079\073\068\251\067\035\001\181\057\054\048\082\253\105\085\196\175\036\205\176\217\164",
        "\048\168\011\001\148\008\090\007\243\097\124\079\080\253\172\211\064\240\059\198\211\251\018\240\046\074\060\184\161\076\027\144\229\162\118\241\165\124\223\194",
        "\023\236\214\245\244\164\094\092\175\204\185\013\223\174\237\046\094\124\002\032\117\147\000\107\036\181\099\212\067\192\155\241\011\219\093\195\061\227\053\086",
        "\055\106\083\110\194\175\233\222\069\117\237\148\043\063\200\205\138\235\201\248\133\138\037\169\160\107\216\231\204\116\205\187\034\145\247\021\226\086\083\182",
        "\202\153\108\002\164\085\018\248\026\203\203\069\050\170\008\148\066\098\011\027\175\140\002\095\197\167\148\021\248\198\031\101\216\075\221\169\024\159\139\063",
        "\036\237\236\084\204\208\161\252\243\095\092\202\006\217\231\062\000\124\027\095\195\179\135\073\062\085\117\024\199\217\166\069\122\033\190\145\247\249\248\034",
        "\174\172\168\054\111\133\130\061\057\053\043\026\222\034\186\253\022\038\042\255\042\087\055\117\033\128\157\108\250\176\158\147\128\119\074\164\121\060\217\007",
        "\243\132\142\093\162\098\086\137\063\191\070\220\101\171\034\043\087\055\117\035\000\041\014\077\199\010\007\227\051\153\039\072\142\233\072\224\021\248\178\247",
        "\233\244\062\083\254\121\124\166\244\009\252\254\134\013\248\012\234\070\124\011\053\059\042\243\108\154\070\128\094\041\134\126\121\245\057\066\128\185\169\207",
        "\199\240\205\002\199\050\064\109\165\164\174\022\019\175\019\001\178\188\167\086\015\123\144\087\170\210\006\184\126\147\172\049\001\250\017\006\178\207\148\167",
        "\046\220\157\103\140\208\188\225\154\006\242\100\167\034\166\198\020\001\154\051\254\015\181\101\129\026\026\002\070\188\000\000\000\000\073\069\078\068\174\066",
        "\096\130"
    }),
    Combat = table.concat({
        "\137\080\078\071\013\010\026\010\000\000\000\013\073\072\068\082\000\000\000\096\000\000\000\096\008\006\000\000\000\226\152\119\056\000\000\012\162\073\068\065",
        "\084\120\218\237\157\121\172\093\069\025\192\127\231\220\251\094\091\090\132\040\022\212\152\212\000\018\064\012\098\149\082\040\020\069\210\167\033\052\072\075",
        "\171\020\080\068\080\003\046\049\136\026\073\136\096\163\198\096\052\113\009\136\130\032\086\144\004\033\032\130\162\160\093\216\005\044\069\048\032\032\109\208",
        "\214\176\216\210\215\123\239\231\031\243\125\233\244\244\044\115\222\059\119\043\103\146\201\123\239\044\115\230\091\230\219\103\094\036\034\012\089\139\180\119",
        "\050\238\013\021\064\205\033\068\190\104\063\018\152\163\048\220\015\220\161\215\135\138\008\205\033\228\252\233\192\079\128\197\137\251\191\007\150\001\235\129",
        "\056\099\133\012\030\080\067\036\130\012\169\215\001\039\003\173\020\102\090\013\028\163\247\100\024\086\066\060\036\200\111\040\242\231\042\242\183\233\181\166",
        "\215\199\085\036\157\164\207\054\134\133\171\134\069\252\160\220\045\158\056\074\091\033\199\012\147\082\139\025\174\038\041\136\079\194\051\173\038\064\247\218",
        "\243\001\207\116\106\002\244\119\190\081\077\128\186\213\004\168\009\080\183\154\000\053\001\234\086\019\096\208\091\115\072\152\164\081\210\012\109\178\061\124",
        "\209\169\009\048\049\164\199\064\091\017\184\085\175\191\028\240\238\086\092\048\174\149\128\115\032\137\049\072\209\208\072\145\046\009\068\189\021\056\020\056",
        "\012\056\014\056\074\239\199\041\030\112\012\060\129\139\152\062\168\253\031\137\111\052\148\176\082\019\096\123\051\164\088\059\004\056\001\024\083\196\239\054",
        "\193\113\199\129\135\129\223\001\055\002\247\036\086\069\223\009\209\111\002\152\156\022\096\020\088\004\156\001\028\203\142\225\228\142\199\225\069\122\064\020",
        "\177\017\059\135\164\087\002\087\001\215\002\047\101\016\255\053\065\128\200\147\241\040\210\191\008\028\236\061\211\242\158\155\104\124\071\060\145\214\240\198",
        "\121\010\248\062\240\003\213\025\062\035\236\242\004\240\211\133\243\128\229\184\252\046\030\065\038\131\244\188\102\043\201\140\143\071\128\175\002\055\245\107",
        "\053\244\154\000\006\096\019\184\004\056\223\067\124\212\067\191\036\073\136\043\128\047\000\047\234\181\214\174\072\000\003\108\095\224\074\229\122\091\246\253",
        "\074\031\250\223\127\012\056\013\184\175\151\068\232\021\001\012\160\163\129\095\001\123\227\242\186\035\003\098\002\183\116\142\255\083\125\116\125\175\136\016",
        "\247\016\249\139\129\219\020\249\173\146\200\055\203\166\029\200\213\101\205\075\051\073\167\171\015\113\158\071\148\161\094\001\134\252\069\202\249\100\056\081",
        "\033\034\098\034\173\237\233\158\050\086\083\012\124\030\248\110\183\087\066\055\009\096\010\247\040\092\213\218\072\137\085\215\073\060\187\025\184\091\175\143",
        "\021\120\194\015\171\153\057\031\216\195\067\108\104\169\138\120\134\194\098\093\017\093\035\066\220\069\209\214\006\102\001\055\000\083\002\191\103\192\155\195",
        "\117\063\240\105\224\029\192\002\224\242\004\129\210\136\182\010\088\008\028\164\074\245\079\037\067\016\145\103\042\255\028\120\175\034\191\049\044\004\176\154",
        "\157\017\224\151\192\027\061\164\022\113\189\033\234\033\092\001\214\123\128\031\042\071\199\192\254\001\223\159\166\099\060\175\008\156\015\028\015\220\229\057",
        "\099\157\000\188\136\050\206\010\096\079\138\075\098\006\134\000\198\253\023\003\135\007\114\143\017\168\005\124\025\087\225\246\107\079\143\140\042\210\070\011",
        "\056\216\034\167\109\101\128\134\142\123\059\174\096\235\147\106\235\199\001\034\165\161\207\204\002\126\084\082\119\149\048\047\068\170\236\013\253\057\071\068",
        "\058\034\178\077\127\230\181\150\254\124\082\068\142\076\025\203\255\253\056\125\118\060\101\028\187\118\166\062\219\076\188\031\235\239\007\138\200\189\250\236",
        "\054\041\110\246\204\201\041\243\154\116\175\154\000\177\136\068\034\114\079\002\185\069\200\191\087\068\222\164\099\140\232\024\105\099\055\068\228\078\125\103",
        "\171\034\103\155\254\046\034\242\184\136\236\238\205\035\057\134\017\101\186\136\220\018\072\132\182\050\209\051\250\094\214\216\125\039\128\001\183\044\016\048",
        "\067\254\125\010\088\146\107\179\136\187\143\136\220\157\050\222\163\202\221\120\220\158\183\074\017\145\155\003\231\106\247\191\022\048\207\082\189\042\051\212",
        "\148\211\168\154\129\251\123\246\116\150\172\142\129\167\113\021\207\235\003\003\097\145\055\238\041\106\226\054\052\206\191\066\061\217\056\080\201\154\194\254",
        "\131\090\058\237\028\093\101\072\250\047\112\000\176\049\113\189\239\058\192\056\098\073\128\232\233\232\253\113\017\057\124\002\028\021\021\172\146\178\250\106",
        "\150\136\108\242\068\077\209\042\184\160\202\085\080\149\086\055\142\059\059\128\043\204\033\186\016\088\163\214\074\171\196\074\179\125\001\141\132\197\210\044",
        "\025\198\054\103\235\105\245\053\138\086\142\153\166\031\211\057\183\171\048\075\171\016\065\054\241\003\129\071\189\073\069\057\182\254\090\224\093\094\088\056",
        "\100\018\105\034\106\079\029\239\197\004\242\202\196\245\205\203\189\029\151\115\206\019\069\038\058\143\215\231\039\157\063\168\098\005\216\024\039\121\062\064",
        "\148\035\075\035\224\043\026\013\141\074\034\127\020\088\010\092\163\196\126\082\251\090\245\027\206\002\094\231\249\021\033\028\106\223\063\223\099\144\162\216",
        "\212\162\028\038\235\185\014\048\185\187\178\064\254\219\245\135\084\142\199\037\101\245\137\106\233\020\181\167\068\228\227\158\190\136\074\124\227\230\002\024",
        "\218\250\243\105\017\025\013\208\073\093\055\067\013\137\111\017\145\045\158\146\205\083\098\231\148\080\098\134\152\229\137\113\090\158\210\236\232\239\173\132",
        "\057\249\083\143\208\081\192\119\034\017\089\144\064\116\150\017\033\034\050\187\010\199\172\153\177\220\067\151\150\137\134\119\003\083\115\228\167\168\172\221",
        "\010\220\226\041\204\188\100\184\141\189\028\184\064\229\116\156\017\163\143\082\242\001\103\232\179\203\010\100\117\195\019\087\127\006\054\000\251\228\132\030",
        "\076\121\207\209\152\085\179\004\190\036\009\111\156\018\068\107\179\189\178\172\168\091\021\218\033\005\118\177\041\200\059\128\103\244\157\113\047\058\025\101",
        "\032\255\067\138\252\109\030\162\066\116\210\136\142\127\042\240\169\012\198\240\225\221\166\115\122\069\179\097\004\248\018\135\234\059\175\150\192\215\078\240",
        "\054\019\014\014\234\220\028\161\247\214\007\090\064\099\129\074\061\082\206\220\091\159\189\079\173\009\127\135\187\069\043\167\000\151\122\142\087\089\133\103",
        "\229\136\223\208\152\254\127\018\223\072\194\059\010\252\075\149\120\158\130\053\024\231\042\044\033\134\196\094\202\020\059\195\235\201\201\025\034\178\066\122",
        "\223\238\240\226\064\113\073\167\046\052\144\230\059\079\003\005\111\036\034\182\220\175\007\062\060\193\204\079\168\222\072\043\144\077\238\112\183\080\241\010",
        "\053\247\218\147\200\205\154\057\186\090\057\054\246\230\145\181\227\062\014\020\117\050\065\031\160\169\014\232\209\064\203\180\241\017\094\072\183\211\099\142",
        "\176\072\230\041\009\139\228\177\000\139\164\168\025\044\155\068\100\079\207\250\152\059\000\240\046\246\067\017\243\200\222\129\222\139\202\140\014\174\030\212",
        "\184\118\015\096\102\101\206\142\243\152\103\122\127\031\061\000\240\206\247\021\074\147\254\151\107\055\083\044\148\042\211\164\113\226\091\003\001\175\077\106",
        "\141\023\108\234\117\051\043\103\165\167\079\094\170\052\228\235\198\251\183\247\247\234\001\128\119\149\175\112\254\168\213\003\102\063\183\074\246\080\064\058",
        "\137\247\198\245\155\127\087\165\024\123\182\249\090\118\222\172\049\145\040\173\104\188\104\163\183\018\238\084\152\211\224\237\148\064\100\089\060\025\188\079",
        "\168\209\019\251\086\193\018\245\004\071\217\241\024\152\144\030\149\144\127\254\123\163\192\223\180\140\036\185\253\232\166\010\196\144\201\249\091\189\213\101",
        "\240\046\205\128\055\046\033\214\202\226\201\224\061\209\224\181\112\116\050\211\052\023\087\166\023\005\032\180\163\074\124\223\156\210\013\191\104\234\001\125",
        "\102\179\058\038\201\076\150\189\063\003\120\092\157\182\137\068\110\109\245\140\107\022\235\217\196\055\146\240\238\174\215\014\080\199\044\043\020\097\048\110",
        "\000\126\027\232\136\137\122\204\059\195\027\152\105\042\234\023\021\228\086\237\250\117\129\153\044\011\112\157\158\083\005\017\106\238\093\152\017\052\203\130",
        "\247\091\129\176\092\085\065\016\115\007\203\067\072\223\214\019\018\140\123\164\192\100\180\049\023\040\071\111\244\056\167\157\034\119\045\118\115\165\154\167",
        "\167\107\188\038\068\220\153\108\030\085\183\255\098\047\232\071\006\188\054\151\017\047\214\095\180\226\254\234\137\150\050\206\235\142\240\086\020\142\158\229",
        "\113\105\167\032\031\112\170\114\095\081\056\058\242\234\121\174\074\009\071\119\018\189\157\224\218\219\180\218\034\042\017\142\158\023\224\252\217\189\035\171",
        "\008\071\079\054\035\102\242\244\159\154\161\010\049\027\207\009\180\110\252\208\237\105\192\185\192\011\094\062\056\074\116\083\240\047\003\023\001\031\084\089",
        "\027\106\202\138\070\078\243\034\161\166\023\054\224\182\192\194\100\247\030\087\088\017\113\073\064\141\141\113\207\049\037\184\199\207\158\205\020\145\047\137",
        "\200\093\034\242\130\151\148\217\036\034\107\068\228\235\034\242\182\146\122\205\018\054\251\171\222\232\020\036\149\058\034\114\117\085\085\114\085\036\229\077",
        "\015\028\134\171\102\206\043\098\053\217\190\074\045\143\050\187\019\147\073\021\011\047\068\026\106\222\056\201\164\252\010\092\057\122\094\082\222\238\045\196",
        "\237\059\158\116\217\122\085\133\089\230\085\174\001\102\147\095\139\111\064\156\133\043\055\047\003\068\068\246\025\016\121\247\138\144\255\001\220\102\238\162",
        "\138\136\008\120\078\077\213\087\171\240\212\171\170\011\050\002\092\022\096\023\091\229\196\119\128\183\083\174\246\190\040\004\220\046\129\124\155\199\027\112",
        "\039\241\022\149\159\027\001\174\006\182\232\156\039\205\189\085\151\038\078\007\214\001\111\038\191\052\209\056\237\065\117\226\182\004\042\180\172\204\157\101",
        "\154\008\116\140\252\013\027\055\171\194\046\042\077\020\157\231\129\186\010\034\170\056\252\163\011\197\185\231\149\044\206\189\053\163\112\054\075\025\103\101",
        "\178\146\153\181\060\165\107\223\185\188\100\113\238\165\085\151\168\087\073\000\067\208\020\017\089\231\217\230\033\128\253\070\068\118\043\040\087\049\164\094",
        "\231\189\235\119\017\145\085\090\175\083\084\158\094\006\249\109\237\027\069\100\047\029\059\150\001\221\031\096\156\049\054\129\013\016\171\068\100\063\015\217",
        "\113\202\184\121\153\044\011\061\044\073\065\182\207\245\051\149\224\161\249\102\155\223\217\221\216\160\081\245\150\027\147\163\183\002\063\011\180\112\236\153",
        "\057\106\069\125\212\179\100\026\137\114\148\050\103\071\071\222\251\086\043\052\166\223\056\129\240\173\083\077\220\209\248\063\166\011\103\073\116\099\143\152",
        "\033\238\060\141\243\055\003\038\109\207\188\094\173\140\091\148\032\109\175\135\084\063\199\106\008\052\061\164\183\113\167\176\092\163\227\206\010\076\244\155",
        "\215\187\017\087\017\221\149\127\012\209\013\002\216\036\095\214\028\195\150\064\139\161\225\153\153\099\234\172\221\136\043\206\154\161\028\187\046\224\251\155",
        "\189\096\220\177\074\208\007\128\143\036\086\086\072\024\036\210\048\136\031\202\174\180\117\115\163\182\137\150\147\112\149\203\045\194\203\087\146\038\225\179",
        "\026\123\159\138\043\053\204\219\168\189\082\061\242\049\096\191\156\049\139\162\169\035\192\103\129\239\209\197\141\218\189\058\170\224\092\005\164\076\217\184",
        "\033\109\050\199\216\136\071\152\208\082\117\019\079\223\198\149\172\015\237\081\005\073\034\124\014\087\106\088\134\027\125\238\238\004\230\043\202\028\111\150",
        "\124\207\196\178\143\252\174\158\043\215\235\227\106\078\081\235\104\042\061\058\141\036\176\249\115\049\177\211\147\211\179\250\113\096\211\028\220\017\002\251",
        "\209\251\147\178\242\068\206\011\192\039\112\197\000\061\059\176\041\238\003\151\173\198\029\097\112\173\103\227\183\232\109\141\142\041\090\171\108\184\077\231",
        "\212\083\228\211\007\206\051\075\104\147\154\133\075\112\007\171\090\174\183\076\093\206\068\125\020\031\241\027\112\059\036\023\224\118\075\054\122\137\252\094",
        "\139\160\100\052\210\194\193\187\227\014\071\250\012\219\235\055\039\170\072\179\144\046\158\175\001\174\082\238\010\224\155\074\132\168\178\232\230\144\016\192",
        "\119\190\076\209\205\004\206\212\080\196\193\025\057\128\050\007\183\146\226\119\060\133\059\066\231\050\253\029\094\163\007\183\166\197\230\109\233\143\000\239",
        "\083\007\238\253\184\130\175\201\180\231\112\101\151\055\168\051\183\217\067\124\095\014\107\029\052\002\100\017\002\220\054\165\119\226\014\110\154\173\138\242",
        "\032\210\179\087\118\109\061\238\252\135\007\128\123\113\073\159\087\018\214\216\192\156\164\062\136\255\075\210\055\075\147\162\097\041\240\139\012\031\194\174",
        "\093\142\203\055\039\069\029\131\192\241\105\182\249\160\053\095\134\027\049\236\060\137\169\001\239\219\073\089\035\184\106\186\078\063\101\252\048\018\032\141",
        "\024\081\009\095\193\127\167\061\224\240\213\255\067\166\038\064\077\128\186\213\004\168\009\080\183\154\000\053\001\134\162\117\106\002\244\183\205\012\244\164",
        "\107\002\116\169\077\163\248\236\232\241\154\000\221\241\136\193\213\010\101\021\072\089\053\246\154\097\034\192\032\006\227\242\152\037\194\157\186\053\095\057",
        "\221\223\104\062\138\171\196\155\141\219\027\038\012\088\224\109\087\081\194\075\129\191\176\227\014\247\081\220\209\006\011\217\190\227\094\234\021\208\133\249",
        "\122\162\102\017\238\095\097\053\113\113\255\021\184\100\075\087\074\008\107\002\236\076\132\172\021\061\084\166\234\255\001\199\246\085\074\077\028\155\157\000",
        "\000\000\000\073\069\078\068\174\066\096\130"
    }),
    Visuals = table.concat({
        "\137\080\078\071\013\010\026\010\000\000\000\013\073\072\068\082\000\000\000\096\000\000\000\096\008\006\000\000\000\226\152\119\056\000\000\009\143\073\068\065",
        "\084\120\218\237\157\127\168\092\071\021\199\063\247\238\054\047\105\048\073\075\026\090\107\181\006\172\098\032\254\042\254\108\053\082\139\133\160\082\016\091",
        "\177\082\169\073\165\254\132\170\173\034\136\104\210\087\164\081\020\139\104\130\173\022\041\006\011\133\022\037\138\160\077\212\054\127\168\169\105\180\233\079",
        "\169\063\098\107\172\073\120\038\105\118\239\241\143\061\099\206\187\220\095\123\239\220\221\251\210\025\024\246\189\221\187\051\103\206\247\204\204\249\053\179",
        "\145\136\016\202\244\074\028\088\016\000\008\000\132\018\000\008\000\132\018\000\008\000\132\018\000\008\000\132\018\000\008\000\132\018\000\008\000\132\050\153",
        "\210\095\160\116\071\057\239\075\000\160\157\089\026\105\021\032\041\096\116\100\158\023\243\124\119\037\169\163\241\128\158\050\113\152\195\236\023\100\008\207",
        "\000\056\146\003\074\079\219\025\006\000\138\151\149\056\131\073\231\003\175\004\222\004\172\001\094\002\156\011\156\102\150\034\001\078\000\127\003\254\002\060",
        "\004\252\022\216\007\060\153\001\110\210\149\229\170\011\000\056\009\029\152\247\222\012\092\170\245\181\192\146\154\109\031\005\126\007\252\092\235\111\082\203",
        "\239\112\218\064\076\019\128\052\227\087\000\239\005\054\000\111\072\061\235\024\021\153\154\183\009\139\121\182\151\250\252\001\096\027\240\099\224\063\093\000",
        "\098\090\000\244\204\082\115\046\240\049\224\131\192\139\012\035\135\169\077\181\078\177\155\118\207\180\243\087\224\014\224\086\093\182\210\052\157\178\000\196",
        "\070\066\207\006\174\007\062\004\156\101\036\061\106\209\062\177\096\000\060\003\220\014\124\013\056\096\102\087\114\042\002\208\055\203\205\117\192\023\021\004",
        "\167\193\244\026\072\122\157\153\049\052\154\212\001\224\203\192\183\051\104\093\240\000\196\070\250\214\002\095\005\222\057\037\198\151\001\177\003\184\001\120",
        "\112\082\179\033\158\128\212\039\090\063\001\220\175\204\031\232\224\251\083\100\190\083\004\250\074\203\064\105\187\095\065\112\066\211\095\168\051\192\109\106",
        "\023\000\223\052\082\063\204\208\078\186\082\044\109\191\002\174\005\246\183\185\036\197\045\073\149\051\168\174\006\118\043\243\135\169\013\208\199\242\097\171",
        "\047\161\113\179\225\109\074\251\213\250\127\220\198\108\141\091\104\207\169\126\179\170\097\044\055\146\213\100\000\137\050\034\203\038\136\140\004\015\026\234",
        "\245\145\177\013\150\235\024\102\141\006\021\119\117\009\114\075\206\098\224\123\192\251\061\108\178\233\077\050\109\229\030\211\191\023\001\075\051\158\241\217",
        "\255\157\192\053\218\167\055\155\193\023\000\110\141\060\007\216\014\092\164\255\055\217\192\210\123\197\031\128\095\234\038\249\136\234\240\115\202\164\037\106",
        "\075\172\006\094\015\172\003\046\052\253\015\027\046\033\110\044\187\128\247\001\255\240\182\047\136\072\211\218\215\215\181\034\242\152\140\202\009\169\095\134",
        "\230\239\067\034\242\045\017\185\176\006\093\107\068\228\038\017\057\144\211\246\184\197\141\233\049\029\171\029\123\237\218\148\249\167\233\235\058\101\086\083",
        "\230\015\244\053\081\198\159\159\001\118\095\068\098\173\145\169\177\136\244\244\243\200\124\103\149\136\108\018\145\255\166\250\104\002\194\033\029\179\229\193",
        "\196\001\112\232\191\075\068\230\060\014\110\191\136\188\053\213\079\092\131\190\056\037\161\107\069\228\001\143\066\050\167\099\111\052\019\154\074\254\149\158",
        "\167\247\079\068\228\204\134\140\079\215\200\048\104\070\068\110\243\032\044\118\172\087\054\153\009\077\036\255\010\067\140\015\230\223\105\250\232\121\096\124",
        "\186\246\204\210\180\197\211\094\229\198\125\069\221\153\048\174\022\228\118\254\117\026\224\136\027\218\019\078\211\217\001\092\150\242\027\085\213\217\173\202",
        "\056\078\012\098\027\240\225\134\218\090\098\094\047\085\045\109\044\237\104\028\000\092\195\023\041\195\150\052\052\076\018\253\238\019\026\245\058\084\193\249",
        "\101\093\213\195\012\059\036\170\096\132\217\024\195\078\224\141\013\221\035\137\182\117\084\045\254\093\227\128\080\021\000\235\215\249\053\176\210\048\176\073",
        "\160\036\002\046\102\020\042\044\051\110\178\062\095\161\109\028\074\001\087\214\086\172\207\175\006\246\000\167\151\068\218\170\010\211\191\128\183\168\255\168",
        "\146\177\086\133\129\206\175\179\018\184\071\095\135\013\077\242\068\009\252\174\050\191\095\145\249\139\212\194\254\033\176\023\120\084\235\062\224\046\096\035",
        "\176\172\130\225\229\188\156\143\003\155\012\032\077\092\048\245\120\084\065\131\136\085\123\216\233\097\227\114\058\126\034\034\071\068\228\133\070\167\047\218",
        "\060\017\145\247\136\200\222\010\237\063\033\034\215\024\250\163\146\177\157\046\034\079\041\077\195\134\099\115\188\217\169\060\139\011\250\047\213\130\172\250",
        "\182\221\019\243\109\027\183\086\208\028\028\243\103\083\223\031\040\179\018\195\184\065\138\190\219\012\147\163\018\141\238\051\045\140\111\187\233\035\170\003",
        "\128\035\238\022\109\240\057\241\083\018\101\214\171\149\176\094\069\230\159\168\040\161\067\067\235\029\037\106\173\003\231\108\157\145\142\190\166\197\245\127",
        "\075\153\144\149\049\255\042\207\204\119\012\220\099\102\089\017\243\215\155\254\199\101\204\113\125\189\174\002\008\136\200\189\030\012\180\044\016\174\042\002",
        "\033\206\217\080\006\140\178\208\182\022\184\131\155\232\205\191\048\155\107\150\154\152\000\051\192\215\141\170\059\174\134\226\194\161\055\153\077\049\202\025",
        "\111\164\118\077\085\123\162\106\255\067\229\225\026\019\212\041\212\130\156\042\054\163\154\198\226\012\131\167\105\180\012\117\041\151\069\165\046\007\094\102",
        "\052\166\058\154\073\162\170\234\134\002\192\093\068\109\119\193\051\077\198\186\088\121\057\147\165\234\198\057\234\212\102\224\085\038\160\225\043\132\232\250",
        "\123\164\192\226\117\018\120\185\135\112\163\203\146\126\119\065\127\238\189\039\213\152\138\060\135\056\007\202\203\205\089\170\105\156\161\107\191\006\248\116",
        "\075\193\115\103\049\062\157\051\221\035\179\084\172\165\121\146\150\091\094\094\161\051\033\041\152\205\207\170\033\213\070\114\194\064\121\122\113\154\175\113",
        "\074\242\034\053\076\196\243\210\147\014\037\206\149\060\179\028\088\229\145\134\021\021\218\059\102\232\018\207\066\231\098\229\091\053\116\250\127\065\200\146",
        "\174\101\029\072\015\137\060\131\223\102\186\163\183\172\008\183\246\125\158\249\039\076\124\151\025\179\185\231\149\195\192\065\143\210\120\088\099\200\069\237",
        "\045\170\064\087\083\191\215\070\157\101\110\070\204\003\192\173\077\187\128\045\021\252\051\117\203\210\130\229\064\204\094\180\143\230\071\140\092\042\201\163",
        "\010\104\209\006\187\130\147\073\194\062\103\159\083\227\183\168\247\117\158\147\046\206\113\146\125\065\189\132\062\065\136\076\091\171\011\006\234\222\187\199",
        "\003\035\220\190\246\211\002\021\211\241\224\197\042\028\210\002\243\247\040\079\123\105\129\138\115\116\226\227\192\007\056\153\119\035\030\167\035\154\058\146",
        "\183\206\059\045\232\071\154\254\081\215\083\041\070\235\250\078\129\026\234\232\120\093\170\127\095\099\061\166\188\060\158\181\172\199\005\174\218\135\116\205",
        "\234\225\047\047\210\013\236\018\242\015\205\057\123\225\136\238\071\113\205\089\120\066\105\191\025\120\042\075\250\082\066\247\014\207\075\173\179\161\054\042",
        "\047\251\153\253\079\216\025\231\188\151\199\069\228\002\227\173\044\242\007\221\062\166\063\040\049\180\254\204\164\171\068\057\030\095\068\228\012\017\057\216",
        "\037\103\220\036\220\209\179\037\196\057\079\105\044\034\063\200\112\071\039\169\058\076\209\183\067\068\150\150\196\004\092\223\215\122\116\196\121\115\071\183",
        "\029\144\121\070\037\175\040\032\099\153\247\113\017\249\103\133\246\015\139\200\151\204\012\042\011\200\244\069\228\207\093\012\200\164\221\181\043\069\228\097",
        "\079\146\226\190\191\185\066\080\198\046\083\171\068\228\070\017\185\079\068\158\054\065\153\127\107\210\213\087\068\228\165\025\075\076\145\244\111\240\060\166",
        "\135\149\087\084\201\107\154\102\080\094\128\231\024\101\068\252\169\070\080\222\185\023\034\245\225\028\028\051\040\047\058\142\189\250\010\205\051\060\198\014",
        "\202\079\051\045\197\025\126\191\231\100\106\072\217\009\246\200\012\076\114\062\075\040\079\109\113\154\221\189\192\122\166\152\150\018\143\169\086\185\020\237",
        "\245\006\221\186\150\170\245\190\110\165\218\033\014\119\122\069\140\127\199\094\206\049\168\192\124\199\156\077\058\142\065\067\230\059\097\090\063\046\243\203",
        "\212\208\073\167\038\110\201\088\243\125\214\216\108\204\215\119\037\053\177\107\201\185\219\204\032\250\101\026\068\013\161\065\083\213\197\168\178\011\046\057",
        "\183\237\244\244\093\034\242\242\084\063\117\128\136\082\140\063\071\068\238\246\192\252\078\164\167\183\117\064\195\030\128\184\065\068\150\101\228\251\247\082",
        "\007\051\210\135\052\250\169\012\136\069\106\104\253\221\051\125\083\063\160\209\214\017\037\059\139\030\023\145\207\138\200\121\053\232\058\075\068\062\034\034",
        "\127\204\105\187\019\071\148\186\122\072\079\082\217\016\135\129\251\024\165\179\236\214\000\250\179\204\063\037\121\006\112\158\122\053\047\097\116\206\215\094",
        "\002\210\201\067\122\093\063\166\154\144\125\093\192\156\002\048\103\082\063\206\100\116\149\089\150\107\187\137\193\184\032\142\169\090\187\194\233\198\179\192",
        "\231\082\070\087\211\176\158\148\000\234\235\158\161\052\205\055\171\107\028\154\103\082\183\010\128\013\112\036\140\142\249\127\131\147\167\229\125\029\247\151",
        "\028\075\216\087\219\078\234\015\001\159\002\190\207\252\187\142\232\050\000\089\254\163\112\089\135\007\087\068\221\120\232\126\070\231\191\062\169\254\146\158",
        "\113\039\116\165\136\217\175\142\002\055\002\111\111\155\249\109\207\128\052\200\225\194\166\009\207\128\044\077\230\065\157\013\031\101\116\077\152\187\176\105",
        "\210\051\194\073\188\115\206\029\080\154\046\083\026\251\076\232\214\221\112\105\223\243\232\210\190\188\224\074\184\182\114\074\037\092\220\074\184\186\248\121",
        "\125\117\113\022\016\227\094\222\109\053\172\112\121\183\231\061\162\202\245\245\118\211\012\215\215\183\168\057\133\031\112\232\026\221\005\155\240\130\042\011",
        "\245\055\100\078\153\159\001\015\191\162\020\000\008\000\132\018\000\008\000\132\018\000\008\000\132\018\000\008\000\132\018\000\008\000\132\018\000\008\000\132",
        "\050\161\242\063\013\110\030\079\217\004\248\228\000\000\000\000\073\069\078\068\174\066\096\130"
    }),
    Split = table.concat({
        "\137\080\078\071\013\010\026\010\000\000\000\013\073\072\068\082\000\000\000\096\000\000\000\096\008\006\000\000\000\226\152\119\056\000\000\010\071\073\068\065",
        "\084\120\218\237\157\107\172\092\085\021\199\127\231\156\185\197\222\154\002\069\077\081\177\133\042\080\065\081\033\002\062\130\010\138\018\034\024\163\034\138",
        "\154\248\036\042\062\176\031\048\190\099\099\140\130\004\162\033\065\197\247\197\071\226\131\196\043\001\031\031\020\136\138\021\212\182\212\090\091\081\010\038",
        "\037\218\098\044\247\206\204\242\195\094\203\217\247\048\119\238\156\115\246\121\245\206\078\078\102\238\157\153\243\248\255\215\094\175\189\246\222\145\136\048",
        "\105\245\181\120\002\065\189\173\211\146\251\140\114\254\078\038\004\020\239\161\017\208\043\216\195\251\019\002\242\129\103\192\173\002\086\100\252\125\023\056",
        "\048\228\092\019\002\198\084\057\125\096\003\176\025\120\030\176\050\131\058\018\096\014\184\019\248\008\240\187\166\146\016\053\208\011\138\021\192\099\129\095",
        "\002\071\023\060\223\127\128\023\001\191\006\146\002\234\108\217\120\065\145\018\240\105\005\255\097\253\059\207\049\167\234\235\090\239\188\147\030\048\006\248",
        "\171\128\093\192\099\003\121\065\061\224\201\192\158\166\169\162\166\198\001\135\001\083\005\128\079\147\218\001\166\039\070\056\155\228\074\224\243\133\214\253",
        "\137\039\032\162\189\074\014\021\002\162\064\210\239\159\047\014\120\046\022\033\052\179\157\105\042\001\243\250\128\018\176\055\205\005\180\081\168\107\124\166",
        "\098\248\091\224\022\253\044\019\009\077\035\064\084\082\015\168\015\127\174\002\055\149\209\024\027\016\093\253\237\054\053\192\069\060\161\216\115\016\190\012",
        "\188\058\245\249\079\129\075\128\189\089\012\125\147\227\128\103\104\028\016\194\120\158\007\204\022\136\003\034\047\056\252\001\112\129\146\155\022\230\059\128",
        "\179\244\179\177\236\088\019\189\160\190\062\236\022\224\108\224\087\192\193\012\134\217\087\057\191\007\206\087\240\227\000\224\207\040\248\243\010\184\127\204",
        "\001\103\000\175\208\239\038\109\237\001\195\114\065\235\213\053\093\013\220\170\175\146\242\066\236\253\203\128\191\170\020\254\165\096\046\040\013\254\069\122",
        "\222\206\034\185\167\024\184\030\120\135\126\167\219\086\035\076\074\138\118\235\235\170\049\164\120\135\006\113\190\171\216\013\004\254\188\103\143\130\096\218",
        "\105\168\228\155\196\246\134\120\071\075\117\089\031\236\222\144\115\246\075\002\223\028\136\219\218\152\138\136\060\227\235\003\116\056\112\034\112\010\176\017",
        "\056\001\056\103\009\032\126\001\252\017\184\007\184\011\216\010\236\075\093\043\025\225\230\230\001\223\212\210\014\224\052\092\002\112\044\155\085\055\001\209",
        "\016\227\248\020\224\197\170\203\079\003\214\022\188\198\062\053\198\179\234\171\223\157\210\000\062\017\069\193\191\080\093\222\198\187\161\105\224\167\213\123",
        "\184\004\120\033\011\007\095\252\052\066\052\134\119\225\003\154\164\098\007\081\215\246\155\192\119\129\007\189\239\249\041\133\172\224\111\085\143\237\254\204",
        "\006\095\068\170\062\018\239\253\106\017\121\175\136\236\148\133\109\094\068\186\034\210\151\226\173\175\231\154\079\253\255\062\017\249\152\136\060\046\117\127",
        "\051\250\249\220\018\231\181\243\253\073\068\214\014\121\182\177\142\042\129\143\068\164\163\239\059\034\114\153\136\236\242\030\168\027\016\244\081\205\174\099",
        "\237\001\017\249\176\136\028\039\034\223\079\129\091\042\248\034\082\153\010\242\187\229\089\192\103\085\191\251\254\115\213\065\161\169\054\243\004\015\002\143",
        "\210\251\140\051\170\157\220\035\109\085\016\144\120\015\186\025\216\228\249\230\117\000\063\140\136\190\119\159\073\085\224\087\065\128\069\131\027\128\175\002",
        "\207\245\220\179\166\165\065\100\137\100\095\112\240\203\038\192\192\063\027\184\017\120\204\136\048\190\233\205\122\070\080\240\203\076\198\077\041\216\023\001",
        "\063\081\240\123\129\193\239\235\053\186\148\059\198\107\234\105\187\006\129\193\192\047\171\007\116\060\240\103\074\082\057\195\012\101\191\004\129\050\112\246",
        "\002\079\005\254\077\224\210\150\184\100\240\251\037\130\191\021\248\012\240\041\224\055\148\087\237\032\192\026\224\141\094\048\024\240\236\225\003\172\023\136",
        "\072\207\059\066\054\059\223\023\069\100\069\234\250\031\079\125\039\084\243\227\146\215\121\113\076\016\220\066\169\032\147\190\245\184\161\196\035\075\148\252",
        "\109\192\201\250\247\148\103\036\251\192\207\052\149\177\148\059\153\215\085\237\227\198\130\131\085\217\133\000\200\018\088\083\234\237\172\041\073\031\155\122",
        "\249\161\007\254\188\030\150\243\153\073\233\238\144\185\043\123\198\111\003\071\140\225\182\086\070\128\073\194\039\129\211\213\006\036\148\215\254\203\035\007",
        "\215\171\136\045\098\125\182\245\192\117\161\132\044\014\000\126\023\087\158\177\169\002\240\241\198\013\134\181\199\151\124\109\115\050\094\003\188\042\132\170",
        "\139\011\118\075\209\110\121\157\215\077\163\146\065\144\049\212\084\021\002\112\077\008\085\020\023\148\254\062\240\054\224\233\021\073\127\019\154\141\099\172",
        "\005\062\084\084\021\197\005\164\191\135\027\036\191\162\161\185\157\050\155\009\223\165\192\019\138\144\016\023\184\001\001\222\082\244\006\090\218\108\216\114",
        "\090\109\095\110\053\020\023\144\254\149\192\229\161\220\177\150\246\002\019\194\181\138\073\092\005\001\118\225\011\128\099\150\161\244\015\083\195\111\202\139",
        "\103\030\224\204\211\120\051\045\152\135\091\129\065\070\243\068\022\015\069\101\018\096\041\135\013\184\161\069\088\222\179\237\013\143\019\129\231\228\113\070",
        "\226\156\140\159\171\254\127\102\198\015\193\102\026\225\124\079\053\149\070\128\093\236\188\060\023\059\196\213\208\075\061\187\016\149\065\128\185\094\143\006",
        "\158\061\081\063\011\112\001\087\058\185\046\171\087\024\231\096\250\036\220\244\081\153\244\128\005\222\208\020\112\106\086\092\227\028\076\159\162\175\189\009",
        "\246\255\111\230\013\062\171\010\055\116\099\067\030\118\148\141\170\171\109\028\227\030\115\019\096\039\221\080\163\001\022\220\076\153\197\218\202\154\013\241",
        "\122\079\016\162\144\004\068\158\116\029\083\019\001\150\234\222\049\068\202\236\253\029\053\027\226\163\113\249\161\210\122\064\164\094\080\213\205\006\062\102",
        "\113\021\118\233\057\005\246\249\143\112\115\180\058\184\069\062\170\086\073\043\201\056\171\051\171\013\056\028\055\224\094\117\015\176\107\093\057\226\218\022",
        "\133\110\198\205\041\059\204\035\170\042\034\086\103\197\039\206\001\068\029\085\204\054\121\251\174\017\198\214\106\144\246\168\167\246\062\220\108\201\164\066",
        "\034\050\227\211\166\064\106\156\009\118\166\038\247\003\087\227\038\123\215\065\196\033\069\128\057\000\054\097\111\169\146\118\035\161\211\006\034\178\018\176",
        "\159\193\188\042\169\088\250\001\222\201\096\252\033\241\060\163\152\071\206\005\235\142\073\068\072\018\050\227\147\149\128\030\110\010\102\213\173\163\064\093",
        "\140\027\129\242\087\083\241\215\234\073\134\244\134\197\136\120\015\174\194\045\036\009\007\113\117\075\193\123\128\255\112\255\168\161\007\248\170\232\122\224",
        "\011\184\074\140\021\250\012\079\074\165\071\198\033\226\026\092\033\217\039\002\144\096\088\060\000\060\084\150\010\178\046\190\171\070\002\172\038\231\082\245",
        "\136\182\233\177\093\131\176\087\102\036\034\006\062\010\252\156\252\139\121\248\088\236\241\174\091\138\010\066\031\184\110\163\108\064\029\007\028\175\001\208",
        "\233\192\247\128\219\051\016\097\118\224\198\130\066\101\191\219\158\053\070\202\147\011\186\187\001\030\084\194\194\138\101\255\253\025\025\137\128\124\139\121",
        "\012\211\014\091\202\244\130\076\071\254\001\248\023\163\107\052\171\084\073\113\234\253\082\068\152\250\233\120\118\229\229\005\162\123\179\143\061\220\210\101",
        "\100\177\039\089\123\064\172\224\223\153\245\066\021\187\214\163\136\048\245\211\085\111\234\237\184\018\155\177\023\089\090\164\023\237\100\176\062\081\105\107",
        "\198\217\131\205\226\102\011\054\185\044\037\078\165\040\140\136\091\113\203\142\205\227\022\004\185\144\098\165\149\150\122\190\133\193\068\196\177\085\090\214",
        "\025\050\070\192\073\106\011\170\168\134\014\029\204\197\139\068\206\069\206\027\227\006\229\111\038\227\204\153\060\083\148\140\132\219\084\170\242\118\221\186",
        "\090\122\121\154\036\000\248\187\053\077\050\151\085\005\197\005\186\246\013\180\115\080\062\241\140\112\018\168\087\205\224\198\031\018\050\170\229\060\061\192",
        "\038\102\172\086\163\115\020\203\175\060\061\237\194\158\160\249\165\204\017\117\156\243\194\022\206\127\158\133\195\149\203\169\153\075\251\045\006\201\189\204",
        "\056\228\157\166\106\170\231\072\224\207\184\169\058\109\050\200\033\164\223\150\187\057\089\049\200\037\136\113\129\027\072\112\169\215\171\011\230\081\218\042",
        "\253\049\240\013\092\145\064\238\100\094\145\137\218\038\241\043\113\171\020\174\091\038\182\192\164\255\033\092\029\208\222\034\106\056\046\120\035\017\110\124",
        "\224\093\203\200\022\152\244\095\001\220\071\193\084\118\136\165\010\044\242\187\001\055\083\164\173\107\002\141\011\126\130\091\041\253\028\026\178\096\147\037",
        "\194\166\113\201\168\227\009\191\086\067\083\034\233\072\237\222\051\129\191\135\232\245\033\244\181\049\120\000\183\076\205\195\169\032\229\080\209\251\070\192",
        "\027\128\123\009\052\148\025\007\238\154\091\244\006\019\194\239\003\083\183\234\233\000\031\000\126\204\096\197\093\154\066\128\127\147\223\001\222\207\232\245",
        "\153\219\212\204\166\093\133\171\204\203\148\237\028\199\128\150\113\179\159\211\238\122\165\231\053\068\045\084\059\061\015\252\203\067\074\126\089\004\164\037",
        "\006\037\193\116\104\091\098\132\190\151\114\073\131\031\180\071\087\177\108\229\235\129\047\225\074\072\218\224\162\250\247\184\009\183\202\111\041\224\151\077",
        "\128\079\194\153\192\215\112\219\009\246\168\167\200\055\139\202\249\039\174\000\236\038\074\222\000\052\174\072\154\110\199\149\141\204\048\040\005\233\054\196",
        "\064\167\107\133\110\214\123\189\169\012\157\095\053\001\070\130\037\238\046\214\227\094\006\085\009\117\017\033\044\172\146\120\016\120\055\110\104\113\055\131",
        "\213\192\074\109\085\110\224\224\111\218\176\006\248\032\240\086\220\192\142\017\085\197\098\222\086\045\097\122\126\014\248\058\174\068\241\111\084\188\013\122",
        "\029\059\104\248\058\245\088\224\050\205\033\029\145\146\076\115\093\163\000\146\238\123\097\006\240\065\085\137\087\225\178\185\080\195\134\207\077\217\194\228",
        "\137\184\237\075\094\011\060\109\072\128\039\140\191\038\157\191\161\243\176\065\247\157\184\237\075\190\194\096\194\095\066\206\221\080\219\074\128\111\131\252",
        "\090\207\024\120\062\110\045\138\151\224\214\107\094\017\032\066\223\129\171\007\154\197\021\226\030\244\128\023\106\204\091\053\105\027\171\097\070\111\003\174",
        "\150\255\084\092\217\199\058\220\234\084\211\106\059\252\242\200\253\010\236\253\170\203\239\209\220\212\022\037\160\151\114\143\251\052\032\097\216\196\045\205",
        "\099\070\239\126\183\010\055\003\242\168\148\193\222\135\203\196\030\024\017\147\072\093\170\166\045\004\044\166\162\034\178\237\138\237\111\095\213\167\193\153",
        "\217\166\019\176\088\047\097\136\049\150\212\107\043\090\027\135\014\091\009\116\157\145\240\164\141\104\255\003\235\171\054\109\031\092\166\165\000\000\000\000",
        "\073\069\078\068\174\066\096\130"
    }),
    Settings = table.concat({
        "\137\080\078\071\013\010\026\010\000\000\000\013\073\072\068\082\000\000\000\096\000\000\000\096\008\006\000\000\000\226\152\119\056\000\000\006\157\073\068\065",
        "\084\120\218\237\157\075\136\028\085\020\134\191\170\158\025\227\036\065\013\226\099\097\064\152\217\068\093\040\026\162\019\196\103\068\084\162\040\010\234\206",
        "\133\046\116\225\082\112\151\141\232\086\023\046\092\005\087\034\146\248\000\021\084\162\024\005\221\136\081\124\096\124\141\163\193\007\198\232\152\158\238\190",
        "\046\250\092\056\185\212\212\116\059\115\235\158\170\234\003\151\234\233\153\174\186\117\254\186\231\117\255\057\157\057\231\152\072\058\201\039\042\152\000\048",
        "\001\096\034\233\100\170\197\247\158\005\063\187\009\000\213\172\248\028\024\200\040\250\157\003\250\149\061\005\045\137\130\058\162\112\125\179\211\192\022\121",
        "\253\015\112\178\224\051\253\009\000\235\055\051\185\082\228\229\192\045\192\085\192\028\112\166\188\127\028\248\022\248\000\120\013\120\087\173\010\023\211\060",
        "\053\025\128\076\041\238\106\224\113\224\198\017\063\123\024\120\002\056\168\128\024\076\000\024\207\214\015\196\199\061\009\060\170\028\109\095\192\201\148\035",
        "\118\106\116\212\251\251\129\071\128\063\099\129\208\068\000\188\242\102\129\003\192\245\202\254\119\070\060\071\095\249\129\079\128\155\128\159\099\128\048\046",
        "\000\153\065\133\187\002\155\159\001\175\003\215\001\043\226\112\255\143\248\207\030\001\118\139\175\032\000\033\091\099\078\235\078\196\050\089\202\089\176\084",
        "\173\140\240\126\250\098\118\214\171\124\031\041\173\000\023\001\207\137\226\139\242\135\112\104\157\173\107\005\100\193\077\110\053\150\059\228\098\159\123\042",
        "\108\188\018\120\095\189\183\017\171\182\039\247\125\055\240\130\188\238\201\185\207\010\116\052\144\057\049\138\003\047\003\192\043\127\010\120\016\184\007\152",
        "\007\102\012\152\162\129\220\216\034\176\019\088\086\000\188\013\092\035\175\059\027\120\189\012\248\026\184\088\086\133\215\207\155\192\101\114\189\092\128\057",
        "\042\254\231\105\224\175\082\016\156\115\069\035\151\227\121\206\185\247\156\093\217\047\243\156\145\227\165\206\185\129\115\174\031\225\090\061\057\222\038\215",
        "\218\036\199\125\037\159\057\226\156\219\017\232\244\148\145\151\056\218\211\128\151\128\005\160\043\008\091\177\251\043\114\124\043\240\101\123\101\254\049\098",
        "\118\127\237\059\003\071\251\142\138\156\252\223\012\068\103\059\128\087\128\109\171\057\236\188\036\109\127\000\216\037\039\154\081\246\052\245\064\057\184\079",
        "\131\176\113\033\098\180\230\163\171\157\114\092\145\247\191\144\050\070\039\136\196\102\068\119\023\002\143\137\078\059\163\000\224\159\158\251\087\251\144\145",
        "\088\191\043\177\185\118\146\115\017\001\240\231\188\000\056\071\249\133\223\128\095\075\138\157\014\184\075\034\170\094\056\183\188\224\034\003\137\118\230\084",
        "\133\208\162\156\016\007\231\205\193\086\224\140\010\242\149\045\018\249\248\235\044\007\243\008\245\153\009\104\219\139\230\150\151\044\183\014\245\146\204\104",
        "\162\088\170\207\188\192\209\100\018\199\030\165\184\110\110\069\102\129\205\074\249\039\074\158\196\141\148\101\149\017\059\009\086\054\175\178\242\188\083\094",
        "\002\190\047\154\219\106\078\024\224\197\160\148\107\173\252\176\073\108\177\159\115\023\248\038\034\000\254\156\139\192\047\042\015\216\006\156\093\082\083\202",
        "\128\087\129\127\149\079\040\005\192\039\020\207\000\095\042\111\062\048\018\130\102\042\228\219\161\156\029\192\135\196\171\223\251\251\255\088\174\239\075\028",
        "\243\192\233\202\082\232\080\121\026\248\029\216\183\090\120\156\151\032\125\028\184\029\248\074\064\200\013\133\161\254\245\066\048\231\131\042\012\140\229\099",
        "\014\004\186\219\021\100\203\126\076\003\199\128\059\128\031\198\001\064\167\250\159\203\005\158\146\052\188\075\228\029\162\049\067\194\061\098\138\186\050\223",
        "\195\242\132\102\027\108\058\189\114\127\082\032\251\114\196\173\065\233\166\007\124\007\060\011\092\001\028\082\185\213\216\197\056\093\195\152\150\112\106\218",
        "\144\047\200\196\238\119\085\129\236\102\134\219\138\189\013\044\028\250\115\061\036\138\213\197\184\249\192\249\246\129\031\197\230\175\171\024\167\111\178\035",
        "\023\180\046\190\032\247\060\112\239\006\148\163\181\242\015\001\215\042\083\226\070\152\139\091\043\138\028\103\067\198\106\156\061\040\152\227\172\148\164\047",
        "\089\039\008\094\249\075\082\130\088\044\176\229\121\073\221\104\109\165\054\112\075\210\047\249\243\129\055\164\124\220\027\051\171\247\249\207\148\040\125\015",
        "\240\025\017\182\036\155\072\077\244\001\196\018\067\054\132\223\064\241\057\077\111\149\144\122\032\191\247\097\248\020\195\106\235\110\081\126\039\070\082\218",
        "\084\110\168\007\225\015\134\187\088\247\049\220\215\237\040\048\194\240\214\151\011\058\082\005\120\024\184\129\033\095\040\026\073\043\165\009\170\130\155\153",
        "\041\155\061\035\017\210\094\009\015\183\075\001\015\224\111\009\049\063\098\088\191\127\089\074\027\025\241\246\023\146\000\144\138\155\089\244\004\159\203\169",
        "\204\184\099\193\223\052\138\154\104\129\155\169\051\228\126\201\060\025\049\204\172\005\000\086\185\153\089\112\116\017\205\096\050\000\106\193\205\076\158\202",
        "\071\002\160\054\220\204\038\002\080\043\110\102\221\000\088\139\007\105\133\155\153\090\042\229\134\134\231\179\192\205\180\176\105\084\009\055\212\034\055\211",
        "\066\022\030\157\027\234\176\201\205\236\024\048\061\149\114\067\173\115\051\083\075\052\110\168\117\110\102\234\017\149\027\010\246\185\153\169\071\116\110\104",
        "\093\184\153\169\037\042\055\180\014\220\204\228\121\022\021\114\067\045\115\051\083\075\020\110\104\029\184\153\022\050\226\040\220\208\186\112\051\083\075\020",
        "\110\104\093\184\153\022\254\141\042\010\055\084\219\123\203\220\204\212\035\042\055\212\139\053\110\166\005\123\095\041\055\212\034\055\211\130\221\079\198\013",
        "\181\196\205\076\045\149\113\067\045\114\051\173\132\159\107\043\053\194\150\100\173\184\153\022\050\180\024\225\098\109\184\153\077\004\064\131\096\158\155\153",
        "\188\088\084\001\049\203\052\055\147\196\253\067\171\164\038\090\226\102\154\233\031\090\037\057\215\002\055\211\092\255\208\084\244\244\170\185\153\102\251\135",
        "\182\161\115\174\105\142\106\211\001\048\207\081\109\122\231\092\048\206\081\109\066\223\208\162\240\049\053\071\181\085\125\067\045\114\084\091\211\055\084\043",
        "\220\010\071\181\021\125\067\195\146\135\037\142\234\073\134\027\050\173\232\027\106\157\163\218\216\190\161\214\057\170\125\026\220\055\180\014\253\067\027\223",
        "\055\084\175\086\203\028\213\070\247\013\245\098\153\163\218\170\190\161\004\055\109\045\076\110\092\223\080\084\169\193\042\071\181\177\125\067\245\003\099\153",
        "\163\218\200\190\161\117\232\031\218\232\190\161\214\251\135\250\255\032\109\116\223\208\048\036\180\196\081\109\085\223\080\013\132\021\142\106\171\251\134\234",
        "\064\034\053\071\181\053\125\067\195\012\094\207\053\021\071\181\213\125\067\067\243\105\154\163\218\228\175\052\175\005\071\181\233\223\041\111\158\163\218\150",
        "\111\212\054\203\081\109\011\000\097\116\164\037\105\255\208\182\001\000\198\250\135\182\017\128\162\076\058\089\255\208\041\218\045\201\026\182\182\037\010\170",
        "\069\178\050\145\009\000\237\149\255\000\163\075\104\179\175\226\170\220\000\000\000\000\073\069\078\068\174\066\096\130"
    }),
    Game = table.concat({
        "\137\080\078\071\013\010\026\010\000\000\000\013\073\072\068\082\000\000\000\096\000\000\000\096\008\006\000\000\000\226\152\119\056\000\000\007\213\073\068\065\084\120\218\237\156\203\139\029",
        "\069\020\198\127\221\247\078\146\073\162\121\170\200\072\124\096\196\133\032\040\100\017\002\034\042\152\004\131\010\046\012\146\077\192\232\042\070\241\047\016\023\081\020\005\077\012\036\027",
        "\021\132\168\168\241\017\140\047\016\116\017\212\128\018\018\081\199\248\032\162\162\198\201\100\050\175\123\143\139\123\138\084\218\190\183\171\031\183\187\103\166\014\052\115\167\031\213\085",
        "\231\059\117\206\087\167\170\043\016\017\188\084\039\161\087\129\007\192\003\224\197\003\224\001\240\226\001\240\000\120\241\000\120\000\188\120\000\060\000\094\060\000\030\000\047\229\072\179",
        "\224\242\130\140\207\085\149\146\173\188\190\205\002\027\018\002\173\140\207\055\128\118\137\064\212\166\190\065\193\243\001\011\128\193\148\207\076\002\103\042\234\001\149\215\183\089\128\037",
        "\025\107\122\012\216\012\044\178\206\039\117\099\001\038\128\183\129\071\129\209\062\187\164\250\213\087\068\242\028\013\253\251\184\228\151\151\035\101\246\227\168\093\125\243\184\160\064\145",
        "\095\008\012\003\043\051\050\043\177\044\232\010\224\087\045\163\221\007\235\175\093\125\139\160\161\161\229\202\130\156\229\012\148\068\189\107\083\223\060\000\136\178\129\081\224\053\253\029",
        "\100\060\026\192\251\192\137\062\089\127\125\235\155\211\167\006\034\018\138\200\098\245\137\163\034\210\018\145\182\131\015\109\235\189\103\069\228\093\017\185\212\042\175\095\049\160\118\245",
        "\045\154\134\014\001\139\083\118\239\113\181\036\211\035\203\024\011\152\119\092\102\213\215\245\153\113\224\167\072\092\169\124\028\096\186\102\155\185\033\097\036\024\087\062\018\238\022\075",
        "\006\149\117\164\097\022\117\203\133\141\119\025\120\229\025\073\023\006\128\105\128\169\200\042\224\022\096\045\112\061\112\049\112\065\001\140\163\010\049\006\113\006\248\019\056\010\124\006",
        "\124\012\124\087\084\207\207\227\130\026\150\226\111\006\182\001\027\083\248\212\153\042\147\192\135\192\030\224\064\140\046\074\001\192\188\240\114\224\073\224\030\235\090\075\173\039\112\028",
        "\226\207\148\158\208\142\241\026\135\052\037\241\117\086\016\178\000\208\004\166\085\233\187\129\021\086\102\048\156\005\010\119\001\164\109\025\226\056\240\008\176\043\075\150\052\204\168\252",
        "\135\129\253\170\252\105\045\167\049\067\149\047\218\134\150\030\211\009\010\052\003\049\099\241\011\128\231\129\167\244\255\084\070\152\166\007\216\202\055\047\011\082\130\040\049\141\153\013",
        "\061\098\090\211\018\079\107\111\048\186\042\012\000\131\246\221\192\235\090\120\090\139\111\199\128\213\166\186\105\081\019\167\090\192\011\192\065\061\191\030\120\064\219\039\041\218\056\165",
        "\032\236\000\158\113\141\009\046\000\152\065\199\016\240\013\112\097\142\060\210\105\203\050\066\096\073\133\202\023\085\208\157\192\123\145\235\027\128\055\035\249\034\151\050\141\194\215\000",
        "\071\092\064\112\081\162\025\110\063\011\044\205\096\181\038\096\061\001\172\006\174\209\099\181\186\179\118\005\035\104\227\171\247\170\242\231\091\126\125\190\158\219\155\114\176\101\128\106",
        "\042\069\117\075\171\056\078\096\172\211\132\212\116\202\073\011\147\228\026\209\004\088\220\059\134\245\158\150\148\039\166\029\183\107\050\173\017\105\115\168\215\178\180\121\074\255\110\214",
        "\242\154\189\116\236\106\201\219\187\004\081\082\248\199\121\086\208\014\173\223\019\179\140\166\026\143\177\061\226\001\082\187\032\211\253\134\116\132\107\130\113\026\031\107\231\120\036\230",
        "\104\247\184\191\159\084\115\074\207\111\210\058\052\045\023\212\212\115\155\044\227\113\165\168\182\142\214\000\055\106\089\141\172\000\000\220\166\073\181\150\099\048\106\115\254\228\119\064",
        "\239\153\163\001\139\091\247\043\171\026\068\148\188\064\021\185\085\003\238\132\165\228\009\061\183\085\239\089\016\001\039\112\140\049\000\119\036\209\109\151\100\220\186\148\150\025\090\108",
        "\199\208\184\083\061\158\255\011\088\110\005\247\034\217\081\047\170\185\077\221\226\091\026\052\163\215\012\151\223\147\129\162\154\243\107\019\221\080\194\236\017\034\114\216\049\024\153\032",
        "\186\083\068\046\017\145\149\034\178\076\143\165\086\121\209\099\137\117\223\010\017\185\072\068\118\104\121\121\002\179\153\193\154\020\145\013\049\239\221\032\034\019\093\102\195\218\122\173",
        "\219\115\147\009\051\105\230\252\047\034\050\063\162\207\243\142\036\229\207\019\145\159\029\088\138\011\219\073\123\228\101\071\134\141\236\210\242\230\043\195\105\088\074\217\165\247\156\085",
        "\003\155\214\223\174\207\077\037\232\099\076\068\134\122\001\144\196\130\022\167\204\231\071\217\142\075\070\052\136\137\025\069\176\035\243\206\003\090\094\052\223\019\090\233\228\001\203\207",
        "\015\164\120\046\073\039\131\073\250\011\251\016\236\130\024\202\042\041\242\067\179\041\079\148\059\027\058\070\186\117\144\013\224\108\012\245\116\165\173\109\235\111\163\128\000\156\133\106",
        "\166\161\168\073\109\155\176\244\039\105\130\112\096\249\172\175\028\125\177\185\254\144\136\012\168\207\012\082\046\025\049\190\118\139\250\215\153\030\132\079\138\200\096\175\024\208\043\025",
        "\103\104\216\075\192\125\250\219\117\014\121\088\045\201\080\181\127\117\060\049\018\227\162\014\002\087\090\052\180\001\092\029\161\145\253\162\161\221\168\102\094\026\218\210\123\062\005\110",
        "\162\215\226\173\030\022\105\114\024\015\038\068\252\110\232\219\050\038\034\203\099\122\023\034\114\194\177\140\162\037\201\202\039\114\212\099\074\159\221\153\148\015\010\029\178\152\135\172",
        "\252\191\056\006\098\147\225\108\233\223\177\030\207\142\233\061\211\214\115\069\007\224\104\042\098\092\223\177\175\071\054\116\159\222\051\158\050\021\129\197\230\222\073\138\021\073\000\132",
        "\192\015\192\071\041\083\004\097\228\008\034\083\117\113\180\211\062\250\145\032\107\102\164\154\003\041\083\017\070\111\071\129\207\147\244\022\058\040\018\224\185\156\010\104\070\216\145\205",
        "\118\154\204\046\049\202\222\109\197\002\201\010\128\145\149\057\044\175\173\179\104\247\171\053\133\150\069\109\161\179\198\190\236\169\201\052\020\053\107\118\214\073\103\073\083\146\102\074",
        "\237\128\102\246\166\115\090\236\176\197\179\139\100\059\117\152\146\140\050\160\035\192\013\036\044\224\237\005\128\121\176\001\028\087\101\229\177\212\056\037\151\173\120\087\138\154\101\082",
        "\062\090\238\008\112\149\102\123\187\130\224\002\192\050\013\196\203\010\080\088\187\207\169\144\058\136\173\163\107\129\111\123\141\003\202\014\128\097\077\021\214\138\012\016\075\091\100\214",
        "\196\075\080\165\030\154\053\179\196\178\021\095\185\052\107\102\137\115\078\252\110\041\115\184\007\216\108\097\061\240\035\253\251\068\053\142\221\045\001\062\208\065\098\101\116\184\046\046",
        "\232\024\231\190\060\044\075\006\113\092\193\060\023\000\088\200\185\068\092\089\061\096\097\029\226\078\093\000\176\023\232\150\005\064\045\062\169\245\065\216\003\224\001\240\226\001\240\000",
        "\084\061\066\173\130\141\212\162\093\046\000\140\208\089\086\098\006\079\069\203\040\240\079\031\203\175\117\187\194\132\145\170\153\176\062\078\241\031\079\152\178\078\000\127\148\216\011\106",
        "\213\046\215\073\249\067\020\176\055\078\012\247\135\206\230\023\038\007\095\086\015\168\077\187\066\199\194\094\165\179\126\167\200\013\149\076\195\095\172\192\253\212\166\093\046\000\052\232",
        "\236\012\184\219\234\186\121\197\044\244\122\003\248\146\028\187\141\228\000\160\022\237\114\249\080\219\172\010\088\004\124\065\231\027\223\060\171\035\204\170\129\191\233\236\041\116\178\164",
        "\020\068\045\219\229\194\130\012\066\167\233\044\225\248\077\043\057\149\195\066\198\128\187\212\002\171\080\126\109\218\021\166\236\178\199\128\091\129\239\057\183\188\207\172\233\020\186\127",
        "\138\106\214\084\054\149\025\108\164\179\114\184\065\181\073\177\234\219\149\113\235\223\229\034\178\071\087\016\167\145\253\034\178\202\229\011\242\146\143\202\218\149\101\195\038\059\103\127",
        "\029\112\175\090\207\106\058\123\073\216\114\154\206\076\215\039\192\043\192\097\061\095\118\208\173\109\187\178\110\089\022\183\255\254\010\254\191\030\242\020\240\123\164\145\085\237\144\088",
        "\203\118\229\221\055\052\180\042\220\171\032\179\224\117\166\236\043\090\090\187\138\220\057\055\110\017\107\157\173\189\022\237\042\122\235\098\047\025\115\034\094\060\000\030\000\047\030\000",
        "\015\128\023\015\128\007\192\139\007\192\003\224\197\003\224\001\240\226\001\240\000\120\233\179\252\007\067\025\230\098\215\030\038\085\000\000\000\000\073\069\078\068\174\066\096\130",
    }),
}
    local function loadIconAssets()
        local assets = {}
        if type(writefile) ~= "function" or type(getcustomasset) ~= "function" then
            return assets
        end
        local embeddedSealPath = "atropine_seal.png"
        local okEmbedded = pcall(writefile, embeddedSealPath, decodeBase64(SEAL_BASE64))
        if okEmbedded then
            local okAsset, embeddedAsset = pcall(getcustomasset, embeddedSealPath)
            if okAsset and embeddedAsset then
                assets.Seal = embeddedAsset
            end
        end
        -- Keep the external file as a fallback for older executor workspaces.
        local sealPaths = { "Seal2.png", "C:/Users/manu/Downloads/Seal2.png" }
        for _, sealPath in ipairs(sealPaths) do
            local okSeal, sealAsset = pcall(getcustomasset, sealPath)
            if not assets.Seal and okSeal and sealAsset then
                assets.Seal = sealAsset
                break
            end
        end
        for kind, png in pairs(ICON_PNGS) do
            if assets[kind] then
                continue
            end
            local path = "duels_icon_" .. kind:lower() .. ".png"
            if pcall(writefile, path, png) then
                local ok, asset = pcall(getcustomasset, path)
                if ok and asset then
                    assets[kind] = asset
                end
            end
        end
        return assets
    end
    local iconAssets = loadIconAssets()
    if uiState.logoImage and iconAssets.Seal then
        uiState.logoImage.Image = iconAssets.Seal
    end
        local builders = {}
        builders.Home = function(c, p)
        shape(c, p, 8, 1, 2, 2)             shape(c, p, 6, 3, 6, 2)
        shape(c, p, 4, 5, 10, 2)
        shape(c, p, 1, 7, 16, 2)            shape(c, p, 3, 9, 4, 8)             shape(c, p, 11, 9, 4, 8)            shape(c, p, 7, 9, 4, 3)         end
        builders.Blacklist = function(c, p)
        shape(c, p, 2, 2, 14, 14, true, true)
        shape(c, p, 1, 8, 16, 2, false, false, -45)
    end
        builders.Combat = function(c, p)
        shape(c, p, 4, 4, 10, 10, true, true)
        shape(c, p, 8, 0, 2, 4)           shape(c, p, 8, 14, 2, 4)          shape(c, p, 0, 8, 4, 2)           shape(c, p, 14, 8, 4, 2)          shape(c, p, 7, 7, 4, 4, true)     end
        builders.Visuals = function(c, p)
        shape(c, p, 2, 5, 14, 8, true, true)
        shape(c, p, 6, 6, 6, 6, true)
    end
    builders.Game = function(c, p)
        -- gamepad: body (pill), D-pad on the left, two buttons on the right
        shape(c, p, 2, 4, 14, 10, true, true)
        shape(c, p, 3, 8, 6, 2)
        shape(c, p, 5, 6, 2, 6)
        shape(c, p, 11, 9, 2, 2, true)
        shape(c, p, 13, 6, 2, 2, true)
    end
        builders.Split = function(c, p)
        shape(c, p, 3, 4, 12, 12, true, true)
        shape(c, p, 8, 6, 2, 5)           shape(c, p, 8, 9, 4, 2)           shape(c, p, 7, 0, 4, 2)       end
        builders.Settings = function(c, p)
        shape(c, p, 0, 2, 18, 2)
        shape(c, p, 0, 8, 18, 2)
        shape(c, p, 0, 14, 18, 2)
        shape(c, p, 10, 0, 6, 6, true)
        shape(c, p, 3, 6, 6, 6, true)
        shape(c, p, 11, 12, 6, 6, true)
    end
    local function decorateTab(tab, kind)
        local displayNames = {
            Combat = "Combat",
            Split = "Split Second",
        }
        local text = displayNames[kind] or tab.Text
        local font = tab.FontFace
        local textSize = 14
        local textW = FontKit.measure(
            text, textSize, font, Vector2.new(200, 30)
        ).X
        local startX = ICON_X
                        tab.Text = ""
        local label = Instance.new("TextLabel")
        label.Name = "Label"
        label.BackgroundTransparency = 1
        label.AnchorPoint = Vector2.new(0, 0.5)
        label.Position = UDim2.new(0, startX + ICON + GAP, 0.5, 0)
        label.Size = UDim2.fromOffset(textW + 4, 20)
        label.FontFace = font
        label.TextSize = textSize
        label.Text = text
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.ZIndex = 4
        label.Active = false
        label.Parent = tab
        table.insert(uiState.sidebarFade, label)
        local container = Instance.new("Frame")
        container.Name = "Icon"
        container.BackgroundTransparency = 1
        container.AnchorPoint = Vector2.new(0, 0.5)
        container.Position = UDim2.new(0, startX, 0.5, 0)
        container.Size = UDim2.fromOffset(ICON, ICON)
        container.ZIndex = 4
        container.Active = false
        container.Parent = tab
        local parts = {}
        local asset = iconAssets[kind]
        if asset then
            local image = Instance.new("ImageLabel")
            image.Name = "Image"
            image.BackgroundTransparency = 1
            image.Size = UDim2.fromScale(1, 1)
            image.Image = asset
            image.ScaleType = Enum.ScaleType.Fit
            image.ZIndex = 4
            image.Active = false
            image.Parent = container
            table.insert(parts, { image, "ImageColor3" })
        else
            builders[kind](container, parts)
        end
                local function recolor()
            local color = tab.TextColor3
            label.TextColor3 = color
            for _, part in ipairs(parts) do
                part[1][part[2]] = color
            end
        end
        tab:GetPropertyChangedSignal("TextColor3"):Connect(recolor)
        recolor()
    end
    decorateTab(uiState.homeTab, "Home")
    decorateTab(mainTab, "Combat")
    decorateTab(uiState.visualsTab, "Visuals")
    decorateTab(gameTab, "Game") -- klucz ikony; napis na zakladce to "Events" (tab.Text)
    decorateTab(uiState.blacklistTab, "Blacklist")
    decorateTab(settingsTab, "Settings")
end
do
    local SB_EXP, SB_COL = uiState.sidebarW, uiState.sidebarColW
    local SLIDE = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local FADE_OUT = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local FADE_IN = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.12)
        local separator = Instance.new("Frame")
    separator.Name = "Separator"
    separator.AnchorPoint = Vector2.new(1, 0)
    separator.Position = UDim2.new(1, 0, 0, 8)
    separator.Size = UDim2.new(0, 1, 1, -16)
    separator.BackgroundColor3 = COLORS.border
    separator.BorderSizePixel = 0
    separator.ZIndex = 3
    separator.Parent = tabsRow
    onRepaint(function()
        separator.BackgroundColor3 = COLORS.border
    end)
    uiState.version = "v6.9.3"
        function uiState.setSidebarCollapsed(collapsed, instant)
        collapsed = collapsed and true or false
        uiState.sidebarCollapsed = collapsed
        if uiState.sidebarToggleGlyph then
            uiState.sidebarToggleGlyph.Text = collapsed and "\194\187" or "\194\171" -- » / «
        end
        local sidebarSize = UDim2.new(0, collapsed and SB_COL or SB_EXP, 1, -34 - uiState.statsH)
        local panelSize = UDim2.fromOffset(
            uiState.frameWidth(), frame.Size.Y.Offset
        )
        if instant then
            tabsRow.Size = sidebarSize
            frame.Size = panelSize
            for _, item in ipairs(uiState.sidebarFade) do
                item.TextTransparency = collapsed and 1 or 0
            end
            return
        end
                TweenService:Create(tabsRow, SLIDE, { Size = sidebarSize }):Play()
        TweenService:Create(frame, SLIDE, { Size = panelSize }):Play()
                        for _, item in ipairs(uiState.sidebarFade) do
            TweenService:Create(item, collapsed and FADE_OUT or FADE_IN, {
                TextTransparency = collapsed and 1 or 0,
            }):Play()
        end
        saveBlacklist()
    end
    -- przycisk zwijania / rozwijania sidebaru: na dole paska bocznego, wyglada jak zakladka
    -- (bez skalowania i obrotow, zeby hover/klik nie migotal)
    do
        local ICON_W = 20
        local ICON_LEFT = math.floor((SB_COL - 12 - ICON_W) / 2 + 0.5)
        local button = Instance.new("TextButton")
        button.Name = "CollapseButton"
        button.AnchorPoint = Vector2.new(0, 1)
        button.Position = UDim2.new(0, 6, 1, -8)
        button.Size = UDim2.new(1, -12, 0, 32)
        button.BackgroundColor3 = COLORS.accent
        button.BackgroundTransparency = 1
        button.BorderSizePixel = 0
        button.AutoButtonColor = false
        button.Text = ""
        button.ZIndex = 3
        button.Parent = tabsRow
        addCorner(button, 6)
        local glyph = Instance.new("TextLabel")
        glyph.Name = "Glyph"
        glyph.BackgroundTransparency = 1
        glyph.AnchorPoint = Vector2.new(0, 0.5)
        glyph.Position = UDim2.new(0, ICON_LEFT, 0.5, 0)
        glyph.Size = UDim2.fromOffset(ICON_W, ICON_W)
        glyph.FontFace = FontKit.Bold
        glyph.TextSize = 20
        glyph.Text = "\194\171"
        glyph.TextXAlignment = Enum.TextXAlignment.Center
        glyph.TextYAlignment = Enum.TextYAlignment.Center
        glyph.ZIndex = 4
        glyph.Active = false
        glyph.Parent = button
        local label = Instance.new("TextLabel")
        label.Name = "Label"
        label.BackgroundTransparency = 1
        label.AnchorPoint = Vector2.new(0, 0.5)
        label.Position = UDim2.new(0, ICON_LEFT + ICON_W + 12, 0.5, 0)
        label.Size = UDim2.fromOffset(90, 20)
        label.FontFace = FontKit.SemiBold
        label.TextSize = 14
        label.Text = "Collapse"
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.ZIndex = 4
        label.Active = false
        label.Parent = button
        table.insert(uiState.sidebarFade, label) -- zanika razem z napisami zakladek
        uiState.sidebarToggleGlyph = glyph
        local hovered = false
        local function paint()
            local color = hovered and COLORS.text or COLORS.muted
            glyph.TextColor3 = color
            label.TextColor3 = color
        end
        paint()
        onRepaint(function()
            button.BackgroundColor3 = COLORS.accent
            paint()
        end)
        button.MouseEnter:Connect(function()
            hovered = true
            paint()
            TweenService:Create(button, TWEEN_FAST, { BackgroundTransparency = 0.94 }):Play()
        end)
        button.MouseLeave:Connect(function()
            hovered = false
            paint()
            TweenService:Create(button, TWEEN_FAST, { BackgroundTransparency = 1 }):Play()
        end)
        button.Activated:Connect(function()
            if uiState.playUiSound then
                uiState.playUiSound("click")
            end
            uiState.setSidebarCollapsed(not uiState.sidebarCollapsed)
        end)
    end
        uiState.setSidebarCollapsed(uiState.sidebarCollapsed, true)
end
local mainPage = Instance.new("ScrollingFrame")
mainPage.Name = "MainPage"
mainPage.Position = UDim2.fromOffset(0, 0)
mainPage.Size = UDim2.new(1, 0, 1, -8)
mainPage.BackgroundTransparency = 1
mainPage.BorderSizePixel = 0
mainPage.ZIndex = 3
mainPage.ScrollingDirection = Enum.ScrollingDirection.Y
mainPage.CanvasSize = UDim2.new(0, 0, 0, 0)
mainPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
mainPage.ScrollBarThickness = 3
mainPage.ScrollBarImageColor3 = COLORS.accent
mainPage.ScrollBarImageTransparency = 0.3
mainPage.Parent = uiState.content
onRepaint(function()
    mainPage.ScrollBarImageColor3 = COLORS.accent
end)
local mainPageLayout = Instance.new("UIListLayout")
mainPageLayout.SortOrder = Enum.SortOrder.LayoutOrder
mainPageLayout.Padding = UDim.new(0, 4)
mainPageLayout.Parent = mainPage
local mainPagePadding = Instance.new("UIPadding")
mainPagePadding.PaddingTop = UDim.new(0, 8)
mainPagePadding.PaddingLeft = UDim.new(0, 12)
mainPagePadding.PaddingRight = UDim.new(0, 12) mainPagePadding.PaddingBottom = UDim.new(0, 8)
mainPagePadding.Parent = mainPage
local settingsPage = Instance.new("ScrollingFrame")
settingsPage.Name = "SettingsPage"
settingsPage.Position = UDim2.fromOffset(0, 0)
settingsPage.Size = UDim2.new(1, 0, 1, -8)
settingsPage.BackgroundTransparency = 1
settingsPage.BorderSizePixel = 0
settingsPage.Visible = false
settingsPage.ZIndex = 3
settingsPage.ScrollingDirection = Enum.ScrollingDirection.Y
settingsPage.CanvasSize = UDim2.new(0, 0, 0, 0)
settingsPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
settingsPage.ScrollBarThickness = 3
settingsPage.ScrollBarImageColor3 = COLORS.accent
settingsPage.ScrollBarImageTransparency = 0.3
settingsPage.Parent = uiState.content
onRepaint(function()
    settingsPage.ScrollBarImageColor3 = COLORS.accent
end)
local settingsPageLayout = Instance.new("UIListLayout")
settingsPageLayout.SortOrder = Enum.SortOrder.LayoutOrder
settingsPageLayout.Padding = UDim.new(0, 4)
settingsPageLayout.Parent = settingsPage
local settingsPagePadding = Instance.new("UIPadding")
settingsPagePadding.PaddingTop = UDim.new(0, 8)
settingsPagePadding.PaddingLeft = UDim.new(0, 12)
settingsPagePadding.PaddingRight = UDim.new(0, 12) settingsPagePadding.Parent = settingsPage
do
    local visualsPage = Instance.new("ScrollingFrame")
    visualsPage.Name = "VisualsPage"
    visualsPage.Position = UDim2.fromOffset(0, 0)
    visualsPage.Size = UDim2.new(1, 0, 1, -8)
    visualsPage.BackgroundTransparency = 1
    visualsPage.BorderSizePixel = 0
    visualsPage.Visible = false
    visualsPage.ZIndex = 3
    visualsPage.ScrollingDirection = Enum.ScrollingDirection.Y
    visualsPage.CanvasSize = UDim2.new(0, 0, 0, 0)
    visualsPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
    visualsPage.ScrollBarThickness = 3
    visualsPage.ScrollBarImageColor3 = COLORS.accent
    visualsPage.ScrollBarImageTransparency = 0.3
    visualsPage.Parent = uiState.content
    onRepaint(function()
        visualsPage.ScrollBarImageColor3 = COLORS.accent
    end)
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 4)
    layout.Parent = visualsPage
    local padding = Instance.new("UIPadding")
    padding.PaddingTop = UDim.new(0, 8)
    padding.PaddingLeft = UDim.new(0, 12)
    padding.PaddingRight = UDim.new(0, 12)     padding.PaddingBottom = UDim.new(0, 8)
    padding.Parent = visualsPage
    uiState.visualsPage = visualsPage
end
do
    local function makePage(name)
        local page = Instance.new("ScrollingFrame")
        page.Name = name
        page.Position = UDim2.fromOffset(0, 0)
        page.Size = UDim2.new(1, 0, 1, -8)
        page.BackgroundTransparency = 1
        page.BorderSizePixel = 0
        page.Visible = false
        page.ZIndex = 3
        page.ScrollingDirection = Enum.ScrollingDirection.Y
        page.CanvasSize = UDim2.new(0, 0, 0, 0)
        page.AutomaticCanvasSize = Enum.AutomaticSize.Y
        page.ScrollBarThickness = 3
        page.ScrollBarImageColor3 = COLORS.accent
        page.ScrollBarImageTransparency = 0.3
        page.Parent = uiState.content
        onRepaint(function()
            page.ScrollBarImageColor3 = COLORS.accent
        end)
        local layout = Instance.new("UIListLayout")
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Padding = UDim.new(0, 4)
        layout.Parent = page
        local padding = Instance.new("UIPadding")
        padding.PaddingTop = UDim.new(0, 8)
        padding.PaddingLeft = UDim.new(0, 12)
        padding.PaddingRight = UDim.new(0, 12)
        padding.PaddingBottom = UDim.new(0, 8)
        padding.Parent = page
        return page
    end
    uiState.homePage = makePage("HomePage")
    uiState.blacklistPage = makePage("BlacklistPage")
    uiState.gamePage = makePage("GamePage")
        uiState.homePage.Visible = true
    mainPage.Visible = false
end
local groups = {}
do
local function createGroup(name, order, initiallyOpen, parent)
    local container = Instance.new("Frame")
    container.Name = name .. "Group"
    container.LayoutOrder = order
    container.Size = UDim2.new(1, 0, 0, 0)
    container.AutomaticSize = Enum.AutomaticSize.Y
    container.BackgroundColor3 = COLORS.row
    container.BackgroundTransparency = 0     container.BorderSizePixel = 0
    container.ZIndex = 3
    container.Parent = parent or settingsPage
    addCorner(container, 6)
    addDepth(container)
        local containerPad = Instance.new("UIPadding")
    containerPad.PaddingTop = UDim.new(0, 4)
    containerPad.PaddingBottom = UDim.new(0, 4)
    containerPad.PaddingLeft = UDim.new(0, 4)
    containerPad.PaddingRight = UDim.new(0, 4)
    containerPad.Parent = container
    onRepaint(function()
        container.BackgroundColor3 = COLORS.row
    end)
    local containerLayout = Instance.new("UIListLayout")
    containerLayout.SortOrder = Enum.SortOrder.LayoutOrder
    containerLayout.Padding = UDim.new(0, 4)
    containerLayout.Parent = container
        local header = Instance.new("TextButton")
    header.Name = "GroupHeader"
    header.LayoutOrder = 0
    header.Size = UDim2.new(1, 0, 0, uiState.sz(30))
    header.BackgroundColor3 = COLORS.row
    header.BorderSizePixel = 0
    header.AutoButtonColor = false
    header.Text = ""
    header.ZIndex = 3
    header.Parent = container
    header.BackgroundTransparency = 1     addCorner(header, 6)
        header.MouseEnter:Connect(function()
        TweenService:Create(container, TWEEN_FAST, { BackgroundColor3 = COLORS.rowHover }):Play()
    end)
    header.MouseLeave:Connect(function()
        TweenService:Create(container, TWEEN_FAST, { BackgroundColor3 = COLORS.row }):Play()
    end)
    addPressEffect(header)
    local headerLabel = Instance.new("TextLabel")
    headerLabel.Size = UDim2.new(1, -40, 1, 0)
    headerLabel.Position = UDim2.fromOffset(16, 0)
    headerLabel.BackgroundTransparency = 1
    headerLabel.FontFace = FontKit.Bold
    headerLabel.TextSize = 13
    headerLabel.TextColor3 = COLORS.text
    headerLabel.TextXAlignment = Enum.TextXAlignment.Left
    headerLabel.Text = name
    headerLabel.ZIndex = 4
    headerLabel.Parent = header
        local accentBar = Instance.new("Frame")
    accentBar.Name = "Accent"
    accentBar.AnchorPoint = Vector2.new(0, 0.5)
    accentBar.Position = UDim2.new(0, 7, 0.5, 0)
    accentBar.Size = UDim2.fromOffset(3, 14)
    accentBar.BackgroundColor3 = COLORS.section
    accentBar.BorderSizePixel = 0
    accentBar.ZIndex = 4
    accentBar.Parent = header
    addCorner(accentBar, 2)
            local isOpen = initiallyOpen and true or false
    local ACCENT_SPRING = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    local function accentTargets(open)
        return {
            Size = open and UDim2.fromOffset(3, 20) or UDim2.fromOffset(3, 8),
            BackgroundColor3 = open and COLORS.section or COLORS.muted,
        }
    end
    local function setIndicator(open, instant)
        isOpen = open
        local labelPos = UDim2.fromOffset(open and 20 or 16, 0)
        if instant then
            for k, v in pairs(accentTargets(open)) do
                accentBar[k] = v
            end
            headerLabel.Position = labelPos
            return
        end
        TweenService:Create(accentBar, ACCENT_SPRING, accentTargets(open)):Play()
        TweenService:Create(headerLabel, TWEEN_FAST, { Position = labelPos }):Play()
    end
    setIndicator(isOpen, true)
        local content = Instance.new("Frame")
    content.Name = "GroupContent"
    content.LayoutOrder = 1
    content.Size = UDim2.new(1, 0, 0, 0)
    content.AutomaticSize = Enum.AutomaticSize.Y
    content.BackgroundTransparency = 1
    content.Visible = initiallyOpen and true or false
    content.ZIndex = 3
    content.Parent = container
    local contentLayout = Instance.new("UIListLayout")
    contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
    contentLayout.Padding = UDim.new(0, 4)
    contentLayout.Parent = content
        local contentPad = Instance.new("UIPadding")
    contentPad.PaddingLeft = UDim.new(0, 0)
    contentPad.PaddingRight = UDim.new(0, 0)
    contentPad.Parent = content
    onRepaint(function()
        header.BackgroundColor3 = COLORS.row
        headerLabel.TextColor3 = COLORS.text
        accentBar.BackgroundColor3 = isOpen and COLORS.section or COLORS.muted
    end)
            local function applyPad(open)
        local pad = UDim.new(0, open and 4 or 0)
        containerPad.PaddingTop = pad
        containerPad.PaddingBottom = pad
        containerPad.PaddingLeft = pad
        containerPad.PaddingRight = pad
    end
    applyPad(content.Visible)
    header.Activated:Connect(function()
        content.Visible = not content.Visible
        setIndicator(content.Visible)
        applyPad(content.Visible)
    end)
    return content
end
uiState.createGroup = createGroup
groups.blacklist = uiState.blacklistPage groups.config = createGroup("Configuration", 0, false)
groups.theme = createGroup("Theme", 1, false)
uiState.visualsGroups = {}
uiState.visualsGroups.players =
    createGroup("Players", 1, true, uiState.visualsPage)
uiState.visualsGroups.game =
    createGroup("Game", 2, true, uiState.visualsPage)
uiState.gameGroups = {}
uiState.gameGroups.maze = createGroup("Maze", 1, true, uiState.gamePage)
uiState.gameGroups.noMansLand = createGroup("No Man's Land", 2, true, uiState.gamePage)
uiState.gameGroups.thePit = createGroup("The Pit", 3, true, uiState.gamePage)
uiState.gameGroups.splitSecond = createGroup("Split Second", 4, true, uiState.gamePage)
uiState.combatGroups = {}
uiState.combatGroups.main = uiState.homePage
uiState.combatGroups.pvp = mainPage
groups.colors = createGroup("Highlight Colors", 2, false)
groups.hlConfig = createGroup("Highlight Configuration", 3, false)
function uiState.buildThemePicker(parent)
    local row = Instance.new("Frame")
    row.Name = "ThemeRow"
    row.LayoutOrder = 1
    local columns = 6
    local rowCount = math.ceil(#uiState.themeOrder / columns)
    row.Size = UDim2.new(1, 0, 0, 36 + rowCount * 38)
    row.BackgroundColor3 = COLORS.row
    row.BorderSizePixel = 0
    row.ZIndex = 3
    row.Parent = parent
    addCorner(row, 6)
    addDepth(row)
    addStroke(row, 0.3)
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(0.5, -10, 0, 22)
    title.Position = UDim2.fromOffset(12, 6)
    title.BackgroundTransparency = 1
    title.FontFace = FontKit.Medium
    title.TextSize = 15
    title.TextColor3 = COLORS.text
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Text = "UI theme"
    title.ZIndex = 4
    title.Parent = row
    local current = Instance.new("TextLabel")
    current.AnchorPoint = Vector2.new(1, 0)
    current.Size = UDim2.new(0.5, -10, 0, 22)
    current.Position = UDim2.new(1, -12, 0, 6)
    current.BackgroundTransparency = 1
    current.FontFace = FontKit.SemiBold
    current.TextSize = 14
    current.TextColor3 = COLORS.muted
    current.TextXAlignment = Enum.TextXAlignment.Right
    current.Text = uiState.themeName
    current.ZIndex = 4
    current.Parent = row
    local swatches = {}
    local function refresh()
        current.Text = uiState.themeName
        for name, swatch in pairs(swatches) do
            local ring = swatch:FindFirstChildOfClass("UIStroke")
            if ring then
                ring.Color = COLORS.text
                ring.Transparency = (name == uiState.themeName) and 0 or 1
            end
        end
    end
    for index, name in ipairs(uiState.themeOrder) do
        local swatch = Instance.new("TextButton")
        swatch.Name = "Theme_" .. name
        swatch.AutoButtonColor = false
        swatch.Text = ""
        local col = (index - 1) % columns
        local line = math.floor((index - 1) / columns)
        swatch.Size = UDim2.fromOffset(28, 28)
        swatch.Position = UDim2.fromOffset(12 + col * 42, 34 + line * 38)
        swatch.BackgroundColor3 = uiState.themes[name].accent
        swatch.BorderSizePixel = 0
        swatch.ZIndex = 4
        swatch:SetAttribute("NoTheme", true)         swatch.Parent = row
        addCorner(swatch, 14, true)
        addPressEffect(swatch)
        local ring = Instance.new("UIStroke")
        ring.Thickness = 2
        ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        ring.Transparency = 1
        ring.Parent = swatch
        local palette = uiState.themes[name]
        if palette.toggle ~= palette.accent then
            swatch.BackgroundColor3 = Color3.new(1, 1, 1)
            local stripes = Instance.new("UIGradient")
            stripes.Rotation = 45
            stripes.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0.00, palette.accent),
                ColorSequenceKeypoint.new(0.36, palette.accent),
                ColorSequenceKeypoint.new(0.37, palette.toggle),
                ColorSequenceKeypoint.new(0.63, palette.toggle),
                ColorSequenceKeypoint.new(0.64, palette.slider),
                ColorSequenceKeypoint.new(1.00, palette.slider),
            })
            stripes.Parent = swatch
        end
        swatch.Activated:Connect(function()
            if uiState.closeRgbPicker then
                uiState.closeRgbPicker()
            end
            uiState.applyTheme(name)
            saveBlacklist()
        end)
        swatches[name] = swatch
    end
    onRepaint(function()
        row.BackgroundColor3 = COLORS.row
        title.TextColor3 = COLORS.text
        current.TextColor3 = COLORS.muted
        refresh()
    end)
    refresh()
end
do
    local Stats = game:GetService("Stats")

    ----------------------------------------------------------------
    -- SEKCJE: maly naglowek (kropka + NAPIS + linia) dla list toggli
    -- uzycie: uiState.makeSection(parent, "Nazwa", LayoutOrder)
    ----------------------------------------------------------------
    function uiState.makeSection(parent, text, order)
        local holder = Instance.new("Frame")
        holder.Name = "Section_" .. text
        holder.LayoutOrder = order
        holder.Size = UDim2.new(1, 0, 0, 24)
        holder.BackgroundTransparency = 1
        holder.BorderSizePixel = 0
        holder.ZIndex = 3
        holder.Parent = parent

        local dot = Instance.new("Frame")
        dot.AnchorPoint = Vector2.new(0, 0.5)
        dot.Position = UDim2.new(0, 4, 0.5, 2)
        dot.Size = UDim2.fromOffset(3, 10)
        dot.BorderSizePixel = 0
        dot.ZIndex = 4
        dot.Parent = holder
        addCorner(dot, 2)

        local upper = string.upper(text)
        local textW = FontKit.measure(upper, 11, FontKit.Bold, Vector2.new(300, 20)).X

        local label = Instance.new("TextLabel")
        label.AnchorPoint = Vector2.new(0, 0.5)
        label.Position = UDim2.new(0, 14, 0.5, 2)
        label.Size = UDim2.fromOffset(textW + 4, 16)
        label.BackgroundTransparency = 1
        label.FontFace = FontKit.Bold
        label.TextSize = 12
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Text = upper
        label.ZIndex = 4
        label.Parent = holder

        local line = Instance.new("Frame")
        line.AnchorPoint = Vector2.new(0, 0.5)
        line.Position = UDim2.new(0, 14 + textW + 12, 0.5, 2)
        line.Size = UDim2.new(1, -(14 + textW + 12 + 4), 0, 1)
        line.BorderSizePixel = 0
        line.ZIndex = 4
        line.Parent = holder

        local function repaint()
            dot.BackgroundColor3 = COLORS.accent
            label.TextColor3 = COLORS.muted
            line.BackgroundColor3 = COLORS.border
        end
        repaint()
        onRepaint(repaint)
        return holder
    end

    -- sekcje na stronie Main (LayoutOrder toggli: 11-12, 21-23)
    uiState.makeSection(uiState.homePage, "Automation", 10)
    uiState.makeSection(uiState.homePage, "Protection", 20)

end
uiState.buildThemePicker(groups.theme)
end
-- Split Second zyje teraz w zakladce Events (grupa "Split Second")
local splitPage = uiState.gameGroups.splitSecond
local function repaintTabs()
    local tabTween = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    for index, pair in ipairs({
        { uiState.homeTab, "Home" },
        { mainTab, "Combat" },
        { uiState.visualsTab, "Visuals" },
        { gameTab, "Events" },
        { uiState.blacklistTab, "Blacklist" },
        { settingsTab, "Settings" },
    }) do
        local button, tabName = pair[1], pair[2]
        local isActive = activeTab == tabName
        TweenService:Create(button, tabTween, {
            BackgroundColor3 = COLORS.accent,
            BackgroundTransparency = 1,             TextColor3 = isActive and uiState.tabActiveText or COLORS.muted,
        }):Play()
        if isActive and uiState.movePill then
            uiState.movePill(index - 1)         end
    end
end
onRepaint(repaintTabs)
uiState.tabSlide = {
    offset = 0.12,       time = 0.30,         stagger = 0.01,     maxDelay = 0.3,      tweens = {},
    moved = {},          clipped = {},        runId = 0,
}
function uiState.slideWrap(child)
    local parent = child.Parent
    if parent and parent.Name == "SlideHolder" then
        return child
    end
    local holder = Instance.new("Frame")
    holder.Name = "SlideHolder"
    holder.BackgroundTransparency = 1
    holder.BorderSizePixel = 0
    holder.Active = false
    holder.LayoutOrder = child.LayoutOrder
    holder.Size = UDim2.new(child.Size.X.Scale, child.Size.X.Offset, 0, 0)
    holder.AutomaticSize = Enum.AutomaticSize.Y
    holder.ZIndex = child.ZIndex
    holder.Visible = child.Visible
    holder.Parent = parent
    child.Position = UDim2.fromOffset(0, 0)
    child.Parent = holder
        child:GetPropertyChangedSignal("Visible"):Connect(function()
        holder.Visible = child.Visible
    end)
    return child
end
function uiState.resetTabSlide()
    local slide = uiState.tabSlide
    slide.runId += 1
    for _, tween in ipairs(slide.tweens) do
        tween:Cancel()
    end
    table.clear(slide.tweens)
    for element in pairs(slide.moved) do
        if element.Parent then
            element.Position = UDim2.fromOffset(0, 0)
        end
    end
    table.clear(slide.moved)
    for container in pairs(slide.clipped) do
        if container.Parent then
            container.ClipsDescendants = false
        end
    end
    table.clear(slide.clipped)
end
function uiState.collectSlideItems(page)
    local holders = {}
    for _, child in ipairs(page:GetChildren()) do
        if child:IsA("GuiObject") then
                        local element = child.Name == "SlideHolder"
                and child:FindFirstChildWhichIsA("GuiObject")
                or uiState.slideWrap(child)
            if element then
                table.insert(holders, element)
            end
        end
    end
    table.sort(holders, function(a, b)
        return a.Parent.LayoutOrder < b.Parent.LayoutOrder
    end)
    local items = {}
    for _, element in ipairs(holders) do
        if element.Visible then
            local content = element:FindFirstChild("GroupContent")
                        local header = content and element:FindFirstChild("GroupHeader", true)
            if content and header and content.Visible then
                                uiState.slideWrap(header)
                table.insert(items, { element = header, clip = element })
                local rows = {}
                for _, child in ipairs(content:GetChildren()) do
                    if child:IsA("GuiObject") then
                        local row = child.Name == "SlideHolder"
                            and child:FindFirstChildWhichIsA("GuiObject")
                            or uiState.slideWrap(child)
                        if row then
                            table.insert(rows, row)
                        end
                    end
                end
                table.sort(rows, function(a, b)
                    return a.Parent.LayoutOrder < b.Parent.LayoutOrder
                end)
                for _, row in ipairs(rows) do
                    if row.Visible then
                        table.insert(items, { element = row, clip = element })
                    end
                end
            else
                table.insert(items, { element = element })
            end
        end
    end
    return items
end
uiState.tabAnimStyle = "fade"
do
    local FADE_TIME = 0.45
    local overlay, overlayTween
    function uiState.fadeTabPage(page)
        uiState.resetTabSlide()
        if page:IsA("ScrollingFrame") then
            page.CanvasPosition = Vector2.new(0, 0)
        end
        if not overlay or not overlay.Parent then
            overlay = Instance.new("Frame")
            overlay.Name = "TabFade"
            overlay.Size = UDim2.fromScale(1, 1)
            overlay.BorderSizePixel = 0
            overlay.Active = false
            overlay.ZIndex = 100
            overlay.Parent = uiState.content
            addCorner(overlay, 10)
        end
        if overlayTween then
            overlayTween:Cancel()
        end
        overlay.BackgroundColor3 = COLORS.panel
        overlay.BackgroundTransparency = 0
        overlay.Visible = true
        overlayTween = TweenService:Create(
            overlay,
            TweenInfo.new(FADE_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
            { BackgroundTransparency = 1 }
        )
        local thisTween = overlayTween
        thisTween.Completed:Connect(function(state)
            if state == Enum.PlaybackState.Completed and overlayTween == thisTween then
                overlay.Visible = false
            end
        end)
        thisTween:Play()
    end
end
function uiState.animateTabPage(page)
    if uiState.tabAnimStyle == "fade" then
        uiState.fadeTabPage(page)
        return
    end
    local slide = uiState.tabSlide
    uiState.resetTabSlide()
    if page:IsA("ScrollingFrame") then
                page.CanvasPosition = Vector2.new(0, 0)
    else
                page.ClipsDescendants = true
    end
    local items = uiState.collectSlideItems(page)
    local runId = slide.runId
    local lastDelay = 0
    for index, item in ipairs(items) do
        local element = item.element
        local delay = math.min((index - 1) * slide.stagger, slide.maxDelay)
        lastDelay = math.max(lastDelay, delay)
        slide.moved[element] = true
                element.Position = UDim2.new(slide.offset, 0, 0, 0)
        if item.clip then
            item.clip.ClipsDescendants = true
            slide.clipped[item.clip] = true
        end
        local tween = TweenService:Create(
            element,
            TweenInfo.new(
                slide.time,
                Enum.EasingStyle.Quint,
                Enum.EasingDirection.Out,
                0,
                false,
                delay
            ),
            { Position = UDim2.fromOffset(0, 0) }
        )
        table.insert(slide.tweens, tween)
        tween.Completed:Connect(function(state)
            if state == Enum.PlaybackState.Completed then
                slide.moved[element] = nil
            end
        end)
        tween:Play()
    end
        task.delay(lastDelay + slide.time + 0.1, function()
        if slide.runId ~= runId then
            return
        end
        for container in pairs(slide.clipped) do
            if container.Parent then
                container.ClipsDescendants = false
            end
        end
        table.clear(slide.clipped)
    end)
end
local function setTab(name, force)
        local changed = force or name ~= activeTab
    local tabSwitched = name ~= activeTab
    activeTab = name
            if tabSwitched and uiState.closeHlWindow then
        uiState.closeHlWindow()
    end
    if tabSwitched and uiState.closeAimWindow then
        uiState.closeAimWindow()
    end
    if tabSwitched and uiState.closeSimonWindow then
        uiState.closeSimonWindow()
    end
    if tabSwitched and uiState.closeChangePovWindow then
        uiState.closeChangePovWindow()
    end
    if tabSwitched and uiState.closeLeaderboardWindow then
        uiState.closeLeaderboardWindow()
    end
        if changed and uiState.closeDropdown then
        uiState.closeDropdown()
    end
    uiState.homePage.Visible = name == "Home"
    mainPage.Visible = name == "Combat"
    uiState.blacklistPage.Visible = name == "Blacklist"
    uiState.visualsPage.Visible = name == "Visuals"
    uiState.gamePage.Visible = name == "Events"
    settingsPage.Visible = name == "Settings"
    repaintTabs()
            if changed then
        local pages = {
            Home = uiState.homePage,
            Blacklist = uiState.blacklistPage,
            Combat = mainPage,
            Visuals = uiState.visualsPage,
            Events = uiState.gamePage,
            Settings = settingsPage,
        }
        local page = pages[name]
        if page then
            uiState.animateTabPage(page)
        end
    end
end
uiState.homeTab.Activated:Connect(function()
    setTab("Home")
end)
uiState.blacklistTab.Activated:Connect(function()
    setTab("Blacklist")
end)
mainTab.Activated:Connect(function()
    setTab("Combat")
end)
uiState.visualsTab.Activated:Connect(function()
    setTab("Visuals")
end)
gameTab.Activated:Connect(function()
    setTab("Events")
end)
settingsTab.Activated:Connect(function()
    setTab("Settings")
end)
do
    local compact = false
                local ICON_DANGER = Color3.fromRGB(255, 125, 135)
    local function makeIconButton(name, xOffset)
        local button = Instance.new("TextButton")
        button.Name = name
        button.AnchorPoint = Vector2.new(0.5, 0.5)
        button.Position = UDim2.new(1, xOffset, 0.5, 0)
        button.Size = UDim2.fromOffset(24, 24)
        button.BackgroundColor3 = COLORS.rowHover
        button.BackgroundTransparency = 1
        button.BorderSizePixel = 0
        button.AutoButtonColor = false
        button.Text = ""
        button.ZIndex = 5
        button.Parent = titleBar
        addCorner(button, 12, true)         addPressEffect(button)
        onRepaint(function()
            button.BackgroundColor3 = COLORS.rowHover
        end)
        return button
    end
    local function makeBar(parent, width, height, rotation)
        local bar = Instance.new("Frame")
        bar.AnchorPoint = Vector2.new(0.5, 0.5)
        bar.Position = UDim2.fromScale(0.5, 0.5)
        bar.Size = UDim2.fromOffset(width, height)
        bar.Rotation = rotation
        bar.BackgroundColor3 = COLORS.muted
        bar.BorderSizePixel = 0
        bar.Active = false
        bar.ZIndex = 6
        bar.Parent = parent
        bar:SetAttribute("NoTheme", true)
        addCorner(bar, 2)
        return bar
    end
            local function makeHolder(button)
        local holder = Instance.new("Frame")
        holder.AnchorPoint = Vector2.new(0.5, 0.5)
        holder.Position = UDim2.fromScale(0.5, 0.5)
        holder.Size = UDim2.fromScale(1, 1)
        holder.BackgroundTransparency = 1
        holder.BorderSizePixel = 0
        holder.Active = false
        holder.ZIndex = 6
        holder.Parent = button
        local scale = Instance.new("UIScale")
        scale.Parent = holder
        return holder, scale
    end
    local ICON_SPIN = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
            uiState.titleHoverResets = uiState.titleHoverResets or {}
            local function bindHover(button, bars, holder, scale, hoverColor, hoverRotation)
        local hovered = false
        local activeTweens = {}
        local function play(instance, info, goal)
            local tween = TweenService:Create(instance, info, goal)
            table.insert(activeTweens, tween)
            tween.Completed:Connect(function()
                local index = table.find(activeTweens, tween)
                if index then
                    table.remove(activeTweens, index)
                end
            end)
            tween:Play()
        end
        local function paint(instant)
            local color = hovered and (hoverColor or COLORS.text) or COLORS.muted
            for _, bar in ipairs(bars) do
                if instant then
                    bar.BackgroundColor3 = color
                else
                    play(bar, TWEEN_FAST, { BackgroundColor3 = color })
                end
            end
        end
        button.MouseEnter:Connect(function()
            hovered = true
            paint(false)
            play(button, TWEEN_FAST, { BackgroundTransparency = 0.35 })
            play(scale, ICON_SPIN, { Scale = 1.18 })
            if hoverRotation then
                play(holder, ICON_SPIN, { Rotation = hoverRotation })
            end
        end)
        button.MouseLeave:Connect(function()
            hovered = false
            paint(false)
            play(button, TWEEN_FAST, { BackgroundTransparency = 1 })
            play(scale, ICON_SPIN, { Scale = 1 })
            if hoverRotation then
                play(holder, ICON_SPIN, { Rotation = 0 })
            end
        end)
        -- Gdy panel sie chowa, MouseLeave sie nie wywola, wiec hover resetujemy recznie
        -- (natychmiast, bez tweenow), zanim animacja ukrywania zapamieta stan hovera.
        table.insert(uiState.titleHoverResets, function()
            hovered = false
            for _, tween in ipairs(activeTweens) do
                tween:Cancel()
            end
            table.clear(activeTweens)
            paint(true)
            button.BackgroundTransparency = 1
            scale.Scale = 1
            if hoverRotation then
                holder.Rotation = 0
            end
        end)
        onRepaint(function()
            paint(true)
        end)
    end
            local chevron = makeIconButton("CompactButton", -50)
    local minHolder, minScale = makeHolder(chevron)
    local minBar = makeBar(minHolder, 12, 3, 0)
    local plusH = makeBar(minHolder, 12, 3, 0)
    local plusV = makeBar(minHolder, 12, 3, 90)
    plusH.Visible = false
    plusV.Visible = false
    bindHover(chevron, { minBar, plusH, plusV }, minHolder, minScale)
        function uiState.titleDotCompact(state)
        local compact = state and true or false
        minBar.Visible = not compact
        plusH.Visible = compact
        plusV.Visible = compact
        TweenService:Create(minHolder, ICON_SPIN, { Rotation = compact and 180 or 0 }):Play()
    end
                local closeButton = makeIconButton("CloseButton", -22)
    local closeHolder, closeScale = makeHolder(closeButton)
    local closeA = makeBar(closeHolder, 15, 3, 45)
    local closeB = makeBar(closeHolder, 15, 3, -45)
    bindHover(closeButton, { closeA, closeB }, closeHolder, closeScale, ICON_DANGER, 90)
    closeButton.Activated:Connect(function()
        if uiState.unloadRequest then
            uiState.unloadRequest()
        end
    end)
                            local COMPACT_TWEEN = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local compactRun = 0
    local function setCompact(state)
        local newState = state and true or false
        if newState == compact then
            return
        end
        compact = newState
        uiState.uiCompact = compact
        compactRun += 1
        local run = compactRun
        uiState.titleDotCompact(compact)
        local target = UDim2.fromOffset(uiState.frameWidth(), compact and 36 or uiState.panelH)
        if compact then
                        if uiState.closeDropdown then
                uiState.closeDropdown()
            end
            if uiState.closeHlWindow then
                uiState.closeHlWindow()
            end
            if uiState.closeAimWindow then
                uiState.closeAimWindow()
            end
            if uiState.closeSimonWindow then
                uiState.closeSimonWindow()
            end
            if uiState.closeChangePovWindow then
                uiState.closeChangePovWindow()
            end
            if uiState.closeLeaderboardWindow then
                uiState.closeLeaderboardWindow()
            end
            local listFrame = uiState.content:FindFirstChild("PlayerList")
            if listFrame then
                listFrame.Visible = false
            end
        else
            tabsRow.Visible = true
            divider.Visible = true
            uiState.statsBar.Visible = true
            setTab(activeTab, true)
        end
        if compact then
            uiState.statsBar.Visible = false
        end
        frame.ClipsDescendants = true
        local tween = TweenService:Create(frame, COMPACT_TWEEN, { Size = target })
        tween.Completed:Connect(function()
                        if run ~= compactRun then
                return
            end
            frame.ClipsDescendants = false
            if compact then
                tabsRow.Visible = false
                divider.Visible = false
                uiState.homePage.Visible = false
                mainPage.Visible = false
                uiState.blacklistPage.Visible = false
                uiState.visualsPage.Visible = false
                settingsPage.Visible = false
            end
        end)
        tween:Play()
    end
    function uiState.setCompact(state)
        setCompact(state)
    end
    chevron.Activated:Connect(function()
        -- to samo co klawisz Show / Hide UI (animowane ukrycie calego panelu)
        if uiState.toggleUi then
            uiState.toggleUi()
        end
    end)
    end
do
    local dragging = false
    local dragStart, startPos
    titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    uiState.panelX = frame.Position.X.Offset
                    uiState.panelY = frame.Position.Y.Offset
                    saveBlacklist()
                end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging
            and (input.UserInputType == Enum.UserInputType.MouseMovement
                or input.UserInputType == Enum.UserInputType.Touch)
        then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
end
-- Wspolny budowniczy suwakow: panel glowny i okna ustawien korzystaja z tego samego kodu.
function uiState.buildSliderRow(opts)
    local min, max, step = opts.min, opts.max, opts.step
    local get, set = opts.get, opts.set
    local format = opts.format or tostring
    local onChange = opts.onChange
    local labelWidth = opts.labelWidth or 112
    local trackX = labelWidth + 14
    local row = Instance.new("Frame")
    row.Name = (opts.name or tostring(opts.text):gsub("%s", "")) .. "Row"
    row.LayoutOrder = opts.order or 0
    row.Size = UDim2.new(1, 0, 0, uiState.sz(30))
    row.BackgroundColor3 = COLORS.row
    row.BorderSizePixel = 0
    row.ZIndex = 3
    row.Parent = opts.parent
    addCorner(row, 6)
    addHover(row)
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(0, labelWidth, 1, 0)
    label.Position = UDim2.fromOffset(10, 0)
    label.BackgroundTransparency = 1
    label.FontFace = FontKit.Medium
    label.TextSize = 12
    label.TextColor3 = COLORS.text
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Text = opts.text
    label.ZIndex = 4
    label.Parent = row
    local track = Instance.new("Frame")
    track.Name = "Track"
    track.AnchorPoint = Vector2.new(0, 0.5)
    track.Position = UDim2.new(0, trackX, 0.5, 0)
    track.Size = UDim2.new(1, -(trackX + 56), 0, 5)
    track.BackgroundColor3 = COLORS.panel
    track.BorderSizePixel = 0
    track.ZIndex = 4
    track.Parent = row
    addCorner(track, 3)
    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.Size = UDim2.fromScale(0, 1)
    fill.BackgroundColor3 = COLORS.slider
    fill.BorderSizePixel = 0
    fill.ZIndex = 5
    fill.Parent = track
    addCorner(fill, 3)
    local knob = Instance.new("Frame")
    knob.Name = "Knob"
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.fromScale(0, 0.5)
    knob.Size = UDim2.fromOffset(9, 13)
    knob.BackgroundColor3 = COLORS.text
    knob.BorderSizePixel = 0
    knob.ZIndex = 6
    knob.Parent = track
    addCorner(knob, 3)
    local valueLabel = Instance.new("TextLabel")
    valueLabel.Name = "Value"
    valueLabel.AnchorPoint = Vector2.new(1, 0.5)
    valueLabel.Position = UDim2.new(1, -8, 0.5, 0)
    valueLabel.Size = UDim2.fromOffset(42, 20)
    valueLabel.BackgroundTransparency = 1
    valueLabel.FontFace = FontKit.SemiBold
    valueLabel.TextSize = 12
    valueLabel.TextColor3 = COLORS.text
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    valueLabel.ZIndex = 4
    valueLabel.Parent = row
    onRepaint(function()
        row.BackgroundColor3 = COLORS.row
        label.TextColor3 = COLORS.text
        valueLabel.TextColor3 = COLORS.text
        track.BackgroundColor3 = COLORS.panel
        fill.BackgroundColor3 = COLORS.slider
        knob.BackgroundColor3 = COLORS.text
    end)
    local function show()
        local rel = (get() - min) / (max - min)
        fill.Size = UDim2.new(rel, 0, 1, 0)
        knob.Position = UDim2.new(rel, 0, 0.5, 0)
        valueLabel.Text = format(get())
    end
    local function apply(value, final)
        value = math.clamp(math.floor(value / step + 0.5) * step, min, max)
        value = math.floor(value * 1000 + 0.5) / 1000
        set(value)
        show()
        if onChange then
            onChange(value, final)
        end
    end
    show()
    local hit = Instance.new("Frame")
    hit.Name = "Hit"
    hit.Position = UDim2.new(0, trackX - 4, 0, 0)
    hit.Size = UDim2.new(1, -(trackX + 54), 1, 0)
    hit.BackgroundTransparency = 1
    hit.BorderSizePixel = 0
    hit.Active = true
    hit.ZIndex = 8
    hit.Parent = row
    local KNOB_IDLE = UDim2.fromOffset(10, 14)
    local KNOB_HELD = UDim2.fromOffset(14, 20)
    local dragging, dragInput, moveConn, endConn = false, nil, nil, nil
    local function fromInput(x)
        local rel = (x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
        apply(min + math.clamp(rel, 0, 1) * (max - min), false)
    end
    local function stopDrag()
        if not dragging then
            return
        end
        dragging = false
        dragInput = nil
        if moveConn then
            moveConn:Disconnect()
            moveConn = nil
        end
        if endConn then
            endConn:Disconnect()
            endConn = nil
        end
        TweenService:Create(knob, TWEEN_FAST, { Size = KNOB_IDLE }):Play()
        if onChange then
            onChange(get(), true)
        end
        saveBlacklist()
    end
    hit.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1
            and input.UserInputType ~= Enum.UserInputType.Touch
        then
            return
        end
        fromInput(input.Position.X)
        if dragging then
            return
        end
        dragging = true
        dragInput = input
        TweenService:Create(knob, TWEEN_FAST, { Size = KNOB_HELD }):Play()
        moveConn = UserInputService.InputChanged:Connect(function(changed)
            if not dragging then
                return
            end
            if dragInput.UserInputType == Enum.UserInputType.MouseButton1
                and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
            then
                stopDrag()
                return
            end
            if changed.UserInputType == Enum.UserInputType.MouseMovement
                or changed == dragInput
            then
                fromInput(changed.Position.X)
            end
        end)
        endConn = UserInputService.InputEnded:Connect(function(ended)
            if ended == dragInput
                or (dragInput.UserInputType == Enum.UserInputType.MouseButton1
                    and ended.UserInputType == Enum.UserInputType.MouseButton1)
            then
                stopDrag()
            end
        end)
    end)
    return { row = row, show = show, apply = apply }
end
-- Jedna wspolna fabryka suwakow (zastepuje dwie rozne lokalne funkcje makeSlider).
-- Argumenty: order, text, min, max, step, get, set, format, onChange, tip, parent, labelWidth
-- Zwraca: row, show. Domyslny parent = Highlight Configuration.
uiState.sliderSyncers = {}
function uiState.makeSlider(order, text, min, max, step, get, set, format, onChange, tip, parent, labelWidth)
    local slider = uiState.buildSliderRow({
        order = order, text = text, min = min, max = max, step = step,
        get = get, set = set, format = format, onChange = onChange,
        tip = tip, parent = parent or groups.hlConfig, labelWidth = labelWidth,
    })
    table.insert(uiState.sliderSyncers, slider.show)
    return slider.row, slider.show
end

uiState.toggleDependents = uiState.toggleDependents or {}
-- Opcje podrzedne chowaja sie razem z przelacznikiem nadrzednym.
-- Wpis: GuiObject (widoczny gdy wlaczone) albo { GuiObject, "off" } (widoczny gdy wylaczone).
local function applyToggleDependents(button, on)
    local rows = uiState.toggleDependents[button]
    if not rows then
        return
    end
    for _, entry in ipairs(rows) do
        local row, mode = entry, "on"
        if type(entry) == "table" then
            row, mode = entry[1], entry[2] or "on"
        end
        if row then
            row.Visible = (mode == "off") and not on or on
        end
    end
end
function uiState.bindDependent(button, rows)
    if not button then
        return
    end
    uiState.toggleDependents[button] = rows
    applyToggleDependents(button, button:GetAttribute("ToggleOn") == true)
end
local function createToggle(name, order, initialState, parent, description, compact)
        local trackW, trackH = compact and 28 or 34, compact and 14 or 18
    local knobS, knobPad = compact and 10 or 12, compact and 2 or 3
    local knobOnPos = UDim2.new(1, -(knobS + knobPad), 0.5, 0)
    local knobOffPos = UDim2.new(0, knobPad, 0.5, 0)
    local button = Instance.new("TextButton")
    button.Name = name .. "Toggle"
    button:SetAttribute("UiToggle", true)     button.LayoutOrder = order
    button.Size = UDim2.new(1, 0, 0, uiState.sz(compact and 24 or 30))
    button.BackgroundColor3 = COLORS.row
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Text = ""
    button.ZIndex = 3
    button.Parent = parent or mainPage
    addCorner(button, 6)
    addDepth(button)
    addHover(button)
    addPressEffect(button)
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, compact and -44 or -60, 1, 0)
    label.Position = UDim2.fromOffset(compact and 9 or 12, 0)
    label.BackgroundTransparency = 1
    label.Text = name
    label.FontFace = FontKit.Medium
    label.TextSize = compact and 11 or 13
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.ZIndex = 4
    label.Parent = button
        local checkbox = Instance.new("Frame")
    checkbox.Name = "Checkbox"
    checkbox.AnchorPoint = Vector2.new(1, 0.5)
    checkbox.Position = UDim2.new(1, compact and -7 or -9, 0.5, 0)
    checkbox.Size = UDim2.fromOffset(trackW, trackH)
    checkbox.BackgroundColor3 = COLORS.switchOff
    checkbox.BorderSizePixel = 0
    checkbox.ZIndex = 4
    checkbox.Parent = button
    addCorner(checkbox, math.floor(trackH / 2), true)
    local checkboxStroke = Instance.new("UIStroke")
    checkboxStroke.Color = COLORS.border
    checkboxStroke.Thickness = 1
    checkboxStroke.Transparency = 0.5
    checkboxStroke.Parent = checkbox
    local checkMark = Instance.new("Frame")     checkMark.Name = "Knob"
    checkMark.AnchorPoint = Vector2.new(0, 0.5)
    checkMark.Position = knobOffPos
    checkMark.Size = UDim2.fromOffset(knobS, knobS)
    checkMark.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    checkMark.BorderSizePixel = 0
    checkMark.ZIndex = 5
    checkMark.Parent = checkbox
    addCorner(checkMark, math.floor(knobS / 2), true)
    local toggleState = initialState and true or false
                    button.Activated:Connect(function()
        local before = toggleState
        task.defer(function()
            if toggleState ~= before then
                uiState.playUiSound(toggleState and "on" or "off")
            else
                uiState.playUiSound("click")
            end
        end)
    end)
    local function update(state, instant)
        toggleState = state and true or false
        button:SetAttribute("ToggleOn", toggleState)
        applyToggleDependents(button, toggleState)
        local knobPos = state and knobOnPos or knobOffPos
        local trackColor = state and COLORS.toggle or COLORS.switchOff
        if instant then
            checkbox.BackgroundColor3 = trackColor
            checkMark.Position = knobPos
            label.TextColor3 = state and COLORS.text or COLORS.muted
            return
        end
        local slide = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
        TweenService:Create(checkbox, TWEEN_FAST, { BackgroundColor3 = trackColor }):Play()
        TweenService:Create(checkMark, slide, { Position = knobPos }):Play()
        label.TextColor3 = state and COLORS.text or COLORS.muted
    end
    onRepaint(function()
        button.BackgroundColor3 = COLORS.row
        checkbox.BackgroundColor3 = toggleState and COLORS.toggle or COLORS.switchOff
        checkboxStroke.Color = COLORS.border
        checkMark.Position = toggleState and knobOnPos or knobOffPos
        label.TextColor3 = toggleState and COLORS.text or COLORS.muted
    end)
    update(initialState, true)
    return button, update
end
function uiState.setToggleLabel(button, text)
    local label = button and button:FindFirstChildOfClass("TextLabel")
    if label then
        label.Text = text
    end
end
uiState.keyBoxes = {}
do
    local KEY_SHORT = {
        LeftShift = "LShift", RightShift = "RShift",
        LeftControl = "LCtrl", RightControl = "RCtrl",
        LeftAlt = "LAlt", RightAlt = "RAlt",
        Backquote = "`", Return = "Enter", Backspace = "Bksp",
        Escape = "Esc", Delete = "Del", Insert = "Ins",
        PageUp = "PgUp", PageDown = "PgDn", CapsLock = "Caps",
        Minus = "-", Equals = "=", LeftBracket = "[", RightBracket = "]",
        BackSlash = "\\", Semicolon = ";", Quote = "'",
        Comma = ",", Period = ".", Slash = "/",
        Zero = "0", One = "1", Two = "2", Three = "3", Four = "4",
        Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9",
    }
        function uiState.keyLabel(bind)
        if not bind then
            return "None"
        end
        local name = bind.Name
        if name == "MouseButton2" then
            return "RMB"
        elseif name == "MouseButton3" then
            return "MMB"
        end
        return KEY_SHORT[name] or name
    end
    function uiState.refreshKeyBoxes()
        local TextService = game:GetService("TextService")
        for field, box in pairs(uiState.keyBoxes) do
            local capturing = uiState.capturing == field
            local armed = uiState.keyBoxArmed == field
            local text = capturing and "..."
                or (armed and "sure?" or uiState.keyLabel(uiState[field]))
            local width = FontKit.measure(
                text, 10, box.FontFace, Vector2.new(200, 20)
            ).X
            box.Text = text
            box.Size = UDim2.fromOffset(math.max(20, width + 11), 18)
            box.TextColor3 = capturing and COLORS.accent
                or (armed and Color3.fromRGB(255, 205, 90) or COLORS.muted)
        end
    end
    function uiState.attachKeyBox(toggleButton, field, title)
        local box = Instance.new("TextButton")
        box.Name = "KeyBox"
        box.AnchorPoint = Vector2.new(1, 0.5)
        box.Position = UDim2.new(1, -49, 0.5, 0)         box.Size = UDim2.fromOffset(20, 18)
        box.BackgroundColor3 = COLORS.panel
        box.BorderSizePixel = 0
        box.AutoButtonColor = false
        box.FontFace = FontKit.SemiBold
        box.TextSize = 13
        box.TextColor3 = COLORS.muted
        box.ZIndex = 5
        box.Parent = toggleButton
        addCorner(box, 5)
        addStroke(box, 0.4)
        addPressEffect(box)
        onRepaint(function()
            box.BackgroundColor3 = COLORS.panel
        end)
                        box.Activated:Connect(function()
            if uiState.capturing == field then
                return
            end
            if uiState.keyBoxArmed ~= field then
                uiState.keyBoxArmed = field
                local armedAt = os.clock()
                uiState.keyBoxArmedAt = armedAt
                uiState.refreshKeyBoxes()
                task.delay(2, function()
                    if uiState.keyBoxArmed == field and uiState.keyBoxArmedAt == armedAt then
                        uiState.keyBoxArmed = nil
                        uiState.refreshKeyBoxes()
                    end
                end)
                return
            end
            uiState.keyBoxArmed = nil
            uiState.capturing = field
            uiState.refreshKeyBoxes()
            if uiState.notify then                 uiState.notify("Press a key to rebind (" .. title .. ")"
                    .. (uiState.clearableKeys[field] and " - Backspace / Del = none" or ""))
            end
        end)
                box.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton2
                and uiState.clearableKeys[field]
                and uiState.capturing ~= field
                and uiState[field] ~= nil
            then
                uiState[field] = nil
                uiState.keyBoxArmed = nil
                saveBlacklist()
                uiState.refreshKeyBoxes()
                if uiState.notify then
                    uiState.notify("Key cleared (" .. title .. ")")
                end
            end
        end)
                uiState.keyBoxes[field] = box
        uiState.refreshKeyBoxes()
        return box
    end
end
local hotkeyButton, updateHotkey =
    createToggle("Aim lock", 5, hotkeyEnabled, uiState.combatGroups.pvp,
        "Toggles the FOV circle with the key in the box. A picked target is always aimed, even outside the circle.")
uiState.attachKeyBox(hotkeyButton, "aimKey", "Aim lock")
local clickButton, updateClick
do
    local aimLabel = hotkeyButton:FindFirstChildOfClass("TextLabel")
    if aimLabel then
        aimLabel.Size = UDim2.new(1, -60, 0, 30)
    end
    hotkeyButton.Size = UDim2.new(1, 0, 0, 62)
    local aimSwitch = hotkeyButton:FindFirstChild("Checkbox")
    if aimSwitch then
        aimSwitch.Position = UDim2.new(1, -9, 0, 15)
    end
    local aimKeyBox = hotkeyButton:FindFirstChild("KeyBox")
    if aimKeyBox then
        aimKeyBox.Position = UDim2.new(1, -49, 0, 15)
    end
    local chipRow = Instance.new("Frame")
    chipRow.Name = "AimChips"
    chipRow.Position = UDim2.fromOffset(12, 33)
    chipRow.Size = UDim2.new(1, -52, 0, 24)
    chipRow.BackgroundTransparency = 1
    chipRow.ZIndex = 4
    chipRow.Parent = hotkeyButton
    local chipLayout = Instance.new("UIListLayout")
    chipLayout.FillDirection = Enum.FillDirection.Horizontal
    chipLayout.SortOrder = Enum.SortOrder.LayoutOrder
    chipLayout.Padding = UDim.new(0, 4)
    chipLayout.Parent = chipRow
    uiState.aimChipRow = chipRow
            local function makeAimChip(name, order, initial, description)
        local button = Instance.new("TextButton")
        button.Name = name .. "Toggle"
        button:SetAttribute("UiToggle", true)
        button.LayoutOrder = order
        button.Size = UDim2.new(0, 0, 1, 0)
        button.AutomaticSize = Enum.AutomaticSize.X
        button.BorderSizePixel = 0
        button.AutoButtonColor = false
        button.FontFace = FontKit.Medium
        button.TextSize = 13
        button.Text = name
        button.ZIndex = 4
        button.Parent = chipRow
        addCorner(button, 6)
        addPressEffect(button)
        local chipPad = Instance.new("UIPadding")
        chipPad.PaddingLeft = UDim.new(0, 10)
        chipPad.PaddingRight = UDim.new(0, 10)
        chipPad.Parent = button
        local chip = { state = initial and true or false }
        local function paint(instant)
            local props = {
                BackgroundColor3 = chip.state and COLORS.toggle or COLORS.panel,
                BackgroundTransparency = chip.state and 0.7 or 0,
                TextColor3 = chip.state and COLORS.text or COLORS.muted,
            }
            if instant then
                for key, value in pairs(props) do
                    button[key] = value
                end
            else
                TweenService:Create(button, TWEEN_FAST, props):Play()
            end
        end
                button.Activated:Connect(function()
            local before = chip.state
            task.defer(function()
                if chip.state ~= before then
                    uiState.playUiSound(chip.state and "on" or "off")
                else
                    uiState.playUiSound("click")
                end
            end)
        end)
        button.MouseEnter:Connect(function()
            if not chip.state then
                TweenService:Create(button, TWEEN_FAST, { BackgroundColor3 = COLORS.rowHover }):Play()
            end
        end)
        button.MouseLeave:Connect(function()
            paint()
        end)
        if description then
                    end
        onRepaint(function()
            paint(true)
        end)
        paint(true)
        local function update(state, instant)
            chip.state = state and true or false
            paint(instant)
        end
        return button, update
    end
    uiState.aimBehindWall = false
    clickButton, updateClick = makeAimChip("Auto Shoot", 1, autoClickEnabled,
        "Clicks every frame while Aim lock has a visible (green) target: Pistol (hand/backpack) or Knife (hand only).")
    uiState.aimBehindWallButton, uiState.aimBehindWallUpdate = makeAimChip(
        "Wall-Check", 2, false,
        "Keeps lock-on aimed at a target behind a wall (red circle). Auto Shoot still won't fire through walls."
    )
end
do
    local players = uiState.visualsGroups.players
                local masterButton, masterUpdate = createToggle(
        "Enable Highlights", 1, true, players,
        "Master switch for player highlights. Off = no highlights at all (Danger / All are remembered)."
    )
    masterButton.Size = UDim2.new(1, 0, 0, 62)
    local masterLabel = masterButton:FindFirstChildOfClass("TextLabel")
    if masterLabel then
        masterLabel.Size = UDim2.new(1, -60, 0, 30)     end
    local masterSwitch = masterButton:FindFirstChild("Checkbox")
    if masterSwitch then
        masterSwitch.Position = UDim2.new(1, -9, 0, 15)     end
    uiState.hlMasterButton = masterButton
    uiState.hlMasterUpdate = masterUpdate
    uiState.hlMasterOn = true
            uiState.attachKeyBox(masterButton, "hlKey", "Enable Highlights").Position =
        UDim2.new(1, -49, 0, 15)
    local rowFrame = masterButton
    local row = Instance.new("Frame")     row.Name = "Chips"
    row.Position = UDim2.fromOffset(12, 33)
    row.Size = UDim2.new(1, -52, 0, 24)
    row.BackgroundTransparency = 1
    row.ZIndex = 4
    row.Parent = masterButton
    local rowLayout = Instance.new("UIListLayout")
    rowLayout.FillDirection = Enum.FillDirection.Horizontal
    rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
    rowLayout.Padding = UDim.new(0, 4)
    rowLayout.Parent = row
    uiState.hlRow = row
        local pills = {}
    local function paintPill(pill, instant)
        local on = pill.state
        local locked = uiState.hlMasterOn == false
        local props = {
            BackgroundColor3 = on and COLORS.toggle or COLORS.panel,
            BackgroundTransparency = on and 0.7 or 0,
            TextColor3 = on and COLORS.text or COLORS.muted,
            TextTransparency = locked and 0.55 or 0,
        }
        if instant then
            for key, value in pairs(props) do
                pill.button[key] = value
            end
        else
            TweenService:Create(pill.button, TWEEN_FAST, props):Play()
        end
    end
    function uiState.makeHlPill(name, order, initial, description)
        local button = Instance.new("TextButton")
        button.Name = name .. "Toggle"
        button:SetAttribute("UiToggle", true)
        button.LayoutOrder = order
                button.Size = UDim2.new(0, 0, 1, 0)
        button.AutomaticSize = Enum.AutomaticSize.X
        button.BorderSizePixel = 0
        button.AutoButtonColor = false
        button.FontFace = FontKit.Medium
        button.TextSize = 13
        button.Text = name
        button.ZIndex = 4
        button.Parent = row
        addCorner(button, 6)
        addPressEffect(button)
        local chipPad = Instance.new("UIPadding")
        chipPad.PaddingLeft = UDim.new(0, 10)
        chipPad.PaddingRight = UDim.new(0, 10)
        chipPad.Parent = button
        local pill = { button = button, state = initial and true or false }
        table.insert(pills, pill)
                button.Activated:Connect(function()
            local before = pill.state
            task.defer(function()
                if pill.state ~= before then
                    uiState.playUiSound(pill.state and "on" or "off")
                else
                    uiState.playUiSound("click")
                end
            end)
        end)
        button.MouseEnter:Connect(function()
            if not pill.state and uiState.hlMasterOn ~= false then
                TweenService:Create(button, TWEEN_FAST, { BackgroundColor3 = COLORS.rowHover }):Play()
            end
        end)
        button.MouseLeave:Connect(function()
            paintPill(pill)
        end)
        if description then
                    end
        onRepaint(function()
            paintPill(pill, true)
        end)
        paintPill(pill, true)
        local function update(state, instant)
            pill.state = state and true or false
            paintPill(pill, instant)
        end
        return button, update
    end
        function uiState.hlRepaintPills()
        for _, pill in ipairs(pills) do
            paintPill(pill)
        end
    end
                    ;(function()
        local WIN_W = 176
        local GAP = 8
        local OPEN_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        local CLOSE_INFO = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        local win = Instance.new("CanvasGroup")         win.Name = "HighlightSettingsWindow"
        win.Size = UDim2.new(0, WIN_W, 0, 0)
        win.AutomaticSize = Enum.AutomaticSize.Y
        win.BackgroundColor3 = COLORS.panel
        win.BorderSizePixel = 0
        win.GroupTransparency = 1
        win.Visible = false
        win.ZIndex = 2
        win.Parent = gui
        addCorner(win, 10)
        addStroke(win, 0.3)
        local winPad = Instance.new("UIPadding")
        winPad.PaddingTop = UDim.new(0, 6)
        winPad.PaddingBottom = UDim.new(0, 6)
        winPad.PaddingLeft = UDim.new(0, 6)
        winPad.PaddingRight = UDim.new(0, 6)
        winPad.Parent = win
        local winLayout = Instance.new("UIListLayout")
        winLayout.SortOrder = Enum.SortOrder.LayoutOrder
        winLayout.Padding = UDim.new(0, 3)
        winLayout.Parent = win
        local winScale = Instance.new("UIScale")         winScale.Scale = 0.94
        winScale.Parent = win
        local title = Instance.new("TextLabel")
        title.Name = "Title"
        title.LayoutOrder = 0
        title.Size = UDim2.new(1, 0, 0, 20)
        title.BackgroundTransparency = 1
        title.FontFace = FontKit.Bold
        title.TextSize = 13
        title.TextColor3 = COLORS.muted
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.Text = "Highlight settings"
        title.ZIndex = 4
        title.Parent = win
        local titlePad = Instance.new("UIPadding")
        titlePad.PaddingLeft = UDim.new(0, 4)
        titlePad.Parent = title
        onRepaint(function()
            win.BackgroundColor3 = COLORS.panel
            title.TextColor3 = COLORS.muted
        end)
                local function place()
            if not win.Visible then
                return
            end
            local fPos, fSize = frame.AbsolutePosition, frame.AbsoluteSize
            local view = gui.AbsoluteSize
            local onRight = fPos.X + fSize.X + GAP + WIN_W <= view.X
            win.AnchorPoint = Vector2.new(onRight and 0 or 1, 0)
            local x = onRight and (fPos.X + fSize.X + GAP) or (fPos.X - GAP)
            local y = math.clamp(fPos.Y, 0, math.max(0, view.Y - win.AbsoluteSize.Y))
            win.Position = UDim2.fromOffset(x, y)
        end
        frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
        frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
        win:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
        local run = 0
        function uiState.hlWindowSet(open)
            run += 1
            local this = run
            if open then
                win.Visible = true
                place()
                TweenService:Create(win, OPEN_INFO, { GroupTransparency = 0 }):Play()
                TweenService:Create(winScale, OPEN_INFO, { Scale = 1 }):Play()
            elseif win.Visible then
                local tween = TweenService:Create(win, CLOSE_INFO, { GroupTransparency = 1 })
                TweenService:Create(winScale, CLOSE_INFO, { Scale = 0.94 }):Play()
                tween.Completed:Connect(function()
                    if run == this then
                        win.Visible = false
                    end
                end)
                tween:Play()
            end
        end
        uiState.hlSettings = win
    end)()
        local GEAR_PNG = table.concat({
            "\137\080\078\071\013\010\026\010\000\000\000\013\073\072\068\082\000\000\000\096\000\000\000\096\008\006\000\000\000\226\152\119\056\000\000\011\167\073\068\065",
            "\084\120\218\237\157\109\140\029\085\025\199\127\051\247\238\214\118\165\196\170\088\090\090\169\049\018\133\015\022\138\109\073\045\066\096\139\006\075\108\240",
            "\083\053\166\253\096\072\036\096\108\210\164\026\063\144\024\234\007\010\068\251\197\096\036\209\208\196\023\140\212\016\074\005\161\034\021\104\161\070\043\072",
            "\090\131\116\075\105\181\248\214\055\182\123\239\125\252\048\207\147\061\123\058\119\247\206\204\153\219\217\219\123\146\201\157\221\123\231\188\252\159\115\158",
            "\247\115\038\018\017\250\229\252\149\184\015\065\159\000\125\002\244\203\249\043\245\105\050\073\098\160\005\116\042\176\034\231\153\086\149\007\023\085\092\008",
            "\071\025\064\047\179\142\011\114\005\024\112\243\129\027\128\023\129\227\083\000\106\223\125\000\088\010\060\003\188\085\101\034\084\149\000\177\002\182\016\248",
            "\061\176\000\024\005\078\119\248\252\044\096\006\048\002\172\208\207\184\138\236\168\202\004\104\000\195\014\248\051\244\234\180\188\171\207\014\003\063\004\106",
            "\085\036\064\085\181\160\150\178\141\157\192\155\192\160\035\132\059\185\090\192\123\128\067\090\071\084\085\097\092\101\033\108\044\227\019\192\203\206\236\143",
            "\166\120\206\006\244\047\096\009\240\247\170\178\159\110\172\128\072\217\092\092\224\249\166\206\230\040\227\115\003\192\127\011\008\224\088\251\030\077\087\002",
            "\216\192\027\014\075\201\243\252\229\030\091\234\180\204\086\013\074\114\182\221\210\190\075\153\068\136\075\006\127\054\176\022\184\034\199\064\236\183\243\029",
            "\002\100\001\015\096\094\135\108\043\173\239\087\104\223\103\151\073\132\122\073\224\199\170\117\236\002\062\169\172\224\038\229\229\089\249\241\130\156\066\060",
            "\006\046\203\072\000\083\127\151\000\079\001\023\003\127\084\155\162\153\209\026\063\047\043\032\082\224\155\192\022\005\255\180\014\100\216\249\062\075\089\088",
            "\160\063\089\137\087\211\062\014\107\159\079\235\024\182\232\152\106\161\087\066\092\002\248\013\237\240\157\122\063\195\147\005\157\046\103\091\037\151\229\096",
            "\035\121\136\023\057\042\172\241\254\025\122\127\167\142\169\017\156\008\034\018\226\138\068\164\174\247\091\036\041\099\050\094\154\034\210\016\145\123\156\103",
            "\106\147\212\087\211\250\034\017\217\239\212\209\105\105\232\231\014\173\099\080\068\226\041\218\179\251\123\244\121\183\061\027\203\022\253\141\245\173\048\118",
            "\221\000\223\074\075\063\183\139\200\028\103\032\062\016\053\239\239\099\222\243\157\020\003\239\085\175\254\056\133\240\214\135\057\218\183\118\109\149\066\132",
            "\110\129\239\015\226\128\136\092\235\012\164\230\013\102\145\136\124\093\068\158\081\048\179\128\239\018\124\076\068\158\019\145\111\138\200\149\109\086\025\218",
            "\151\003\025\250\031\140\008\221\004\223\031\196\105\017\089\239\213\121\179\136\252\076\068\078\074\248\114\086\068\030\023\145\047\120\109\174\215\190\100\237",
            "\127\016\034\020\001\159\028\224\075\010\063\191\079\068\134\069\228\169\148\129\054\002\000\223\072\233\219\139\034\178\070\219\150\028\050\198\039\002\121\137",
            "\144\199\023\100\218\194\044\096\051\112\151\106\007\089\109\010\115\156\197\158\230\099\255\011\109\248\136\099\077\199\041\142\191\172\237\217\152\191\007\108",
            "\082\149\053\179\219\035\043\001\172\147\239\087\047\227\226\156\224\167\169\155\146\195\070\040\210\166\056\186\127\222\098\099\223\167\182\195\059\158\067\048",
            "\184\029\080\211\202\087\043\248\167\002\204\212\216\177\156\187\233\132\172\005\104\051\082\012\022\043\038\153\039\081\156\099\230\068\192\011\192\009\096\200",
            "\033\202\133\086\012\236\033\197\226\133\060\113\135\034\050\224\106\096\149\222\111\086\083\189\012\222\093\069\224\091\010\254\038\029\239\147\192\043\121\100",
            "\064\061\103\007\034\109\240\021\199\245\187\041\128\060\152\014\165\169\099\220\012\124\055\101\098\082\246\010\240\249\040\192\152\206\130\097\199\105\213\171",
            "\224\215\084\001\089\165\065\031\028\079\041\221\036\128\239\194\157\003\236\001\022\057\238\224\094\042\054\166\055\128\107\073\066\158\133\099\205\113\192\142",
            "\189\003\220\014\156\117\116\252\094\226\251\162\099\187\093\199\026\036\206\028\007\092\154\117\149\009\119\244\160\102\100\066\247\014\029\099\093\199\092\169",
            "\120\128\009\224\135\129\007\025\015\168\151\061\043\203\094\109\198\247\031\212\177\213\117\172\149\011\200\224\184\017\126\065\057\113\212\022\019\131\252\238",
            "\101\223\149\069\244\221\101\168\216\161\243\130\140\047\062\011\092\031\080\035\074\179\049\198\128\147\122\111\169\136\105\051\055\148\140\059\008\092\169\237",
            "\018\106\213\133\036\128\197\130\063\067\146\020\027\066\019\114\141\030\128\189\192\227\058\027\015\002\255\113\236\144\203\129\101\192\231\128\079\123\150\123",
            "\020\136\013\125\005\248\113\080\054\020\040\036\233\134\245\030\205\225\158\150\073\034\104\034\034\187\052\086\208\105\095\150\139\200\099\057\093\205\237\092",
            "\218\045\017\217\227\068\214\130\224\054\213\010\112\055\071\180\058\096\061\011\129\191\146\100\178\081\096\230\217\234\105\000\027\129\007\156\250\106\041\194",
            "\215\149\005\077\231\255\095\006\190\079\146\225\080\116\069\218\243\075\129\151\156\021\095\008\187\120\010\159\079\154\208\051\011\184\238\092\003\250\221\026",
            "\096\166\118\044\042\192\118\204\203\120\139\130\031\059\192\055\152\152\163\099\108\170\201\120\054\131\121\058\127\002\172\004\222\014\160\183\219\179\107\029",
            "\055\142\123\213\028\057\149\134\093\038\002\152\095\099\030\240\037\253\076\027\172\093\163\250\221\109\005\181\031\183\254\213\192\211\074\220\086\070\237\166",
            "\169\215\000\240\039\224\102\071\094\228\037\130\097\117\139\126\142\122\024\248\147\194\199\046\234\084\008\187\155\035\158\035\073\110\026\081\193\246\111\224",
            "\131\192\092\173\120\062\240\097\253\092\064\146\081\086\015\032\236\190\161\051\127\192\209\058\242\022\171\099\013\240\104\000\237\072\084\025\056\076\146\058",
            "\255\150\126\030\001\142\002\255\004\222\151\130\221\161\084\215\069\138\096\176\064\251\058\021\064\103\244\243\152\094\099\082\078\177\248\239\243\161\115\111",
            "\156\049\253\212\107\043\116\025\115\112\114\177\091\215\038\013\167\237\010\104\145\164\228\189\236\176\163\056\133\085\136\199\182\106\001\132\220\013\106\071",
            "\212\008\103\084\217\170\254\040\176\223\241\098\070\005\086\042\158\018\224\219\041\045\007\187\107\072\114\076\207\145\067\147\009\225\083\158\080\113\053\143",
            "\040\069\016\135\000\127\031\073\066\111\028\216\162\181\250\015\000\059\002\120\049\107\222\248\107\109\048\050\194\156\202\163\005\197\041\130\057\132\081\051",
            "\153\134\241\171\148\213\022\204\234\215\235\151\033\045\217\014\049\138\187\229\011\042\234\147\218\093\034\056\198\050\095\210\207\122\021\060\182\085\032\128",
            "\056\070\215\193\018\009\096\117\142\000\255\160\098\051\111\050\119\111\183\202\009\146\141\028\148\220\238\073\085\167\169\234\010\176\078\029\119\000\233\214",
            "\074\184\224\210\091\170\180\002\222\011\092\084\080\061\236\164\204\084\239\105\217\237\076\027\025\096\042\225\032\240\145\018\129\113\055\253\125\104\058\172",
            "\128\110\206\014\083\067\151\150\168\234\154\077\115\141\099\228\085\122\005\140\121\044\168\076\150\100\064\172\118\172\236\178\100\204\109\037\011\224\052\156",
            "\050\185\163\013\140\185\036\126\125\223\178\019\206\245\134\054\041\110\089\182\128\229\036\041\143\161\051\165\205\021\049\143\156\073\180\041\128\054\061\028",
            "\154\076\116\219\187\222\227\161\044\004\176\255\173\036\137\181\142\234\255\206\144\228\197\180\115\067\132\008\063\198\192\119\008\031\208\055\031\204\183\021",
            "\140\086\193\250\227\054\238\008\179\103\206\232\189\097\183\184\029\222\089\220\209\171\072\142\128\153\075\178\117\212\119\069\095\066\146\021\087\100\096\230",
            "\042\094\011\108\035\140\059\218\226\183\043\073\098\213\033\054\128\140\144\184\158\015\051\238\142\062\172\215\081\085\040\118\208\129\059\186\093\072\210\013",
            "\200\220\008\252\150\196\223\061\089\025\080\130\125\138\137\129\244\060\252\243\052\112\029\240\231\130\068\048\240\047\085\023\196\252\002\190\038\115\232\189",
            "\009\092\197\120\070\070\187\226\099\151\158\188\219\225\062\048\011\068\199\206\238\194\186\179\195\113\064\127\243\173\000\001\121\011\160\031\017\145\171\028",
            "\063\122\150\064\120\236\248\222\231\137\200\095\002\004\231\199\052\048\255\144\183\187\211\199\034\078\233\107\219\184\070\220\001\079\174\051\049\184\156\038",
            "\128\205\117\252\115\157\173\069\082\019\173\173\075\129\223\001\095\100\060\182\090\115\250\227\039\102\185\124\217\226\177\055\002\207\147\156\057\212\044\040",
            "\167\172\205\109\029\040\035\045\015\187\246\088\004\076\075\049\170\063\169\051\165\104\212\201\157\173\143\164\236\243\157\236\090\036\034\091\157\212\150\016",
            "\125\105\233\074\138\117\070\071\221\072\075\201\170\074\090\048\253\049\194\100\166\185\059\041\207\002\079\104\221\123\084\168\157\208\223\013\041\207\093\002",
            "\220\010\124\094\093\027\066\152\248\130\141\229\046\146\052\151\096\137\089\101\164\038\066\018\180\094\076\216\212\068\191\158\099\076\204\140\187\196\251\077",
            "\232\212\196\183\129\143\049\030\221\146\042\018\192\210\182\063\075\146\066\024\114\183\140\107\033\215\038\033\020\132\221\171\102\089\223\095\005\030\034\112",
            "\118\116\025\251\185\132\100\171\082\025\238\138\154\055\251\196\179\222\107\037\181\139\010\242\240\149\007\092\001\054\051\214\001\063\162\183\246\138\217\088",
            "\214\019\120\143\064\040\002\152\000\190\026\248\003\019\211\244\122\161\184\025\123\203\073\118\201\004\073\155\233\111\210\203\046\140\043\179\073\047\086\055",
            "\129\025\093\219\020\252\038\189\249\094\002\203\085\090\164\099\053\143\234\064\145\241\022\057\080\181\165\086\239\024\112\175\010\222\006\189\187\071\216\088",
            "\173\157\105\125\175\051\254\220\222\213\254\081\005\249\229\065\144\163\010\178\018\192\248\253\199\073\014\167\184\200\233\084\175\003\159\070\008\027\243\009",
            "\146\237\081\175\101\149\011\089\089\144\017\096\153\130\127\138\138\196\086\207\067\177\221\056\167\020\139\101\121\220\030\089\009\096\096\111\039\073\164\029",
            "\010\096\146\155\055\181\155\167\155\187\033\197\162\171\096\072\177\216\078\142\189\209\113\142\006\033\073\218\090\065\114\092\087\094\163\196\229\165\053\071",
            "\203\104\117\001\120\223\117\157\103\018\185\071\150\173\080\076\050\251\136\226\156\192\069\036\081\171\187\129\251\115\016\193\061\187\237\062\146\205\116\175",
            "\058\132\112\079\218\013\001\122\195\209\227\107\036\081\173\175\105\219\113\014\125\222\192\191\095\049\200\117\094\092\130\102\117\142\173\028\212\191\119\075",
            "\121\101\159\136\220\045\034\179\167\251\177\149\101\028\220\234\214\123\157\136\060\160\039\223\054\010\028\220\218\018\145\191\137\200\015\068\228\038\047\084",
            "\088\159\238\007\183\134\062\186\056\074\057\065\055\022\145\215\114\196\115\173\173\227\078\091\180\001\109\090\031\093\092\230\225\221\131\122\255\155\028\097",
            "\069\255\236\232\250\020\128\077\235\195\187\167\034\130\177\144\141\025\059\111\191\123\056\071\166\133\017\235\105\173\035\206\216\255\141\078\092\187\052\240",
            "\167\202\138\200\163\029\217\193\077\027\128\173\122\063\202\196\151\249\100\209\022\132\036\246\075\078\117\249\112\006\227\072\028\205\204\094\222\051\170\247",
            "\091\117\076\022\241\011\022\068\041\227\188\032\011\094\108\032\217\154\057\139\100\163\199\078\231\251\044\101\164\064\127\178\018\207\192\221\169\125\158\165",
            "\099\216\224\248\255\131\199\112\203\012\094\092\079\146\161\176\023\120\061\163\190\045\030\001\226\046\016\192\236\147\189\036\169\242\075\128\095\051\158\019",
            "\027\060\163\186\172\051\062\109\057\255\015\120\196\243\162\102\101\035\071\061\063\084\039\126\039\251\205\145\028\214\169\181\241\186\094\080\226\203\064\203",
            "\012\156\136\199\251\037\231\243\135\148\144\089\158\179\152\196\027\057\193\019\079\022\148\182\085\171\236\083\110\133\252\193\107\099\087\023\115\238\102\145",
            "\078\218\117\083\036\243\120\107\187\242\050\232\170\134\014\221\020\249\093\036\199\229\011\231\030\007\144\118\217\111\006\148\127\047\164\188\221\247\061\079",
            "\128\097\005\240\093\167\175\209\020\151\061\127\150\100\255\194\112\159\000\249\150\191\189\206\118\132\241\035\208\178\020\123\161\115\255\117\182\005\100\128",
            "\251\074\243\253\036\091\127\058\121\165\249\076\146\077\020\149\127\165\121\149\009\016\074\253\171\044\248\221\208\130\066\104\081\238\233\131\089\217\107\087",
            "\052\153\094\094\001\061\095\226\062\004\125\002\244\009\208\047\231\175\252\031\019\147\079\200\091\148\020\128\000\000\000\000\073\069\078\068\174\066\096\130"
    })
    local gearAsset = nil
    if type(writefile) == "function" and type(getcustomasset) == "function" then
        if pcall(writefile, "duels_icon_gear.png", GEAR_PNG) then
            local ok, asset = pcall(getcustomasset, "duels_icon_gear.png")
            if ok and asset then
                gearAsset = asset
            end
        end
    end
    uiState.gearAsset = gearAsset
    local gear = Instance.new("TextButton")
    gear.Name = "HighlightSettingsButton"
    gear.AnchorPoint = Vector2.new(1, 0.5)
    gear.Position = UDim2.new(1, -9, 0, 45)     gear.Size = UDim2.fromOffset(24, 24)
    gear.BackgroundColor3 = COLORS.panel
    gear.BorderSizePixel = 0
    gear.AutoButtonColor = false
    gear.Text = ""
    gear.ZIndex = 4
    gear.Parent = rowFrame
    addCorner(gear, 6)
    addPressEffect(gear)
    onRepaint(function()
        gear.BackgroundColor3 = COLORS.panel
    end)
        local gearIcon = nil
    local gearFallback = {}
    if gearAsset then
        gearIcon = Instance.new("ImageLabel")
        gearIcon.BackgroundTransparency = 1
        gearIcon.Image = gearAsset
        gearIcon.ScaleType = Enum.ScaleType.Fit
        gearIcon.AnchorPoint = Vector2.new(0.5, 0.5)
        gearIcon.Position = UDim2.fromScale(0.5, 0.5)
        gearIcon.Size = UDim2.fromOffset(18, 18)
        gearIcon.ZIndex = 4
        gearIcon.Active = false
        gearIcon.Parent = gear
    else
        gearIcon = Instance.new("Frame")
        gearIcon.BackgroundTransparency = 1
        gearIcon.AnchorPoint = Vector2.new(0.5, 0.5)
        gearIcon.Position = UDim2.fromScale(0.5, 0.5)
        gearIcon.Size = UDim2.fromOffset(18, 18)
        gearIcon.ZIndex = 4
        gearIcon.Active = false
        gearIcon.Parent = gear
        local ring = Instance.new("Frame")
        ring.AnchorPoint = Vector2.new(0.5, 0.5)
        ring.Position = UDim2.fromScale(0.5, 0.5)
        ring.Size = UDim2.fromOffset(12, 12)
        ring.BackgroundTransparency = 1
        ring.BorderSizePixel = 0
        ring.ZIndex = 4
        ring.Parent = gearIcon
        addCorner(ring, 6, true)
        local ringStroke = Instance.new("UIStroke")
        ringStroke.Thickness = 3
        ringStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        ringStroke.Parent = ring
        table.insert(gearFallback, ringStroke)
        for i = 0, 3 do
            local tooth = Instance.new("Frame")
            tooth.AnchorPoint = Vector2.new(0.5, 0.5)
            tooth.Position = UDim2.fromScale(0.5, 0.5)
            tooth.Size = UDim2.fromOffset(18, 3)
            tooth.Rotation = i * 45
            tooth.BorderSizePixel = 0
            tooth.ZIndex = 4
            tooth.Parent = gearIcon
            table.insert(gearFallback, tooth)
        end
    end
    local panelOpen = false
    local GEAR_TWEEN = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    local function paintGear(hover)
        local color = panelOpen and COLORS.accent or (hover and COLORS.text or COLORS.muted)
        if gearAsset then
            TweenService:Create(gearIcon, TWEEN_FAST, { ImageColor3 = color }):Play()
        else
            for _, part in ipairs(gearFallback) do
                if part:IsA("UIStroke") then
                    part.Color = color
                else
                    part.BackgroundColor3 = color
                end
            end
        end
    end
    gear.MouseEnter:Connect(function()
        paintGear(true)
    end)
    gear.MouseLeave:Connect(function()
        paintGear(false)
    end)
    onRepaint(function()
        local color = panelOpen and COLORS.accent or COLORS.muted
        if gearAsset then
            gearIcon.ImageColor3 = color
        else
            for _, part in ipairs(gearFallback) do
                if part:IsA("UIStroke") then
                    part.Color = color
                else
                    part.BackgroundColor3 = color
                end
            end
        end
    end)
                local function setPanelOpen(state, hovered)
        if state == panelOpen then
            return
        end
        panelOpen = state
        uiState.hlWindowSet(state)
        paintGear(hovered)
        TweenService:Create(gearIcon, GEAR_TWEEN, { Rotation = state and 90 or 0 }):Play()
    end
    gear.Activated:Connect(function()
        setPanelOpen(not panelOpen, true)
    end)
    function uiState.closeHlWindow()
        setPanelOpen(false, false)
    end
    frame:GetPropertyChangedSignal("Visible"):Connect(function()
        if not frame.Visible then
            uiState.closeHlWindow()
        end
    end)
    players:GetPropertyChangedSignal("Visible"):Connect(function()
        if not players.Visible then
            uiState.closeHlWindow()
        end
    end)
end
do
    local gearAsset = uiState.gearAsset
    local aimGear = Instance.new("TextButton")
    aimGear.Name = "AimSettingsButton"
    aimGear.AnchorPoint = Vector2.new(1, 0.5)
    aimGear.Position = UDim2.new(1, -9, 0, 45)
    aimGear.Size = UDim2.fromOffset(24, 24)
    aimGear.BackgroundColor3 = COLORS.panel
    aimGear.BorderSizePixel = 0
    aimGear.AutoButtonColor = false
    aimGear.Text = ""
    aimGear.ZIndex = 4
    aimGear.Parent = hotkeyButton
    uiState.bindDependent(hotkeyButton, { aimGear })
    addCorner(aimGear, 6)
    addPressEffect(aimGear)
        local icon
    local fallback = {}
    if gearAsset then
        icon = Instance.new("ImageLabel")
        icon.BackgroundTransparency = 1
        icon.Image = gearAsset
        icon.ScaleType = Enum.ScaleType.Fit
    else
        icon = Instance.new("Frame")
        icon.BackgroundTransparency = 1
        local ring = Instance.new("Frame")
        ring.AnchorPoint = Vector2.new(0.5, 0.5)
        ring.Position = UDim2.fromScale(0.5, 0.5)
        ring.Size = UDim2.fromOffset(12, 12)
        ring.BackgroundTransparency = 1
        ring.BorderSizePixel = 0
        ring.ZIndex = 4
        ring.Parent = icon
        addCorner(ring, 6, true)
        local ringStroke = Instance.new("UIStroke")
        ringStroke.Thickness = 3
        ringStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        ringStroke.Parent = ring
        table.insert(fallback, ringStroke)
        for i = 0, 3 do
            local tooth = Instance.new("Frame")
            tooth.AnchorPoint = Vector2.new(0.5, 0.5)
            tooth.Position = UDim2.fromScale(0.5, 0.5)
            tooth.Size = UDim2.fromOffset(18, 3)
            tooth.Rotation = i * 45
            tooth.BorderSizePixel = 0
            tooth.ZIndex = 4
            tooth.Parent = icon
            table.insert(fallback, tooth)
        end
    end
    icon.AnchorPoint = Vector2.new(0.5, 0.5)
    icon.Position = UDim2.fromScale(0.5, 0.5)
    icon.Size = UDim2.fromOffset(18, 18)
    icon.ZIndex = 4
    icon.Active = false
    icon.Parent = aimGear
    local function paintAimGear(color)
        if gearAsset then
            TweenService:Create(icon, TWEEN_FAST, { ImageColor3 = color }):Play()
            return
        end
        for _, part in ipairs(fallback) do
            if part:IsA("UIStroke") then
                part.Color = color
            else
                part.BackgroundColor3 = color
            end
        end
    end
    aimGear.MouseEnter:Connect(function()
        paintAimGear(COLORS.text)
    end)
    aimGear.MouseLeave:Connect(function()
        paintAimGear(uiState.aimWindowOpen and COLORS.text or COLORS.muted)
    end)
    onRepaint(function()
        aimGear.BackgroundColor3 = COLORS.panel
        if gearAsset then
            icon.ImageColor3 = COLORS.muted
        else
            for _, part in ipairs(fallback) do
                if part:IsA("UIStroke") then
                    part.Color = COLORS.muted
                else
                    part.BackgroundColor3 = COLORS.muted
                end
            end
        end
    end)
    paintAimGear(COLORS.muted)
    uiState.aimSettingsButton = aimGear
                        ;(function()
        local WIN_W = 240
        local GAP = 8
        local OPEN_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        local CLOSE_INFO = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        local GEAR_TWEEN = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
        local win = Instance.new("CanvasGroup")
        win.Name = "AimSettingsWindow"
        win.Size = UDim2.new(0, WIN_W, 0, 0)
        win.AutomaticSize = Enum.AutomaticSize.Y
        win.BackgroundColor3 = COLORS.panel
        win.BorderSizePixel = 0
        win.GroupTransparency = 1
        win.Visible = false
        win.ZIndex = 2
        win.Parent = gui
        addCorner(win, 10)
        addStroke(win, 0.3)
        local winPad = Instance.new("UIPadding")
        winPad.PaddingTop = UDim.new(0, 6)
        winPad.PaddingBottom = UDim.new(0, 6)
        winPad.PaddingLeft = UDim.new(0, 6)
        winPad.PaddingRight = UDim.new(0, 6)
        winPad.Parent = win
        local winLayout = Instance.new("UIListLayout")
        winLayout.SortOrder = Enum.SortOrder.LayoutOrder
        winLayout.Padding = UDim.new(0, 3)
        winLayout.Parent = win
        local winScale = Instance.new("UIScale")
        winScale.Scale = 0.94
        winScale.Parent = win
        local title = Instance.new("TextLabel")
        title.Name = "Title"
        title.LayoutOrder = 0
        title.Size = UDim2.new(1, 0, 0, 20)
        title.BackgroundTransparency = 1
        title.FontFace = FontKit.Bold
        title.TextSize = 13
        title.TextColor3 = COLORS.muted
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.Text = "Aim lock settings"
        title.ZIndex = 4
        title.Parent = win
        local titlePad = Instance.new("UIPadding")
        titlePad.PaddingLeft = UDim.new(0, 4)
        titlePad.Parent = title
        onRepaint(function()
            win.BackgroundColor3 = COLORS.panel
            title.TextColor3 = COLORS.muted
        end)
                local partRow = Instance.new("Frame")
        partRow.Name = "TargetPartRow"
        partRow.LayoutOrder = 1
        partRow.Size = UDim2.new(1, 0, 0, 30)
        partRow.BackgroundColor3 = COLORS.row
        partRow.BorderSizePixel = 0
        partRow.ZIndex = 3
        partRow.Parent = win
        addCorner(partRow, 6)
        addHover(partRow)
        local partLabel = Instance.new("TextLabel")
        partLabel.Size = UDim2.new(0, 50, 1, 0)
        partLabel.Position = UDim2.fromOffset(9, 0)
        partLabel.BackgroundTransparency = 1
        partLabel.FontFace = FontKit.Medium
        partLabel.TextSize = 13
        partLabel.TextColor3 = COLORS.text
        partLabel.TextXAlignment = Enum.TextXAlignment.Left
        partLabel.Text = "Target"
        partLabel.ZIndex = 4
        partLabel.Parent = partRow
        local partHolder = Instance.new("Frame")
        partHolder.AnchorPoint = Vector2.new(1, 0.5)
        partHolder.Position = UDim2.new(1, -5, 0.5, 0)
        partHolder.Size = UDim2.new(0, 0, 0, 22)
        partHolder.AutomaticSize = Enum.AutomaticSize.X
        partHolder.BackgroundTransparency = 1
        partHolder.ZIndex = 4
        partHolder.Parent = partRow
        local partLayout = Instance.new("UIListLayout")
        partLayout.FillDirection = Enum.FillDirection.Horizontal
        partLayout.SortOrder = Enum.SortOrder.LayoutOrder
        partLayout.Padding = UDim.new(0, 3)
        partLayout.Parent = partHolder
        onRepaint(function()
            partRow.BackgroundColor3 = COLORS.row
            partLabel.TextColor3 = COLORS.text
        end)
        local partButtons = {}
        local function paintPart(instant)
            for name, button in pairs(partButtons) do
                local selected = uiState.aimPart == name
                local props = {
                    BackgroundColor3 = selected and COLORS.toggle or COLORS.panel,
                    BackgroundTransparency = selected and 0.7 or 0,
                    TextColor3 = selected and COLORS.text or COLORS.muted,
                }
                if instant then
                    for key, value in pairs(props) do
                        button[key] = value
                    end
                else
                    TweenService:Create(button, TWEEN_FAST, props):Play()
                end
            end
        end
        for index, name in ipairs({ "Head", "Upper", "Torso", "Legs" }) do
            local button = Instance.new("TextButton")
            button.Name = name .. "Part"
            button.LayoutOrder = index
            button.Size = UDim2.new(0, 0, 1, 0)
            button.AutomaticSize = Enum.AutomaticSize.X
            button.BorderSizePixel = 0
            button.AutoButtonColor = false
            button.FontFace = FontKit.Medium
            button.TextSize = 13
            button.Text = name
            button.ZIndex = 5
            button.Parent = partHolder
            addCorner(button, 6)
            addPressEffect(button)
            local buttonPad = Instance.new("UIPadding")
            buttonPad.PaddingLeft = UDim.new(0, 7)
            buttonPad.PaddingRight = UDim.new(0, 7)
            buttonPad.Parent = button
            partButtons[name] = button
            button.MouseEnter:Connect(function()
                if uiState.aimPart ~= name then
                    TweenService:Create(button, TWEEN_FAST, { BackgroundColor3 = COLORS.rowHover }):Play()
                end
            end)
            button.MouseLeave:Connect(function()
                paintPart(false)
            end)
            button.Activated:Connect(function()
                uiState.playUiSound("click")
                uiState.aimPart = name
                paintPart(false)
                saveBlacklist()
            end)
        end
        onRepaint(function()
            paintPart(true)
        end)
        paintPart(true)
                        local FOV_MIN, FOV_MAX = 20, 400
        local _, showFov = uiState.makeSlider(2, "FOV size", FOV_MIN, FOV_MAX, 1,
            function() return uiState.fovRadius end,
            function(value) uiState.fovRadius = value end,
            function(value)
                return tostring(value)
            end, function()
                uiState.applyFovSize()
            end, nil, win, 72)
        local _, showDelay = uiState.makeSlider(3, "Shoot delay", 0, 500, 10,
            function() return uiState.aimShootDelay end,
            function(value) uiState.aimShootDelay = value end,
            function(value)
                return tostring(value) .. " ms"
            end, nil, nil, win, 72)
                function uiState.aimSettingsSync()
            paintPart(true)
            showFov()
            showDelay()
        end
                function uiState.setFov(value)
            uiState.fovRadius = math.clamp(math.floor(value + 0.5), FOV_MIN, FOV_MAX)
            uiState.applyFovSize()
            showFov()
            saveBlacklist()
        end
        function uiState.aimSettingsApply(part, delay)
            if part == "Head" or part == "Upper" or part == "Torso" or part == "Legs" then
                uiState.aimPart = part
            end
            if delay then
                uiState.aimShootDelay = math.clamp(math.floor(delay + 0.5), 0, 500)
            end
            uiState.aimSettingsSync()
            saveBlacklist()
        end
                local function place()
            if not win.Visible then
                return
            end
            local fPos, fSize = frame.AbsolutePosition, frame.AbsoluteSize
            local view = gui.AbsoluteSize
            local onRight = fPos.X + fSize.X + GAP + WIN_W <= view.X
            win.AnchorPoint = Vector2.new(onRight and 0 or 1, 0)
            local x = onRight and (fPos.X + fSize.X + GAP) or (fPos.X - GAP)
            local y = math.clamp(fPos.Y, 0, math.max(0, view.Y - win.AbsoluteSize.Y))
            win.Position = UDim2.fromOffset(x, y)
        end
        frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
        frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
        win:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
        local run = 0
        function uiState.aimWindowSet(open)
            run = run + 1
            local this = run
            if open then
                win.Visible = true
                place()
                TweenService:Create(win, OPEN_INFO, { GroupTransparency = 0 }):Play()
                TweenService:Create(winScale, OPEN_INFO, { Scale = 1 }):Play()
            elseif win.Visible then
                local tween = TweenService:Create(win, CLOSE_INFO, { GroupTransparency = 1 })
                TweenService:Create(winScale, CLOSE_INFO, { Scale = 0.94 }):Play()
                tween.Completed:Connect(function()
                    if run == this then
                        win.Visible = false
                    end
                end)
                tween:Play()
            end
        end
                        uiState.aimWindowOpen = false
        local function setOpen(state)
            if state == uiState.aimWindowOpen then
                return
            end
            uiState.aimWindowOpen = state
            uiState.aimWindowSet(state)
            paintAimGear(state and COLORS.text or COLORS.muted)
            TweenService:Create(icon, GEAR_TWEEN, { Rotation = state and 90 or 0 }):Play()
        end
        aimGear.Activated:Connect(function()
            uiState.playUiSound("click")
            setOpen(not uiState.aimWindowOpen)
        end)
        function uiState.closeAimWindow()
            setOpen(false)
        end
        frame:GetPropertyChangedSignal("Visible"):Connect(function()
            if not frame.Visible then
                uiState.closeAimWindow()
            end
        end)
        uiState.combatGroups.pvp:GetPropertyChangedSignal("Visible"):Connect(function()
            if not uiState.combatGroups.pvp.Visible then
                uiState.closeAimWindow()
            end
        end)
    end)()
end
local inventoryButton, updateInventory =
    createToggle("Inventory", 4, inventoryEnabled, uiState.hlSettings,
        "Shows what every player is holding above their head.", true)
local allButton, updateAll =
    uiState.makeHlPill("All", 1, highlightAllEnabled,
        "Highlights every player, including those without a role.")
local roleButton, updateRole =
    uiState.makeHlPill("Danger only", 2, roleEnabled,
        "Colors players by role: Knife, Gun, Seeker, Bomb, ForceField.")
local scrapButton, updateScrap =
    createToggle("Scrap ESP", 2, scrapEnabled, uiState.visualsGroups.game,
        "Highlights scrap piles and labels them (Cloth / Metal / Wood).")
local simonButton, updateSimon =
    createToggle("Auto Simon", 11, simonEnabled, uiState.combatGroups.main,
        "Automatically reacts to Simon Says commands.")

uiState.simonOpts = {
    deathOrder = true, mines = true, duel = true,
    crouch = true, jump = true, dance = true, sprint = true,
    dontMove = true, move = true, walk = true, findSeat = true,
    blockFake = true, mazeMap = true,
}
for key, value in pairs(uiState.simonOptsSaved or {}) do
    if uiState.simonOpts[key] ~= nil then
        uiState.simonOpts[key] = value
    end
end
do
    local SIMON_OPT_LIST = {
        { "deathOrder", "Death Order", "Death Order: Highlights + Aim lock + Auto Shoot." },
        { "dontMove", "Block on \"Dont Move\"", "Blocks movement keys when Simon says 'don't move'." },
        { "move", "Block on \"Move\"", "Blocks movement keys on 'move' commands." },
        { "crouch", "Auto crouch", "Auto crouch on 'Simon says crouch'." },
        { "jump", "Auto Jump", "Auto jump on 'Simon says jump'." },
        { "dance", "Auto Dance", "Auto dance on 'Simon says dance'." },
        { "sprint", "Sprint", "Auto sprint on 'Simon says sprint'." },
        { "walk", "Auto Sprint Block", "Blocks sprint (Shift) on 'walk' commands." },
        { "findSeat", "Auto Musical chairs block", "Seat barrier + input lock on 'find a seat'." },
        { "mines", "Auto mine field ESP", "Turns Mine field ESP on for 'memorize the mines'." },
        { "mazeMap", "Auto Maze ESP", "Turns Maze ESP on when the timer drops below 4 s on 'memorize the way out'." },
        { "duel", "Duel target", "Aim lock + Auto Shoot when your name + duel is called." },
        { "blockFake", "Block fake dance/sprint", "Blocks dance/sprint when Simon did NOT say it." },
    }
    local WIN_W = 210
    local GAP = 8
    local OPEN_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local CLOSE_INFO = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

    local win = Instance.new("CanvasGroup")
    win.Name = "SimonSettingsWindow"
    win.Size = UDim2.new(0, WIN_W, 0, 0)
    win.AutomaticSize = Enum.AutomaticSize.Y
    win.BackgroundColor3 = COLORS.panel
    win.BorderSizePixel = 0
    win.GroupTransparency = 1
    win.Visible = false
    win.ZIndex = 2
    win.Parent = gui
    addCorner(win, 10)
    addStroke(win, 0.3)
    local winPad = Instance.new("UIPadding")
    winPad.PaddingTop = UDim.new(0, 6)
    winPad.PaddingBottom = UDim.new(0, 6)
    winPad.PaddingLeft = UDim.new(0, 6)
    winPad.PaddingRight = UDim.new(0, 6)
    winPad.Parent = win
    local winLayout = Instance.new("UIListLayout")
    winLayout.SortOrder = Enum.SortOrder.LayoutOrder
    winLayout.Padding = UDim.new(0, 3)
    winLayout.Parent = win
    local winScale = Instance.new("UIScale")
    winScale.Scale = 0.94
    winScale.Parent = win

    local title = Instance.new("TextLabel")
    title.Name = "Title"
    title.LayoutOrder = 0
    title.Size = UDim2.new(1, 0, 0, 20)
    title.BackgroundTransparency = 1
    title.FontFace = FontKit.Bold
    title.TextSize = 13
    title.TextColor3 = COLORS.muted
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Text = "Auto Simon settings"
    title.ZIndex = 4
    title.Parent = win
    local titlePad = Instance.new("UIPadding")
    titlePad.PaddingLeft = UDim.new(0, 4)
    titlePad.Parent = title
    onRepaint(function()
        win.BackgroundColor3 = COLORS.panel
        title.TextColor3 = COLORS.muted
    end)

    for i, opt in ipairs(SIMON_OPT_LIST) do
        local key = opt[1]
        local btn, upd = createToggle(opt[2], i, uiState.simonOpts[key], win, opt[3], true)
        btn.Activated:Connect(function()
            uiState.simonOpts[key] = not uiState.simonOpts[key]
            upd(uiState.simonOpts[key])
            saveBlacklist()
        end)
    end

    local function place()
        if not win.Visible then
            return
        end
        local fPos, fSize = frame.AbsolutePosition, frame.AbsoluteSize
        local view = gui.AbsoluteSize
        local onRight = fPos.X + fSize.X + GAP + WIN_W <= view.X
        win.AnchorPoint = Vector2.new(onRight and 0 or 1, 0)
        local x = onRight and (fPos.X + fSize.X + GAP) or (fPos.X - GAP)
        local y = math.clamp(fPos.Y, 0, math.max(0, view.Y - win.AbsoluteSize.Y))
        win.Position = UDim2.fromOffset(x, y)
    end
    frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
    frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
    win:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

    local run = 0
    local isOpen = false
    local function setOpen(open)
        if open == isOpen then
            return
        end
        isOpen = open
        run += 1
        local this = run
        if open then
            win.Visible = true
            place()
            TweenService:Create(win, OPEN_INFO, { GroupTransparency = 0 }):Play()
            TweenService:Create(winScale, OPEN_INFO, { Scale = 1 }):Play()
        elseif win.Visible then
            local tween = TweenService:Create(win, CLOSE_INFO, { GroupTransparency = 1 })
            TweenService:Create(winScale, CLOSE_INFO, { Scale = 0.94 }):Play()
            tween.Completed:Connect(function()
                if run == this then
                    win.Visible = false
                end
            end)
            tween:Play()
        end
    end

    local gearAsset = uiState.gearAsset
    local gear = Instance.new("TextButton")
    gear.Name = "SimonSettingsButton"
    gear.AnchorPoint = Vector2.new(1, 0.5)
    gear.Position = UDim2.new(1, -50, 0.5, 0)
    gear.Size = UDim2.fromOffset(24, 24)
    gear.BackgroundColor3 = COLORS.panel
    gear.BorderSizePixel = 0
    gear.AutoButtonColor = false
    gear.Text = ""
    gear.ZIndex = 4
    gear.Parent = simonButton
    uiState.bindDependent(simonButton, { gear })
    addCorner(gear, 6)
    addPressEffect(gear)
        local gearIcon
    local gearFallback = {}
    if gearAsset then
        gearIcon = Instance.new("ImageLabel")
        gearIcon.BackgroundTransparency = 1
        gearIcon.Image = gearAsset
        gearIcon.ScaleType = Enum.ScaleType.Fit
    else
        gearIcon = Instance.new("Frame")
        gearIcon.BackgroundTransparency = 1
        local ring = Instance.new("Frame")
        ring.AnchorPoint = Vector2.new(0.5, 0.5)
        ring.Position = UDim2.fromScale(0.5, 0.5)
        ring.Size = UDim2.fromOffset(12, 12)
        ring.BackgroundTransparency = 1
        ring.BorderSizePixel = 0
        ring.ZIndex = 4
        ring.Parent = gearIcon
        addCorner(ring, 6, true)
        local ringStroke = Instance.new("UIStroke")
        ringStroke.Thickness = 3
        ringStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        ringStroke.Parent = ring
        table.insert(gearFallback, ringStroke)
        for i = 0, 3 do
            local tooth = Instance.new("Frame")
            tooth.AnchorPoint = Vector2.new(0.5, 0.5)
            tooth.Position = UDim2.fromScale(0.5, 0.5)
            tooth.Size = UDim2.fromOffset(18, 3)
            tooth.Rotation = i * 45
            tooth.BorderSizePixel = 0
            tooth.ZIndex = 4
            tooth.Parent = gearIcon
            table.insert(gearFallback, tooth)
        end
    end
    gearIcon.AnchorPoint = Vector2.new(0.5, 0.5)
    gearIcon.Position = UDim2.fromScale(0.5, 0.5)
    gearIcon.Size = UDim2.fromOffset(18, 18)
    gearIcon.ZIndex = 4
    gearIcon.Active = false
    gearIcon.Parent = gear

    local GEAR_TWEEN = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    local gearHover = false
    local function paintGear(animate)
        local color = isOpen and COLORS.accent or (gearHover and COLORS.text or COLORS.muted)
        if gearAsset then
            if animate then
                TweenService:Create(gearIcon, TWEEN_FAST, { ImageColor3 = color }):Play()
            else
                gearIcon.ImageColor3 = color
            end
        else
            for _, part in ipairs(gearFallback) do
                if part:IsA("UIStroke") then
                    part.Color = color
                else
                    part.BackgroundColor3 = color
                end
            end
        end
    end
    paintGear(false)
    onRepaint(function()
        gear.BackgroundColor3 = COLORS.panel
        paintGear(false)
    end)
    gear.MouseEnter:Connect(function()
        gearHover = true
        paintGear(true)
    end)
    gear.MouseLeave:Connect(function()
        gearHover = false
        paintGear(true)
    end)
    local function applyOpen(state)
        if state == isOpen then
            return
        end
        setOpen(state)
        paintGear(true)
        TweenService:Create(gearIcon, GEAR_TWEEN, { Rotation = state and 90 or 0 }):Play()
    end
    gear.Activated:Connect(function()
        uiState.playUiSound("click")
        applyOpen(not isOpen)
    end)
    function uiState.closeSimonWindow()
        applyOpen(false)
    end
    frame:GetPropertyChangedSignal("Visible"):Connect(function()
        if not frame.Visible then
            applyOpen(false)
        end
    end)
    uiState.combatGroups.main:GetPropertyChangedSignal("Visible"):Connect(function()
        if not uiState.combatGroups.main.Visible then
            applyOpen(false)
        end
    end)
end
local minesButton, updateMines =
    createToggle("Mine field ESP", 1, minesEnabled, uiState.visualsGroups.game,
        "Highlights parts whose name contains 'mine' or 'eye'.")
do
    local MAP_WHITE = Color3.fromRGB(205, 240, 212)
    local MAP_BLACK = Color3.fromRGB(44, 50, 52)
    local MAP_TOLERANCE = 6
    local DOOR_COLOR = Color3.fromRGB(0, 255, 80)   -- biale elementy mapy (drzwi)
    local GATE_COLOR = Color3.fromRGB(255, 220, 0)  -- kazdy inny kolor niz biel/czern (gate)
    local mapUpdate = nil
    local highlights = {}

    local function clearHighlights()
        for _, highlight in ipairs(highlights) do
            highlight:Destroy()
        end
        highlights = {}
    end

    local function colorMatch(a, b, tol)
        return math.abs(a.R * 255 - b.R * 255) <= tol
            and math.abs(a.G * 255 - b.G * 255) <= tol
            and math.abs(a.B * 255 - b.B * 255) <= tol
    end

    local function addHighlight(target, color)
        local highlight = Instance.new("Highlight")
        highlight.Name = "MazeDoorHighlight"
        highlight.Adornee = target
        highlight.FillColor = color
        highlight.FillTransparency = 0.45
        highlight.OutlineColor = color
        highlight.OutlineTransparency = 0
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Parent = gui
        table.insert(highlights, highlight)
    end

    -- E_1_1__1_2 (mapa) -> D_1_1__1_2 (workspace.MazeArena.Doors)
    local function findDoor(doors, name)
        local rest = string.match(name, "^E_(.+)$")
        if rest then
            return doors:FindFirstChild("D_" .. rest), rest
        end
        return doors:FindFirstChild(name) or doors:FindFirstChild("D_" .. name), name
    end

    local function buildMap()
        local mapRoot, doors = nil, nil
        local okFind = pcall(function()
            mapRoot = workspace.MazeArena.MapBoardW.Map
            doors = workspace.MazeArena:FindFirstChild("Doors")
        end)
        if not okFind or not mapRoot then
            notify("Map not found: Workspace.MazeArena.MapBoardW.Map", Color3.fromRGB(255, 90, 90))
            return false
        end
        if not doors then
            notify("Doors not found: Workspace.MazeArena.Doors", Color3.fromRGB(255, 90, 90))
            return false
        end

        clearHighlights()
        local seen = {}
        local whiteCount, gateCount = 0, 0
        for _, obj in ipairs(mapRoot:GetDescendants()) do
            if obj:IsA("GuiObject") and obj.Visible
                and obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.Y > 0
                and obj.BackgroundTransparency < 1 then
                local c = obj.BackgroundColor3
                local isBlack = colorMatch(c, MAP_BLACK, MAP_TOLERANCE)
                local isWhite = colorMatch(c, MAP_WHITE, MAP_TOLERANCE) and not isBlack
                if not isBlack then
                    local door, key = findDoor(doors, obj.Name)
                    if door and not seen[key] then
                        seen[key] = true
                        if isWhite then
                            addHighlight(door, DOOR_COLOR)
                            whiteCount += 1
                        else
                            -- zolty: tylko dziecko "Gate" w D_..., nie caly obiekt
                            local okGate, gate = pcall(function()
                                return door.Gate
                            end)
                            if okGate and gate then
                                addHighlight(gate, GATE_COLOR)
                                gateCount += 1
                            end
                        end
                    end
                end
            end
        end

        if #highlights == 0 then
            notify("Maze ESP: no matching doors found", Color3.fromRGB(255, 90, 90))
            return false
        end
        return true
    end

    local function buildMapWithRetry()
        -- MazeArena and its ScreenGui can appear a few frames apart.
        for attempt = 1, 3 do
            local ok, built = pcall(buildMap)
            if ok and built == true then
                return true
            end
            if attempt < 3 then
                task.wait(0.15)
            end
        end
        return false
    end

    local button, update = createToggle(
        "Maze ESP", 6, false, uiState.visualsGroups.game,
        "Highlights maze doors from MazeArena.MapBoardW.Map: white = green, any other (non-black) color = yellow gate. Click again to clear."
    )
    mapUpdate = update
    uiState.mazeMapOn = false
    uiState.mazeMapSet = function(state)
        uiState.mazeMapOn = state and true or false
        if uiState.mazeMapOn then
            task.defer(function()
                uiState.mazeMapOn = buildMapWithRetry()
                update(uiState.mazeMapOn)
                if uiState.gameMazeUpdate then
                    uiState.gameMazeUpdate(uiState.mazeMapOn)
                end
            end)
        else
            clearHighlights()
            update(false)
            if uiState.gameMazeUpdate then
                uiState.gameMazeUpdate(false)
            end
        end
        return uiState.mazeMapOn
    end
    button.Activated:Connect(function()
        uiState.mazeMapSet(not uiState.mazeMapOn)
    end)
    -- uzywane przez 'memorize the way out' (zawsze przebudowuje highlighty)
    uiState.mazeMapBuild = function()
        task.defer(function()
            uiState.mazeMapOn = buildMapWithRetry()
            update(uiState.mazeMapOn)
            if uiState.gameMazeUpdate then
                uiState.gameMazeUpdate(uiState.mazeMapOn)
            end
        end)
    end
end
do
    local mazeGameButton, mazeGameUpdate = createToggle(
        "Maze ESP", 1, false, uiState.gameGroups.maze,
        "Map-specific Maze ESP from the Visuals tab."
    )
    uiState.gameMazeUpdate = mazeGameUpdate
    mazeGameButton.Activated:Connect(function()
        local enabled = uiState.mazeMapSet and uiState.mazeMapSet(not uiState.mazeMapOn)
        mazeGameUpdate(enabled == true)
    end)

    local mineGameButton, mineGameUpdate = createToggle(
        "Mine field ESP", 1, minesEnabled, uiState.gameGroups.noMansLand,
        "Map-specific Mine field ESP from the Visuals tab."
    )
    uiState.gameMineUpdate = mineGameUpdate
    mineGameButton.Activated:Connect(function()
        if uiState.minesSet then
            mineGameUpdate(uiState.minesSet(not minesEnabled) == true)
        end
    end)

    -- Maze and Mine field are now owned by the Game tab. Remove the old
    -- duplicate rows from Visuals while keeping their runtime connections.
    for _, rowName in ipairs({ "Maze ESPToggle", "Mine field ESPToggle" }) do
        local oldRow = uiState.visualsGroups.game:FindFirstChild(rowName)
        if oldRow then
            oldRow:Destroy()
        end
    end
end
do
    local button, update = createToggle(
        "Better Leaderboard", 5, false, uiState.visualsGroups.game,
        "Replaces the Roblox player list with People / Wins / Rank / RP / Cell. Tab shows or hides it."
    )
    uiState.betterLbButton = button
    uiState.betterLbUpdate = update
end
do
    local button, update = createToggle(
        "Hearts", 1, true, uiState.hlSettings,
        "Shows 'Lives: N' above highlighted players (read from Players.<player>.Lives).", true
    )
    uiState.heartsButton = button
    uiState.heartsUpdate = update
end
do
    local button, update = createToggle(
        "3D Lines", 8, false, uiState.hlSettings,
        "Draws 3D lines from you to highlighted players; line color matches their highlight.", true
    )
    uiState.linesButton = button
    uiState.linesUpdate = update
end
do
    local button, update = createToggle(
        "Rank", 2, false, uiState.hlSettings,
        "Shows RankName and RankRP on one line above highlighted players.", true
    )
    uiState.rankButton = button
    uiState.rankUpdate = update
end
do
    local button, update = createToggle(
        "Wins & Level", 3, false, uiState.hlSettings,
        "Shows OwnWins lv.Level above highlighted players.", true
    )
    uiState.winsButton = button
    uiState.winsUpdate = update
end
do
    uiState.showDevice = false
    local button, update = createToggle(
        "Device", 5, false, uiState.hlSettings,
        "Shows the player's DeviceClass above highlighted players.", true
    )
    uiState.deviceButton = button
    uiState.deviceUpdate = update
end
do
    uiState.showAge = false
    local button, update = createToggle(
        "Account Age", 6, false, uiState.hlSettings,
        "Shows the player's AccountAge (in days) above highlighted players.", true
    )
    uiState.ageButton = button
    uiState.ageUpdate = update
end
do
    uiState.showCell = false
    local button, update = createToggle(
        "Assigned Cell", 7, false, uiState.hlSettings,
        "Shows the player's AssignedCell above highlighted players.", true
    )
    uiState.cellButton = button
    uiState.cellUpdate = update
end
local paletteFrame = Instance.new("Frame")
paletteFrame.Name = "ColorPalette"
paletteFrame.Size = UDim2.fromOffset(168, 116)
paletteFrame.BackgroundColor3 = COLORS.panel
paletteFrame.BorderSizePixel = 0
paletteFrame.ZIndex = 20
paletteFrame.Visible = false
paletteFrame.Parent = gui
addCorner(paletteFrame, 10)
local paletteStroke = Instance.new("UIStroke")
paletteStroke.Color = COLORS.border
paletteStroke.Thickness = 1
paletteStroke.Parent = paletteFrame
onRepaint(function()
    paletteFrame.BackgroundColor3 = COLORS.panel
    paletteStroke.Color = COLORS.border
end)
local paletteGrid = Instance.new("UIGridLayout")
paletteGrid.CellSize = UDim2.fromOffset(22, 22)
paletteGrid.CellPadding = UDim2.fromOffset(4, 4)
paletteGrid.SortOrder = Enum.SortOrder.LayoutOrder
paletteGrid.Parent = paletteFrame
local palettePadding = Instance.new("UIPadding")
palettePadding.PaddingTop = UDim.new(0, 8)
palettePadding.PaddingLeft = UDim.new(0, 8)
palettePadding.PaddingRight = UDim.new(0, 8)
palettePadding.PaddingBottom = UDim.new(0, 8)
palettePadding.Parent = paletteFrame
do
    local picker = Instance.new("Frame")
    picker.Name = "RgbPicker"
    picker.Size = UDim2.fromOffset(196, 176)
    picker.BackgroundColor3 = COLORS.panel
    picker.BorderSizePixel = 0
    picker.ZIndex = 22
    picker.Visible = false
    picker.Parent = gui
    addCorner(picker, 10)
    local pickerStroke = Instance.new("UIStroke")
    pickerStroke.Color = COLORS.border
    pickerStroke.Thickness = 1
    pickerStroke.Parent = picker
    onRepaint(function()
        picker.BackgroundColor3 = COLORS.panel
        pickerStroke.Color = COLORS.border
    end)
    local preview = Instance.new("Frame")
    preview.Position = UDim2.fromOffset(10, 10)
    preview.Size = UDim2.fromOffset(40, 26)
    preview.BorderSizePixel = 0
    preview.ZIndex = 23
    preview:SetAttribute("NoTheme", true)
    preview.Parent = picker
    addCorner(preview, 6)
    local hexBox = Instance.new("TextBox")
    hexBox.Position = UDim2.fromOffset(58, 10)
    hexBox.Size = UDim2.new(1, -68, 0, 26)
    hexBox.BackgroundColor3 = COLORS.row
    hexBox.BorderSizePixel = 0
    hexBox.ClearTextOnFocus = false
    hexBox.FontFace = FontKit.Medium
    hexBox.TextSize = 15
    hexBox.TextColor3 = COLORS.text
    hexBox.PlaceholderText = "#RRGGBB"
    hexBox.ZIndex = 23
    hexBox.Parent = picker
    addCorner(hexBox, 6)
    onRepaint(function()
        hexBox.BackgroundColor3 = COLORS.row
        hexBox.TextColor3 = COLORS.text
    end)
    local current = Color3.new(1, 1, 1)
    local onChangeCb = nil
    local channelRows = {}
    local dragging = nil     local dragConn = nil
    local CHANNELS = {
        { name = "R", color = Color3.fromRGB(255, 90, 90) },
        { name = "G", color = Color3.fromRGB(90, 220, 110) },
        { name = "B", color = Color3.fromRGB(90, 150, 255) },
    }
    local function channelValue(index)
        if index == 1 then
            return math.floor(current.R * 255 + 0.5)
        elseif index == 2 then
            return math.floor(current.G * 255 + 0.5)
        end
        return math.floor(current.B * 255 + 0.5)
    end
    local function refreshUi(skipHex)
        preview.BackgroundColor3 = current
        for index, row in ipairs(channelRows) do
            local value = channelValue(index)
            local alpha = value / 255
            row.fill.Size = UDim2.new(alpha, 0, 1, 0)
            row.knob.Position = UDim2.new(alpha, 0, 0.5, 0)
            row.value.Text = tostring(value)
        end
        if not skipHex then
            hexBox.Text = string.format(
                "#%02X%02X%02X",
                channelValue(1), channelValue(2), channelValue(3)
            )
        end
    end
    local function fire(final)
        if onChangeCb then
            onChangeCb(current, final)
        end
    end
    local function setChannel(index, value)
        local r, g, b = channelValue(1), channelValue(2), channelValue(3)
        value = math.clamp(math.floor(value + 0.5), 0, 255)
        if index == 1 then
            r = value
        elseif index == 2 then
            g = value
        else
            b = value
        end
        current = Color3.fromRGB(r, g, b)
        refreshUi(false)
        fire(false)
    end
    local function stopDrag()
        if dragConn then
            dragConn:Disconnect()
            dragConn = nil
        end
        if dragging then
            dragging = nil
            fire(true)
        end
    end
    for index, channel in ipairs(CHANNELS) do
        local y = 46 + (index - 1) * 28
        local label = Instance.new("TextLabel")
        label.Position = UDim2.fromOffset(10, y)
        label.Size = UDim2.fromOffset(14, 20)
        label.BackgroundTransparency = 1
        label.FontFace = FontKit.SemiBold
        label.TextSize = 14
        label.TextColor3 = channel.color
        label.Text = channel.name
        label.ZIndex = 23
        label.Parent = picker
        label:SetAttribute("NoTheme", true)
                local hit = Instance.new("TextButton")
        hit.Position = UDim2.fromOffset(28, y)
        hit.Size = UDim2.new(1, -74, 0, 20)
        hit.BackgroundTransparency = 1
        hit.Text = ""
        hit.AutoButtonColor = false
        hit.ZIndex = 23
        hit.Parent = picker
        local track = Instance.new("Frame")
        track.AnchorPoint = Vector2.new(0, 0.5)
        track.Position = UDim2.fromScale(0, 0.5)
        track.Size = UDim2.new(1, 0, 0, 6)
        track.BackgroundColor3 = COLORS.switchOff
        track.BorderSizePixel = 0
        track.ZIndex = 23
        track.Parent = hit
        addCorner(track, 3)
        local fill = Instance.new("Frame")
        fill.Size = UDim2.fromScale(0, 1)
        fill.BackgroundColor3 = channel.color
        fill.BorderSizePixel = 0
        fill.ZIndex = 24
        fill.Parent = track
        fill:SetAttribute("NoTheme", true)
        addCorner(fill, 3)
        local knob = Instance.new("Frame")
        knob.AnchorPoint = Vector2.new(0.5, 0.5)
        knob.Size = UDim2.fromOffset(14, 14)
        knob.BackgroundColor3 = Color3.fromRGB(245, 245, 248)
        knob.BorderSizePixel = 0
        knob.ZIndex = 25
        knob.Parent = track
        knob:SetAttribute("NoTheme", true)
        addCorner(knob, 7, true)
        onRepaint(function()
            track.BackgroundColor3 = COLORS.switchOff
        end)
        local valueLabel = Instance.new("TextLabel")
        valueLabel.AnchorPoint = Vector2.new(1, 0)
        valueLabel.Position = UDim2.new(1, -10, 0, y)
        valueLabel.Size = UDim2.fromOffset(34, 20)
        valueLabel.BackgroundTransparency = 1
        valueLabel.FontFace = FontKit.SemiBold
        valueLabel.TextSize = 14
        valueLabel.TextColor3 = COLORS.muted
        valueLabel.TextXAlignment = Enum.TextXAlignment.Right
        valueLabel.ZIndex = 23
        valueLabel.Parent = picker
        onRepaint(function()
            valueLabel.TextColor3 = COLORS.muted
        end)
        channelRows[index] = { fill = fill, knob = knob, value = valueLabel }
        local function fromInput(positionX)
            local alpha = math.clamp(
                (positionX - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1),
                0, 1
            )
            setChannel(index, alpha * 255)
        end
        hit.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch
            then
                dragging = index
                fromInput(input.Position.X)
                if dragConn then
                    dragConn:Disconnect()
                end
                dragConn = UserInputService.InputChanged:Connect(function(changed)
                    if dragging == index
                        and (changed.UserInputType == Enum.UserInputType.MouseMovement
                            or changed.UserInputType == Enum.UserInputType.Touch)
                    then
                        fromInput(changed.Position.X)
                    end
                end)
            end
        end)
    end
    UserInputService.InputEnded:Connect(function(input)
        if dragging
            and (input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch)
        then
            stopDrag()
        end
    end)
        hexBox.FocusLost:Connect(function()
        local text = hexBox.Text:gsub("#", ""):gsub("%s", "")
        local r, g, b = text:match("^(%x%x)(%x%x)(%x%x)$")
        if r then
            current = Color3.fromRGB(
                tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
            )
            refreshUi(false)
            fire(true)
        else
            refreshUi(false)         end
    end)
    local doneButton = Instance.new("TextButton")
    doneButton.AnchorPoint = Vector2.new(0.5, 1)
    doneButton.Position = UDim2.new(0.5, 0, 1, -10)
    doneButton.Size = UDim2.new(1, -20, 0, 26)
    doneButton.BackgroundColor3 = COLORS.accent
    doneButton.BorderSizePixel = 0
    doneButton.AutoButtonColor = false
    doneButton.FontFace = FontKit.SemiBold
    doneButton.TextSize = 14
    doneButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    doneButton.Text = "Done"
    doneButton.ZIndex = 23
    doneButton.Parent = picker
    addCorner(doneButton, 6)
    addPressEffect(doneButton)
    onRepaint(function()
        doneButton.BackgroundColor3 = COLORS.accent
    end)
    function uiState.closeRgbPicker()
        stopDrag()
        picker.Visible = false
        onChangeCb = nil
    end
    doneButton.Activated:Connect(function()
        if onChangeCb then
            fire(true)
        end
        uiState.closeRgbPicker()
    end)
        function uiState.openRgbPicker(startColor, anchor, callback)
        stopDrag()
        onChangeCb = nil
        current = startColor
        refreshUi(false)
        onChangeCb = callback
        local viewport = workspace.CurrentCamera
            and workspace.CurrentCamera.ViewportSize
            or Vector2.new(1920, 1080)
        local pos = anchor.AbsolutePosition
        picker.Position = UDim2.fromOffset(
            math.max(4, pos.X - 204),
            math.clamp(pos.Y - 4, 4, viewport.Y - 184)
        )
        picker.Visible = true
    end
end
local PALETTE = {
    Color3.fromRGB(255, 60, 60),
    Color3.fromRGB(255, 150, 0),
    Color3.fromRGB(255, 230, 80),
    Color3.fromRGB(90, 230, 90),
    Color3.fromRGB(60, 200, 180),
    Color3.fromRGB(80, 160, 255),
    Color3.fromRGB(130, 90, 255),
    Color3.fromRGB(255, 80, 200),
    Color3.fromRGB(255, 255, 255),
    Color3.fromRGB(200, 200, 210),
    Color3.fromRGB(130, 130, 140),
    Color3.fromRGB(70, 70, 80),
    Color3.fromRGB(20, 20, 25),
    Color3.fromRGB(160, 120, 60),
    Color3.fromRGB(0, 255, 80),
    Color3.fromRGB(235, 60, 60),
    Color3.fromRGB(60, 130, 255),
    Color3.fromRGB(235, 235, 255),
}
local paletteSlot = nil
local function hidePalette()
    paletteSlot = nil
    paletteFrame.Visible = false
end
local function showPalette(slot, swatch)
    paletteSlot = slot
    paletteFrame.Visible = true
        local viewport = workspace.CurrentCamera
        and workspace.CurrentCamera.ViewportSize
        or Vector2.new(1920, 1080)
    local pos = swatch.AbsolutePosition
    paletteFrame.Position = UDim2.fromOffset(
        math.max(4, pos.X - 184),
        math.clamp(pos.Y - 4, 4, viewport.Y - 126)
    )
end
for index, color in ipairs(PALETTE) do
    local paletteSwatch = Instance.new("TextButton")
    paletteSwatch.Name = "PaletteColor" .. index
    paletteSwatch.LayoutOrder = index
    paletteSwatch.BackgroundColor3 = color
    paletteSwatch.BorderSizePixel = 0
    paletteSwatch.Text = ""
    paletteSwatch.AutoButtonColor = false
    paletteSwatch.ZIndex = 21
    paletteSwatch.Parent = paletteFrame
    addCorner(paletteSwatch, 11, true)
    local paletteSwatchStroke = Instance.new("UIStroke")
    paletteSwatchStroke.Color = COLORS.border
    paletteSwatchStroke.Transparency = 0.3
    paletteSwatchStroke.Thickness = 1
    paletteSwatchStroke.Parent = paletteSwatch
    paletteSwatch.Activated:Connect(function()
        if paletteSlot then
            paletteSlot.set(color)
                        if paletteSlot.swatch then
                paletteSlot.swatch.BackgroundColor3 = color
            end
                                    if refreshRoleHighlights then
                refreshRoleHighlights()
            end
            if clearScrapHighlights then
                clearScrapHighlights()
            end
                        saveBlacklist()
        end
        hidePalette()
    end)
end
do
    local customTile = Instance.new("TextButton")
    customTile.Name = "PaletteCustom"
    customTile.LayoutOrder = #PALETTE + 1
    customTile.BackgroundColor3 = Color3.new(1, 1, 1)
    customTile.BorderSizePixel = 0
    customTile.Text = ""
    customTile.AutoButtonColor = false
    customTile.ZIndex = 21
    customTile.Parent = paletteFrame
    customTile:SetAttribute("NoTheme", true)
    addCorner(customTile, 11, true)
    local rainbow = Instance.new("UIGradient")
    rainbow.Rotation = 45
    rainbow.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 60, 60)),
        ColorSequenceKeypoint.new(0.20, Color3.fromRGB(255, 200, 60)),
        ColorSequenceKeypoint.new(0.40, Color3.fromRGB(90, 230, 90)),
        ColorSequenceKeypoint.new(0.60, Color3.fromRGB(60, 200, 220)),
        ColorSequenceKeypoint.new(0.80, Color3.fromRGB(110, 110, 255)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 80, 200)),
    })
    rainbow.Parent = customTile
    customTile.Activated:Connect(function()
        local slot = paletteSlot
        if not slot then
            return
        end
        local anchor = slot.swatch or customTile
        hidePalette()
        uiState.openRgbPicker(slot.get(), anchor, function(color, final)
            slot.set(color)
            if slot.swatch then
                slot.swatch.BackgroundColor3 = color
            end
                        if final then
                if refreshRoleHighlights then
                    refreshRoleHighlights()
                end
                if clearScrapHighlights then
                    clearScrapHighlights()
                end
                saveBlacklist()
            end
        end)
    end)
    end
local COLOR_SLOTS = {
    {
        name = "Knife",
        get = function() return WEAPON_COLORS["knife"] end,
        set = function(color) WEAPON_COLORS["knife"] = color end,
    },
    {
        name = "Gun",
        get = function() return WEAPON_COLORS["gun"] end,
        set = function(color) WEAPON_COLORS["gun"] = color end,
    },
    {
        name = "Bomb",
        get = function() return WEAPON_COLORS["hotpotatobomb"] end,
        set = function(color) WEAPON_COLORS["hotpotatobomb"] = color end,
    },
    {
        name = "Seeker",
        get = function() return SEEKER_COLOR end,
        set = function(color) SEEKER_COLOR = color end,
    },
    {
        name = "Yard",
        get = function() return uiState.yardColor end,
        set = function(color) uiState.yardColor = color end,
    },
    {
        name = "ForceField",
        get = function() return FORCEFIELD_COLOR end,
        set = function(color) FORCEFIELD_COLOR = color end,
    },
    {
        name = "Scrap ESP",
        get = function() return SCRAP_COLOR end,
        set = function(color) SCRAP_COLOR = color end,
    },
    {
        name = "All players",
        get = function() return ALL_COLOR end,
        set = function(color) ALL_COLOR = color end,
    },
    {
        name = "Blacklist",
        get = function() return uiState.blacklistColor end,
        set = function(color) uiState.blacklistColor = color end,
    },
}
for slotOrder, slot in ipairs(COLOR_SLOTS) do
    local slotRow = Instance.new("Frame")
    slotRow.Name = slot.name .. "ColorRow"
    slotRow.LayoutOrder = slotOrder + 1
    slotRow.Size = UDim2.new(1, 0, 0, 22)
    slotRow.BackgroundColor3 = COLORS.row
    slotRow.BorderSizePixel = 0
    slotRow.ZIndex = 3
    slotRow.Parent = groups.colors
    addCorner(slotRow, 6)
    addHover(slotRow)
    onRepaint(function()
        slotRow.BackgroundColor3 = COLORS.row
    end)
    local nameLabel = Instance.new("TextLabel")
    nameLabel.Size = UDim2.new(1, -60, 1, 0)
    nameLabel.Position = UDim2.fromOffset(10, 0)
    nameLabel.BackgroundTransparency = 1
    nameLabel.FontFace = FontKit.Medium
    nameLabel.TextSize = 14
    nameLabel.TextColor3 = COLORS.text
    nameLabel.TextXAlignment = Enum.TextXAlignment.Left
    nameLabel.Text = slot.name
    nameLabel.ZIndex = 4
    nameLabel.Parent = slotRow
    onRepaint(function()
        nameLabel.TextColor3 = COLORS.text
    end)
    local swatch = Instance.new("TextButton")
    swatch.Name = "Swatch"
    swatch.AnchorPoint = Vector2.new(1, 0.5)
    swatch.Position = UDim2.new(1, -6, 0.5, 0)
    swatch.Size = UDim2.fromOffset(40, 20)
    swatch.BackgroundColor3 = slot.get()
    swatch.BorderSizePixel = 0
    swatch.Text = ""
    swatch.AutoButtonColor = false
    swatch.ZIndex = 4
    swatch.Parent = slotRow
    addCorner(swatch, 10, true)
    local swatchStroke = Instance.new("UIStroke")
    swatchStroke.Color = COLORS.border
    swatchStroke.Thickness = 1
    swatchStroke.Parent = swatch
    onRepaint(function()
        swatchStroke.Color = COLORS.border
    end)
    swatch.Activated:Connect(function()
        if paletteFrame.Visible and paletteSlot == slot then
            hidePalette()
        else
            if uiState.closeRgbPicker then
                uiState.closeRgbPicker()
            end
            showPalette(slot, swatch)
        end
    end)
        slot.swatch = swatch
end
do
    local cfg = groups.hlConfig
    local KNOB_IDLE = UDim2.fromOffset(10, 14)
    local KNOB_HELD = UDim2.fromOffset(14, 20)
    local makeSlider = uiState.makeSlider -- wspolna definicja (patrz buildSliderRow)
    local function percent(v)
        return string.format("%d%%", math.floor(v * 100 + 0.5))
    end
    local function styleChanged()
        if uiState.applyHighlightStyle then
            uiState.applyHighlightStyle()
        end
    end
    function uiState.addThemeSliders(parent, order)
        makeSlider(order, "UI opacity", 0.2, 1, 0.05,
            function() return uiState.uiOpacity or 1 end,
            function(v) uiState.uiOpacity = v end,
            percent,
            function() uiState.applyUiOpacity() end,
            "Panel transparency. 100% = solid, lower = see-through.",
            parent)
        makeSlider(order + 1, "UI scale", 0.7, 1.2, 0.05,
            function() return uiState.uiSize or 1 end,
            function(v) uiState.uiSize = v end,
            percent,
            function()
                if uiState.updateBaseScale then
                    uiState.updateBaseScale()
                end
            end,
            "Size of the whole panel. 100% = sharpest text. Limited to what fits on screen.",
            parent)
    end
    function uiState.resetThemeSliders()
        uiState.uiOpacity = 1
        uiState.applyUiOpacity()
        uiState.uiSize = 1
        if uiState.updateBaseScale then
            uiState.updateBaseScale()
        end
        for _, show in ipairs(uiState.sliderSyncers) do
            show()
        end
    end
    makeSlider(1, "Fill transparency", 0, 1, 0.05,
        function() return uiState.hlFillTransparency end,
        function(v) uiState.hlFillTransparency = v end,
        percent, styleChanged,
        "Transparency of the highlight fill. 100% = no fill, only the outline.")
    makeSlider(2, "Outline transparency", 0, 1, 0.05,
        function() return uiState.hlOutlineTransparency end,
        function(v) uiState.hlOutlineTransparency = v end,
        percent, styleChanged,
        "Transparency of the highlight outline. 0% = fully visible.")
    makeSlider(3, "Name size", 8, 20, 1,
        function() return uiState.nameSize end,
        function(v) uiState.nameSize = v end,
        function(v) return tostring(math.floor(v + 0.5)) end,
        function()
            if refreshRoleHighlights then
                refreshRoleHighlights()
            end
        end,
        "Text size of the name shown above highlighted players.")
    local matchButton, matchUpdate = createToggle(
        "Name matches highlight", 4, uiState.nameMatchColor, cfg,
        "When on, the name uses the highlight color. Turn off to pick your own Name Color."
    )
    local colorRow = Instance.new("Frame")
    colorRow.Name = "NameColorRow"
    colorRow.LayoutOrder = 5
    colorRow.Size = UDim2.new(1, 0, 0, 22)
    colorRow.BackgroundColor3 = COLORS.row
    colorRow.BorderSizePixel = 0
    colorRow.ZIndex = 3
    colorRow.Parent = cfg
    addCorner(colorRow, 6)
    addHover(colorRow)
    local colorLabel = Instance.new("TextLabel")
    colorLabel.Size = UDim2.new(1, -60, 1, 0)
    colorLabel.Position = UDim2.fromOffset(10, 0)
    colorLabel.BackgroundTransparency = 1
    colorLabel.FontFace = FontKit.Medium
    colorLabel.TextSize = 14
    colorLabel.TextColor3 = COLORS.text
    colorLabel.TextXAlignment = Enum.TextXAlignment.Left
    colorLabel.Text = "Name color"
    colorLabel.ZIndex = 4
    colorLabel.Parent = colorRow
    local colorSwatch = Instance.new("TextButton")
    colorSwatch.Name = "Swatch"
    colorSwatch.AnchorPoint = Vector2.new(1, 0.5)
    colorSwatch.Position = UDim2.new(1, -6, 0.5, 0)
    colorSwatch.Size = UDim2.fromOffset(40, 20)
    colorSwatch.BackgroundColor3 = uiState.nameColor
    colorSwatch.BorderSizePixel = 0
    colorSwatch.Text = ""
    colorSwatch.AutoButtonColor = false
    colorSwatch.ZIndex = 4
    colorSwatch.Parent = colorRow
    addCorner(colorSwatch, 10, true)
    local colorStroke = Instance.new("UIStroke")
    colorStroke.Color = COLORS.border
    colorStroke.Thickness = 1
    colorStroke.Parent = colorSwatch
        -- Nazwa ma wlasny kolor tylko gdy dopasowanie do highlightu jest wylaczone.
    uiState.bindDependent(matchButton, { { colorRow, "off" } })
    local nameSlot = {
        name = "Name color",
        get = function() return uiState.nameColor end,
        set = function(color) uiState.nameColor = color end,
        swatch = colorSwatch,
    }
    local function refreshColorRow()
        local dim = uiState.nameMatchColor
        colorLabel.TextTransparency = dim and 0.55 or 0
        colorSwatch.BackgroundTransparency = dim and 0.6 or 0
        colorSwatch.BackgroundColor3 = uiState.nameColor
    end
    refreshColorRow()
    onRepaint(function()
        colorRow.BackgroundColor3 = COLORS.row
        colorLabel.TextColor3 = COLORS.text
        colorStroke.Color = COLORS.border
    end)
    colorSwatch.Activated:Connect(function()
        if paletteFrame.Visible and paletteSlot == nameSlot then
            hidePalette()
        else
            if uiState.closeRgbPicker then
                uiState.closeRgbPicker()
            end
            showPalette(nameSlot, colorSwatch)
        end
    end)
    matchButton.Activated:Connect(function()
        uiState.nameMatchColor = not uiState.nameMatchColor
        matchUpdate(uiState.nameMatchColor)
        refreshColorRow()
        if refreshRoleHighlights then
            refreshRoleHighlights()
        end
        saveBlacklist()
    end)
    local resetButton = Instance.new("TextButton")
    resetButton.Name = "ResetHighlightConfig"
    resetButton.LayoutOrder = 6
    resetButton.Size = UDim2.new(1, 0, 0, 26)
    resetButton.BackgroundColor3 = COLORS.row
    resetButton.BorderSizePixel = 0
    resetButton.AutoButtonColor = false
    resetButton.FontFace = FontKit.SemiBold
    resetButton.TextSize = 14
    resetButton.TextColor3 = COLORS.text
    resetButton.Text = "Reset highlight settings"
    resetButton.ZIndex = 3
    resetButton.Parent = cfg
    addCorner(resetButton, 6)
    addDepth(resetButton)
    addHover(resetButton)
    addPressEffect(resetButton)
    onRepaint(function()
        resetButton.BackgroundColor3 = COLORS.row
        resetButton.TextColor3 = COLORS.text
    end)
    resetButton.Activated:Connect(function()
        uiState.hlFillTransparency = 0.4
        uiState.hlOutlineTransparency = 0
        uiState.nameSize = 11
        uiState.nameMatchColor = true
        uiState.nameColor = Color3.fromRGB(255, 255, 255)
        for _, show in ipairs(uiState.sliderSyncers) do
            show()
        end
        matchUpdate(true)
        refreshColorRow()
        styleChanged()
        if refreshRoleHighlights then
            refreshRoleHighlights()
        end
        saveBlacklist()
    end)
end
local antiLagButton, updateAntiLag =
    createToggle("Anti Lag", 10, false, uiState.visualsGroups.game,
        "Max FPS: removes lighting, textures, shadows, particles and effects. Everything is restored when off.")
do
    local button, update = createToggle(
        "Full Bright", 11, false, uiState.visualsGroups.game,
        "Maximum brightness: no darkness, fog or color tint - everything is lit. Restored when off."
    )
    uiState.fullBrightButton = button
    uiState.fullBrightUpdate = update
end
do
    local button, update = createToggle(
        "Free Emote Wheel", 2, uiState.emoteWheel == true, uiState.visualsGroups.players,
        "Opens the game's emote wheel with the key in the box. The chosen emote is played through the server."
    )
    uiState.emoteWheelButton = button
    uiState.emoteWheelUpdate = update
    uiState.attachKeyBox(button, "emoteKey", "Free Emote Wheel")
end
local blacklistButton = Instance.new("TextButton")
blacklistButton.Name = "BlacklistButton"
blacklistButton.LayoutOrder = 1
blacklistButton.Size = UDim2.new(1, 0, 0, 26)
blacklistButton.BackgroundColor3 = COLORS.row
blacklistButton.BorderSizePixel = 0
blacklistButton.AutoButtonColor = false
blacklistButton.FontFace = FontKit.SemiBold
blacklistButton.TextSize = 15
blacklistButton.Text = "Blacklist"
blacklistButton.TextColor3 = COLORS.text
blacklistButton.ZIndex = 3
blacklistButton.Parent = groups.blacklist
addCorner(blacklistButton, 6)
addDepth(blacklistButton)
addStroke(blacklistButton, 0.3)
addHover(blacklistButton)
addPressEffect(blacklistButton)
onRepaint(function()
    blacklistButton.BackgroundColor3 = COLORS.row
    blacklistButton.TextColor3 = COLORS.text
end)
do
    local button, update = createToggle(
        "Auto Pick Ups", 13, uiState.autoPrompt == true, uiState.combatGroups.main,
        "Instantly triggers every proximity prompt in range whose ActionText is 'Pick Up'."
    )
    uiState.autoPromptButton = button
    uiState.autoPromptUpdate = update
end
do
    local button, update = createToggle(
        "Anti Ragdoll Model", 21, false, uiState.combatGroups.main,
        "Press the key in the box or click to spawn a pipe that traps your character."
    )
    uiState.spawnModelButton = button
    uiState.spawnModelUpdate = update
    uiState.attachKeyBox(button, "spawnKey", "Anti Ragdoll Model")
end
do
    local KNOCKBACK_DAMP_TIME = 0.4
    local stateConn = nil
    local dampConn = nil
    uiState.ragdollTime = uiState.ragdollTime or 0.5
    -- 0 = knockback untouched, 1 = horizontal knockback fully cancelled
    if uiState.knockbackReduce == nil then
        uiState.knockbackReduce = 1
    end
    if uiState.ragdollTimeOn == nil then
        uiState.ragdollTimeOn = true
    end
    local function active()
        return uiState.ragdollTimeOn
    end
    local function stopDamp()
        if dampConn then
            dampConn:Disconnect()
            dampConn = nil
        end
    end
    local function startDamp(root, extra)
        if uiState.knockbackReduce <= 0 or not root then
            return
        end
        stopDamp()
        local character = root.Parent
        local startedAt = os.clock()
        local duration = (extra or 0) + KNOCKBACK_DAMP_TIME
        dampConn = RunService.Heartbeat:Connect(function()
            if not active() or not root.Parent or os.clock() - startedAt > duration then
                stopDamp()
                return
            end
            local keep = 1 - uiState.knockbackReduce
            -- all body parts: during a ragdoll the limbs fly off on their own
            for _, part in ipairs(character:GetDescendants()) do
                if part:IsA("BasePart") and not part.Anchored then
                    local v = part.AssemblyLinearVelocity
                    part.AssemblyLinearVelocity = Vector3.new(v.X * keep, v.Y, v.Z * keep)
                end
            end
        end)
    end
    local function isBadState(state)
        return state == Enum.HumanoidStateType.Ragdoll
            or state == Enum.HumanoidStateType.FallingDown
            or state == Enum.HumanoidStateType.PlatformStanding
    end
    local function recover(found)
        local character = found.Parent
        local root = character and character:FindFirstChild("HumanoidRootPart")
        found.PlatformStand = false
        found:ChangeState(Enum.HumanoidStateType.GettingUp)
        if root then
            root.Anchored = false
        end
        startDamp(root, 0)
    end
    local function handleBad(found)
        local wait_ = uiState.ragdollTimeOn and uiState.ragdollTime or 0
        -- cancel knockback already during the ragdoll, not only after getting up
        local rootNow = found.Parent and found.Parent:FindFirstChild("HumanoidRootPart")
        startDamp(rootNow, wait_)
        if wait_ <= 0 then
            recover(found)
            return
        end
        task.delay(wait_, function()
            if active() and found.Parent and isBadState(found:GetState()) then
                recover(found)
            end
        end)
    end
    local function detach()
        if stateConn then
            stateConn:Disconnect()
            stateConn = nil
        end
        stopDamp()
    end
    local function attach()
        detach()
        local character = player.Character
        local found = character and character:FindFirstChildOfClass("Humanoid")
        if not found then
            return
        end
        if isBadState(found:GetState()) then
            handleBad(found)
        end
        stateConn = found.StateChanged:Connect(function(_, newState)
            if active() and isBadState(newState) then
                handleBad(found)
            end
        end)
    end
    local function refresh()
        if active() then
            attach()
        else
            detach()
        end
    end
        player.CharacterAdded:Connect(function(character)
        if not active() then
            return
        end
        detach()
        task.spawn(function()
            character:WaitForChild("Humanoid", 10)
            if active() and player.Character == character then
                attach()
            end
        end)
    end)

    -- Ragdoll Time: toggle + slider (czas ragdolla w sekundach; 0 = bez ragdolla)
    local timeButton, timeUpdate = createToggle(
        "Ragdoll settings", 25, uiState.ragdollTimeOn, uiState.combatGroups.main,
        "Limits how long you stay ragdolled: you get up after the time set on the slider."
    )
    function uiState.ragdollTimeSet(state)
        uiState.ragdollTimeOn = state and true or false
        timeUpdate(uiState.ragdollTimeOn)
        if uiState.ragdollSlidersRefresh then
            uiState.ragdollSlidersRefresh()
        end
        refresh()
        return uiState.ragdollTimeOn
    end
    timeButton.Activated:Connect(function()
        local on = uiState.ragdollTimeSet(not uiState.ragdollTimeOn)
        saveBlacklist()
        if uiState.notify then
            uiState.notify(on and "Ragdoll settings on" or "Ragdoll settings off",
                on and Color3.fromRGB(80, 220, 120) or COLORS.muted)
        end
    end)
    if uiState.makeSlider then
        uiState.ragdollSliderRows = {}
        uiState.ragdollSliderRows[1] = uiState.makeSlider(26, "Ragdoll duration", 0, 3, 0.05,
            function() return uiState.ragdollTime end,
            function(v) uiState.ragdollTime = v end,
            function(v) return string.format("%.2fs", v) end,
            function() end,
            "How long (seconds) you stay ragdolled when Ragdoll Time is on. 0 = get up instantly.",
            uiState.combatGroups.main)
        uiState.ragdollSliderRows[2] = uiState.makeSlider(27, "Ragdoll knockback", 0, 1, 0.05,
            function() return uiState.knockbackReduce end,
            function(v) uiState.knockbackReduce = v end,
            function(v)
                if v <= 0 then
                    return "Off"
                end
                return string.format("-%d%%", math.floor(v * 100 + 0.5))
            end,
            function() end,
            "How much of the horizontal knockback is cancelled right after you get up from a ragdoll. Off = no change, -100% = no knockback.",
            uiState.combatGroups.main)
        function uiState.ragdollSlidersRefresh()
            for _, row in ipairs(uiState.ragdollSliderRows) do
                row.Visible = uiState.ragdollTimeOn == true
            end
        end
        uiState.ragdollSlidersRefresh()
    end
    refresh()

    function uiState.antiRagdollUnload()
        uiState.ragdollTimeOn = false
        detach()
    end
end

-- Bigger Hitboxes: expands other players' HumanoidRootPart using the Combat-tab slider.
-- Original size, transparency, and collision are restored when disabled or unloaded.
do
    local originals = setmetatable({}, { __mode = "k" }) -- part -> original properties
    local watched = {}     -- player -> { root, sizeConn, teamConn }
    local playerConns = {} -- player -> CharacterAdded connection
    local globalConns = {}
    local active = false

    local function restorePart(part)
        local data = originals[part]
        originals[part] = nil
        if data and part.Parent then
            pcall(function()
                part.Size = data.size
                part.Transparency = data.transparency
                part.CanCollide = data.canCollide
            end)
        end
    end

    local function restoreAll()
        for part in pairs(originals) do
            restorePart(part)
        end
    end

    -- Applies size / transparency / collision to one player's rootpart.
    local function applyToRoot(other, root)
        if uiState.isTeammate and uiState.isTeammate(other) then
            restorePart(root)
            return
        end
        if not originals[root] then
            originals[root] = {
                size = root.Size,
                transparency = root.Transparency,
                canCollide = root.CanCollide,
            }
        end
        local size = Vector3.new(uiState.rootSize, uiState.rootSize, uiState.rootSize)
        if root.Size ~= size then
            root.Size = size
        end
        local wantTransparency = uiState.rootShow ~= false and 0.7 or 1
        if root.Transparency ~= wantTransparency then
            root.Transparency = wantTransparency
        end
        if root.CanCollide then
            root.CanCollide = false
        end
    end

    local function unwatch(other)
        local w = watched[other]
        if w then
            watched[other] = nil
            w.sizeConn:Disconnect()
            w.teamConn:Disconnect()
            restorePart(w.root)
        end
    end

    -- Refresh happens ONLY when the rootpart's Size changes (GetPropertyChangedSignal).
    local function watchRoot(other, root)
        local w = watched[other]
        if w and w.root == root then
            return
        end
        unwatch(other)
        watched[other] = {
            root = root,
            sizeConn = root:GetPropertyChangedSignal("Size"):Connect(function()
                if uiState.rootSizeOn then
                    pcall(applyToRoot, other, root)
                end
            end),
            teamConn = other:GetPropertyChangedSignal("Team"):Connect(function()
                if uiState.rootSizeOn then
                    pcall(applyToRoot, other, root)
                end
            end),
        }
        pcall(applyToRoot, other, root)
    end

    local function attachPlayer(other)
        if other == player or playerConns[other] then
            return
        end
        local function onCharacter(char)
            task.spawn(function()
                local root = char:WaitForChild("HumanoidRootPart", 10)
                if active and root and root:IsA("BasePart") and other.Character == char then
                    watchRoot(other, root)
                end
            end)
        end
        playerConns[other] = other.CharacterAdded:Connect(onCharacter)
        if other.Character then
            onCharacter(other.Character)
        end
    end

    local function detachPlayer(other)
        local c = playerConns[other]
        if c then
            c:Disconnect()
            playerConns[other] = nil
        end
        unwatch(other)
    end

    -- Re-evaluates every tracked rootpart (slider / Show Rootpart / Blacklist Team changes).
    local function applyAll()
        for other, w in pairs(watched) do
            if w.root.Parent then
                pcall(applyToRoot, other, w.root)
            end
        end
    end

    local function refresh()
        if uiState.rootSizeOn then
            if not active then
                active = true
                globalConns[1] = Players.PlayerAdded:Connect(attachPlayer)
                globalConns[2] = Players.PlayerRemoving:Connect(detachPlayer)
                globalConns[3] = player:GetPropertyChangedSignal("Team"):Connect(applyAll)
                for _, other in ipairs(Players:GetPlayers()) do
                    attachPlayer(other)
                end
            end
            applyAll()
        else
            if active then
                active = false
                for _, c in ipairs(globalConns) do
                    c:Disconnect()
                end
                globalConns = {}
                for _, c in pairs(playerConns) do
                    c:Disconnect()
                end
                playerConns = {}
                for _, w in pairs(watched) do
                    w.sizeConn:Disconnect()
                    w.teamConn:Disconnect()
                end
                watched = {}
            end
            restoreAll()
        end
    end
    uiState.rootSizeRefresh = applyAll

    local rootButton, rootUpdate = createToggle(
        "Bigger Hitboxes", 30, uiState.rootSizeOn, uiState.combatGroups.pvp,
        "Enlarges other players' HumanoidRootPart; your own character is never changed (teammates excluded when Blacklist Team is on)."
    )
    local sizeRow = uiState.makeSlider(31, "Hitbox Size", 4, 30, 1,
        function() return uiState.rootSize end,
        function(v) uiState.rootSize = math.clamp(v, 4, 30) end,
        function(v) return string.format("%d", math.floor(v + 0.5)) end,
        function()
            if uiState.rootSizeOn then
                applyAll()
            end
        end,
        "The square size applied to other players' HumanoidRootPart while Bigger Hitboxes is enabled.",
        uiState.combatGroups.pvp)
    local showRootButton, showRootUpdate = createToggle(
        "Show Rootpart", 32, uiState.rootShow ~= false, uiState.combatGroups.pvp,
        "Shows the enlarged rootpart (semi-transparent box). Off = the hitbox is still bigger but the part stays invisible."
    )
    uiState.rootShowUpdate = showRootUpdate
    local function syncHitboxRows()
        local on = uiState.rootSizeOn == true
        sizeRow.Visible = on
        showRootButton.Visible = on
    end
    showRootButton.Activated:Connect(function()
        uiState.rootShow = not (uiState.rootShow ~= false)
        showRootUpdate(uiState.rootShow)
        if uiState.rootSizeOn then
            applyAll()
        end
        saveBlacklist()
    end)
    do
        local note = Instance.new("TextLabel")
        note.Name = "BiggerHitboxesNote"
        note.LayoutOrder = 29 -- above the Bigger Hitboxes toggle (30)
        note.Size = UDim2.new(1, 0, 0, 16)
        note.BackgroundTransparency = 1
        note.Text = "Doesnt work for gun / fists / push"
        note.FontFace = FontKit.Medium
        note.TextSize = 13
        note.TextColor3 = COLORS.muted -- onRepaint tylko rejestruje callback, wiec kolor ustawiamy od razu
        note.TextXAlignment = Enum.TextXAlignment.Left
        note.ZIndex = 4
        note.Parent = uiState.combatGroups.pvp
        local notePad = Instance.new("UIPadding")
        notePad.PaddingLeft = UDim.new(0, 12)
        notePad.Parent = note
        onRepaint(function()
            note.TextColor3 = COLORS.muted
        end)
    end
    function uiState.rootSizeSet(state)
        uiState.rootSizeOn = state and true or false
        rootUpdate(uiState.rootSizeOn)
        syncHitboxRows()
        refresh()
        return uiState.rootSizeOn
    end
    rootButton.Activated:Connect(function()
        local on = uiState.rootSizeSet(not uiState.rootSizeOn)
        saveBlacklist()
        if uiState.notify then
            uiState.notify(on and "Bigger Hitboxes on" or "Bigger Hitboxes off",
                on and Color3.fromRGB(80, 220, 120) or COLORS.muted)
        end
    end)
    syncHitboxRows()
    refresh()

    function uiState.rootSizeUnload()
        uiState.rootSizeOn = false
        refresh()
    end
end
do
    uiState.autoPunchOn = false
    uiState.autoPunchRadius = 6
    local AP_INTERVAL = 0.2
    local AP_TOOLS = { "Fists", "Knife" }
    local conn = nil
    local lastClick = 0
    local clicking = false

    local function hasToolEquipped()
        local char = player.Character
        if not char then
            return false
        end
        for _, toolName in ipairs(AP_TOOLS) do
            local tool = char:FindFirstChild(toolName)
            if tool and tool:IsA("Tool") then
                return true
            end
        end
        return false
    end

    local function playerInRadius()
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then
            return false
        end
        for _, other in ipairs(Players:GetPlayers()) do
            if other ~= player and not (uiState.isTeammate and uiState.isTeammate(other)) then
                local oChar = other.Character
                local oRoot = oChar and oChar:FindFirstChild("HumanoidRootPart")
                local oHum = oChar and oChar:FindFirstChildOfClass("Humanoid")
                if oRoot and oHum and oHum.Health > 0
                    and (oRoot.Position - root.Position).Magnitude <= uiState.autoPunchRadius
                then
                    return true
                end
            end
        end
        return false
    end

    local function clickScreenCenter()
        local camera = workspace.CurrentCamera
        if not camera or clicking then
            return
        end
        clicking = true
        local size = camera.ViewportSize
        local x, y = size.X / 2, size.Y / 2
        task.spawn(function()
            pcall(function()
                VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
            end)
            task.wait()
            pcall(function()
                VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
            end)
            clicking = false
        end)
    end

    local function tick()
        local now = os.clock()
        if now - lastClick < AP_INTERVAL then
            return
        end
        if hasToolEquipped() and playerInRadius() then
            lastClick = now
            clickScreenCenter()
        end
    end

    local punchButton, punchUpdate = createToggle(
        "Auto Hit", 34, false, uiState.combatGroups.pvp,
        "While Fists or Knife is equipped and a player is inside the radius, clicks the middle of the screen every 0.2 s."
    )
    local radiusRow = uiState.makeSlider(35, "Hit radius", 3, 30, 1,
        function() return uiState.autoPunchRadius end,
        function(v) uiState.autoPunchRadius = v end,
        function(v) return string.format("%d studs", math.floor(v + 0.5)) end,
        function() end,
        "How close (in studs) a player must be for Auto Hit to click.",
        uiState.combatGroups.pvp)
    radiusRow.Visible = false -- shown only while Auto Hit is on

    function uiState.autoPunchSet(state)
        uiState.autoPunchOn = state and true or false
        punchUpdate(uiState.autoPunchOn)
        radiusRow.Visible = uiState.autoPunchOn
        if conn then
            conn:Disconnect()
            conn = nil
        end
        if uiState.autoPunchOn then
            conn = RunService.Heartbeat:Connect(tick)
        end
        return uiState.autoPunchOn
    end
    punchButton.Activated:Connect(function()
        local on = uiState.autoPunchSet(not uiState.autoPunchOn)
        if uiState.notify then
            uiState.notify(on and "Auto Hit on" or "Auto Hit off",
                on and Color3.fromRGB(80, 220, 120) or COLORS.muted)
        end
    end)
    function uiState.autoPunchUnload()
        uiState.autoPunchSet(false)
    end
end
local dropdownButton = Instance.new("TextButton")
dropdownButton.Name = "TargetDropdown"
dropdownButton.LayoutOrder = 7
dropdownButton.Size = UDim2.new(1, 0, 0, 30)
dropdownButton.BackgroundColor3 = COLORS.row
dropdownButton.BorderSizePixel = 0
dropdownButton.Text = ""
dropdownButton.AutoButtonColor = false
dropdownButton.ZIndex = 3
dropdownButton.Parent = uiState.combatGroups.pvp
addCorner(dropdownButton, 6)
addDepth(dropdownButton)
addHover(dropdownButton)
local dropdownLabel = Instance.new("TextLabel")
dropdownLabel.Name = "TargetLabel"
dropdownLabel.Size = UDim2.new(1, -60, 1, 0)
dropdownLabel.Position = UDim2.fromOffset(12, 0)
dropdownLabel.BackgroundTransparency = 1
dropdownLabel.TextColor3 = COLORS.text
dropdownLabel.TextSize = 15
dropdownLabel.FontFace = FontKit.Medium
dropdownLabel.TextXAlignment = Enum.TextXAlignment.Left
dropdownLabel.TextTruncate = Enum.TextTruncate.AtEnd
dropdownLabel.RichText = true
dropdownLabel.Text = "Target   Any in FOV"
dropdownLabel.ZIndex = 4
dropdownLabel.Parent = dropdownButton
onRepaint(function()
    dropdownButton.BackgroundColor3 = COLORS.row
    dropdownLabel.TextColor3 = COLORS.text
end)
local dropdownArrow = Instance.new("TextLabel")
dropdownArrow.AnchorPoint = Vector2.new(1, 0.5)
dropdownArrow.Size = UDim2.fromOffset(16, 16)
dropdownArrow.Position = UDim2.new(1, -10, 0.5, 0) dropdownArrow.BackgroundTransparency = 1
dropdownArrow.Text = "▼"
dropdownArrow.Font = Enum.Font.Arial
dropdownArrow.TextSize = 8
dropdownArrow.TextColor3 = COLORS.muted
dropdownArrow.ZIndex = 4
dropdownArrow.Parent = dropdownButton
onRepaint(function()
    dropdownArrow.TextColor3 = COLORS.muted
end)
local listFrame = Instance.new("Frame")
listFrame.Name = "PlayerList"
listFrame.Size = UDim2.new(1, -24, 0, 290)
listFrame.Position = UDim2.fromOffset(12, 394)
listFrame.BackgroundColor3 = COLORS.panel
listFrame.BorderSizePixel = 0
listFrame.Visible = false
listFrame.ZIndex = 10
listFrame.Parent = uiState.content
addCorner(listFrame, 8)
do
    local dd = { query = "", maxHeight = 290 }
    uiState.dd = dd
        function dd.rgb(c)
        return string.format("rgb(%d,%d,%d)",
            math.floor(c.R * 255 + 0.5),
            math.floor(c.G * 255 + 0.5),
            math.floor(c.B * 255 + 0.5))
    end
    function dd.esc(s)
        s = string.gsub(s, "&", "&amp;")
        s = string.gsub(s, "<", "&lt;")
        s = string.gsub(s, ">", "&gt;")
        return s
    end
        function dd.matches(p)
        local q = dd.query
        if q == "" then
            return true
        end
        return string.find(string.lower(p.DisplayName), q, 1, true) ~= nil
            or string.find(string.lower(p.Name), q, 1, true) ~= nil
    end
    local listStroke = Instance.new("UIStroke")
    listStroke.Color = COLORS.border
    listStroke.Thickness = 1
    listStroke.Parent = listFrame
        local searchHolder = Instance.new("Frame")
    searchHolder.Name = "SearchHolder"
    searchHolder.Position = UDim2.fromOffset(6, 6)
    searchHolder.Size = UDim2.new(1, -12, 0, 28)
    searchHolder.BackgroundColor3 = COLORS.row
    searchHolder.BorderSizePixel = 0
    searchHolder.ZIndex = 11
    searchHolder.Parent = listFrame
    addCorner(searchHolder, 6)
    local searchStroke = Instance.new("UIStroke")
    searchStroke.Color = COLORS.border
    searchStroke.Thickness = 1
    searchStroke.Parent = searchHolder
    local searchBox = Instance.new("TextBox")
    searchBox.Name = "SearchBox"
    searchBox.Position = UDim2.fromOffset(10, 0)
    searchBox.Size = UDim2.new(1, -36, 1, 0)
    searchBox.BackgroundTransparency = 1
    searchBox.BorderSizePixel = 0
    searchBox.FontFace = FontKit.Medium
    searchBox.TextSize = 15
    searchBox.TextColor3 = COLORS.text
    searchBox.PlaceholderText = "Search player..."
    searchBox.PlaceholderColor3 = COLORS.muted
    searchBox.Text = ""
    searchBox.ClearTextOnFocus = false
    searchBox.TextXAlignment = Enum.TextXAlignment.Left
    searchBox.ZIndex = 12
    searchBox.Parent = searchHolder
    local clearBtn = Instance.new("TextButton")
    clearBtn.Name = "ClearSearch"
    clearBtn.AnchorPoint = Vector2.new(1, 0.5)
    clearBtn.Position = UDim2.new(1, -4, 0.5, 0)
    clearBtn.Size = UDim2.fromOffset(22, 22)
    clearBtn.BackgroundTransparency = 1
    clearBtn.AutoButtonColor = false
    clearBtn.FontFace = FontKit.Medium
    clearBtn.TextSize = 20
    clearBtn.Text = "×"
    clearBtn.TextColor3 = COLORS.muted
    clearBtn.Visible = false
    clearBtn.ZIndex = 13
    clearBtn.Parent = searchHolder
    searchBox.Focused:Connect(function()
        searchStroke.Color = COLORS.accent
    end)
    searchBox.FocusLost:Connect(function()
        searchStroke.Color = COLORS.border
    end)
    clearBtn.Activated:Connect(function()
        searchBox.Text = ""
        searchBox:CaptureFocus()
    end)
        local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "Scroll"
    scroll.Position = UDim2.fromOffset(0, 40)
    scroll.Size = UDim2.new(1, 0, 1, -40)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 3
    scroll.ScrollBarImageColor3 = COLORS.accent
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ZIndex = 11
    scroll.Parent = listFrame
    local listLayout = Instance.new("UIListLayout")
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Padding = UDim.new(0, 2)
    listLayout.Parent = scroll
    local listPadding = Instance.new("UIPadding")
    listPadding.PaddingTop = UDim.new(0, 2)
    listPadding.PaddingBottom = UDim.new(0, 4)
    listPadding.PaddingLeft = UDim.new(0, 6)
    listPadding.PaddingRight = UDim.new(0, 6)
    listPadding.Parent = scroll
        local emptyLabel = Instance.new("TextLabel")
    emptyLabel.Name = "Empty"
    emptyLabel.LayoutOrder = 1
    emptyLabel.Size = UDim2.new(1, 0, 0, 28)
    emptyLabel.BackgroundTransparency = 1
    emptyLabel.FontFace = FontKit.Regular
    emptyLabel.TextSize = 14
    emptyLabel.TextColor3 = COLORS.muted
    emptyLabel.Text = "No players found"
    emptyLabel.Visible = false
    emptyLabel.ZIndex = 12
    emptyLabel.Parent = scroll
        function dd.fit()
        local h = 40 + listLayout.AbsoluteContentSize.Y + 8
        listFrame.Size = UDim2.new(1, -24, 0, math.clamp(h, 96, dd.maxHeight))
    end
    listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(dd.fit)
        function dd.makeRow(rowName, order, text, active, textColor, onClick)
        local option = Instance.new("TextButton")
        option.Name = rowName
        option.LayoutOrder = order
        option.Size = UDim2.new(1, 0, 0, 28)
        option.BackgroundColor3 = active and COLORS.selected or COLORS.rowHover
        option.BackgroundTransparency = active and 0 or 1
        option.BorderSizePixel = 0
        option.AutoButtonColor = false
        option.RichText = true
        option.Text = text
        option.TextColor3 = textColor or COLORS.text
        option.TextSize = 14
        option.FontFace = active and FontKit.SemiBold or FontKit.Medium
        option.TextXAlignment = Enum.TextXAlignment.Left
        option.TextTruncate = Enum.TextTruncate.AtEnd
        option.ZIndex = 12
        option.Parent = scroll
        addCorner(option, 6)
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 12)
        pad.PaddingRight = UDim.new(0, 8)
        pad.Parent = option
        if active then
                        local bar = Instance.new("Frame")
            bar.AnchorPoint = Vector2.new(0, 0.5)
            bar.Position = UDim2.new(0, -9, 0.5, 0)
            bar.Size = UDim2.new(0, 3, 0.6, 0)
            bar.BackgroundColor3 = COLORS.accent
            bar.BorderSizePixel = 0
            bar.ZIndex = 13
            bar.Parent = option
            addCorner(bar, 2)
        else
            option.MouseEnter:Connect(function()
                TweenService:Create(option, TWEEN_FAST, { BackgroundTransparency = 0 }):Play()
            end)
            option.MouseLeave:Connect(function()
                TweenService:Create(option, TWEEN_FAST, { BackgroundTransparency = 1 }):Play()
            end)
        end
        if not dd.firstClick then
            dd.firstClick = onClick         end
        option.Activated:Connect(onClick)
        return option
    end
    dd.scroll = scroll
    dd.searchBox = searchBox
    dd.clearBtn = clearBtn
    dd.emptyLabel = emptyLabel
    onRepaint(function()
        listFrame.BackgroundColor3 = COLORS.panel
        listStroke.Color = COLORS.border
        searchHolder.BackgroundColor3 = COLORS.row
        searchStroke.Color = searchBox:IsFocused() and COLORS.accent or COLORS.border
        searchBox.TextColor3 = COLORS.text
        searchBox.PlaceholderColor3 = COLORS.muted
        clearBtn.TextColor3 = COLORS.muted
        emptyLabel.TextColor3 = COLORS.muted
        scroll.ScrollBarImageColor3 = COLORS.accent
    end)
end
local notify
do
local activeNotifications = {}
local NOTIF_WIDTH = 250
local NOTIF_HEIGHT = 50
local NOTIF_DURATION = 3
local NOTIF_GAP = 8
local NOTIF_BG_ALPHA = 0.14
local NOTIF_GREEN = Color3.fromRGB(80, 220, 120) local NOTIF_RED = Color3.fromRGB(255, 85, 85)    local NOTIF_WHITE = Color3.fromRGB(255, 255, 255)
local NOTIF_GREEN_TEXT = Color3.fromRGB(150, 232, 170)
local NOTIF_RED_TEXT = Color3.fromRGB(255, 150, 150)
local NOTIF_TITLE_TINT = 0.55
local function relayoutNotifications()
    for index, note in ipairs(activeNotifications) do
        local slotY = 12 + (index - 1) * (NOTIF_HEIGHT + NOTIF_GAP)
        TweenService:Create(note, TWEEN_FAST, {
            Position = UDim2.new(1, -(NOTIF_WIDTH + 12), 1, -(slotY + NOTIF_HEIGHT)),
        }):Play()
    end
end
function notify(text, textColor)
        if not notificationsEnabled then
        return
    end
    local index = #activeNotifications + 1
    local slotY = 12 + (index - 1) * (NOTIF_HEIGHT + NOTIF_GAP)
    local title = text
    local subtitle = nil
    local subtitleColor = nil
    local lineColor = COLORS.accent
    local titleColor = NOTIF_WHITE
    if textColor == NOTIF_GREEN or textColor == COLORS.muted then
        local isOn = textColor == NOTIF_GREEN
        local base = string.match(text, isOn and "^(.-) on$" or "^(.-) off$")
        if base and base ~= "" then
            title = base
            subtitle = isOn and "Enabled" or "Disabled"
        end
        local stateText = isOn and NOTIF_GREEN_TEXT or NOTIF_RED_TEXT
        subtitleColor = stateText
        titleColor = NOTIF_WHITE:Lerp(stateText, NOTIF_TITLE_TINT)
        lineColor = isOn and NOTIF_GREEN or NOTIF_RED
    elseif textColor == NOTIF_RED then
        lineColor = NOTIF_RED
        titleColor = NOTIF_WHITE:Lerp(NOTIF_RED_TEXT, NOTIF_TITLE_TINT)
    end
        do
        local soundKind = "notify"
        if textColor == NOTIF_GREEN then
            soundKind = "notifyOn"
        elseif textColor == COLORS.muted then
            soundKind = "notifyOff"
        elseif textColor == NOTIF_RED then
            soundKind = "notifyError"
        end
        if uiState.playUiSound and (uiState.uiCompact or uiState.uiHidden) then
            uiState.playUiSound(soundKind)
        end
    end
    local note = Instance.new("Frame")
    note.Name = "Notification"
    note.Size = UDim2.fromOffset(NOTIF_WIDTH, NOTIF_HEIGHT)
    note.BackgroundColor3 = COLORS.panel
    note.BorderSizePixel = 0
    note.ZIndex = 30
    note.Parent = gui
    addCorner(note, 14)
    local noteScale = Instance.new("UIScale")
    noteScale.Scale = 0.94
    noteScale.Parent = note
        local tint = Instance.new("Frame")
    tint.Name = "Tint"
    tint.Size = UDim2.fromScale(1, 1)
    tint.BackgroundColor3 = NOTIF_WHITE     tint.BorderSizePixel = 0
    tint.Active = false
    tint.ZIndex = 30
    tint.Parent = note
    addCorner(tint, 14)
    local tintGradient = Instance.new("UIGradient")
    tintGradient.Rotation = 135
    tintGradient.Color = ColorSequence.new(COLORS.accent)
    tintGradient.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.62),
        NumberSequenceKeypoint.new(1, 0.88),
    })
    tintGradient.Parent = tint
    local titleLabel = Instance.new("TextLabel")
    titleLabel.Name = "Title"
    titleLabel.BackgroundTransparency = 1
    titleLabel.FontFace = FontKit.SemiBold
    titleLabel.TextSize = 14
    titleLabel.TextColor3 = titleColor
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.Text = title
    titleLabel.ZIndex = 31
    titleLabel.Active = false
    if subtitle then
        titleLabel.Position = UDim2.fromOffset(16, 9)
        titleLabel.Size = UDim2.new(1, -32, 0, 16)
        titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
    else
                titleLabel.Position = UDim2.fromOffset(16, 0)
        titleLabel.Size = UDim2.new(1, -32, 1, -8)
        titleLabel.TextYAlignment = Enum.TextYAlignment.Center
        titleLabel.TextWrapped = true
        titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
    end
    titleLabel.Parent = note
    local subLabel = nil
    if subtitle then
        subLabel = Instance.new("TextLabel")
        subLabel.Name = "Subtitle"
        subLabel.Position = UDim2.fromOffset(16, 26)
        subLabel.Size = UDim2.new(1, -32, 0, 14)
        subLabel.BackgroundTransparency = 1
        subLabel.FontFace = FontKit.Medium
        subLabel.TextSize = 12
        subLabel.TextColor3 = subtitleColor
        subLabel.TextXAlignment = Enum.TextXAlignment.Left
        subLabel.Text = subtitle
        subLabel.ZIndex = 31
        subLabel.Active = false
        subLabel.Parent = note
    end
        local track = Instance.new("Frame")
    track.Name = "Track"
    track.AnchorPoint = Vector2.new(0, 1)
    track.Position = UDim2.new(0, 14, 1, -5)
    track.Size = UDim2.new(1, -28, 0, 2)
    track.BackgroundColor3 = NOTIF_WHITE
    track.BackgroundTransparency = 1
    track.BorderSizePixel = 0
    track.ZIndex = 31
    track.Parent = note
    addCorner(track, 1)
        local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = NOTIF_WHITE     fill.BackgroundTransparency = 1
    fill.BorderSizePixel = 0
    fill.ZIndex = 32
    fill.Parent = track
    addCorner(fill, 1)
    local fillGradient = Instance.new("UIGradient")
    fillGradient.Color = ColorSequence.new(lineColor, lineColor:Lerp(NOTIF_WHITE, 0.3))
    fillGradient.Parent = fill
        note.Position = UDim2.new(1, 12, 1, -(slotY + NOTIF_HEIGHT))
    note.BackgroundTransparency = 1
    tint.BackgroundTransparency = 1
    titleLabel.TextTransparency = 1
    if subLabel then
        subLabel.TextTransparency = 1
    end
    table.insert(activeNotifications, note)
        local enter = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    TweenService:Create(note, enter, {
        Position = UDim2.new(1, -(NOTIF_WIDTH + 12), 1, -(slotY + NOTIF_HEIGHT)),
        BackgroundTransparency = NOTIF_BG_ALPHA,
    }):Play()
    TweenService:Create(noteScale, enter, { Scale = 1 }):Play()
    TweenService:Create(tint, TWEEN_FAST, { BackgroundTransparency = 0 }):Play()
    TweenService:Create(titleLabel, TWEEN_FAST, { TextTransparency = 0 }):Play()
    if subLabel then
        TweenService:Create(subLabel, TWEEN_FAST, { TextTransparency = 0 }):Play()
    end
    TweenService:Create(track, TWEEN_FAST, { BackgroundTransparency = 0.9 }):Play()
    TweenService:Create(fill, TWEEN_FAST, { BackgroundTransparency = 0 }):Play()
        TweenService:Create(fill, TweenInfo.new(NOTIF_DURATION, Enum.EasingStyle.Linear), {
        Size = UDim2.fromScale(0, 1),
    }):Play()
    task.delay(NOTIF_DURATION, function()
                local exit = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        TweenService:Create(note, exit, {
            Position = UDim2.new(1, 12, note.Position.Y.Scale, note.Position.Y.Offset),
            BackgroundTransparency = 1,
        }):Play()
        TweenService:Create(noteScale, exit, { Scale = 0.96 }):Play()
        TweenService:Create(tint, exit, { BackgroundTransparency = 1 }):Play()
        TweenService:Create(titleLabel, exit, { TextTransparency = 1 }):Play()
        if subLabel then
            TweenService:Create(subLabel, exit, { TextTransparency = 1 }):Play()
        end
        TweenService:Create(track, exit, { BackgroundTransparency = 1 }):Play()
        TweenService:Create(fill, exit, { BackgroundTransparency = 1 }):Play()
        task.wait(0.3)
        local noteIndex = table.find(activeNotifications, note)
        if noteIndex then
            table.remove(activeNotifications, noteIndex)
        end
        relayoutNotifications()
        note:Destroy()
    end)
end
end
uiState.notify = notify
local function notifyToggle(onText, offText, state)
    notify(state and onText or offText,
        state and Color3.fromRGB(80, 220, 120) or COLORS.muted)
end
do
local splitButton, updateSplit =
    createToggle("Auto Split Second", 1, autoSplitSecondEnabled, splitPage)
local manualButton, updateManual =
    createToggle("Split: Manual", 2, false, splitPage)
uiState.splitUpdate = updateSplit
uiState.manualUpdate = updateManual
local splitManualMode = false
local splitHintLabel = Instance.new("TextLabel")
splitHintLabel.Name = "SplitHint"
splitHintLabel.LayoutOrder = 0
splitHintLabel.Size = UDim2.new(1, 0, 0, 22)
splitHintLabel.BackgroundTransparency = 1
splitHintLabel.FontFace = FontKit.Medium
splitHintLabel.TextSize = 13
splitHintLabel.TextColor3 = COLORS.muted
splitHintLabel.TextXAlignment = Enum.TextXAlignment.Left
splitHintLabel.Text = "Move your cursor over the split second button!"
splitHintLabel.ZIndex = 4
splitHintLabel.Parent = splitPage
onRepaint(function()
    splitHintLabel.TextColor3 = COLORS.muted
end)
local targetRow = Instance.new("Frame")
targetRow.Name = "SplitTargetRow"
targetRow.LayoutOrder = 3
targetRow.Size = UDim2.new(1, 0, 0, 30)
targetRow.BackgroundColor3 = COLORS.row
targetRow.BorderSizePixel = 0
targetRow.ZIndex = 3
targetRow.Visible = splitManualMode targetRow.Parent = splitPage
addCorner(targetRow, 6)
local targetLabel = Instance.new("TextLabel")
targetLabel.Size = UDim2.new(0, 80, 1, 0)
targetLabel.Position = UDim2.fromOffset(10, 0)
targetLabel.BackgroundTransparency = 1
targetLabel.FontFace = FontKit.Medium
targetLabel.TextSize = 15
targetLabel.TextColor3 = COLORS.text
targetLabel.TextXAlignment = Enum.TextXAlignment.Left
targetLabel.Text = "Target"
targetLabel.ZIndex = 4
targetLabel.Parent = targetRow
local targetBox = Instance.new("TextBox")
targetBox.Name = "SplitTargetBox"
targetBox.AnchorPoint = Vector2.new(1, 0.5)
targetBox.Position = UDim2.new(1, -8, 0.5, 0)
targetBox.Size = UDim2.new(0, 110, 0, 22)
targetBox.BackgroundColor3 = COLORS.panel
targetBox.BorderSizePixel = 0
targetBox.FontFace = FontKit.Medium
targetBox.TextSize = 14
targetBox.TextColor3 = COLORS.text
targetBox.PlaceholderText = "e.g. 88.8"
targetBox.PlaceholderColor3 = COLORS.muted
targetBox.Text = ""
targetBox.ClearTextOnFocus = false
targetBox.TextXAlignment = Enum.TextXAlignment.Center
targetBox.ZIndex = 4
targetBox.Parent = targetRow
addCorner(targetBox, 4)
local splitDebugLabel = Instance.new("TextLabel")
splitDebugLabel.Name = "SplitDebug"
splitDebugLabel.LayoutOrder = 4
splitDebugLabel.Size = UDim2.new(1, 0, 0, 22)
splitDebugLabel.BackgroundTransparency = 1
splitDebugLabel.FontFace = FontKit.Medium
splitDebugLabel.TextSize = 13
splitDebugLabel.TextColor3 = COLORS.muted
splitDebugLabel.TextXAlignment = Enum.TextXAlignment.Left
splitDebugLabel.Text = "Clock: (none)"
splitDebugLabel.ZIndex = 4
splitDebugLabel.Parent = splitPage
onRepaint(function()
    splitDebugLabel.TextColor3 = COLORS.muted
end)
local splitCommandDebug = Instance.new("TextLabel")
splitCommandDebug.Name = "SplitCommandDebug"
splitCommandDebug.LayoutOrder = 5
splitCommandDebug.Size = UDim2.new(1, 0, 0, 22)
splitCommandDebug.BackgroundTransparency = 1
splitCommandDebug.FontFace = FontKit.Medium
splitCommandDebug.TextSize = 13
splitCommandDebug.TextColor3 = COLORS.muted
splitCommandDebug.TextXAlignment = Enum.TextXAlignment.Left
splitCommandDebug.Text = "Command: -"
splitCommandDebug.ZIndex = 4
splitCommandDebug.Parent = splitPage
onRepaint(function()
    splitCommandDebug.TextColor3 = COLORS.muted
end)
local splitStatusLabel = Instance.new("TextLabel")
splitStatusLabel.Name = "SplitStatus"
splitStatusLabel.LayoutOrder = 6
splitStatusLabel.Size = UDim2.new(1, 0, 0, 22)
splitStatusLabel.BackgroundTransparency = 1
splitStatusLabel.FontFace = FontKit.Medium
splitStatusLabel.TextSize = 13
splitStatusLabel.TextColor3 = COLORS.muted
splitStatusLabel.TextXAlignment = Enum.TextXAlignment.Left
splitStatusLabel.Text = "Status: -"
splitStatusLabel.ZIndex = 4
splitStatusLabel.Parent = splitPage
onRepaint(function()
    splitStatusLabel.TextColor3 = COLORS.muted
end)
local offsetButton, updateOffset =
    createToggle("Split: Offset", 7, false, splitPage)
local splitOffsetEnabled = false
local splitOffset = 0
local OFFSET_MIN, OFFSET_MAX, OFFSET_STEP = -0.10, 0.10, 0.01
local offsetRow = Instance.new("Frame")
offsetRow.Name = "OffsetRow"
offsetRow.LayoutOrder = 8
offsetRow.Size = UDim2.new(1, 0, 0, 30)
offsetRow.BackgroundColor3 = COLORS.row
offsetRow.BorderSizePixel = 0
offsetRow.ZIndex = 3
offsetRow.Parent = splitPage
addCorner(offsetRow, 6)
local offsetLabel = Instance.new("TextLabel")
offsetLabel.Size = UDim2.new(0, 56, 1, 0)
offsetLabel.Position = UDim2.fromOffset(10, 0)
offsetLabel.BackgroundTransparency = 1
offsetLabel.FontFace = FontKit.Medium
offsetLabel.TextSize = 15
offsetLabel.TextColor3 = COLORS.text
offsetLabel.TextXAlignment = Enum.TextXAlignment.Left
offsetLabel.Text = "Offset"
offsetLabel.ZIndex = 4
offsetLabel.Parent = offsetRow
local offsetTrack = Instance.new("Frame")
offsetTrack.Name = "OffsetTrack"
offsetTrack.AnchorPoint = Vector2.new(0, 0.5)
offsetTrack.Position = UDim2.new(0, 70, 0.5, 0)
offsetTrack.Size = UDim2.new(1, -135, 0, 6)
offsetTrack.BackgroundColor3 = COLORS.panel
offsetTrack.BorderSizePixel = 0
offsetTrack.ZIndex = 4
offsetTrack.Parent = offsetRow
addCorner(offsetTrack, 3)
local offsetFill = Instance.new("Frame")
offsetFill.Name = "OffsetFill"
offsetFill.Size = UDim2.new(0.5, 0, 1, 0) offsetFill.BackgroundColor3 = COLORS.slider
offsetFill.BorderSizePixel = 0
offsetFill.ZIndex = 5
offsetFill.Parent = offsetTrack
addCorner(offsetFill, 3)
onRepaint(function()
    offsetFill.BackgroundColor3 = COLORS.slider
end)
local offsetKnob = Instance.new("Frame")
offsetKnob.Name = "OffsetKnob"
offsetKnob.AnchorPoint = Vector2.new(0.5, 0.5)
offsetKnob.Position = UDim2.new(0.5, 0, 0.5, 0) offsetKnob.Size = UDim2.new(0, 10, 0, 14)
offsetKnob.BackgroundColor3 = COLORS.text
offsetKnob.BorderSizePixel = 0
offsetKnob.ZIndex = 6
offsetKnob.Parent = offsetTrack
addCorner(offsetKnob, 3)
local offsetValue = Instance.new("TextLabel")
offsetValue.Name = "OffsetValue"
offsetValue.AnchorPoint = Vector2.new(1, 0.5)
offsetValue.Position = UDim2.new(1, -8, 0.5, 0)
offsetValue.Size = UDim2.new(0, 55, 0, 22)
offsetValue.BackgroundTransparency = 1
offsetValue.FontFace = FontKit.SemiBold
offsetValue.TextSize = 14
offsetValue.TextColor3 = COLORS.text
offsetValue.TextXAlignment = Enum.TextXAlignment.Right
offsetValue.Text = "+0.00"
offsetValue.ZIndex = 4
offsetValue.Parent = offsetRow
onRepaint(function()
    offsetRow.BackgroundColor3 = COLORS.row
    offsetLabel.TextColor3 = COLORS.text
    offsetValue.TextColor3 = COLORS.text
end)
local function formatOffset(value)
    if value >= 0 then
        return string.format("+%.2f", value)
    end
    return string.format("-%.2f", -value)
end
local function setSplitOffset(value)
    value = math.clamp(value, OFFSET_MIN, OFFSET_MAX)
        value = math.floor(value / OFFSET_STEP + 0.5) * OFFSET_STEP
    splitOffset = value
    local rel = (value - OFFSET_MIN) / (OFFSET_MAX - OFFSET_MIN)
    offsetKnob.Position = UDim2.new(rel, 0, 0.5, 0)
    offsetFill.Size = UDim2.new(rel, 0, 1, 0)
    offsetValue.Text = formatOffset(value)
end
setSplitOffset(0)
local offsetDragging = false
local function offsetFromInput(x)
    local rel = (x - offsetTrack.AbsolutePosition.X)
        / math.max(offsetTrack.AbsoluteSize.X, 1)
    setSplitOffset(OFFSET_MIN + math.clamp(rel, 0, 1)
        * (OFFSET_MAX - OFFSET_MIN))
end
offsetTrack.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
    then
        offsetDragging = true
        offsetFromInput(input.Position.X)
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if offsetDragging
        and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch)
    then
        offsetFromInput(input.Position.X)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
    then
        offsetDragging = false
    end
end)
offsetButton.Activated:Connect(function()
    splitOffsetEnabled = not splitOffsetEnabled
    updateOffset(splitOffsetEnabled)
    notifyToggle("Offset on (" .. formatOffset(splitOffset) .. ")",
        "Offset off", splitOffsetEnabled)
end)
function uiState.setManual(value)
    splitManualMode = value and true or false
    updateManual(splitManualMode)
    targetRow.Visible = splitManualMode
end
manualButton.Activated:Connect(function()
    splitManualMode = not splitManualMode
    updateManual(splitManualMode)
    targetRow.Visible = splitManualMode
    notifyToggle("Manual target", "Command target", splitManualMode)
end)
splitButton.Activated:Connect(function()
    autoSplitSecondEnabled = not autoSplitSecondEnabled
    updateSplit(autoSplitSecondEnabled)
    notifyToggle("Auto Split Second on", "Auto Split Second off",
        autoSplitSecondEnabled)
end)
local splitCommandTarget = nil
function clearSplitCommandTarget()
    if splitCommandTarget ~= nil then
        splitCommandTarget = nil
        splitCommandDebug.Text = "Command: (none)"
    end
end
function setSplitCommandTarget(capturedText)
        local value = tonumber((capturedText:gsub("%.+$", "")))
    if value then
        splitCommandTarget = value
        splitCommandDebug.Text = "Command: stop at " .. value
    else
        splitCommandDebug.Text = "Command: " .. capturedText .. " (invalid)"
    end
end
local function getNearestClock()
    local timeTables = workspace:FindFirstChild("TimeTables")
    local character = player.Character
    local myRoot = character and character:FindFirstChild("HumanoidRootPart")
    if not timeTables or not myRoot then
        return nil, nil
    end
    local nearest = nil
    local nearestDistance = math.huge
    for _, inst in ipairs(timeTables:GetChildren()) do
                if inst.Name:lower():match("^timetable%d+$") then
            if inst:IsA("PVInstance") then
                local distance = (inst:GetPivot().Position - myRoot.Position).Magnitude
                if distance < nearestDistance then
                    nearestDistance = distance
                    nearest = inst
                end
            end
        end
    end
    if not nearest then
        return nil, nil
    end
    local screen = nearest:FindFirstChild("ClockScreen", true)
    local clockGui = screen and screen:FindFirstChild("Gui")
    local digits = clockGui and clockGui:FindFirstChild("Digits")
    return nearest.Name, digits
end
local function parseDigitsText(text)
    if type(text) ~= "string" then
        return nil
    end
    local cleaned = text:gsub(":", "."):gsub(",", ".")
    return tonumber(cleaned:match("^%s*(%d+%.?%d*)%s*$"))
end
local function sendMouseClick()
    local mousePos = UserInputService:GetMouseLocation()
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(mousePos.X, mousePos.Y, 0, true, game, 0)
    end)
    task.wait()
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(mousePos.X, mousePos.Y, 0, false, game, 0)
    end)
end
local splitArmed = true
local splitHeartbeat
local splitWasOn = false
splitHeartbeat = RunService.Heartbeat:Connect(function()
    if not gui.Parent then
        splitHeartbeat:Disconnect()         return
    end
            if not autoSplitSecondEnabled then
        if splitWasOn then
            splitWasOn = false
            splitDebugLabel.Text = "Clock: (Auto Split Second off)"
            splitStatusLabel.Text = "Status: off"
        end
        return
    end
    if not splitWasOn then
        splitWasOn = true
        splitArmed = true     end
    local timetableName, digits = getNearestClock()
    local text = digits and digits.Text or ""
    if timetableName then
        splitDebugLabel.Text = "Clock (" .. timetableName .. "): "
            .. (text ~= "" and text or "(none)")
    else
        splitDebugLabel.Text = "Clock: (no timetable)"
    end
    local value = parseDigitsText(text)
    local status
    if value == 88.88 then
        splitArmed = true         status = "pre-round (88.88), waiting"
    elseif value then
                                local target
        if splitManualMode then
            target = tonumber((targetBox.Text:gsub(",", ".")))
        else
            target = splitCommandTarget
        end
        if target and splitOffsetEnabled then
            target = target + splitOffset
        end
        if not target then
            status = splitManualMode and "enter target"
                or "waiting for command (stop the clock at N)"
        elseif not splitArmed then
            status = "clicked, waiting for clock reset"
        elseif value + SPLIT_CLICK_LEAD >= target then
            splitArmed = false
            if not splitManualMode then
                splitCommandTarget = nil
            end
            status = "CLICK @ " .. text
            task.spawn(function()
                sendMouseClick()
                notify("Auto Split: click @ " .. text)
            end)
        else
            status = string.format("waiting: %.2f < %g", value, target)
        end
    else
        status = "can't read clock (bad format?)"
    end
    splitStatusLabel.Text = "Status: " .. status
end)
end
local function stopLock()
    lockActive = false
    lockedTarget = nil
    lockedHumanoid = nil
    targetVisibleNow = false
    uiState.fovCircle.Visible = false
    uiState.fovStateName = nil
    uiState.setCameraInputBlock(false)
    RunService:UnbindFromRenderStep(RENDER_BIND_NAME)
end
local visibilityParams = RaycastParams.new()
visibilityParams.FilterType = Enum.RaycastFilterType.Exclude
visibilityParams.IgnoreWater = true
local visibilityCharacter = nil
local function canSeeTarget(targetCharacter, myCharacter, targetRoot)
    local camera = workspace.CurrentCamera
    if not camera then
        return false
    end
                local myRoot = myCharacter
        and myCharacter:FindFirstChild("HumanoidRootPart")
    local origin = myRoot and myRoot.Position or camera.CFrame.Position
    local targetPosition = targetRoot.Position
            if visibilityCharacter ~= myCharacter then
        visibilityCharacter = myCharacter
        visibilityParams.FilterDescendantsInstances = { myCharacter }
    end
    local result = workspace:Raycast(
        origin,
        targetPosition - origin,
        visibilityParams
    )
    return result == nil
        or result.Instance:IsDescendantOf(targetCharacter)
end
uiState.aimLegParts = {
    "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
    "Left Leg", "Right Leg",
}
function uiState.aimPartPoint(targetRoot, camera)
    local character = targetRoot.Parent
    local mode = uiState.aimPart
    if mode == "Head" and character then
        local head = character:FindFirstChild("Head")
        if head and head:IsA("BasePart") then
            return head.Position, false
        end
    elseif mode == "Upper" and character then
        local upper = character:FindFirstChild("UpperTorso")
        if upper and upper:IsA("BasePart") then
            return upper.Position + Vector3.yAxis * 0.35, false
        end
        local torso = character:FindFirstChild("Torso")
        if torso and torso:IsA("BasePart") then
            return torso.Position + Vector3.yAxis * 0.6, false
        end
        return targetRoot.Position + Vector3.yAxis * 0.9, false
    elseif mode == "Legs" and character then
        local sum, count = Vector3.zero, 0
        for _, name in ipairs(uiState.aimLegParts) do
            local part = character:FindFirstChild(name)
            if part and part:IsA("BasePart") then
                sum = sum + part.Position
                count = count + 1
            end
        end
        if count > 0 then
            return sum / count, false
        end
    end
    return targetRoot.Position, true
end
function uiState.legacyAimAtTarget(targetRoot, camera)
    local velocity = targetRoot.AssemblyLinearVelocity
    local lead = velocity * 0.06
    if lead.Magnitude > 3 then
        lead = lead.Unit * 3
    end
    local point, isTorso = uiState.aimPartPoint(targetRoot, camera)
    local aimPoint = point + lead
        - camera.CFrame.RightVector * LOCK_LEFT_OFFSET
    if isTorso then
        aimPoint = aimPoint - Vector3.yAxis * LOCK_DOWN_OFFSET
    end
    local origin = camera.CFrame.Position
    camera.CFrame = CFrame.lookAt(origin, aimPoint, Vector3.yAxis)
    uiState.aimOnTarget = true
    uiState.aimedThisFrame = true
end
function uiState.aimAtTarget(targetRoot, camera)
    local velocity = targetRoot.AssemblyLinearVelocity
    local lead = velocity * 0.06
    if lead.Magnitude > 3 then
        lead = lead.Unit * 3
    end
    local point, isTorso = uiState.aimPartPoint(targetRoot, camera)
    local aimPoint = point + lead
        - camera.CFrame.RightVector * LOCK_LEFT_OFFSET
    if isTorso then
        aimPoint = aimPoint - Vector3.yAxis * LOCK_DOWN_OFFSET
    end
    local origin = camera.CFrame.Position
    camera.CFrame = CFrame.lookAt(origin, aimPoint, Vector3.yAxis)
    uiState.aimOnTarget = true
    uiState.aimedThisFrame = true
end
uiState.fovPlayers = {}
for _, otherPlayer in ipairs(Players:GetPlayers()) do
    if otherPlayer ~= player then
        table.insert(uiState.fovPlayers, otherPlayer)
    end
end
uiState.fovConnections = {
    Players.PlayerAdded:Connect(function(otherPlayer)
        if otherPlayer ~= player then
            table.insert(uiState.fovPlayers, otherPlayer)
        end
    end),
    Players.PlayerRemoving:Connect(function(otherPlayer)
        local index = table.find(uiState.fovPlayers, otherPlayer)
        if index then
            table.remove(uiState.fovPlayers, index)
        end
    end),
}
gui.Destroying:Connect(function()
    uiState.setCameraInputBlock(false)
    for _, connection in ipairs(uiState.fovConnections) do
        connection:Disconnect()
    end
    table.clear(uiState.fovConnections)
end)
function uiState.fovStepInner()
    local character = player.Character
    local camera = workspace.CurrentCamera
    if not character or not camera then
        lockedTarget = nil
        lockedHumanoid = nil
        targetVisibleNow = false
        uiState.setFovState("idle")
        return
    end
    local viewport = camera.ViewportSize
    local centerX, centerY = viewport.X / 2, viewport.Y / 2
    local radius = uiState.fovRadius
    local visRoot, visHumanoid, visDist = nil, nil, math.huge
    local hidRoot, hidHumanoid, hidDist = nil, nil, math.huge
    local hasSelected = selectedPlayer ~= nil
                    if lockedTarget and lockedHumanoid and lockedTarget.Parent then
        local heldCharacter = lockedTarget.Parent
        local heldPlayer = Players:GetPlayerFromCharacter(heldCharacter)
        local heldValid = lockedHumanoid.Health > 0
            and not hasIgnoredHealth(lockedHumanoid)
            and not isBlacklisted(heldPlayer)
            and not hasForceField(heldCharacter)
            and (not hasSelected or (
                heldPlayer == selectedPlayer
                and selectedPlayer.Character == heldCharacter
            ))
        if heldValid then
                        local heldVisible = canSeeTarget(heldCharacter, character, lockedTarget)
            targetVisibleNow = heldVisible
            uiState.setFovState(heldVisible and "visible" or "hidden")
            if heldVisible or hasSelected or uiState.aimBehindWall then
                uiState.aimAtTarget(lockedTarget, camera)
            end
            return
        end
    end
    for _, otherPlayer in ipairs(uiState.fovPlayers) do
                if hasSelected and otherPlayer ~= selectedPlayer then
            continue
        end
        local otherCharacter = otherPlayer.Character
        local root = otherCharacter
            and otherCharacter:FindFirstChild("HumanoidRootPart")
        if root then
                        local screenPoint, onScreen = camera:WorldToViewportPoint(root.Position)
            local dist = math.huge
            if onScreen then
                local dx = screenPoint.X - centerX
                local dy = screenPoint.Y - centerY
                dist = math.sqrt(dx * dx + dy * dy)
            end
                        local inCircle = onScreen and dist <= radius
            local canPick = hasSelected or inCircle
                                    if canPick and (hasSelected or dist < math.max(visDist, hidDist)) then
                local humanoid =
                    otherCharacter:FindFirstChildOfClass("Humanoid")
                if humanoid and humanoid.Health > 0
                    and not hasIgnoredHealth(humanoid)
                    and not isBlacklisted(otherPlayer)
                    and not hasForceField(otherCharacter)
                then
                    if canSeeTarget(otherCharacter, character, root) then
                        if hasSelected or dist < visDist then
                            visRoot, visHumanoid, visDist = root, humanoid, dist
                        end
                    elseif hasSelected or dist < hidDist then
                        hidRoot, hidHumanoid, hidDist = root, humanoid, dist
                    end
                end
            end
        end
    end
    if visRoot then
        lockedTarget, lockedHumanoid = visRoot, visHumanoid
        targetVisibleNow = true
        uiState.setFovState("visible")
                uiState.aimAtTarget(visRoot, camera)
    elseif hidRoot then
        lockedTarget, lockedHumanoid = hidRoot, hidHumanoid
        targetVisibleNow = false
        uiState.setFovState("hidden")
                                if hasSelected or uiState.aimBehindWall then
            uiState.aimAtTarget(hidRoot, camera)
        end
    else
        lockedTarget, lockedHumanoid = nil, nil
        targetVisibleNow = false
        uiState.setFovState("idle")
    end
end
function uiState.fovStep()
    uiState.aimedThisFrame = false
    uiState.fovStepInner()
    uiState.setCameraInputBlock(uiState.aimedThisFrame)
end
local function startLock()
    if lockActive then
        return
    end
    lockActive = true
    lockedTarget = nil
    lockedHumanoid = nil
    targetVisibleNow = false
    uiState.fovStateName = nil
    uiState.setFovState("idle")
    uiState.fovCircle.Visible = true
    RunService:BindToRenderStep(
        RENDER_BIND_NAME,
        Enum.RenderPriority.Camera.Value + 10,
        uiState.fovStep
    )
end
local function toggleLock()
    if not hotkeyEnabled then
        return
    end
    if lockActive then
        stopLock()
    else
        startLock()
    end
end
local dropdownOpen = false
local function closeDropdown()
    dropdownOpen = false
    listFrame.Visible = false
    uiState.dd.searchBox:ReleaseFocus()
    TweenService:Create(dropdownArrow, TWEEN_FAST, { Rotation = 0 }):Play()
end
local listMode = "target"
local clearHealthGuis
local refreshPlayerList
local function updateDropdownButton()
    local label = selectedPlayer
        and selectedPlayer.DisplayName
        or "Any in FOV"
    local dd = uiState.dd
    dropdownLabel.Text = string.format(
        '<font color="%s">Target</font>   %s',
        dd.rgb(COLORS.muted), dd.esc(label)
    )
end
local function selectPlayer(newPlayer)
    selectedPlayer = newPlayer
    updateDropdownButton()
    end
function uiState.setTargetPlayer(newPlayer)
    selectPlayer(newPlayer)
end
function uiState.getTargetPlayer()
    return selectedPlayer
end
local function clearList()
    local dd = uiState.dd
    dd.firstClick = nil
    for _, child in ipairs(dd.scroll:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end
end
local function addOption(text, order, optionPlayer)
    local dd = uiState.dd
    if optionPlayer then
        text = dd.esc(text)
                if optionPlayer.Name ~= optionPlayer.DisplayName then
            text = text .. string.format(
                '  <font color="%s" size="11">@%s</font>',
                dd.rgb(COLORS.muted), dd.esc(optionPlayer.Name)
            )
        end
    end
    dd.makeRow("Option", order, text, selectedPlayer == optionPlayer, COLORS.text, function()
        selectPlayer(optionPlayer)
        closeDropdown()
    end)
end
local refreshSavedBlacklist
local function addBlacklistOption(text, order, optionPlayer)
    local dd = uiState.dd
    local ignored = isBlacklisted(optionPlayer, true)
    text = dd.esc(text)
    if optionPlayer.Name ~= optionPlayer.DisplayName then
        text = text .. string.format(
            '  <font color="%s" size="11">@%s</font>',
            dd.rgb(COLORS.muted), dd.esc(optionPlayer.Name)
        )
    end
    dd.makeRow(
        "BlacklistOption", order, text, ignored,
        ignored and Color3.fromRGB(255, 150, 160) or COLORS.text,
        function()
            if isBlacklisted(optionPlayer, true) then
                blacklist[optionPlayer.Name:lower()] = nil
                notify(optionPlayer.DisplayName .. " unignored")
            else
                blacklist[optionPlayer.Name:lower()] = true
                notify(optionPlayer.DisplayName .. " ignored", Color3.fromRGB(255, 85, 85))
                                clearHealthGuis()
            end
            saveBlacklist()
                        if refreshRoleHighlights then
                refreshRoleHighlights()
            end
            if refreshSavedBlacklist then
                refreshSavedBlacklist()
            end
            refreshPlayerList()
        end
    )
end
function uiState.toggleBlacklistPlayer(optionPlayer)
    local nowIgnored
    if isBlacklisted(optionPlayer, true) then
        blacklist[optionPlayer.Name:lower()] = nil
        notify(optionPlayer.DisplayName .. " unignored")
        nowIgnored = false
    else
        blacklist[optionPlayer.Name:lower()] = true
        notify(optionPlayer.DisplayName .. " ignored", Color3.fromRGB(255, 85, 85))
        if clearHealthGuis then
            clearHealthGuis()
        end
        nowIgnored = true
    end
    saveBlacklist()
    if refreshRoleHighlights then
        refreshRoleHighlights()
    end
    if refreshSavedBlacklist then
        refreshSavedBlacklist()
    end
    if dropdownOpen then
        refreshPlayerList()
    end
    return nowIgnored
end
function refreshPlayerList()
    clearList()
    local dd = uiState.dd
        local others = {}
    for _, otherPlayer in ipairs(Players:GetPlayers()) do
        if otherPlayer ~= player and dd.matches(otherPlayer) then
            table.insert(others, otherPlayer)
        end
    end
    table.sort(others, function(a, b)
        return a.DisplayName:lower() < b.DisplayName:lower()
    end)
    local shown = 0
    if listMode == "blacklist" then
                dd.searchBox.PlaceholderText = "Search player to ignore..."
        for index, otherPlayer in ipairs(others) do
            local label = otherPlayer.DisplayName
            if isBlacklisted(otherPlayer, true) then
                label = label .. " [IGNORED]"
            end
            addBlacklistOption(label, index, otherPlayer)
            shown = shown + 1
        end
    else
        dd.searchBox.PlaceholderText = "Search player..."
                if dd.query == "" or string.find("any in fov", dd.query, 1, true) then
            addOption("Any in FOV", 0, nil)
            shown = shown + 1
        end
        for index, otherPlayer in ipairs(others) do
            local label = otherPlayer.DisplayName
                        if isBlacklisted(otherPlayer, true) then
                label = label .. " [IGNORED]"
            end
            addOption(label, index, otherPlayer)
            shown = shown + 1
        end
    end
    dd.emptyLabel.Visible = shown == 0
    dd.fit()
end
local function setDropdownOpen(open, mode)
    dropdownOpen = open
    if mode then
        listMode = mode
    end
    listFrame.Visible = open
        TweenService:Create(dropdownArrow, TWEEN_FAST, {
        Rotation = (open and listMode == "target") and 180 or 0,
    }):Play()
    local dd = uiState.dd
    if open then
                        local anchorButton = listMode == "blacklist"
            and blacklistButton
            or dropdownButton
        local pos = anchorButton.AbsolutePosition
        local base = uiState.content.AbsolutePosition
        listFrame.Position = UDim2.fromOffset(
            math.max(4, pos.X - base.X),
            pos.Y - base.Y + anchorButton.AbsoluteSize.Y + 4
        )
                dd.searchBox.Text = ""
        refreshPlayerList()
                task.delay(0.05, function()
            if dropdownOpen and listFrame.Visible then
                dd.searchBox:CaptureFocus()
            end
        end)
    else
        dd.searchBox:ReleaseFocus()
    end
end
do
    local dd = uiState.dd
    dd.searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        local text = dd.searchBox.Text
        dd.query = string.lower(string.match(text, "^%s*(.-)%s*$"))
        dd.clearBtn.Visible = text ~= ""
        if dropdownOpen then
            refreshPlayerList()
        end
    end)
    dd.searchBox.FocusLost:Connect(function(enterPressed)
        if enterPressed
            and dropdownOpen
            and listMode == "target"
            and dd.query ~= ""
            and dd.firstClick
        then
            dd.firstClick()
        end
    end)
        onRepaint(updateDropdownButton)
    updateDropdownButton()
end
dropdownButton.Activated:Connect(function()
        local shouldOpen = not (dropdownOpen and listMode == "target")
    setDropdownOpen(shouldOpen, "target")
end)
blacklistButton.Activated:Connect(function()
    local shouldOpen = not (dropdownOpen and listMode == "blacklist")
    setDropdownOpen(shouldOpen, "blacklist")
end)
function uiState.closeDropdown()
    if dropdownOpen then
        setDropdownOpen(false)
    end
end
Players.PlayerAdded:Connect(function()
    if dropdownOpen then
        refreshPlayerList()
    end
end)
Players.PlayerRemoving:Connect(function(leavingPlayer)
    if leavingPlayer == selectedPlayer then
        selectPlayer(nil)
    end
    if dropdownOpen then
        task.defer(refreshPlayerList)
    end
end)
onRepaint(function()
    if dropdownOpen then
        refreshPlayerList()
    end
end)
do
        local notificationsButton, updateNotifications =
        createToggle("Show Notifications", 3, notificationsEnabled, groups.config)
    uiState.notificationsUpdate = updateNotifications
    notificationsButton.Activated:Connect(function()
        notificationsEnabled = not notificationsEnabled
        updateNotifications(notificationsEnabled)
        notifyToggle("Notifications shown", "Notifications hidden",
            notificationsEnabled)
    end)
    uiState.addThemeSliders(groups.theme, 2)
        uiState.hlBlacklistButton, uiState.updateHlBlacklist =
        createToggle("Highlight Blacklist", 3, uiState.highlightBlacklist,
            uiState.blacklistPage,
            "Yellow highlight for blacklisted players.")
        do
        local soundButton, updateSound =
            createToggle("UI Sounds", 7, uiState.uiSoundsEnabled, groups.config,
                "Soft sounds for hovering, clicking and toggling UI elements.")
        soundButton.Activated:Connect(function()
            uiState.uiSoundsEnabled = not uiState.uiSoundsEnabled
            updateSound(uiState.uiSoundsEnabled)
            saveBlacklist()
            notifyToggle("UI sounds on", "UI sounds off", uiState.uiSoundsEnabled)
        end)
                function uiState.setUiSounds(state)
            uiState.uiSoundsEnabled = state and true or false
            updateSound(uiState.uiSoundsEnabled)
        end
    end
        local useBlacklistButton, updateUseBlacklist =
        createToggle("Use Blacklist", 2, useBlacklist, groups.blacklist)
    uiState.useBlacklistUpdate = updateUseBlacklist
    useBlacklistButton.Activated:Connect(function()
        useBlacklist = not useBlacklist
        updateUseBlacklist(useBlacklist)
        notifyToggle("Blacklist in use", "Blacklist ignored", useBlacklist)
        refreshPlayerList()
        if refreshRoleHighlights then
            refreshRoleHighlights()
        end
    end)
    do
        local function countTeammates()
            local count = 0
            for _, otherPlayer in ipairs(Players:GetPlayers()) do
                if uiState.isTeammate(otherPlayer) then
                    count += 1
                end
            end
            return count
        end
        local teamModeButton, updateTeamMode =
            createToggle("Blacklist Team", 4, uiState.teamMode, groups.blacklist,
                "Treats every player on your team as blacklisted.")
        uiState.teamModeUpdate = updateTeamMode
        teamModeButton.Activated:Connect(function()
            uiState.teamMode = not uiState.teamMode
            updateTeamMode(uiState.teamMode)
            if uiState.rootSizeRefresh then
                uiState.rootSizeRefresh()
            end
            saveBlacklist()
            notifyToggle("Blacklist Team on: " .. countTeammates() .. " teammates matched",
                "Blacklist Team off", uiState.teamMode)
            refreshPlayerList()
            if refreshRoleHighlights then
                refreshRoleHighlights()
            end
        end)
        local teamConns = {}
        local function watchTeam(otherPlayer)
            table.insert(teamConns, otherPlayer:GetPropertyChangedSignal("Team"):Connect(function()
                if uiState.teamMode and refreshRoleHighlights then
                    refreshRoleHighlights()
                end
            end))
        end
        for _, otherPlayer in ipairs(Players:GetPlayers()) do
            watchTeam(otherPlayer)
        end
        table.insert(teamConns, Players.PlayerAdded:Connect(watchTeam))
        function uiState.teamModeUnload()
            for _, connection in ipairs(teamConns) do
                connection:Disconnect()
            end
            table.clear(teamConns)
        end
    end
    local savedList = Instance.new("Frame")
    savedList.Name = "SavedBlacklist"
    savedList.LayoutOrder = 5
    savedList.Size = UDim2.new(1, 0, 0, 0)
    savedList.AutomaticSize = Enum.AutomaticSize.Y
    savedList.BackgroundColor3 = COLORS.row
    savedList.BorderSizePixel = 0
    savedList.ZIndex = 3
    savedList.Parent = groups.blacklist
    addCorner(savedList, 6)
    local savedLayout = Instance.new("UIListLayout")
    savedLayout.SortOrder = Enum.SortOrder.LayoutOrder
    savedLayout.Padding = UDim.new(0, 2)
    savedLayout.Parent = savedList
    local savedPad = Instance.new("UIPadding")
    savedPad.PaddingTop = UDim.new(0, 4)
    savedPad.PaddingBottom = UDim.new(0, 4)
    savedPad.PaddingLeft = UDim.new(0, 6)
    savedPad.PaddingRight = UDim.new(0, 6)
    savedPad.Parent = savedList
    onRepaint(function()
        savedList.BackgroundColor3 = COLORS.row
    end)
    local function rebuildSavedList()
                for _, child in ipairs(savedList:GetChildren()) do
            if child:IsA("TextButton") or child:IsA("TextLabel") then
                child:Destroy()
            end
        end
        local names = {}
        for name in pairs(blacklist) do
            names[#names + 1] = name
        end
        table.sort(names)
        local header = Instance.new("TextLabel")
        header.LayoutOrder = 0
        header.Size = UDim2.new(1, 0, 0, 16)
        header.BackgroundTransparency = 1
        header.FontFace = FontKit.SemiBold
        header.TextSize = 12
        header.TextColor3 = COLORS.muted
        header.TextXAlignment = Enum.TextXAlignment.Left
        header.Text = "SAVED BLACKLIST (" .. #names .. ")"
        header.ZIndex = 4
        header.Parent = savedList
        onRepaint(function()
            header.TextColor3 = COLORS.muted
        end)
        if #names == 0 then
            local empty = Instance.new("TextLabel")
            empty.LayoutOrder = 1
            empty.Size = UDim2.new(1, 0, 0, 18)
            empty.BackgroundTransparency = 1
            empty.FontFace = FontKit.Regular
            empty.TextSize = 14
            empty.TextColor3 = COLORS.muted
            empty.TextXAlignment = Enum.TextXAlignment.Left
            empty.Text = "No saved players"
            empty.ZIndex = 4
            empty.Parent = savedList
            return
        end
        for index, name in ipairs(names) do
            local row = Instance.new("TextButton")
            row.Name = "SavedRow"
            row.LayoutOrder = index
            row.Size = UDim2.new(1, 0, 0, 20)
            row.BackgroundColor3 = COLORS.option
            row.BorderSizePixel = 0
            row.AutoButtonColor = true
            row.FontFace = FontKit.Medium
            row.TextSize = 13
            row.TextColor3 = Color3.fromRGB(255, 150, 160)
            row.TextXAlignment = Enum.TextXAlignment.Left
            row.TextTruncate = Enum.TextTruncate.AtEnd
            row.Text = name .. "  (click to remove)"
            row.ZIndex = 4
            row.Parent = savedList
            addCorner(row, 4)
            local rowPad = Instance.new("UIPadding")
            rowPad.PaddingLeft = UDim.new(0, 6)
            rowPad.Parent = row
            row.MouseEnter:Connect(function()
                TweenService:Create(row, TWEEN_FAST, {
                    BackgroundColor3 = COLORS.rowHover,
                }):Play()
            end)
            row.MouseLeave:Connect(function()
                TweenService:Create(row, TWEEN_FAST, {
                    BackgroundColor3 = COLORS.option,
                }):Play()
            end)
            onRepaint(function()
                row.BackgroundColor3 = COLORS.option
            end)
            row.Activated:Connect(function()
                blacklist[name] = nil
                saveBlacklist()
                rebuildSavedList()
                refreshPlayerList()
                notify(name .. " removed from blacklist")
                if refreshRoleHighlights then
                    refreshRoleHighlights()
                end
            end)
        end
    end
    refreshSavedBlacklist = rebuildSavedList
    rebuildSavedList()
end
uiState.tag = {
    tags = {},              ANCHOR_STUDS = 1.4,     WIDTH = 200,
    HEIGHT = 340,           MAX_DISTANCE = 450,
}
function uiState.tag.get(targetPlayer)
    local tag = uiState.tag.tags[targetPlayer]
    if tag and tag.gui.Parent then
        return tag
    end
    local gui3d = Instance.new("BillboardGui")
    gui3d.Name = "PlayerTag"
    gui3d.Size = UDim2.fromOffset(uiState.tag.WIDTH, uiState.tag.HEIGHT)
    gui3d.StudsOffsetWorldSpace = Vector3.new(0, uiState.tag.ANCHOR_STUDS, 0)
    gui3d.AlwaysOnTop = true     gui3d.ResetOnSpawn = false
    gui3d.MaxDistance = uiState.tag.MAX_DISTANCE
        local list = Instance.new("Frame")
    list.Name = "Stack"
    list.AnchorPoint = Vector2.new(0.5, 1)
    list.Position = UDim2.fromScale(0.5, 0.5)
    list.Size = UDim2.fromScale(1, 0)
    list.AutomaticSize = Enum.AutomaticSize.Y
    list.BackgroundTransparency = 1
    list.Parent = gui3d
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.Padding = UDim.new(0, 2)
    layout.Parent = list
    gui3d.Parent = playerGui
    tag = { gui = gui3d, list = list, slots = {}, player = targetPlayer }
    uiState.tag.tags[targetPlayer] = tag
    return tag
end
function uiState.tag.destroySlot(slot)
    local tag = slot.tag
    if tag.slots[slot.slotName] == slot then
        tag.slots[slot.slotName] = nil
    end
    slot.frame:Destroy()
    if next(tag.slots) == nil then
        tag.gui:Destroy()
        if uiState.tag.tags[tag.player] == tag then
            uiState.tag.tags[tag.player] = nil
        end
    end
end
uiState.tag.slotMeta = {
    __index = function(_, key)
        if key == "Destroy" then
            return uiState.tag.destroySlot
        end
        return nil
    end,
    __newindex = function(self, key, value)
        if key == "Adornee" then
            self.tag.gui.Adornee = value
        elseif key == "Enabled" then
            self.frame.Visible = value and true or false
        end
    end,
}
function uiState.tag.slot(targetPlayer, slotName, order)
    local tag = uiState.tag.get(targetPlayer)
    local existing = tag.slots[slotName]
    if existing then
        return existing
    end
    local frame = Instance.new("Frame")
    frame.Name = slotName
    frame.LayoutOrder = order
    frame.Size = UDim2.fromScale(1, 0)
    frame.AutomaticSize = Enum.AutomaticSize.Y
    frame.BackgroundTransparency = 1
    frame.Parent = tag.list
        local inner = Instance.new("UIListLayout")
    inner.SortOrder = Enum.SortOrder.LayoutOrder
    inner.VerticalAlignment = Enum.VerticalAlignment.Bottom
    inner.HorizontalAlignment = Enum.HorizontalAlignment.Center
    inner.Padding = UDim.new(0, 2)
    inner.Parent = frame
    local slot = setmetatable(
        { frame = frame, tag = tag, slotName = slotName },
        uiState.tag.slotMeta
    )
    tag.slots[slotName] = slot
    return slot
end
function uiState.tag.styleChip(label, padX, padY)
    label.BackgroundColor3 = Color3.fromRGB(18, 19, 27)
    label.BackgroundTransparency = 0.62     label.BorderSizePixel = 0
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, padX)
    pad.PaddingRight = UDim.new(0, padX)
    pad.PaddingTop = UDim.new(0, padY)
    pad.PaddingBottom = UDim.new(0, padY)
    pad.Parent = label
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 4)
    corner.Parent = label
end
function uiState.toHex(color)
    return string.format(
        "#%02X%02X%02X",
        math.floor(color.R * 255 + 0.5),
        math.floor(color.G * 255 + 0.5),
        math.floor(color.B * 255 + 0.5)
    )
end
function uiState.rankColor(rankName)
    local n = string.lower(tostring(rankName))
    local tiers = {
        { "grandmaster", Color3.fromRGB(255, 90, 90) },
        { "champion", Color3.fromRGB(255, 120, 90) },
        { "legend", Color3.fromRGB(255, 160, 60) },
        { "master", Color3.fromRGB(205, 125, 255) },
        { "diamond", Color3.fromRGB(110, 200, 255) },
        { "platinum", Color3.fromRGB(100, 230, 215) },
        { "emerald", Color3.fromRGB(80, 220, 130) },
        { "gold", Color3.fromRGB(255, 205, 60) },
        { "silver", Color3.fromRGB(205, 210, 222) },
        { "bronze", Color3.fromRGB(215, 140, 80) },
        { "iron", Color3.fromRGB(165, 165, 175) },
        { "unranked", Color3.fromRGB(160, 160, 170) },
    }
    for _, tier in ipairs(tiers) do
        if string.find(n, tier[1], 1, true) then
            return tier[2]
        end
    end
    return Color3.fromRGB(215, 220, 240) end
function uiState.toolColor(toolName)
    local n = string.lower(tostring(toolName))
    local function has(...)
        for _, word in ipairs({ ... }) do
            if string.find(n, word, 1, true) then
                return true
            end
        end
        return false
    end
    if has("knife", "sword", "blade", "dagger", "axe") then
        return Color3.fromRGB(255, 125, 125)
    elseif has("gun", "pistol", "rifle", "revolver", "shotgun", "sniper", "blaster") then
        return Color3.fromRGB(255, 196, 90)
    elseif has("trap", "bomb", "grenade", "mine") then
        return Color3.fromRGB(255, 150, 90)
    elseif has("heal", "med", "potion", "bandage") then
        return Color3.fromRGB(120, 235, 150)
    end
    return Color3.fromRGB(240, 242, 250)
end
function uiState.livesColor(count)
    if count >= 3 then
        return Color3.fromRGB(120, 235, 140)
    elseif count == 2 then
        return Color3.fromRGB(255, 215, 90)
    elseif count == 1 then
        return Color3.fromRGB(255, 115, 115)
    end
    return Color3.fromRGB(150, 152, 165)
end
local inventoryGuis = {}
local function getToolCounts(targetPlayer)
    local counts, order = {}, {}
    local function add(container)
        if not container then
            return
        end
        for _, item in ipairs(container:GetChildren()) do
            if item:IsA("Tool") and not IGNORED_TOOLS[item.Name:lower()] then
                if not counts[item.Name] then
                    counts[item.Name] = 0
                    table.insert(order, item.Name)
                end
                counts[item.Name] += 1
            end
        end
    end
    add(targetPlayer:FindFirstChildOfClass("Backpack"))     add(targetPlayer.Character)
    table.sort(order)
    return counts, order
end
local function destroyInventoryGui(targetPlayer)
    local data = inventoryGuis[targetPlayer]
    if data then
        data.gui:Destroy()
        inventoryGuis[targetPlayer] = nil
    end
end
local function createInventoryGui(targetPlayer)
    local slot = uiState.tag.slot(targetPlayer, "Inventory", 1)
    local list = Instance.new("Frame")
    list.Name = "List"
    list.Size = UDim2.fromScale(1, 0)
    list.AutomaticSize = Enum.AutomaticSize.Y
    list.BackgroundTransparency = 1
    list.Parent = slot.frame
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.Padding = UDim.new(0, 2)
    layout.Parent = list
    local data = { gui = slot, list = list, signature = nil }
    inventoryGuis[targetPlayer] = data
    return data
end
local function updatePlayerInventory(targetPlayer)
    local character = targetPlayer.Character
    local adornee = character and (
        character:FindFirstChild("Head")
        or character:FindFirstChild("HumanoidRootPart")
    )
    if not adornee then
        destroyInventoryGui(targetPlayer)
        return
    end
    local data = inventoryGuis[targetPlayer] or createInventoryGui(targetPlayer)
    data.gui.Adornee = adornee
    data.gui.Enabled = true
    local counts, order = getToolCounts(targetPlayer)
        local parts = {}
    for _, name in ipairs(order) do
        table.insert(parts, name .. "x" .. counts[name])
    end
    local signature = table.concat(parts, "|")
    if signature == data.signature then
        return
    end
    data.signature = signature
    for _, child in ipairs(data.list:GetChildren()) do
        if child:IsA("TextLabel") then
            child:Destroy()
        end
    end
    if #order == 0 then
        local empty = Instance.new("TextLabel")
        empty.LayoutOrder = 1
        empty.Size = UDim2.new(1, 0, 0, 18)
        empty.BackgroundTransparency = 1
        empty.FontFace = FontKit.Regular
        empty.TextSize = 15
        empty.TextColor3 = Color3.fromRGB(170, 170, 170)
        empty.TextStrokeTransparency = 0.5
        empty.Text = "(empty)"
        empty.Parent = data.list
        return
    end
    for index, name in ipairs(order) do
        local label = Instance.new("TextLabel")
        label.LayoutOrder = index
        label.Size = UDim2.fromOffset(0, 14)
        label.AutomaticSize = Enum.AutomaticSize.X         label.FontFace = FontKit.SemiBold
        label.TextSize = 12
        label.TextColor3 = uiState.toolColor(name)
        label.TextStrokeColor3 = Color3.new(0, 0, 0)
        label.TextStrokeTransparency = 0.3         label.Text = counts[name] > 1 and (name .. " x" .. counts[name]) or name
        label.Parent = data.list
        uiState.tag.styleChip(label, 5, 0)
    end
end
local function clearAllInventories()
    for targetPlayer in pairs(inventoryGuis) do
        destroyInventoryGui(targetPlayer)
    end
end
do
    -- Shared event-driven index of workspace objects (replaces per-second full-tree scans)
    local sets = { trap = {}, mine = {} }
    local started, lastResync, resyncing = false, 0, false
    local lastUsed, addedConn, removingConn = 0, nil, nil
    local function classify(inst)
        local name = inst.Name
        if name == "MineZone" or name == "MineOutline" or name == "DUELS_MineZones" then
            return
        end
        local lower = name:lower()
        if lower:find("beartrap_", 1, true)
            and (inst:IsA("BasePart") or inst:IsA("Model"))
        then
            sets.trap[inst] = true
        end
        if (lower:find("mine", 1, true) or lower:find("eye", 1, true))
            and (inst:IsA("Model") or inst:IsA("BasePart"))
        then
            sets.mine[inst] = true
        end
    end
    local function resync()
        if resyncing then
            return
        end
        resyncing = true
        lastResync = os.clock()
        task.spawn(function()
            local list = workspace:GetDescendants()
            for i = 1, #list do
                classify(list[i])
                if i % 3000 == 0 then
                    task.wait()
                end
            end
            for _, set in pairs(sets) do
                for inst in pairs(set) do
                    if not inst:IsDescendantOf(workspace) then
                        set[inst] = nil
                    end
                end
            end
            resyncing = false
        end)
    end
    local function stop()
        started = false
        if addedConn then
            addedConn:Disconnect()
            addedConn = nil
        end
        if removingConn then
            removingConn:Disconnect()
            removingConn = nil
        end
        table.clear(sets.trap)
        table.clear(sets.mine)
    end
    local function onAdded(inst)
        -- nobody asked for the index in the last 10 s (feature off): stop listening
        if os.clock() - lastUsed > 10 then
            stop()
            return
        end
        classify(inst)
    end
    local function start()
        started = true
        addedConn = workspace.DescendantAdded:Connect(onAdded)
        removingConn = workspace.DescendantRemoving:Connect(function(inst)
            sets.trap[inst] = nil
            sets.mine[inst] = nil
        end)
        resync()
    end
    uiState.wsIndex = {}
    -- returns a snapshot array, safe to iterate while the scene changes
    function uiState.wsIndex.get(kind)
        lastUsed = os.clock()
        if not started then
            start()
        elseif os.clock() - lastResync > 20 then
            resync()
        end
        local list = {}
        for inst in pairs(sets[kind]) do
            list[#list + 1] = inst
        end
        return list
    end
end
task.spawn(function()
    while true do
        if inventoryEnabled then
            for _, otherPlayer in ipairs(Players:GetPlayers()) do
                if otherPlayer ~= player then
                                        if isBlacklisted(otherPlayer) then
                        destroyInventoryGui(otherPlayer)
                    else
                        updatePlayerInventory(otherPlayer)
                    end
                end
            end
        end
        task.wait(0.25)
    end
end)
Players.PlayerRemoving:Connect(destroyInventoryGui)
do
    local function findStatObject(targetPlayer, key)
        local direct = targetPlayer:FindFirstChild(key)
        if direct and direct:IsA("ValueBase") then
            return direct
        end
        local leaderstats = targetPlayer:FindFirstChild("leaderstats")
        if leaderstats then
            local stat = leaderstats:FindFirstChild(key)
            if stat and stat:IsA("ValueBase") then
                return stat
            end
        end
        local recursive = targetPlayer:FindFirstChild(key, true)
        if recursive and recursive:IsA("ValueBase") then
            return recursive
        end
        return nil
    end
    function uiState.readPlayerStat(targetPlayer, key)
        if not targetPlayer then
            return nil
        end
        local ok, attribute = pcall(function()
            return targetPlayer:GetAttribute(key)
        end)
        if ok and attribute ~= nil then
            return attribute
        end
                local propertyOk, property = pcall(function()
            return targetPlayer[key]
        end)
        if propertyOk
            and (type(property) == "number" or type(property) == "string")
        then
            return property
        end
        local object = findStatObject(targetPlayer, key)
        if object and object:IsA("ValueBase") then
            return object.Value
        end
        return nil
    end
    function uiState.readPlayerNumber(targetPlayer, key)
        local value = uiState.readPlayerStat(targetPlayer, key)
        if type(value) == "number" then
            return value
        elseif type(value) == "string" then
            return tonumber(value)
        end
        return nil
    end
        local RICH_TEXT_ESCAPE = {
        ["&"] = "&amp;",
        ["<"] = "&lt;",
        [">"] = "&gt;",
    }
    function uiState.escapeRichText(value)
        return (tostring(value):gsub("[&<>]", RICH_TEXT_ESCAPE))
    end
end
uiState.origDisplayType = setmetatable({}, { __mode = "k" })
function uiState.setDefaultNameHidden(targetPlayer, hidden)
    local character = targetPlayer and targetPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid then
        return
    end
    if hidden then
        if uiState.origDisplayType[humanoid] == nil then
            uiState.origDisplayType[humanoid] = humanoid.DisplayDistanceType
        end
        if humanoid.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
            humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        end
    else
        local original = uiState.origDisplayType[humanoid]
        if original ~= nil then
            humanoid.DisplayDistanceType = original
            uiState.origDisplayType[humanoid] = nil
        end
    end
end
local nameGuis = {}
local function destroyNameGui(targetPlayer)
    local data = nameGuis[targetPlayer]
    if data then
        data.gui:Destroy()
        nameGuis[targetPlayer] = nil
        uiState.setDefaultNameHidden(targetPlayer, false)     end
end
local function clearNameGuis()
    for targetPlayer in pairs(nameGuis) do
        destroyNameGui(targetPlayer)
    end
end
do
    local statConnections = {}     local statObjects = {}
            local STAT_NAMES = {
        Lives = true,
        RankName = true,
        RankRP = true,
        OwnWins = true,
        Level = true,
        DeviceClass = true,
        AssignedCell = true,
    }
    local function requestRefresh()
        if refreshRoleHighlights then
            refreshRoleHighlights()
        end
    end
    local function bindValue(targetPlayer, object)
        if not STAT_NAMES[object.Name] or not object:IsA("ValueBase") then
            return
        end
        local watched = statObjects[targetPlayer]
        if watched[object] then
            return
        end
        watched[object] = true
        table.insert(
            statConnections[targetPlayer],
            object.Changed:Connect(requestRefresh)
        )
    end
    local function bindContainer(targetPlayer, container)
        for _, child in ipairs(container:GetChildren()) do
            bindValue(targetPlayer, child)
        end
    end
    function uiState.watchNameStats(targetPlayer)
        if statConnections[targetPlayer] then
            return
        end
        statObjects[targetPlayer] = {}
        local list = {}
        statConnections[targetPlayer] = list
        table.insert(
            list,
            targetPlayer.AttributeChanged:Connect(function(attribute)
                if STAT_NAMES[attribute] then
                    requestRefresh()
                end
            end)
        )
        bindContainer(targetPlayer, targetPlayer)
        local leaderstats = targetPlayer:FindFirstChild("leaderstats")
        if leaderstats then
            bindContainer(targetPlayer, leaderstats)
        end
        table.insert(list, targetPlayer.ChildAdded:Connect(function(child)
            bindValue(targetPlayer, child)
            if child.Name == "leaderstats" then
                bindContainer(targetPlayer, child)
            end
        end))
    end
    function uiState.clearNameStatWatchers(targetPlayer)
        local list = statConnections[targetPlayer]
        if not list then
            return
        end
        for _, connection in ipairs(list) do
            connection:Disconnect()
        end
        statConnections[targetPlayer] = nil
        statObjects[targetPlayer] = nil
    end
    function uiState.clearAllNameStatWatchers()
        local players = {}
        for targetPlayer in pairs(statConnections) do
            table.insert(players, targetPlayer)
        end
        for _, targetPlayer in ipairs(players) do
            uiState.clearNameStatWatchers(targetPlayer)
        end
    end
end
local function formatStatValue(value)
    if value == nil then
        return nil
    end
    if type(value) == "number" then
        if value % 1 == 0 then
            return tostring(math.floor(value))
        end
        return string.format("%.1f", value)
    end
    return tostring(value)
end
local function buildNameLines(targetPlayer, roleName)
    local name = uiState.escapeRichText(
        targetPlayer.DisplayName or targetPlayer.Name
    )
    if roleName then
        name = name .. ": " .. uiState.escapeRichText(roleName)
    end
    local lines = { name }
    if showRank then
        local rankName = uiState.readPlayerStat(targetPlayer, "RankName")
        local rankRP = uiState.readPlayerStat(targetPlayer, "RankRP")
        if rankName ~= nil or rankRP ~= nil then
            local left = rankName ~= nil
                and uiState.escapeRichText(rankName)
                or "?"
            local right = uiState.escapeRichText(formatStatValue(rankRP) or "?")
                        local rankHex = rankName ~= nil
                and uiState.toHex(uiState.rankColor(rankName))
                or "#C8CCDC"
            table.insert(
                lines,
                '<font color="' .. rankHex .. '">' .. left .. "</font>"
                    .. ' <font color="#8C93A8">|</font> '
                    .. '<font color="#FFFFFF">' .. right .. "</font>"
                    .. ' <font color="#8C93A8">RP</font>'
            )
        end
    end
    if showWins then
        local wins = uiState.readPlayerStat(targetPlayer, "OwnWins")
        local level = uiState.readPlayerStat(targetPlayer, "Level")
        if wins ~= nil or level ~= nil then
            local winsText = uiState.escapeRichText(formatStatValue(wins) or "?")
            local levelText = uiState.escapeRichText(formatStatValue(level) or "?")
            table.insert(
                lines,
                '<font color="#FFD84D">' .. winsText .. "</font>"
                    .. ' <font color="#8C93A8">wins</font>'
                    .. ' <font color="#8C93A8">-</font> '
                    .. '<font color="#8C93A8">lv.</font>'
                    .. '<font color="#7FD8FF">' .. levelText .. "</font>"
            )
        end
    end
    if uiState.showDevice then
        local device = uiState.readPlayerStat(targetPlayer, "DeviceClass")
        table.insert(
            lines,
            '<font color="#8C93A8">Device</font> '
                .. '<font color="#9CF29C">'
                .. uiState.escapeRichText(device ~= nil and tostring(device) or "?")
                .. "</font>"
        )
    end
    if uiState.showAge then
        local age = uiState.readPlayerStat(targetPlayer, "AccountAge")
        table.insert(
            lines,
            '<font color="#FFB86B">'
                .. uiState.escapeRichText(age ~= nil and formatStatValue(age) or "?")
                .. "</font>"
                .. ' <font color="#8C93A8">days</font>'
        )
    end
    if uiState.showCell then
        local cell = uiState.readPlayerStat(targetPlayer, "AssignedCell")
                if typeof(cell) == "Instance" then
            cell = cell.Name
        end
        table.insert(
            lines,
            '<font color="#8C93A8">Cell</font> '
                .. '<font color="#7FE0D0">'
                .. uiState.escapeRichText(cell ~= nil and tostring(cell) or "?")
                .. "</font>"
        )
    end
    return lines
end
function uiState.applyNameLines(data, lines, nameColor)
    local rows = data.rows
    for index, line in ipairs(lines) do
        local row = rows[index]
        if not row then
            row = Instance.new("TextLabel")
            row.Name = "Row" .. index
            row.LayoutOrder = index
            row.BackgroundTransparency = 1
            row.AutomaticSize = Enum.AutomaticSize.X
            row.FontFace = FontKit.SemiBold
            row.RichText = true             row.TextWrapped = false
            row.TextXAlignment = Enum.TextXAlignment.Center
            row.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
            row.TextStrokeTransparency = 0.3             row.Parent = data.chip
            rows[index] = row
        end
        local nameSize = uiState.nameSize or 11
        row.Size = UDim2.fromOffset(0, index == 1 and (nameSize + 3) or (nameSize + 1))
        row.TextSize = index == 1 and nameSize or math.max(nameSize - 1, 8)
        row.TextColor3 = index == 1
            and (uiState.nameMatchColor and nameColor or uiState.nameColor)
            or Color3.fromRGB(230, 233, 245)
        row.Text = line
    end
        for index = #lines + 1, #rows do
        rows[index]:Destroy()
        rows[index] = nil
    end
end
local function createNameGui(targetPlayer)
    local slot = uiState.tag.slot(targetPlayer, "Name", 2)
        local chip = Instance.new("Frame")
    chip.Name = "Chip"
    chip.AutomaticSize = Enum.AutomaticSize.XY
    chip.Size = UDim2.fromOffset(0, 0)
    chip.Parent = slot.frame
    uiState.tag.styleChip(chip, 6, 2)
    local rowsLayout = Instance.new("UIListLayout")
    rowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
    rowsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    rowsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    rowsLayout.Padding = UDim.new(0, 1)
    rowsLayout.Parent = chip
    local limit = Instance.new("UISizeConstraint")
    limit.MaxSize = Vector2.new(uiState.tag.WIDTH - 10, 200)
    limit.Parent = chip
    local data = { gui = slot, chip = chip, rows = {} }
    nameGuis[targetPlayer] = data
    uiState.applyNameLines(
        data,
        buildNameLines(targetPlayer, nil),
        Color3.fromRGB(255, 255, 255)
    )
    uiState.watchNameStats(targetPlayer)
    return data
end
function uiState.refreshNameLabelsForAll()
    if refreshRoleHighlights then
        refreshRoleHighlights()
    end
end
Players.PlayerRemoving:Connect(function(targetPlayer)
    destroyNameGui(targetPlayer)
    if uiState.clearNameStatWatchers then
        uiState.clearNameStatWatchers(targetPlayer)
    end
end)
local roleHighlights = {} local seekerObjects = {}
-- Seeker highlight: bez sledzenia zdarzen na obiektach. Jedno skanowanie workspace
-- odpala sie tylko po komunikacie "The seeker has been released."
do
local SEEKER_ANNOUNCE_PHRASE = "the seeker has been released"
local SEEKER_SCAN_DELAY = 0.5   -- sekundy po komunikacie (gra musi ustawic Adornee)
local SEEKER_SCAN_COOLDOWN = 3  -- ten sam komunikat z kilku kanalow = jedno skanowanie
local lastSeekerScan = 0
-- Bomba: odswiezenie tylko po komunikacie "... PLANTED A BOMB ..." i po Remotes.Game.BombHolderChanged
local BOMB_ANNOUNCE_PHRASE = "planted a bomb"
local BOMB_REFRESH_DELAY = 0.2  -- sekundy: gra musi przeniesc bombe do plecaka/postaci
local bombRefreshPending = false
local function requestBombRefresh()
    if bombRefreshPending then
        return
    end
    bombRefreshPending = true
    task.delay(BOMB_REFRESH_DELAY, function()
        bombRefreshPending = false
        if refreshRoleHighlights then
            refreshRoleHighlights()
        end
    end)
end
local function scanSeekerObjects()
    table.clear(seekerObjects)
    for _, inst in ipairs(workspace:GetDescendants()) do
        if SEEKER_OBJECT_NAMES[inst.Name:lower()] then
            seekerObjects[inst] = true
        end
    end
    if refreshRoleHighlights then
        refreshRoleHighlights()
    end
end
local function onPossibleAnnouncement(text)
    if type(text) ~= "string" then
        return
    end
    local lowered = text:lower()
    if lowered:find(BOMB_ANNOUNCE_PHRASE, 1, true) then
        requestBombRefresh()
        return
    end
    if not lowered:find(SEEKER_ANNOUNCE_PHRASE, 1, true) then
        return
    end
    local now = os.clock()
    if now - lastSeekerScan < SEEKER_SCAN_COOLDOWN then
        return
    end
    lastSeekerScan = now
    task.delay(SEEKER_SCAN_DELAY, scanSeekerObjects)
end
-- Kanal 1: RemoteEvent-y (np. Remotes.Simon.WardenAnnounce, argument tekstowy)
task.spawn(function()
    local ok, remotes = pcall(function()
        return game:GetService("ReplicatedStorage"):WaitForChild("Remotes", 10)
    end)
    if not ok or not remotes then
        return
    end
    local function hookRemote(inst)
        if inst:IsA("RemoteEvent") then
            if inst.Name == "BombHolderChanged" then
                inst.OnClientEvent:Connect(function()
                    requestBombRefresh()
                end)
            end
            inst.OnClientEvent:Connect(function(...)
                for i = 1, select("#", ...) do
                    onPossibleAnnouncement((select(i, ...)))
                end
            end)
        end
    end
    for _, inst in ipairs(remotes:GetDescendants()) do
        hookRemote(inst)
    end
    remotes.DescendantAdded:Connect(hookRemote)
end)
-- Kanal 2: tekst na ekranie (gdy komunikat idzie przez GUI, a nie remote)
local function hookLabel(inst)
    if inst:IsA("TextLabel") then
        inst:GetPropertyChangedSignal("Text"):Connect(function()
            onPossibleAnnouncement(inst.Text)
        end)
        onPossibleAnnouncement(inst.Text)
    end
end
for _, inst in ipairs(playerGui:GetDescendants()) do
    if inst:IsA("TextLabel") then
        inst:GetPropertyChangedSignal("Text"):Connect(function()
            onPossibleAnnouncement(inst.Text)
        end)
    end
end
playerGui.DescendantAdded:Connect(hookLabel)
end
local function getWeaponColor(targetPlayer)
    local found = {}
    local function scan(container)
        if not container then
            return
        end
        for _, item in ipairs(container:GetDescendants()) do
            local name = item.Name:lower()
                                    if name == "hotpotatobomb" then
                found["hotpotatobomb"] = true
            elseif item:IsA("Tool") then
                                                found[name] = true
            end
        end
    end
    scan(targetPlayer:FindFirstChildOfClass("Backpack"))
    scan(targetPlayer.Character)
    for _, weaponName in ipairs(WEAPON_PRIORITY) do
        if found[weaponName] then
            if weaponName == "pistol" then
                return WEAPON_COLORS["gun"]
            end
            return WEAPON_COLORS[weaponName]
        end
    end
    return nil
end
local function getWeaponRole(targetPlayer)
    local found = {}
    local function scan(container)
        if not container then
            return
        end
        for _, item in ipairs(container:GetDescendants()) do
            local name = item.Name:lower()
                                    if name == "hotpotatobomb" then
                found["hotpotatobomb"] = true
            elseif item:IsA("Tool") then
                                                found[name] = true
            end
        end
    end
    scan(targetPlayer:FindFirstChildOfClass("Backpack"))
    scan(targetPlayer.Character)
    for _, weaponName in ipairs(WEAPON_PRIORITY) do
        if found[weaponName] then
            if weaponName == "hotpotatobomb" then
                return "Bomb"
            end
            return weaponName:sub(1, 1):upper() .. weaponName:sub(2)
        end
    end
    return nil
end
do
-- Fill tylko za sciana: outline widoczny zawsze, fill tylko gdy gracz jest zasloniety
uiState.hlFillOnlyBehindWall = true
uiState.hlBehindWall = setmetatable({}, { __mode = "k" })
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.IgnoreWater = true
wallParams.RespectCanCollide = true
local function adorneeCharacter(adornee)
    if adornee:IsA("Model") then
        return adornee
    end
    return adornee:FindFirstAncestorOfClass("Model")
end
local function isAdorneeBehindWall(adornee, camera, ignoreList)
    local character = adorneeCharacter(adornee)
    local origin = camera.CFrame.Position
    local points = {}
    if character then
        for _, name in ipairs({ "Head", "HumanoidRootPart" }) do
            local part = character:FindFirstChild(name)
            if part and part:IsA("BasePart") then
                table.insert(points, part.Position)
            end
        end
    end
    if #points == 0 then
        if adornee:IsA("BasePart") then
            table.insert(points, adornee.Position)
        else
            return false
        end
    end
    wallParams.FilterDescendantsInstances = ignoreList
    for _, point in ipairs(points) do
        local result = workspace:Raycast(origin, point - origin, wallParams)
        if result == nil then
            return false -- jakikolwiek punkt widoczny = gracz nie jest za sciana
        end
    end
    return true
end
function uiState.roleFillFor(adornee)
    if not uiState.hlFillOnlyBehindWall then
        return uiState.hlFillTransparency
    end
    if uiState.hlBehindWall[adornee] then
        return uiState.hlFillTransparency
    end
    return 1
end
-- Rozlozone w czasie: stala liczba graczy na klatke (round-robin), cache listy ignorowanych,
-- pomijanie graczy poza ekranem. Koszt nie rosnie z liczba graczy.
uiState.hlWallPlayersPerFrame = 2
local ignoreList, ignoreAt = {}, 0
local queue, queueIndex = {}, 1
RunService.Heartbeat:Connect(function()
    if not uiState.hlFillOnlyBehindWall then
        return
    end
    local camera = workspace.CurrentCamera
    if not camera then
        return
    end
    local now = os.clock()
    if now - ignoreAt > 1 then
        ignoreAt = now
        ignoreList = {}
        for _, other in ipairs(Players:GetPlayers()) do
            if other.Character then
                table.insert(ignoreList, other.Character)
            end
        end
    end
    if queueIndex > #queue then
        queue, queueIndex = {}, 1
        for adornee in pairs(roleHighlights) do
            table.insert(queue, adornee)
        end
        if #queue == 0 then
            return
        end
    end
    local budget = uiState.hlWallPlayersPerFrame
    while budget > 0 and queueIndex <= #queue do
        local adornee = queue[queueIndex]
        queueIndex = queueIndex + 1
        local highlight = roleHighlights[adornee]
        if highlight and adornee.Parent then
            local character = adorneeCharacter(adornee)
            local root = character and character:FindFirstChild("HumanoidRootPart")
                or (adornee:IsA("BasePart") and adornee or nil)
            local onScreen = true
            if root then
                local _, visibleOnScreen = camera:WorldToViewportPoint(root.Position)
                onScreen = visibleOnScreen
            end
            if onScreen then
                budget = budget - 1
                uiState.hlBehindWall[adornee] =
                    isAdorneeBehindWall(adornee, camera, ignoreList)
                local want = uiState.roleFillFor(adornee)
                if highlight.FillTransparency ~= want then
                    highlight.FillTransparency = want
                end
            end
        end
    end
end)
end
local function removeRoleHighlight(adornee)
    local highlight = roleHighlights[adornee]
    if highlight then
        highlight:Destroy()
        roleHighlights[adornee] = nil
    end
end
local function clearRoleHighlights()
    for adornee in pairs(roleHighlights) do
        removeRoleHighlight(adornee)
    end
end
local function applyRoleHighlight(adornee, color)
    local highlight = roleHighlights[adornee]
    if not highlight then
        highlight = Instance.new("Highlight")
        highlight.Name = "RoleHighlight"
        highlight.Adornee = adornee
        highlight.FillTransparency = 1         highlight.OutlineTransparency = 0
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop         highlight.Parent = gui
        roleHighlights[adornee] = highlight
    end
    highlight.FillColor = color
    highlight.OutlineColor = color
    highlight.FillTransparency = uiState.roleFillFor(adornee)
    highlight.OutlineTransparency = uiState.hlOutlineTransparency
end
function uiState.applyHighlightStyle()
    for adornee, h in pairs(roleHighlights) do
        h.FillTransparency = uiState.roleFillFor(adornee)
        h.OutlineTransparency = uiState.hlOutlineTransparency
    end
    if uiState.applyScrapHighlightStyle then
        uiState.applyScrapHighlightStyle()
    end
end
local function updateRoleHighlights()
    local desired = {}           local desiredRoles = {}
                    uiState.blacklistColor = uiState.blacklistColor or Color3.fromRGB(255, 220, 0)
    for _, otherPlayer in ipairs(Players:GetPlayers()) do
        if otherPlayer ~= player and isBlacklisted(otherPlayer) then
            local character = otherPlayer.Character
            local humanoid = character
                and character:FindFirstChildOfClass("Humanoid")
                        if uiState.highlightBlacklist
                and character and not hasIgnoredHealth(humanoid)
            then
                desired[character] = uiState.blacklistColor
                desiredRoles[character] = "Blacklist"
            end
        elseif otherPlayer ~= player then
            local character = otherPlayer.Character
            if character then
                local humanoid = character:FindFirstChildOfClass("Humanoid")
                                if not hasIgnoredHealth(humanoid) then
                    local color = roleEnabled and getWeaponColor(otherPlayer) or nil
                                                                                if not color and hasForceField(character) then
                        color = FORCEFIELD_COLOR
                    end
                    if color then
                        desired[character] = color
                        desiredRoles[character] = getWeaponRole(otherPlayer)
                    end
                end
            end
        end
    end
        for obj in pairs(seekerObjects) do
        local ok, adornee = pcall(function()
            return obj.Adornee
        end)
        if roleEnabled and ok and adornee and adornee ~= player.Character then
            local seekerCharacter = adornee:IsA("Model")
                and adornee or adornee:FindFirstAncestorOfClass("Model")
            local seekerHumanoid = seekerCharacter
                and seekerCharacter:FindFirstChildOfClass("Humanoid")
            if not hasIgnoredHealth(seekerHumanoid) then
                                local ownerBlacklisted = false
                for _, otherPlayer in ipairs(Players:GetPlayers()) do
                    if isBlacklisted(otherPlayer)
                        and otherPlayer.Character
                        and adornee:IsDescendantOf(otherPlayer.Character)
                    then
                        ownerBlacklisted = true
                        break
                    end
                end
                if not ownerBlacklisted then
                    desired[adornee] = SEEKER_COLOR
                    desiredRoles[adornee] = "Seeker"
                end
            end
        end
    end
    if roleEnabled and uiState.yardActive and uiState.yardTaggers then
        for tagger in pairs(uiState.yardTaggers()) do
            if tagger ~= player.Character
                and desiredRoles[tagger] ~= "Blacklist"
            then
                local taggerHumanoid = tagger:FindFirstChildOfClass("Humanoid")
                if not hasIgnoredHealth(taggerHumanoid) then
                    desired[tagger] = uiState.yardColor
                    desiredRoles[tagger] = "Yard"
                end
            end
        end
    end
            if highlightAllEnabled then
        local roleAdornees = {}
        for adornee in pairs(desired) do
            table.insert(roleAdornees, adornee)
        end
        for _, otherPlayer in ipairs(Players:GetPlayers()) do
            if otherPlayer ~= player and not isBlacklisted(otherPlayer) then
                local character = otherPlayer.Character
                local humanoid = character
                    and character:FindFirstChildOfClass("Humanoid")
                if humanoid and humanoid.Health > 0
                    and not hasIgnoredHealth(humanoid)
                then
                                        local hasRole = false
                    for _, adornee in ipairs(roleAdornees) do
                        if adornee == character
                            or adornee:IsDescendantOf(character)
                            or character:IsDescendantOf(adornee)
                        then
                            hasRole = true
                            break
                        end
                    end
                    if not hasRole then
                        desired[character] = ALL_COLOR
                    end
                end
            end
        end
    end
        for adornee in pairs(roleHighlights) do
        if not desired[adornee] or not adornee:IsDescendantOf(workspace) then
            removeRoleHighlight(adornee)
        end
    end
        for adornee, color in pairs(desired) do
        if adornee:IsDescendantOf(workspace) then
            applyRoleHighlight(adornee, color)
        end
    end
        for _, otherPlayer in ipairs(Players:GetPlayers()) do
        if otherPlayer ~= player then
            local character = otherPlayer.Character
            local head = character and (
                character:FindFirstChild("Head")
                or character:FindFirstChild("HumanoidRootPart")
            )
            local humanoid = character
                and character:FindFirstChildOfClass("Humanoid")
            local color = character and desired[character]
            if color and head and humanoid and humanoid.Health > 0
                and not hasIgnoredHealth(humanoid)
            then
                local data = nameGuis[otherPlayer] or createNameGui(otherPlayer)
                data.gui.Adornee = head
                data.gui.Enabled = true
                                uiState.setDefaultNameHidden(otherPlayer, true)
                                local roleName = character and desiredRoles[character]
                                uiState.applyNameLines(
                    data,
                    buildNameLines(otherPlayer, roleName),
                    color:Lerp(Color3.new(1, 1, 1), 0.3)
                )
            else
                destroyNameGui(otherPlayer)
            end
        end
    end
end
do
local roleRefreshQueued = false
refreshRoleHighlights = function()
    if not (roleEnabled or highlightAllEnabled) then
                        if uiState.refreshHighlightDependents then
            uiState.refreshHighlightDependents()
        end
        return
    end
    if roleRefreshQueued then
        return
    end
    roleRefreshQueued = true
    task.defer(function()
        roleRefreshQueued = false
        if roleEnabled or highlightAllEnabled then
            updateRoleHighlights()
        end
                        if uiState.refreshHighlightDependents then
            uiState.refreshHighlightDependents()
        end
    end)
end
local playerConnections = {}    local characterConnections = {} local backpackConnections = {}
local function disconnectAll(list)
    if not list then
        return
    end
    for _, connection in ipairs(list) do
        connection:Disconnect()
    end
end
local function isRelevantRoleObject(inst)
    if inst.Name:lower() == "hotpotatobomb" then
        return false -- bomba odswiezana tylko komunikatem i BombHolderChanged
    end
    if inst:IsA("Tool") then
        return true
    end
    return inst.Name == "ForceField"
end
local function watchCharacter(targetPlayer, character)
    disconnectAll(characterConnections[targetPlayer])
    characterConnections[targetPlayer] = nil
    if not character then
        return
    end
    local list = {}
    local function onDescendantChange(inst)
        if isRelevantRoleObject(inst) then
            refreshRoleHighlights()
        end
    end
    table.insert(list, character.DescendantAdded:Connect(onDescendantChange))
    table.insert(list, character.DescendantRemoving:Connect(onDescendantChange))
        local function watchHumanoid(inst)
        if not inst or not inst:IsA("Humanoid") then
            return
        end
        table.insert(list, inst.Died:Connect(function()
            refreshRoleHighlights()
        end))
                        local wasIgnored = hasIgnoredHealth(inst)
        table.insert(list, inst:GetPropertyChangedSignal("Health"):Connect(function()
            local isIgnored = hasIgnoredHealth(inst)
            if isIgnored ~= wasIgnored then
                                local droppedBelowLimit = wasIgnored and not isIgnored
                wasIgnored = isIgnored
                refreshRoleHighlights()
                if droppedBelowLimit then
                    notify(
                        targetPlayer.Name .. ": HP "
                            .. math.floor(inst.Health + 0.5) .. " (<=200)",
                        Color3.fromRGB(80, 220, 120)
                    )
                end
            end
        end))
        refreshRoleHighlights()
    end
    watchHumanoid(character:FindFirstChildOfClass("Humanoid"))
    table.insert(list, character.ChildAdded:Connect(watchHumanoid))
    characterConnections[targetPlayer] = list
end
local function watchBackpack(targetPlayer, backpack)
    disconnectAll(backpackConnections[targetPlayer])
    backpackConnections[targetPlayer] = nil
    if not backpack then
        return
    end
    local function onDescendantChange(inst)
        if isRelevantRoleObject(inst) then
            refreshRoleHighlights()
        end
    end
    backpackConnections[targetPlayer] = {
        backpack.DescendantAdded:Connect(onDescendantChange),
        backpack.DescendantRemoving:Connect(onDescendantChange),
    }
end
local function watchPlayer(targetPlayer)
    if targetPlayer == player then
        return
    end
    disconnectAll(playerConnections[targetPlayer])
    playerConnections[targetPlayer] = nil
    local list = {}
    table.insert(list, targetPlayer.CharacterAdded:Connect(function(character)
        watchCharacter(targetPlayer, character)
        watchBackpack(targetPlayer, targetPlayer:FindFirstChildOfClass("Backpack"))
        refreshRoleHighlights()
    end))
    table.insert(list, targetPlayer.CharacterRemoving:Connect(function()
                disconnectAll(characterConnections[targetPlayer])
        disconnectAll(backpackConnections[targetPlayer])
        characterConnections[targetPlayer] = nil
        backpackConnections[targetPlayer] = nil
        refreshRoleHighlights()
    end))
        table.insert(list, targetPlayer.ChildAdded:Connect(function(inst)
        if inst:IsA("Backpack") then
            watchBackpack(targetPlayer, inst)
            refreshRoleHighlights()
        end
    end))
    table.insert(list, targetPlayer.ChildRemoved:Connect(function(inst)
        if inst:IsA("Backpack") then
            disconnectAll(backpackConnections[targetPlayer])
            backpackConnections[targetPlayer] = nil
            refreshRoleHighlights()
        end
    end))
    playerConnections[targetPlayer] = list
    watchCharacter(targetPlayer, targetPlayer.Character)
    watchBackpack(targetPlayer, targetPlayer:FindFirstChildOfClass("Backpack"))
end
for _, otherPlayer in ipairs(Players:GetPlayers()) do
    watchPlayer(otherPlayer)
end
Players.PlayerAdded:Connect(watchPlayer)
Players.PlayerRemoving:Connect(function(targetPlayer)
    if targetPlayer == player then
        return
    end
    disconnectAll(playerConnections[targetPlayer])
    disconnectAll(characterConnections[targetPlayer])
    disconnectAll(backpackConnections[targetPlayer])
    playerConnections[targetPlayer] = nil
    characterConnections[targetPlayer] = nil
    backpackConnections[targetPlayer] = nil
    refreshRoleHighlights()
end)
refreshRoleHighlights()
end
do
    local BEARTRAP_COLOR = Color3.fromRGB(255, 150, 60)     local LOCAL_TRAP_COLOR = Color3.fromRGB(90, 200, 130)     local beartrapHighlights = {}     local beartrapLabels = {}
            local function getPlayerFromTrapName(instName)
        local username = instName:lower():match("beartrap_(.+)")
        if not username or username == "" then
            return nil
        end
        for _, otherPlayer in ipairs(Players:GetPlayers()) do
            if otherPlayer.Name:lower() == username then
                return otherPlayer
            end
        end
        return nil
    end
    local function getTrapColor(targetPlayer)
                        if targetPlayer == player then
            return LOCAL_TRAP_COLOR
        end
        local character = targetPlayer.Character
        local highlight = character and roleHighlights[character]
        if highlight then
            return highlight.FillColor
        end
        local color = getWeaponColor(targetPlayer)
        if color then
            return color
        end
        if hasForceField(character) then
            return FORCEFIELD_COLOR
        end
        return BEARTRAP_COLOR
    end
    local function removeBeartrapVisual(inst)
        local highlight = beartrapHighlights[inst]
        if highlight then
            highlight:Destroy()
            beartrapHighlights[inst] = nil
        end
        local label = beartrapLabels[inst]
        if label then
            label:Destroy()
            beartrapLabels[inst] = nil
        end
    end
    function uiState.clearBeartrapHighlights()
        for inst in pairs(beartrapHighlights) do
            removeBeartrapVisual(inst)
        end
        for inst in pairs(beartrapLabels) do
            removeBeartrapVisual(inst)
        end
    end
    local function getLabelAdornee(inst)
        if inst:IsA("BasePart") then
            return inst
        end
        return inst.PrimaryPart
            or inst:FindFirstChildWhichIsA("BasePart", true)
    end
    local function applyBeartrapVisual(inst, displayName, color)
                local highlight = beartrapHighlights[inst]
        if not highlight then
            highlight = Instance.new("Highlight")
            highlight.Name = "BeartrapHighlight"
            highlight.Adornee = inst
            highlight.FillTransparency = 1
            highlight.OutlineTransparency = 0
            highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            highlight.Parent = gui
            beartrapHighlights[inst] = highlight
        end
        highlight.FillColor = color
        highlight.OutlineColor = color
                local label = beartrapLabels[inst]
        local adornee = getLabelAdornee(inst)
        if not adornee then
            if label then
                label:Destroy()
                beartrapLabels[inst] = nil
            end
            return
        end
                if label and (
            not label.Parent
            or not label.Adornee
            or not label.Adornee.Parent
        ) then
            label:Destroy()
            beartrapLabels[inst] = nil
            label = nil
        end
        if not label then
            label = Instance.new("BillboardGui")
            label.Name = "BeartrapNameLabel"
            label.Size = UDim2.fromOffset(160, 18)
            label.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
            label.AlwaysOnTop = true
            label.ResetOnSpawn = false
            label.MaxDistance = 500
            label.Adornee = adornee
            local text = Instance.new("TextLabel")
            text.Size = UDim2.fromScale(1, 1)
            text.BackgroundTransparency = 1
            text.FontFace = FontKit.Bold
            text.TextSize = 14
            text.TextStrokeColor3 = Color3.new(0, 0, 0)
            text.TextStrokeTransparency = 0.15
            text.TextTruncate = Enum.TextTruncate.AtEnd
            text.Parent = label
            label.Parent = playerGui
            beartrapLabels[inst] = label
        end
        local text = label:FindFirstChildOfClass("TextLabel")
        if text then
            text.Text = displayName .. " trap"
            text.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.3)
        end
    end
    local function updateBeartraps()
        if not uiState.beartrapHighlight then
            uiState.clearBeartrapHighlights()
            return
        end
        local wanted = {}
        -- jednorazowy skan workspace (wsIndex usypia po 10 s bez uzycia i po wznowieniu
        -- skanuje asynchronicznie, wiec nie nadaje sie do pojedynczego odswiezenia)
        for _, inst in ipairs(workspace:GetDescendants()) do
            if inst.Name:lower():find("beartrap_", 1, true)
                and (inst:IsA("BasePart") or inst:IsA("Model"))
            then
                local targetPlayer = getPlayerFromTrapName(inst.Name)
                if targetPlayer and not isBlacklisted(targetPlayer) then
                    wanted[inst] = {
                        displayName = targetPlayer.DisplayName or targetPlayer.Name,
                        color = getTrapColor(targetPlayer),
                    }
                end
            end
        end
                for inst in pairs(beartrapHighlights) do
            if not wanted[inst] then
                removeBeartrapVisual(inst)
            end
        end
        for inst in pairs(beartrapLabels) do
            if not wanted[inst] then
                removeBeartrapVisual(inst)
            end
        end
                for inst, info in pairs(wanted) do
            applyBeartrapVisual(inst, info.displayName, info.color)
        end
    end
    function uiState.refreshBeartraps()
        updateBeartraps()
    end
    -- Odswiezanie tylko po Remotes.Game.BearTrapEffect z pierwszym argumentem "TrapPlaced"
    local trapRefreshPending = false
    task.spawn(function()
        local ok, remote = pcall(function()
            return game:GetService("ReplicatedStorage")
                :WaitForChild("Remotes", 10)
                :WaitForChild("Game", 10)
                :WaitForChild("BearTrapEffect", 10)
        end)
        if not ok or not remote then
            return
        end
        remote.OnClientEvent:Connect(function(action)
            if action ~= "TrapPlaced" or trapRefreshPending then
                return
            end
            trapRefreshPending = true
            task.delay(0.3, function() -- gra musi utworzyc obiekt pulapki
                trapRefreshPending = false
                updateBeartraps()
            end)
        end)
    end)
    local beartrapButton, updateBeartrapToggle =
        createToggle("Beartraps ESP", 7, uiState.beartrapHighlight, uiState.visualsGroups.game,
            "Highlights and labels beartraps with the owner's name. Refreshes when a trap is placed.")
    beartrapButton.Activated:Connect(function()
        uiState.beartrapHighlight = not uiState.beartrapHighlight
        updateBeartrapToggle(uiState.beartrapHighlight)
        saveBlacklist()
        notifyToggle("Beartraps ESP on", "Beartraps ESP off", uiState.beartrapHighlight)
        uiState.refreshBeartraps()
    end)
end
do
local healthGuis = {}
local function destroyHealthGui(targetPlayer)
    local data = healthGuis[targetPlayer]
    if data then
        data.gui:Destroy()
        healthGuis[targetPlayer] = nil
    end
end
function clearHealthGuis()
    for targetPlayer in pairs(healthGuis) do
        destroyHealthGui(targetPlayer)
    end
end
local function createHealthGui(targetPlayer)
    local slot = uiState.tag.slot(targetPlayer, "Health", 4)
        local bar = Instance.new("Frame")
    bar.Name = "Bar"
    bar.Size = UDim2.fromOffset(46, 4)
    bar.BackgroundColor3 = Color3.fromRGB(10, 10, 14)
    bar.BackgroundTransparency = 0.4
    bar.BorderSizePixel = 0
    bar.ClipsDescendants = true
    bar.Parent = slot.frame
    addCorner(bar, 2)
    local barOutline = Instance.new("UIStroke")
    barOutline.Thickness = 1
    barOutline.Color = Color3.fromRGB(0, 0, 0)
    barOutline.Transparency = 0.5
    barOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    barOutline.Parent = bar
    local fill = Instance.new("Frame")
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = Color3.fromRGB(70, 230, 110)
    fill.BorderSizePixel = 0
    fill.Parent = bar
    addCorner(fill, 2)
    local data = { gui = slot, fill = fill }
    healthGuis[targetPlayer] = data
    return data
end
local function updateHealthGui(targetPlayer)
    local character = targetPlayer.Character
    local humanoid = character
        and character:FindFirstChildOfClass("Humanoid")
    local head = character and (
        character:FindFirstChild("Head")
        or character:FindFirstChild("HumanoidRootPart")
    )
    if not humanoid or not head or humanoid.Health <= 0
        or hasIgnoredHealth(humanoid)
    then
        destroyHealthGui(targetPlayer)
        return
    end
    local data = healthGuis[targetPlayer] or createHealthGui(targetPlayer)
    data.gui.Adornee = head
    local maxHealth = math.max(humanoid.MaxHealth, 1)
    local ratio = math.clamp(humanoid.Health / maxHealth, 0, 1)
    data.fill.Size = UDim2.fromScale(ratio, 1)
        local green = Color3.fromRGB(70, 230, 110)
    local yellow = Color3.fromRGB(255, 210, 50)
    local red = Color3.fromRGB(235, 60, 60)
    if ratio >= 0.5 then
        data.fill.BackgroundColor3 = yellow:Lerp(green, (ratio - 0.5) * 2)
    else
        data.fill.BackgroundColor3 = red:Lerp(yellow, ratio * 2)
    end
end
local hb = {
    wanted = {},         playerConns = {},     charConns = {},   }
local function disconnectList(list)
    if list then
        for _, connection in ipairs(list) do
            connection:Disconnect()
        end
    end
end
function hb.computeWanted()
    local wanted = hb.wanted
    table.clear(wanted)
    if highlightAllEnabled then
        for _, otherPlayer in ipairs(Players:GetPlayers()) do
            if otherPlayer ~= player and not isBlacklisted(otherPlayer) then
                wanted[otherPlayer] = true
            end
        end
    elseif roleEnabled then
                                for adornee in pairs(roleHighlights) do
            local character = adornee
                        if not character:IsA("Model")
                or not character:FindFirstChildOfClass("Humanoid")
            then
                character = adornee:FindFirstAncestorOfClass("Model")
            end
            local otherPlayer = character
                and Players:GetPlayerFromCharacter(character)
            if otherPlayer
                and otherPlayer ~= player
                and not isBlacklisted(otherPlayer)
            then
                wanted[otherPlayer] = true
            end
        end
    end
end
function hb.onHealthEvent(targetPlayer)
    if hb.wanted[targetPlayer] then
        updateHealthGui(targetPlayer)
    end
end
function hb.refreshAll()
    hb.computeWanted()
    for targetPlayer in pairs(healthGuis) do
        if not hb.wanted[targetPlayer] then
            destroyHealthGui(targetPlayer)
        end
    end
    for targetPlayer in pairs(hb.wanted) do
        updateHealthGui(targetPlayer)
    end
end
uiState.healthRefreshAll = hb.refreshAll
function hb.watchCharacter(targetPlayer, character)
    disconnectList(hb.charConns[targetPlayer])
    local list = {}
    hb.charConns[targetPlayer] = list
    local function hook(humanoid)
        local function onChange()
            hb.onHealthEvent(targetPlayer)
        end
        table.insert(list, humanoid:GetPropertyChangedSignal("Health"):Connect(onChange))
        table.insert(list, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(onChange))
        table.insert(list, humanoid.Died:Connect(onChange))
        onChange()
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        hook(humanoid)
    else
                task.spawn(function()
            local found = character:WaitForChild("Humanoid", 10)
            if found and hb.charConns[targetPlayer] == list then
                hook(found)
            end
        end)
    end
end
function hb.watchPlayer(targetPlayer)
    if targetPlayer == player or hb.playerConns[targetPlayer] then
        return
    end
    hb.playerConns[targetPlayer] = {
        targetPlayer.CharacterAdded:Connect(function(character)
            hb.watchCharacter(targetPlayer, character)
        end),
                targetPlayer.CharacterRemoving:Connect(function()
            destroyHealthGui(targetPlayer)
        end),
    }
    if targetPlayer.Character then
        hb.watchCharacter(targetPlayer, targetPlayer.Character)
    end
end
function hb.unwatchPlayer(targetPlayer)
    disconnectList(hb.playerConns[targetPlayer])
    disconnectList(hb.charConns[targetPlayer])
    hb.playerConns[targetPlayer] = nil
    hb.charConns[targetPlayer] = nil
    hb.wanted[targetPlayer] = nil
    destroyHealthGui(targetPlayer)
end
for _, existing in ipairs(Players:GetPlayers()) do
    hb.watchPlayer(existing)
end
Players.PlayerAdded:Connect(hb.watchPlayer)
Players.PlayerRemoving:Connect(hb.unwatchPlayer)
gui.Destroying:Connect(function()
    for targetPlayer in pairs(hb.playerConns) do
        hb.unwatchPlayer(targetPlayer)
    end
end)
end
do
local scrapHighlights = {} local scrapLabels = {}
function uiState.applyScrapHighlightStyle()
    for _, h in pairs(scrapHighlights) do
        h.FillTransparency = uiState.hlFillTransparency
        h.OutlineTransparency = uiState.hlOutlineTransparency
    end
end
local function getScrapLabelAdornee(inst)
        if inst:IsA("BasePart") then
        return inst
    end
    return inst.PrimaryPart
        or inst:FindFirstChildWhichIsA("BasePart", true)
end
local function removeScrapLabel(inst)
    local label = scrapLabels[inst]
    if label then
        label:Destroy()
        scrapLabels[inst] = nil
    end
end
local function removeScrapHighlight(inst)
    local highlight = scrapHighlights[inst]
    if highlight then
        highlight:Destroy()
        scrapHighlights[inst] = nil
    end
    removeScrapLabel(inst)
end
function clearScrapHighlights()
    for inst in pairs(scrapHighlights) do
        removeScrapHighlight(inst)
    end
end
local function applyScrapHighlight(inst)
    local highlight = scrapHighlights[inst]
    if not highlight then
        highlight = Instance.new("Highlight")
        highlight.Name = "ScrapHighlight"
        highlight.Adornee = inst
        highlight.FillTransparency = 1         highlight.OutlineTransparency = 0
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop         highlight.FillColor = SCRAP_COLOR
        highlight.OutlineColor = SCRAP_COLOR
        highlight.Parent = gui
        scrapHighlights[inst] = highlight
    end
    highlight.FillTransparency = uiState.hlFillTransparency
    highlight.OutlineTransparency = uiState.hlOutlineTransparency
                        local label = scrapLabels[inst]
    local labelAdornee = label and label.Adornee
    if label
        and (
            not label.Parent
            or not labelAdornee
            or not labelAdornee.Parent
        )
    then
        removeScrapLabel(inst)
    end
    if not scrapLabels[inst] then
        local adornee = getScrapLabelAdornee(inst)
        if adornee then
            local gui3d = Instance.new("BillboardGui")
            gui3d.Name = "ScrapNameLabel"
            gui3d.Size = UDim2.fromOffset(110, 16)
            gui3d.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
            gui3d.AlwaysOnTop = true
            gui3d.MaxDistance = 250
            gui3d.ResetOnSpawn = false
            local text = Instance.new("TextLabel")
            text.Size = UDim2.fromScale(1, 1)
            text.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
            text.BackgroundTransparency = 0.4
            text.BorderSizePixel = 0
            text.FontFace = FontKit.Medium
            text.TextSize = 13
            text.TextColor3 = SCRAP_COLOR
            text.TextStrokeTransparency = 0.6
            text.TextTruncate = Enum.TextTruncate.AtEnd
            text.Text = SCRAP_NAMES[inst.Name:lower()] or inst.Name
            text.Parent = gui3d
            local c = Instance.new("UICorner")
            c.CornerRadius = UDim.new(0, 3)
            c.Parent = text
            gui3d.Adornee = adornee
            gui3d.Parent = playerGui
            scrapLabels[inst] = gui3d
        end
    end
end
local function updateScrapHighlights()
        for inst in pairs(scrapHighlights) do
        if not inst:IsDescendantOf(workspace) then
            removeScrapHighlight(inst)
        end
    end
    local folder = workspace:FindFirstChild("ScrapPieces")
    if not folder then
        return
    end
    for _, inst in ipairs(folder:GetDescendants()) do
                        if inst:IsA("Model") then
            applyScrapHighlight(inst)
        elseif inst:IsA("BasePart")
            and not inst:FindFirstAncestorOfClass("Model")
        then
            applyScrapHighlight(inst)
        end
    end
end
task.spawn(function()
    while true do
        if scrapEnabled then
            updateScrapHighlights()
        end
        task.wait(2)     end
end)
end
local clearObjectNameLabels
do
local objectNameLabels = {}     local objectNameCandidates = {} local lastCandidateScan = 0
local function getObjectNameAdornee(inst)
        if inst:IsA("BasePart") then
        return inst
    end
    return inst.PrimaryPart
        or inst:FindFirstChildWhichIsA("BasePart", true)
end
local function removeObjectNameLabel(inst)
    local label = objectNameLabels[inst]
    if label then
        label:Destroy()
        objectNameLabels[inst] = nil
    end
end
function clearObjectNameLabels()
    for inst in pairs(objectNameLabels) do
        removeObjectNameLabel(inst)
    end
end
local function applyObjectNameLabel(inst)
        local label = objectNameLabels[inst]
    local labelAdornee = label and label.Adornee
    if label
        and (
            not label.Parent
            or not labelAdornee
            or not labelAdornee.Parent
        )
    then
        removeObjectNameLabel(inst)
    end
    if objectNameLabels[inst] then
        return
    end
    local anchor = getObjectNameAdornee(inst)
    if not anchor then
        return
    end
    local gui3d = Instance.new("BillboardGui")
    gui3d.Name = "ObjectLabel"
    gui3d.Size = UDim2.fromOffset(240, 16)     gui3d.StudsOffsetWorldSpace = Vector3.new(0, anchor.Size.Y / 2 + 2, 0)
    gui3d.AlwaysOnTop = true
    gui3d.MaxDistance = OBJECT_NAMES_RADIUS
    gui3d.ResetOnSpawn = false
    local text = Instance.new("TextLabel")
    text.Size = UDim2.fromScale(1, 1)
    text.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
    text.BackgroundTransparency = 0.4
    text.BorderSizePixel = 0
    text.FontFace = FontKit.Medium
    text.TextSize = 13
    text.TextColor3 = OBJECT_NAMES_COLOR
    text.TextStrokeTransparency = 0.6
    text.TextTruncate = Enum.TextTruncate.AtEnd
            local ok, fullPath = pcall(function()
        return inst:GetFullName()
    end)
    text.Text = ok and fullPath or inst.Name
    text.Parent = gui3d
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 3)
    c.Parent = text
    gui3d.Adornee = anchor
    gui3d.Parent = playerGui
    objectNameLabels[inst] = gui3d
end
local function updateObjectNames(myRoot)
        for inst in pairs(objectNameLabels) do
        if not inst:IsDescendantOf(workspace) then
            removeObjectNameLabel(inst)
        end
    end
    local rootPos = myRoot.Position
    local now = os.clock()
            if now - lastCandidateScan >= 15 then
        lastCandidateScan = now
        table.clear(objectNameCandidates)
                local characters = {}
        for _, otherPlayer in ipairs(Players:GetPlayers()) do
            if otherPlayer.Character then
                characters[otherPlayer.Character] = true
            end
        end
        for _, inst in ipairs(workspace:GetDescendants()) do
            if (inst:IsA("Model") or inst:IsA("BasePart"))
                and not inst:IsA("Terrain")
            then
                                local ancestor = inst
                local insideCharacter = false
                while ancestor and ancestor ~= workspace do
                    if characters[ancestor] then
                        insideCharacter = true
                        break
                    end
                    ancestor = ancestor.Parent
                end
                if not insideCharacter then
                    table.insert(objectNameCandidates, inst)
                end
            end
        end
    end
        local near = {}
    for _, inst in ipairs(objectNameCandidates) do
        local anchor = getObjectNameAdornee(inst)
        if anchor and anchor.Parent then
            local dist = (anchor.Position - rootPos).Magnitude
            if dist <= OBJECT_NAMES_RADIUS then
                table.insert(near, { inst = inst, dist = dist })
            end
        end
    end
    table.sort(near, function(a, b)
        return a.dist < b.dist
    end)
    local wanted = {}
    for index = 1, math.min(#near, OBJECT_NAMES_MAX) do
        local entry = near[index]
        wanted[entry.inst] = true
        applyObjectNameLabel(entry.inst)
    end
        for inst in pairs(objectNameLabels) do
        if not wanted[inst] then
            removeObjectNameLabel(inst)
        end
    end
end
task.spawn(function()
    while true do
        if objectNamesEnabled then
            local character = player.Character
            local myRoot = character
                and character:FindFirstChild("HumanoidRootPart")
            if myRoot then
                updateObjectNames(myRoot)
            end
        end
        task.wait(0.5)
    end
end)
end
local clearMineZones
do
local minesFolder = nil
local mineZones = {}
local MINE_OUTLINE_COLOR = Color3.fromRGB(0, 255, 170)
local function getMineBounds(inst)
    if inst:IsA("BasePart") then
        return inst.CFrame, inst.Size
    end
        local cf, size = inst:GetBoundingBox()
    return cf, size
end
local function removeMineZone(inst)
    local zone = mineZones[inst]
    if zone then
        zone:Destroy()
        mineZones[inst] = nil
    end
end
function clearMineZones()
    for inst in pairs(mineZones) do
        removeMineZone(inst)
    end
        if minesFolder then
        minesFolder:Destroy()
        minesFolder = nil
    end
end
local function sanitizeMineClone(clone)
    local doomed = {}
    for _, child in ipairs(clone:GetDescendants()) do
        if child:IsA("BaseScript")
            or child:IsA("Sound")
            or child:IsA("ParticleEmitter")
            or child:IsA("Fire")
            or child:IsA("Smoke")
            or child:IsA("Light")
            or child:IsA("Explosion")
        then
            table.insert(doomed, child)
        end
    end
    for _, child in ipairs(doomed) do
        child:Destroy()
    end
end
local function applyMineZone(inst, folder)
    local zone = mineZones[inst]
        if zone and not zone.Parent then
        removeMineZone(inst)
        zone = nil
    end
    if zone then
        return
    end
        pcall(function()
        inst.Archivable = true
    end)
    zone = inst:Clone()
    if not zone then
                local cf, size = getMineBounds(inst)
        zone = Instance.new("Part")
        zone.Size = size
        zone.CFrame = cf + Vector3.new(0, 1, 0)
        zone.Transparency = MINE_ZONE_TRANSPARENCY
    end
    sanitizeMineClone(zone)
    if zone:IsA("Model") then
        for _, part in ipairs(zone:GetDescendants()) do
            if part:IsA("BasePart") then
                part.Anchored = true
                part.CanCollide = false                 part.CanQuery = false                   part.CanTouch = false
                                if part.Transparency < 1 then
                    part.Transparency = MINE_ZONE_TRANSPARENCY
                end
            end
        end
        zone:PivotTo(inst:GetPivot() + Vector3.new(0, 1, 0))
    elseif zone:IsA("BasePart") then
        zone.Anchored = true
        zone.CanCollide = false
        zone.CanQuery = false
        zone.CanTouch = false
        zone.CastShadow = false
        if zone.Transparency < 1 then
            zone.Transparency = MINE_ZONE_TRANSPARENCY
        end
        zone.CFrame = inst.CFrame + Vector3.new(0, 1, 0)
    end
        local outline = Instance.new("Highlight")
    outline.Name = "MineOutline"
    outline.FillTransparency = 1
    outline.OutlineTransparency = 0
    outline.FillColor = MINE_OUTLINE_COLOR
    outline.OutlineColor = MINE_OUTLINE_COLOR
    outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    outline.Adornee = zone
    outline.Parent = zone
    zone.Name = "MineZone"
    zone.Parent = folder
    mineZones[inst] = zone
end
local function updateMineZones()
    if not minesFolder or not minesFolder.Parent then
        minesFolder = Instance.new("Folder")
        minesFolder.Name = "DUELS_MineZones"
        minesFolder.Parent = workspace
    end
            local matches = {}
    local matchedModels = {}
    for _, inst in ipairs(uiState.wsIndex.get("mine")) do
        if not inst:IsDescendantOf(workspace) then
            continue
        end
        local name = inst.Name:lower()
                                local isOwnObject = minesFolder
            and (inst == minesFolder or inst:IsDescendantOf(minesFolder))
        if not isOwnObject
            and (name:find("mine") or name:find("eye"))
            and (inst:IsA("Model") or inst:IsA("BasePart"))
        then
            table.insert(matches, inst)
            if inst:IsA("Model") then
                matchedModels[inst] = true
            end
        end
    end
        for _, inst in ipairs(matches) do
        local skip = false
        if inst:IsA("BasePart") then
            local model = inst:FindFirstAncestorOfClass("Model")
            if model and matchedModels[model] then
                skip = true
            end
        end
        if not skip then
            applyMineZone(inst, minesFolder)
        end
    end
end
task.spawn(function()
    while true do
        if minesEnabled then
            updateMineZones()
        end
        task.wait(1)
    end
end)
end
uiState.lastSimonText = nil
uiState.deathOrderAllWasOn = nil
uiState.simonCommandId = 0
local pendingSprintId = nil
local SIMON_BLOCK_KEYS = {
    ["SimonBlockMove"] = {
        Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
        Enum.KeyCode.Space,
        Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right,
                Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift,
    },
    ["SimonBlockDance"] = { Enum.KeyCode.B },
    ["SimonBlockSprint"] = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift },
    ["SimonBlockWalk"] = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift },
}
local SIMON_BLOCK_NAMES = { "SimonBlockMove", "SimonBlockDance", "SimonBlockSprint", "SimonBlockWalk" }
uiState.simonBlocksActive = false
uiState.simonBlockSetAt = 0
uiState.simonHiddenGrace = 0.3
uiState.finishBackWallPadding = 10
function uiState.inFinishBackWall()
    local map = workspace:FindFirstChild("Map")
    local arena = map and map:FindFirstChild("SimonRaceArena")
    local part = arena and arena:FindFirstChild("FinishBackWall")
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not part or not root then
        return false
    end
    local cf, size
    if part:IsA("BasePart") then
        cf, size = part.CFrame, part.Size
    elseif part:IsA("Model") then
        local ok, bboxCf, bboxSize = pcall(function()
            return part:GetBoundingBox()
        end)
        if not ok or not bboxCf then
            return false
        end
        cf, size = bboxCf, bboxSize
    else
        return false
    end
    local localPos = cf:Inverse() * root.Position
    local pad = uiState.finishBackWallPadding
    return math.abs(localPos.X) <= size.X / 2 + pad
        and math.abs(localPos.Y) <= size.Y / 2 + pad
        and math.abs(localPos.Z) <= size.Z / 2 + pad
end
local function clearSimonBlocks()
    for _, actionName in ipairs(SIMON_BLOCK_NAMES) do
        pcall(function()
            ContextActionService:UnbindAction(actionName)
        end)
    end
    uiState.simonBlocksActive = false
    uiState.simonBlockNotified = {}
end
uiState.simonBlockNotified = {}
uiState.simonBlockMessages = {
    SimonBlockMove = "Auto Simon: movement blocked",
    SimonBlockDance = "Auto Simon: dance blocked",
    SimonBlockSprint = "Auto Simon: sprint blocked",
    SimonBlockWalk = "Auto Simon: walk blocked",
}
-- Auto Simon pauzuje, gdy moja postac (Workspace.<Gracz>) ma obiekt ForceField
function uiState.simonFfPaused()
    return hasForceField(player.Character)
end
local function setSimonBlock(actionName)
    if uiState.inFinishBackWall() or uiState.simonFfPaused() then
        return
    end
    local keyCodes = SIMON_BLOCK_KEYS[actionName]
            ContextActionService:BindActionAtPriority(
        actionName,
        function()
            return Enum.ContextActionResult.Sink
        end,
        false,
        Enum.ContextActionPriority.High.Value + 1000,
        unpack(keyCodes)
    )
    uiState.simonBlocksActive = true
    uiState.simonBlockSetAt = os.clock()
    -- powiadomienie o zablokowaniu inputu (raz na blokade)
    if not uiState.simonBlockNotified[actionName] then
        uiState.simonBlockNotified[actionName] = true
        if uiState.notify then
            uiState.notify(
                uiState.simonBlockMessages[actionName] or "Auto Simon: input blocked",
                Color3.fromRGB(255, 85, 85)
            )
        end
    end
end
local function simonPressKey(keyCode, duration)
    if uiState.inFinishBackWall() or uiState.simonFfPaused() then
        return
    end
    task.spawn(function()
        pcall(function()
            VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
        end)
        task.wait(duration)
        pcall(function()
            VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
        end)
    end)
end
do
    local wasPaused = false
    local conns = {}
    local function recheck()
        local paused = uiState.simonFfPaused()
        if paused == wasPaused then
            return
        end
        wasPaused = paused
        if paused then
            uiState.simonCommandId = uiState.simonCommandId + 1
            pendingSprintId = nil
            clearSimonBlocks()
            if simonEnabled then
                pcall(notify, "Auto Simon paused: ForceField", Color3.fromRGB(255, 190, 60))
            end
        elseif simonEnabled then
            pcall(notify, "ForceField gone: Auto Simon resumed", Color3.fromRGB(80, 220, 120))
        end
    end
    local function watch(character)
        for _, c in ipairs(conns) do
            c:Disconnect()
        end
        conns = {}
        if not character then
            return
        end
        local function onChange(inst)
            if inst.Name == "ForceField" then
                task.defer(recheck)
            end
        end
        table.insert(conns, character.DescendantAdded:Connect(onChange))
        table.insert(conns, character.DescendantRemoving:Connect(onChange))
        recheck()
    end
    player.CharacterAdded:Connect(watch)
    watch(player.Character)
end
-- Auto crouch: gra moze uzywac Ctrl albo C, a crouch jest utrzymywany klawiszem.
-- Probujemy po kolei, sprawdzamy czy postac faktycznie kuca i trzymamy klawisz
-- do nastepnej komendy Simona (max 6 s), zeby nie wstac przed sprawdzeniem.
uiState.simonCrouchKey = nil
function uiState.simonCrouch(commandId)
    if uiState.inFinishBackWall() or uiState.simonFfPaused() then
        return
    end
    local character = player.Character
    local hum = character and character:FindFirstChildOfClass("Humanoid")
    if not hum then
        return
    end
    local function snapshot()
        return {
            walk = hum.WalkSpeed,
            hip = hum.HipHeight,
            cam = hum.CameraOffset,
        }
    end
    local function isCrouching(base)
        if hum.WalkSpeed < base.walk - 0.5 then
            return true
        end
        if math.abs(hum.HipHeight - base.hip) > 0.05 then
            return true
        end
        if (hum.CameraOffset - base.cam).Magnitude > 0.05 then
            return true
        end
        for name, value in pairs(character:GetAttributes()) do
            if value == true and tostring(name):lower():find("crouch", 1, true) then
                return true
            end
        end
        local ok, tracks = pcall(function()
            return hum:GetPlayingAnimationTracks()
        end)
        if ok and tracks then
            for _, track in ipairs(tracks) do
                local trackName = (track.Name or ""):lower()
                local animName = track.Animation and (track.Animation.Name or ""):lower() or ""
                if trackName:find("crouch", 1, true) or animName:find("crouch", 1, true) then
                    return true
                end
            end
        end
        return false
    end
    local function setKey(key, down)
        pcall(function()
            VirtualInputManager:SendKeyEvent(down, key, false, game)
        end)
    end
    task.spawn(function()
        local held = {}
        local base = snapshot()
        local candidates = { Enum.KeyCode.LeftControl, Enum.KeyCode.C }
        if uiState.simonCrouchKey then
            candidates = { uiState.simonCrouchKey }
        end
        local worked = false
        for _, key in ipairs(candidates) do
            setKey(key, true)
            held[#held + 1] = key
            task.wait(0.3)
            if isCrouching(base) or uiState.simonCrouchKey then
                uiState.simonCrouchKey = key
                worked = true
                break
            end
            setKey(key, false)
            held[#held] = nil
            task.wait(0.1)
        end
        if not worked then
            -- brak widocznego efektu: trzymamy oba klawisze naraz
            for _, key in ipairs({ Enum.KeyCode.LeftControl, Enum.KeyCode.C }) do
                setKey(key, true)
                held[#held + 1] = key
            end
        end
        local startedAt = os.clock()
        while os.clock() - startedAt < 6
            and uiState.simonCommandId == commandId
            and hum.Parent
        do
            task.wait(0.05)
        end
        for _, key in ipairs(held) do
            setKey(key, false)
        end
    end)
end
do
    local posConn = nil
    local function onPosition()
        if uiState.simonBlocksActive and uiState.inFinishBackWall() then
            clearSimonBlocks()
        end
    end
    local function bindRoot(character)
        if posConn then
            posConn:Disconnect()
            posConn = nil
        end
        local root = character and character:WaitForChild("HumanoidRootPart", 10)
        if root then
            posConn = root:GetPropertyChangedSignal("Position"):Connect(onPosition)
        end
    end
    task.spawn(bindRoot, player.Character)
    player.CharacterAdded:Connect(bindRoot)
end
local buildSeatBarrier
local clearSeatBarrier
do
local SEAT_BARRIER_HEIGHT = 26
local SEAT_BARRIER_SEGMENTS = 40
local SEAT_BARRIER_SHRINK = 3 local SEAT_BARRIER_TRANSPARENCY = 0.8 local SEAT_BARRIER_COLOR = Color3.fromRGB(163, 162, 165) local SEAT_BARRIER_OVERLAP = 0.6
local seatBarrierFolder = nil
local seatBarrierActive = false
local seatLastCenter = nil
local seatLastRadius = nil
local function getChairRingGeometry()
    local ring = workspace:FindFirstChild("ChairRing")
    if not ring then
        return nil, nil
    end
    local positions = {}
    for _, inst in ipairs(ring:GetChildren()) do
        if inst.Name:match("^Chair_%d+$") then
            local ok, pos = pcall(function()
                if inst:IsA("BasePart") then
                    return inst.Position
                end
                return inst:GetPivot().Position
            end)
            if ok and pos then
                positions[#positions + 1] = pos
            end
        end
    end
    if #positions < 3 then
        return nil, nil
    end
        local center = Vector3.zero
    for _, pos in ipairs(positions) do
        center += pos
    end
    center /= #positions
        local radius = 0
    for _, pos in ipairs(positions) do
        radius += (pos - center).Magnitude
    end
    radius /= #positions
    return center, radius
end
local function buildSeatBarrierSegments(center, radius)
    if seatBarrierFolder then
        seatBarrierFolder:Destroy()
    end
    seatBarrierFolder = Instance.new("Folder")
    seatBarrierFolder.Name = "SeatBarrier"
    seatBarrierFolder.Parent = workspace
        local wallMidY = center.Y + SEAT_BARRIER_HEIGHT / 2 - 2
                local skinOk = pcall(function()
        local anchor = Instance.new("Part")
        anchor.Name = "SeatBarrierAnchor"
        anchor.Anchored = true
        anchor.CanCollide = false
        anchor.CanQuery = false
        anchor.CanTouch = false
        anchor.CastShadow = false
        anchor.Transparency = 1
        anchor.Size = Vector3.new(0.2, 0.2, 0.2)
        anchor.CFrame = CFrame.new(center.X, wallMidY, center.Z)
        anchor.Parent = seatBarrierFolder
        local tube = Instance.new("CylinderHandleAdornment")
        tube.Name = "SeatBarrierSkin"
        tube.Adornee = anchor
                tube.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
        tube.Height = SEAT_BARRIER_HEIGHT
        tube.Radius = radius + 0.5
        tube.InnerRadius = math.max(radius - 0.5, 0)
        tube.Color3 = SEAT_BARRIER_COLOR
        tube.Transparency = SEAT_BARRIER_TRANSPARENCY
        tube.AlwaysOnTop = false
        tube.ZIndex = 1
        tube.Parent = anchor
    end)
    for i = 0, SEAT_BARRIER_SEGMENTS - 1 do
        local a1 = (i / SEAT_BARRIER_SEGMENTS) * math.pi * 2
        local a2 = ((i + 1) / SEAT_BARRIER_SEGMENTS) * math.pi * 2
        local mid = (a1 + a2) / 2
        local length = 2 * math.sin((a2 - a1) / 2) * radius
            + SEAT_BARRIER_OVERLAP
        local pos = Vector3.new(
            center.X + math.cos(mid) * radius,
            wallMidY,
            center.Z + math.sin(mid) * radius
        )
        local segment = Instance.new("Part")
        segment.Name = "SeatBarrierSegment"
        segment.Anchored = true
        segment.CanCollide = true
        segment.CanQuery = false         segment.CanTouch = false
                segment.Transparency = skinOk and 1 or SEAT_BARRIER_TRANSPARENCY
        segment.Color = SEAT_BARRIER_COLOR
        segment.CastShadow = false
                segment.Size = Vector3.new(1, SEAT_BARRIER_HEIGHT, length)
        segment.CFrame = CFrame.lookAt(pos, Vector3.new(
            center.X + math.cos(a1) * radius,
            wallMidY,
            center.Z + math.sin(a1) * radius
        ))
        segment.Parent = seatBarrierFolder
    end
end
clearSeatBarrier = function()
    seatBarrierActive = false
    if seatBarrierFolder then
        seatBarrierFolder:Destroy()
        seatBarrierFolder = nil
    end
    seatLastCenter = nil
    seatLastRadius = nil
end
buildSeatBarrier = function()
    seatBarrierActive = true
    uiState.seatBarrierSetAt = os.clock()
    seatLastCenter = nil
    seatLastRadius = nil
end
function uiState.seatBarrierIsActive()
    return seatBarrierActive
end
task.spawn(function()
    while true do
        if seatBarrierActive then
            local center, radius = getChairRingGeometry()
            if center then
                radius = math.max(radius - SEAT_BARRIER_SHRINK, 1)
                local changed = seatLastCenter == nil
                    or (center - seatLastCenter).Magnitude > 0.5
                    or math.abs(radius - seatLastRadius) > 0.5
                if changed then
                    seatLastCenter = center
                    seatLastRadius = radius
                    buildSeatBarrierSegments(center, radius)
                end
            elseif seatBarrierFolder
                and #seatBarrierFolder:GetChildren() > 0
            then
                                seatBarrierFolder:Destroy()
                seatBarrierFolder = nil
            end
        end
        task.wait(0.5)
    end
end)
end
do
            local SPAWN_MODEL_EXTEND_DOWN = 5
    local SPAWN_MODEL_HEIGHT = 18 + SPAWN_MODEL_EXTEND_DOWN
    local SPAWN_MODEL_RADIUS = 3.0
    local SPAWN_MODEL_SEGMENTS = 24
    local SPAWN_MODEL_OVERLAP = 0.6
    local SPAWN_MODEL_COLOR = Color3.fromRGB(120, 200, 255)
                local SPAWN_MODEL_COLLIDER_TRANSPARENCY = 1
                local SPAWN_MODEL_VISUAL_TRANSPARENCY = 0.8
    local SPAWN_MODEL_VISUAL_SEGMENTS = 40
    local SPAWN_MODEL_VISUAL_THICKNESS = 0.05
    local enabled = false
    local modelFolder = nil
    local function clearModel()
        if modelFolder then
            modelFolder:Destroy()
            modelFolder = nil
        end
                local stale = workspace:FindFirstChild("SpawnModel")
        if stale then
            stale:Destroy()
        end
    end
    clearModel()
    local function addPart(name, size, cframe, collide, transparency)
        local part = Instance.new("Part")
        part.Name = name
        part.Anchored = true
        part.CanCollide = collide
        part.CanQuery = false         part.CanTouch = false
        part.CastShadow = false
        part.Material = Enum.Material.SmoothPlastic
        part.Transparency = transparency
        part.Color = SPAWN_MODEL_COLOR
        part.Size = size
        part.CFrame = cframe
        part.Parent = modelFolder
        return part
    end
    local function spawnModel()
        clearModel()
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root then
            return false
        end
        modelFolder = Instance.new("Folder")
        modelFolder.Name = "SpawnModel"
        modelFolder.Parent = workspace
        local center = root.Position
        local bottomY = center.Y - 3 - SPAWN_MODEL_EXTEND_DOWN
        local wallMidY = bottomY + SPAWN_MODEL_HEIGHT / 2
        for i = 0, SPAWN_MODEL_SEGMENTS - 1 do
            local a1 = (i / SPAWN_MODEL_SEGMENTS) * math.pi * 2
            local a2 = ((i + 1) / SPAWN_MODEL_SEGMENTS) * math.pi * 2
            local mid = (a1 + a2) / 2
            local length = 2 * math.sin((a2 - a1) / 2) * SPAWN_MODEL_RADIUS
                + SPAWN_MODEL_OVERLAP
            local pos = Vector3.new(
                center.X + math.cos(mid) * SPAWN_MODEL_RADIUS,
                wallMidY,
                center.Z + math.sin(mid) * SPAWN_MODEL_RADIUS
            )
            addPart(
                "SpawnModelWall",
                Vector3.new(1, SPAWN_MODEL_HEIGHT, length),
                CFrame.lookAt(pos, Vector3.new(
                    center.X + math.cos(a1) * SPAWN_MODEL_RADIUS,
                    wallMidY,
                    center.Z + math.sin(a1) * SPAWN_MODEL_RADIUS
                )),
                true,
                SPAWN_MODEL_COLLIDER_TRANSPARENCY
            )
        end
                                        local skinOk = pcall(function()
            local anchor = addPart(
                "SpawnModelAnchor",
                Vector3.new(0.2, 0.2, 0.2),
                CFrame.new(center.X, wallMidY, center.Z),
                false,
                1
            )
            local tube = Instance.new("CylinderHandleAdornment")
            tube.Name = "SpawnModelSkin"
            tube.Adornee = anchor
                        tube.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
            tube.Height = SPAWN_MODEL_HEIGHT
            tube.Radius = SPAWN_MODEL_RADIUS + 0.5
            tube.InnerRadius = SPAWN_MODEL_RADIUS - 0.5
            tube.Color3 = SPAWN_MODEL_COLOR
            tube.Transparency = SPAWN_MODEL_VISUAL_TRANSPARENCY
            tube.AlwaysOnTop = false
            tube.ZIndex = 1
            tube.Parent = anchor
        end)
                if not skinOk then
            local visualCount = SPAWN_MODEL_VISUAL_SEGMENTS
            local visualChord = 2 * math.sin(math.pi / visualCount) * SPAWN_MODEL_RADIUS
            for i = 0, visualCount - 1 do
                local a1 = (i / visualCount) * math.pi * 2
                local a2 = ((i + 1) / visualCount) * math.pi * 2
                local mid = (a1 + a2) / 2
                local pos = Vector3.new(
                    center.X + math.cos(mid) * SPAWN_MODEL_RADIUS,
                    wallMidY,
                    center.Z + math.sin(mid) * SPAWN_MODEL_RADIUS
                )
                addPart(
                    "SpawnModelSkin",
                                        Vector3.new(
                        SPAWN_MODEL_VISUAL_THICKNESS,
                        SPAWN_MODEL_HEIGHT,
                        visualChord + 0.02
                    ),
                    CFrame.lookAt(pos, Vector3.new(
                        center.X + math.cos(a1) * SPAWN_MODEL_RADIUS,
                        wallMidY,
                        center.Z + math.sin(a1) * SPAWN_MODEL_RADIUS
                    )),
                    false,
                    SPAWN_MODEL_VISUAL_TRANSPARENCY
                )
            end
        end
        return true
    end
    function uiState.spawnModelGet()
        return enabled
    end
    function uiState.spawnModelSet(state)
        enabled = state and true or false
        if enabled then
            if not spawnModel() then
                enabled = false
                notify("Spawn Model: no character")
            end
        else
            clearModel()
        end
        if uiState.spawnModelUpdate then
            uiState.spawnModelUpdate(enabled)
        end
        return enabled
    end
    function uiState.spawnModelToggle()
        return uiState.spawnModelSet(not enabled)
    end
        player.CharacterAdded:Connect(function(character)
        if not enabled then
            return
        end
        clearModel()
        task.spawn(function()
            local root = character:WaitForChild("HumanoidRootPart", 10)
            if root and enabled then
                spawnModel()
            end
        end)
    end)
end
local function hasWord(text, word)
    return text:find(word, 1, true) ~= nil
end
function uiState.hasWholeWord(text, word, allowPlural)
    if word == "" then
        return false
    end
    local init = 1
    while true do
        local first, last = text:find(word, init, true)
        if not first then
            return false
        end
        local before = first == 1 and "" or text:sub(first - 1, first - 1)
        local after = text:sub(last + 1, last + 1)
        if allowPlural and after == "s" then
            after = text:sub(last + 2, last + 2)
        end
        if not before:match("[%w_]") and not after:match("[%w_]") then
            return true
        end
        init = first + 1
    end
end
uiState.simonActionDelay = 0.5
uiState.findSeatBlockTime = 0.5
local function handleSimonText(rawText)
        if uiState.inFinishBackWall() or uiState.simonFfPaused() then
        uiState.simonCommandId = uiState.simonCommandId + 1
        pendingSprintId = nil
        clearSimonBlocks()
        clearSeatBarrier()
        return
    end
        local t = rawText:lower():gsub("['`’]", "")
            t = t:gsub("%f[%a]do%s+not%f[%A]", "dont")
    uiState.simonCommandId = uiState.simonCommandId + 1
    clearSimonBlocks()
            clearSeatBarrier()
        if uiState.simonOpts.deathOrder and hasWord(t, "death order") then
                if uiState.deathOrderAllWasOn == nil then
            uiState.deathOrderAllWasOn = highlightAllEnabled
        end
        if not highlightAllEnabled then
            highlightAllEnabled = true
            updateAll(true)
            refreshRoleHighlights()
        end
        if not hotkeyEnabled then
            hotkeyEnabled = true
            updateHotkey(true)
        end
        if not autoClickEnabled then
            autoClickEnabled = true
            updateClick(true)
        end
        notify("Death Order: Highlights + Aim lock + Auto Shoot")
    end
    if uiState.simonOpts.mines and hasWord(t, "simon says") and hasWord(t, "memorize") and hasWord(t, "mine") then
        if not minesEnabled then
            minesEnabled = true
            updateMines(true)
            if uiState.finishZoneSync then
                uiState.finishZoneSync()
            end
            notify("Memorize the mines: Mine field ESP on")
        end
    end
    if uiState.simonOpts.mazeMap and hasWord(t, "simon says") and hasWord(t, "memorize")
        and t:find("way out", 1, true)
    then
        local myId = uiState.simonCommandId
        task.spawn(function()
            local previous
            local startedAt = os.clock()
            while uiState.simonCommandId == myId and os.clock() - startedAt < 30 do
                local simon = playerGui:FindFirstChild("SimonUI")
                local main = simon and simon:FindFirstChild("Main")
                local timer = main and main:FindFirstChild("ReactTimer")
                local value = timer and tonumber(tostring(timer.Text):match("%d+%.?%d*"))
                if value then
                    -- stary, nieruchomy tekst timera nie odpala; liczy sie dopiero odliczanie
                    if previous and value < previous and value > 0 and value < 4 then
                        if uiState.mazeMapBuild then
                            uiState.mazeMapBuild()
                            notify("Memorize the way out: Maze ESP on")
                        end
                        return
                    end
                    previous = value
                end
                task.wait(0.03)
            end
        end)
    end
                            local myName = (player.DisplayName:lower():gsub("['`’]", ""))
    if uiState.simonOpts.duel
        and uiState.hasWholeWord(t, myName, false)
        and uiState.hasWholeWord(t, "duel", true)
        and not uiState.hasWholeWord(t, "obby", true)
    then
        if not hotkeyEnabled then
            hotkeyEnabled = true
            updateHotkey(true)
        end
        if not autoClickEnabled then
            autoClickEnabled = true
            updateClick(true)
        end
        notify("Targeted: Aim lock + Auto Shoot")
    end
                        local stopAtValue = hasWord(t, "simon")
        and t:match("stop[^%d]*at%s+([%d%.]+)")
    if stopAtValue then
        setSplitCommandTarget(stopAtValue)
    else
        clearSplitCommandTarget()
    end
                            if hasWord(t, "dont") and uiState.hasWholeWord(t, "move", false) then
        local myId = uiState.simonCommandId
        task.delay(1.3, function()
            if uiState.simonOpts.dontMove and uiState.simonCommandId == myId then
                setSimonBlock("SimonBlockMove")
            end
        end)
    elseif uiState.simonOpts.findSeat and t:match("^%s*find a seat%.?%s*$") then
                                                        setSimonBlock("SimonBlockMove")
        local seatId = uiState.simonCommandId
        task.delay(uiState.findSeatBlockTime, function()
            if uiState.simonCommandId == seatId then
                clearSimonBlocks()
            end
        end)
        buildSeatBarrier()
    elseif uiState.simonOpts.move and uiState.hasWholeWord(t, "move", false) then
        setSimonBlock("SimonBlockMove")
    end
    local simonSays = hasWord(t, "simon says")
    local isForbidden = hasWord(t, "dont")
            if uiState.simonOpts.walk and hasWord(t, "walk") then
        setSimonBlock("SimonBlockWalk")
    end
                local timedAction = t:match("^%s*simon%s+says%s+(%a+)%s*%.?%s*$")
    if (timedAction == "jump" or timedAction == "crouch" or timedAction == "dance")
        and uiState.simonOpts[timedAction] then
                        local myId = uiState.simonCommandId
        task.delay(uiState.simonActionDelay, function()
            if uiState.simonCommandId ~= myId then
                return
            end
            if timedAction == "jump" then
                simonPressKey(Enum.KeyCode.Space, 0)
                notify("Auto Jumped")
            elseif timedAction == "crouch" then
                uiState.simonCrouch(myId)
                notify("Auto Crouched")
            else
                simonPressKey(Enum.KeyCode.B, 0)
                notify("Auto Danced")
            end
        end)
    elseif simonSays and not isForbidden then
                if hasWord(t, "sprint") then
                                                local myId = uiState.simonCommandId
            pendingSprintId = myId
            task.delay(1.7, function()
                if uiState.simonOpts.sprint and uiState.simonCommandId == myId and pendingSprintId == myId then
                    pendingSprintId = nil
                    simonPressKey(Enum.KeyCode.LeftShift, 1)
                    notify("Auto Sprinted")
                end
            end)
        end
    else
                if not uiState.simonOpts.blockFake then
            -- blokowanie wylaczone
        elseif hasWord(t, "dance") then
            setSimonBlock("SimonBlockDance")
        elseif hasWord(t, "sprint") then
            setSimonBlock("SimonBlockSprint")
        end
    end
end
UserInputService.InputBegan:Connect(function(input, _gameProcessed)
    if input.UserInputType ~= Enum.UserInputType.Keyboard then
        return
    end
    if input.KeyCode == Enum.KeyCode.LeftShift
        or input.KeyCode == Enum.KeyCode.RightShift
    then
        pendingSprintId = nil
    end
end)
local function getSimonLabel()
    local simon = playerGui:FindFirstChild("SimonUI")
    if not simon then
        return nil
    end
        local main = simon:FindFirstChild("Main")
    local announce = main and main:FindFirstChild("AnnounceFrame")
    local label = announce and announce:FindFirstChild("TextLabel")
    if label then
        return label
    end
            local announceAny = simon:FindFirstChild("AnnounceFrame", true)
    label = announceAny and announceAny:FindFirstChild("TextLabel", true)
    if label then
        return label
    end
        announceAny = playerGui:FindFirstChild("AnnounceFrame", true)
    label = announceAny and announceAny:FindFirstChild("TextLabel", true)
    if label and label.Text:match("%S") then
        return label
    end
        local best, bestLength = nil, 0
    for _, desc in ipairs(simon:GetDescendants()) do
        if desc:IsA("TextLabel") then
            local trimmed = desc.Text:match("^%s*(.-)%s*$")
            if #trimmed > bestLength then
                best = desc
                bestLength = #trimmed
            end
        end
    end
    return best
end
task.spawn(function()
        local nextSimonDebug = 0
                local lastSplitText = nil
                local AUTO_OFF_COMMAND = "simon has taken the guns back"
    local lastRoundText = nil
    local function handleSplitText(rawText)
        local t = rawText:lower()
        local stopAtValue = hasWord(t, "simon")
            and t:match("stop[^%d]*at%s+([%d%.]+)")
        if stopAtValue then
            setSplitCommandTarget(stopAtValue)
        else
            clearSplitCommandTarget()
        end
    end
            local boundLabel = nil
    local textConn = nil
    local uiConnections = {}
    local active = true
        local function debugMissingLabel()
        if os.clock() < nextSimonDebug then
            return
        end
        nextSimonDebug = os.clock() + 10
        local simon = playerGui:FindFirstChild("SimonUI")
        if not simon then
            return
        end
        local labelCount = 0
        for _, desc in ipairs(simon:GetDescendants()) do
            if desc:IsA("TextLabel") then
                labelCount += 1
            end
        end
                        if labelCount == 0 then
            local names = {}
            for _, desc in ipairs(simon:GetDescendants()) do
                names[#names + 1] = desc.ClassName .. ":" .. desc.Name
            end
        end
    end
        local function onTextChanged(text)
        if not active then
            return
        end
                                if text ~= lastRoundText then
            lastRoundText = text
            if text and text:match("%S") then
                                                local lowered = text:lower():gsub("%s+", " ")
                if lowered:find(AUTO_OFF_COMMAND, 1, true) then
                    if hotkeyEnabled then
                        hotkeyEnabled = false
                        updateHotkey(false)
                        stopLock()
                    end
                    if autoClickEnabled then
                        autoClickEnabled = false
                        updateClick(false)
                    end
                                                            if uiState.deathOrderAllWasOn == false and highlightAllEnabled then
                        highlightAllEnabled = false
                        updateAll(false)
                        if roleEnabled then
                            clearHealthGuis()
                            refreshRoleHighlights()
                        else
                            clearHealthGuis()
                            clearRoleHighlights()
                            clearNameGuis()
                            if uiState.refreshHighlightDependents then
                                uiState.refreshHighlightDependents()
                            end
                        end
                    end
                    uiState.deathOrderAllWasOn = nil
                    notify("Aim lock + Auto Shoot off")
                end
            end
        end
                if simonEnabled and not (uiState.yardBlockCheck and uiState.yardBlockCheck()) and text ~= uiState.lastSimonText then
            uiState.lastSimonText = text
            if text then
                                                if text:match("%S") then
                    handleSimonText(text)
                end
            else
                                                clearSimonBlocks()
                clearSeatBarrier()
                uiState.deathOrderAllWasOn = nil
            end
        end
                        if autoSplitSecondEnabled and text ~= lastSplitText then
            lastSplitText = text
            if text and text:match("%S") then
                handleSplitText(text)
            end
        end
    end
            local function bindLabel()
        if not active then
            return
        end
        local label = getSimonLabel()
        if label == boundLabel then
            return
        end
        if textConn then
            textConn:Disconnect()
            textConn = nil
        end
        boundLabel = label
        if label then
            textConn = label:GetPropertyChangedSignal("Text"):Connect(function()
                onTextChanged(label.Text)
            end)
                        onTextChanged(label.Text)
        else
            if simonEnabled then
                debugMissingLabel()
            end
            onTextChanged(nil)
        end
    end
            local function onGuiChange(inst)
        if inst.Name == "SimonUI" or inst:FindFirstAncestor("SimonUI") then
            task.defer(bindLabel)
        end
    end
    table.insert(uiConnections, playerGui.DescendantAdded:Connect(onGuiChange))
    table.insert(uiConnections, playerGui.DescendantRemoving:Connect(onGuiChange))
                local function getAnnounceFrame()
        local simon = playerGui:FindFirstChild("SimonUI")
        local main = simon and simon:FindFirstChild("Main")
        local frame = main and main:FindFirstChild("AnnounceFrame")
            or (simon and simon:FindFirstChild("AnnounceFrame", true))
            or playerGui:FindFirstChild("AnnounceFrame", true)
        if frame and frame:IsA("GuiObject") then
            return frame
        end
        return nil
    end
    local hiddenSince = nil
    local function isAnnounceHidden()
        local node = boundLabel
        if node and node.Parent then
            while node and node ~= playerGui do
                if node:IsA("GuiObject") and node.Visible == false then
                    return true
                end
                if node:IsA("ScreenGui") and node.Enabled == false then
                    return true
                end
                node = node.Parent
            end
        end
        local frame = getAnnounceFrame()
        return frame ~= nil and frame.Visible == false
    end
    table.insert(uiConnections, RunService.Heartbeat:Connect(function()
        local blocksOn = uiState.simonBlocksActive
        local barrierOn = uiState.seatBarrierIsActive and uiState.seatBarrierIsActive()
        if not active or not (blocksOn or barrierOn) then
            hiddenSince = nil
            return
        end
        if not isAnnounceHidden() then
            hiddenSince = nil
            return
        end
        local now = os.clock()
        hiddenSince = hiddenSince or now
        if blocksOn
            and now - math.max(hiddenSince, uiState.simonBlockSetAt) >= uiState.simonHiddenGrace
        then
            clearSimonBlocks()
            notify("Unlocked Input (announcement hidden)")
        end
        if barrierOn
            and now - math.max(hiddenSince, uiState.seatBarrierSetAt or 0) >= uiState.simonHiddenGrace
        then
            clearSeatBarrier()
            notify("Seat Barrier removed (announcement hidden)")
        end
    end))
        bindLabel()
        function uiState.simonRefresh()
        if not active then
            return
        end
        local label = getSimonLabel()
        onTextChanged(label and label.Text)
    end
    function uiState.simonUnload()
        active = false
        if textConn then
            textConn:Disconnect()
            textConn = nil
        end
        for _, connection in ipairs(uiConnections) do
            connection:Disconnect()
        end
        table.clear(uiConnections)
        boundLabel = nil
    end
end)
;(function()
local Lighting = game:GetService("Lighting")
local antiLagOn = false
local fullBrightOn = false
local generation = 0
local function getProp(inst, prop)
    local ok, value = pcall(function()
        return inst[prop]
    end)
    if ok then
        return true, value
    end
    if type(gethiddenproperty) == "function" then
        local ok2, value2 = pcall(gethiddenproperty, inst, prop)
        if ok2 then
            return true, value2
        end
    end
    return false, nil
end
local function writeProp(inst, prop, value)
    if pcall(function()
        inst[prop] = value
    end) then
        return true
    end
    if type(sethiddenproperty) == "function" then
        return (pcall(sethiddenproperty, inst, prop, value))
    end
    return false
end
local alSaved = setmetatable({}, { __mode = "k" }) local fbSaved = setmetatable({}, { __mode = "k" })
local function setSaved(store, inst, prop, value)
    local rec = store[inst]
    if not rec then
        rec = {}
        store[inst] = rec
    end
    if rec[prop] == nil then
        local ok, current = getProp(inst, prop)
        if not ok then
            return
        end
        rec[prop] = current
    end
    writeProp(inst, prop, value)
end
local function restoreStore(store)
    for inst, rec in pairs(store) do
        for prop, value in pairs(rec) do
            writeProp(inst, prop, value)
        end
    end
    table.clear(store)
end
local removed = {}
local function removeFromTree(inst)
    if removed[inst] then
        return
    end
    local parent = inst.Parent
    if not parent then
        return
    end
    removed[inst] = parent
    inst.Parent = nil
end
local function restoreRemoved()
    for inst, parent in pairs(removed) do
        if parent:IsDescendantOf(game) then
            pcall(function()
                inst.Parent = parent
            end)
        end
    end
    table.clear(removed)
end
local function isCharacterPart(inst)
    local model = inst:FindFirstAncestorOfClass("Model")
    return model ~= nil and Players:GetPlayerFromCharacter(model) ~= nil
end
local function isLightingEffect(inst)
    if inst:GetAttribute("UIBlur") then
        return false
    end
    return inst:IsA("PostEffect")
        or inst:IsA("Atmosphere")
        or inst:IsA("Sky")
end
local function applyToInstance(inst)
    if inst:IsA("BasePart") then
        if inst:IsA("Terrain") or isCharacterPart(inst) then
            return
        end
        setSaved(alSaved, inst, "Material", Enum.Material.Plastic)
        setSaved(alSaved, inst, "Reflectance", 0)
        setSaved(alSaved, inst, "CastShadow", false)
        if inst:IsA("MeshPart") then
            setSaved(alSaved, inst, "TextureID", "")
            setSaved(alSaved, inst, "RenderFidelity", Enum.RenderFidelity.Performance)
        end
    elseif inst:IsA("Decal") then         if not isCharacterPart(inst) then
            setSaved(alSaved, inst, "Transparency", 1)
        end
    elseif inst:IsA("SurfaceAppearance") then
        if not isCharacterPart(inst) then
            removeFromTree(inst)
        end
    elseif inst:IsA("SpecialMesh") then
        if not isCharacterPart(inst) then
            setSaved(alSaved, inst, "TextureId", "")
        end
    elseif inst:IsA("ParticleEmitter")
        or inst:IsA("Trail")
        or inst:IsA("Fire")
        or inst:IsA("Smoke")
        or inst:IsA("Sparkles")
        or inst:IsA("Light")         or inst:IsA("Clouds")
        or inst:IsA("PostEffect")     then
        setSaved(alSaved, inst, "Enabled", false)
    elseif inst:IsA("Explosion") then
        setSaved(alSaved, inst, "Visible", false)
    end
end
local function scanWorkspace(myGeneration)
    local list = workspace:GetDescendants()
    for index = 1, #list do
        if generation ~= myGeneration then
            return
        end
        local inst = list[index]
        if inst.Parent then
            applyToInstance(inst)
        end
        if index % 1500 == 0 then
            task.wait()
        end
    end
end
local workspaceConn = nil
local savedQuality = nil
local function applyTerrainAndQuality()
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        setSaved(alSaved, terrain, "WaterWaveSize", 0)
        setSaved(alSaved, terrain, "WaterWaveSpeed", 0)
        setSaved(alSaved, terrain, "WaterReflectance", 0)
        setSaved(alSaved, terrain, "Decoration", false)     end
    pcall(function()
        local rendering = settings().Rendering
        if savedQuality == nil then
            savedQuality = rendering.QualityLevel
        end
        rendering.QualityLevel = Enum.QualityLevel.Level01
    end)
end
local function restoreQuality()
    if savedQuality == nil then
        return
    end
    local quality = savedQuality
    savedQuality = nil
    pcall(function()
        settings().Rendering.QualityLevel = quality
    end)
end
local LIGHT_PROPS = {
    "GlobalShadows", "FogEnd", "ShadowSoftness",
    "Brightness", "Ambient", "OutdoorAmbient", "ClockTime",
    "ExposureCompensation", "ColorShift_Top", "ColorShift_Bottom",
}
local FULL_BRIGHT_AMBIENT = Color3.fromRGB(178, 178, 178)
local lightBase = nil local lightWritten = {} local lightConns = {}
local lightChildConn = nil
local function same(a, b)
    if typeof(a) == "number" and typeof(b) == "number" then
        return math.abs(a - b) <= math.max(1e-4, math.abs(b) * 1e-6)
    end
    if typeof(a) == "Color3" and typeof(b) == "Color3" then
        return math.abs(a.R - b.R) < 1e-4
            and math.abs(a.G - b.G) < 1e-4
            and math.abs(a.B - b.B) < 1e-4
    end
    return a == b
end
local function desiredLighting()
    local d = {}
    for _, prop in ipairs(LIGHT_PROPS) do
        d[prop] = lightBase[prop]
    end
    if antiLagOn then
        d.GlobalShadows = false
        d.FogEnd = 9e9
        d.ShadowSoftness = 0
    end
    if fullBrightOn then
        d.GlobalShadows = false
        d.FogEnd = 9e9
        d.Brightness = 2
        d.ClockTime = 14
        d.Ambient = FULL_BRIGHT_AMBIENT
        d.OutdoorAmbient = FULL_BRIGHT_AMBIENT
        d.ExposureCompensation = 0
        d.ColorShift_Top = Color3.new(0, 0, 0)
        d.ColorShift_Bottom = Color3.new(0, 0, 0)
    end
    return d
end
local function applyLighting()
    if not lightBase then
        return
    end
    local d = desiredLighting()
    for _, prop in ipairs(LIGHT_PROPS) do
        local want = d[prop]
        if want ~= nil then
            local ok, current = pcall(function()
                return Lighting[prop]
            end)
            if ok and not same(current, want) then
                pcall(function()
                    Lighting[prop] = want
                end)
                                local _, written = pcall(function()
                    return Lighting[prop]
                end)
                lightWritten[prop] = written
            else
                lightWritten[prop] = current
            end
        end
    end
end
local function onLightingChanged(prop)
    if not lightBase then
        return
    end
    local ok, current = pcall(function()
        return Lighting[prop]
    end)
    if not ok or same(current, lightWritten[prop]) then
        return
    end
    lightBase[prop] = current
    applyLighting()
end
local function tweakEffectForFullBright(inst)
    if inst:GetAttribute("UIBlur") then
        return
    end
    if inst:IsA("PostEffect") then
        setSaved(fbSaved, inst, "Enabled", false)
    elseif inst:IsA("Atmosphere") then
        setSaved(fbSaved, inst, "Density", 0)
        setSaved(fbSaved, inst, "Haze", 0)
        setSaved(fbSaved, inst, "Glare", 0)
    end
end
local function tweakAllEffectsForFullBright()
    for _, container in ipairs({ Lighting, workspace.CurrentCamera }) do
        if container then
            for _, child in ipairs(container:GetChildren()) do
                tweakEffectForFullBright(child)
            end
        end
    end
end
local function onLightingChild(child)
    if not isLightingEffect(child) then
        return
    end
    if antiLagOn then
        task.defer(removeFromTree, child)
    end
    if fullBrightOn then
        tweakEffectForFullBright(child)
    end
end
local function syncLighting()
    local needed = antiLagOn or fullBrightOn
    if needed and not lightBase then
        lightBase = {}
        table.clear(lightWritten)
        for _, prop in ipairs(LIGHT_PROPS) do
            local ok, value = pcall(function()
                return Lighting[prop]
            end)
            if ok then
                lightBase[prop] = value
            end
            table.insert(lightConns, Lighting:GetPropertyChangedSignal(prop):Connect(function()
                onLightingChanged(prop)
            end))
        end
        lightChildConn = Lighting.ChildAdded:Connect(onLightingChild)
    end
    if needed then
        applyLighting()
    elseif lightBase then
                local base = lightBase
        lightBase = nil
        for _, connection in ipairs(lightConns) do
            connection:Disconnect()
        end
        table.clear(lightConns)
        if lightChildConn then
            lightChildConn:Disconnect()
            lightChildConn = nil
        end
        for _, prop in ipairs(LIGHT_PROPS) do
            if base[prop] ~= nil then
                pcall(function()
                    Lighting[prop] = base[prop]
                end)
            end
        end
        table.clear(lightWritten)
    end
end
function uiState.antiLagGet()
    return antiLagOn
end
function uiState.antiLagSet(state)
    state = state and true or false
    if state == antiLagOn then
        return antiLagOn
    end
    antiLagOn = state
    generation += 1
    if state then
        applyTerrainAndQuality()
                for _, child in ipairs(Lighting:GetChildren()) do
            if isLightingEffect(child) then
                removeFromTree(child)
            end
        end
                workspaceConn = workspace.DescendantAdded:Connect(function(inst)
            if antiLagOn then
                applyToInstance(inst)
            end
        end)
        local myGeneration = generation
        task.spawn(scanWorkspace, myGeneration)
    else
        if workspaceConn then
            workspaceConn:Disconnect()
            workspaceConn = nil
        end
        restoreStore(alSaved)
        restoreRemoved()
        restoreQuality()
    end
    syncLighting()
    return antiLagOn
end
function uiState.antiLagToggle()
    return uiState.antiLagSet(not antiLagOn)
end
function uiState.fullBrightGet()
    return fullBrightOn
end
function uiState.fullBrightSet(state)
    state = state and true or false
    if state == fullBrightOn then
        return fullBrightOn
    end
    fullBrightOn = state
    if state then
        tweakAllEffectsForFullBright()
    else
        restoreStore(fbSaved)
    end
    syncLighting()
    return fullBrightOn
end
function uiState.fullBrightToggle()
    return uiState.fullBrightSet(not fullBrightOn)
end
function uiState.lightingUnload()
    uiState.antiLagSet(false)
    uiState.fullBrightSet(false)
end
uiState.fullBrightButton.Activated:Connect(function()
    local on = uiState.fullBrightToggle()
    if uiState.fullBrightUpdate then
        uiState.fullBrightUpdate(on)
    end
    notifyToggle("Full Bright on", "Full Bright off", on)
end)
end)()
do
    local button = Instance.new("TextButton")
    button.Name = "Manual1v1Button"
    button.LayoutOrder = 8
    button.Size = UDim2.new(1, 0, 0, 30)
    button.BackgroundColor3 = COLORS.row
    button.BorderSizePixel = 0
    button.TextColor3 = COLORS.text
    button.TextSize = 15
    button.FontFace = FontKit.SemiBold
    button.AutoButtonColor = false
    button.Text = "1v1 mode"
    button.ZIndex = 3
    button.Parent = uiState.combatGroups.pvp
    addCorner(button, 6)
    addDepth(button)
    addStroke(button, 0.3)
    addHover(button)
    addPressEffect(button)
    onRepaint(function()
        button.BackgroundColor3 = COLORS.row
        button.TextColor3 = COLORS.text
    end)
    -- silent = true: bez notyfikacji "No 1v1 opponent found" (uzywane przez auto-trigger)
    local function run1v1(silent)
        local alive = {}
        for _, p in ipairs(Players:GetPlayers()) do
            local humanoid = p.Character
                and p.Character:FindFirstChildOfClass("Humanoid")
            if humanoid and humanoid.Health > 0
                and not hasIgnoredHealth(humanoid)
            then
                table.insert(alive, p)
            end
        end
        local opponent
        if #alive == 2 then
            if alive[1] == player then
                opponent = alive[2]
            elseif alive[2] == player then
                opponent = alive[1]
            end
        end
        if not opponent then
            if not silent then
                notify("No 1v1 opponent found")
            end
            return false
        end
        notify("1v1 mode")
        if not hotkeyEnabled then
            hotkeyEnabled = true
            updateHotkey(true)
        end
        if not autoClickEnabled then
            autoClickEnabled = true
            updateClick(true)
        end
        selectPlayer(opponent)
        return true
    end
    uiState.run1v1 = run1v1
    button.Activated:Connect(function()
        run1v1(false)
    end)
end
;(function()
    -- CHANGE SPECTATE POV
    -- Zamiast usuwac SpectatePovSender, hookuje FireServer na SpectatePovFeed
    -- i podmienia rotacje kamery (oraz opcjonalnie punkt celowania) na zlerpowana.
    uiState.povRotSpeed = 12.8  -- im nizej, tym wolniejszy lerp (nie zapisuje sie)
    uiState.povAimSpeed = 0     -- 0 = aim bez wygladzania (Off)
    uiState.povTurnSpeed = 260  -- stopnie/s, limit predkosci kamery; 0 = bez limitu
    uiState.changeSpectatePov = false

    local RESET_GAP = 0.5 -- przerwa miedzy wysylkami > tyle s = start od aktualnej kamery
    local ReplicatedStorage = game:GetService("ReplicatedStorage")

    local povButton, updatePov = createToggle(
        "Change spectate-pov", 9, false,
        uiState.combatGroups.pvp,
        "Smooths the camera rotation that SpectatePovSender sends to spectators. Use the gear for lerp settings (not saved)."
    )

    local feedRemote
    local hookInstalled = false
    local renderConn
    local smoothCF, smoothAim
    local lastSend = 0

    local function resolveFeed()
        if feedRemote and feedRemote.Parent then
            return feedRemote
        end
        local ok, remote = pcall(function()
            return ReplicatedStorage:WaitForChild("Remotes", 5)
                :WaitForChild("Game", 5)
                :WaitForChild("SpectatePovFeed", 5)
        end)
        if ok and remote then
            feedRemote = remote
        end
        return feedRemote
    end

    local function installHook()
        if hookInstalled then
            return true
        end
        if type(hookmetamethod) ~= "function"
            or type(getnamecallmethod) ~= "function"
            or type(newcclosure) ~= "function" then
            return false
        end
        local feed = resolveFeed()
        if not feed then
            return false
        end
        local old
        old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            if self == feed and uiState.changeSpectatePov
                and getnamecallmethod() == "FireServer"
                and not (type(checkcaller) == "function" and checkcaller()) then
                local args = table.pack(...)
                local cf = args[1]
                if typeof(cf) == "CFrame" then
                    local now = os.clock()
                    local step = now - lastSend
                    if step > RESET_GAP then
                        smoothCF = cf
                        smoothAim = nil
                        step = 0.05
                    end
                    lastSend = now
                    if smoothCF then
                        -- rotacja z lerpa, pozycja prawdziwa
                        args[1] = CFrame.new(cf.Position) * (smoothCF - smoothCF.Position)
                    end
                    local aimSpeed = uiState.povAimSpeed or 0
                    if aimSpeed > 0 and typeof(args[2]) == "Vector3" then
                        if not smoothAim then
                            smoothAim = args[2]
                        else
                            local a = 1 - math.exp(-aimSpeed * step)
                            smoothAim = smoothAim:Lerp(args[2], a)
                        end
                        args[2] = smoothAim
                    end
                    return old(self, table.unpack(args, 1, args.n))
                end
            end
            return old(self, ...)
        end))
        hookInstalled = true
        return true
    end

    local function startRender()
        if renderConn then
            return
        end
        renderConn = RunService.RenderStepped:Connect(function(dt)
            local cam = workspace.CurrentCamera
            if not cam then
                return
            end
            local target = cam.CFrame
            if not smoothCF then
                smoothCF = target
                return
            end
            local alpha = 1 - math.exp(-(uiState.povRotSpeed or 0.6) * dt)
            -- limit predkosci katowej: czas dogonienia rosnie wraz z katem obrotu
            local turn = uiState.povTurnSpeed or 0
            if turn > 0 then
                local _, angle = smoothCF:ToObjectSpace(target):ToAxisAngle()
                angle = math.abs(angle)
                if angle > 1e-4 then
                    local capAlpha = math.rad(turn) * dt / angle
                    if capAlpha < alpha then
                        alpha = capAlpha
                    end
                end
            end
            smoothCF = smoothCF:Lerp(target, alpha)
        end)
    end

    local function stopRender()
        if renderConn then
            renderConn:Disconnect()
            renderConn = nil
        end
        smoothCF = nil
        smoothAim = nil
    end

    local function refreshSliders() end

    local function setChangePov(state)
        state = state and true or false
        if state and not installHook() then
            uiState.changeSpectatePov = false
            updatePov(false)
            refreshSliders()
            if uiState.notify then
                uiState.notify("Change spectate-pov: hook unavailable", Color3.fromRGB(255, 120, 120))
            end
            return false
        end
        uiState.changeSpectatePov = state
        updatePov(state)
        if state then
            smoothCF, smoothAim = nil, nil
            startRender()
        else
            stopRender()
        end
        refreshSliders()
        return state
    end
    -- nazwy zostawione dla presetow i unloadu
    uiState.blockSpectatePovSet = setChangePov

    local function speedText(v)
        return string.format("%.1f", v)
    end

    -- ===== ZEBATKA + WYSKAKUJACE OKNO USTAWIEN =====
    local win
    do
        local gearAsset = uiState.gearAsset
        local WIN_W, GAP = 320, 8
        local OPEN_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        local CLOSE_INFO = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        local GEAR_TWEEN = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

        win = Instance.new("CanvasGroup")
        win.Name = "ChangePovSettingsWindow"
        win.Size = UDim2.new(0, WIN_W, 0, 0)
        win.AutomaticSize = Enum.AutomaticSize.Y
        win.BackgroundColor3 = COLORS.panel
        win.BorderSizePixel = 0
        win.GroupTransparency = 1
        win.Visible = false
        win.ZIndex = 2
        win.Parent = gui
        addCorner(win, 10)
        addStroke(win, 0.3)
        local winPad = Instance.new("UIPadding")
        winPad.PaddingTop = UDim.new(0, 6)
        winPad.PaddingBottom = UDim.new(0, 6)
        winPad.PaddingLeft = UDim.new(0, 6)
        winPad.PaddingRight = UDim.new(0, 6)
        winPad.Parent = win
        local winLayout = Instance.new("UIListLayout")
        winLayout.SortOrder = Enum.SortOrder.LayoutOrder
        winLayout.Padding = UDim.new(0, 3)
        winLayout.Parent = win
        local winScale = Instance.new("UIScale")
        winScale.Scale = 0.94
        winScale.Parent = win
        local title = Instance.new("TextLabel")
        title.Name = "Title"
        title.LayoutOrder = 0
        title.Size = UDim2.new(1, 0, 0, 20)
        title.BackgroundTransparency = 1
        title.FontFace = FontKit.Bold
        title.TextSize = 15
        title.TextColor3 = COLORS.muted
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.Text = "Change spectate-pov settings"
        title.ZIndex = 4
        title.Parent = win
        local titlePad = Instance.new("UIPadding")
        titlePad.PaddingLeft = UDim.new(0, 4)
        titlePad.Parent = title
        onRepaint(function()
            win.BackgroundColor3 = COLORS.panel
            title.TextColor3 = COLORS.muted
        end)

        -- zebatka w rzedzie togglea (po lewej od przelacznika)
        local povLabel = povButton:FindFirstChildOfClass("TextLabel")
        if povLabel then
            povLabel.Size = UDim2.new(1, -92, 1, 0)
        end
        local gear = Instance.new("TextButton")
        gear.Name = "ChangePovSettingsButton"
        gear.AnchorPoint = Vector2.new(1, 0.5)
        gear.Position = UDim2.new(1, -50, 0.5, 0)
        gear.Size = UDim2.fromOffset(24, 24)
        gear.BackgroundColor3 = COLORS.panel
        gear.BorderSizePixel = 0
        gear.AutoButtonColor = false
        gear.Text = ""
        gear.ZIndex = 6
        gear.Parent = povButton
        uiState.bindDependent(povButton, { gear })
        addCorner(gear, 6)
        addPressEffect(gear)
                local icon
        local fallback = {}
        if gearAsset then
            icon = Instance.new("ImageLabel")
            icon.BackgroundTransparency = 1
            icon.Image = gearAsset
            icon.ScaleType = Enum.ScaleType.Fit
        else
            icon = Instance.new("Frame")
            icon.BackgroundTransparency = 1
            local ring = Instance.new("Frame")
            ring.AnchorPoint = Vector2.new(0.5, 0.5)
            ring.Position = UDim2.fromScale(0.5, 0.5)
            ring.Size = UDim2.fromOffset(12, 12)
            ring.BackgroundTransparency = 1
            ring.BorderSizePixel = 0
            ring.ZIndex = 6
            ring.Parent = icon
            addCorner(ring, 6, true)
            local ringStroke = Instance.new("UIStroke")
            ringStroke.Thickness = 3
            ringStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            ringStroke.Parent = ring
            table.insert(fallback, ringStroke)
            for i = 0, 3 do
                local tooth = Instance.new("Frame")
                tooth.AnchorPoint = Vector2.new(0.5, 0.5)
                tooth.Position = UDim2.fromScale(0.5, 0.5)
                tooth.Size = UDim2.fromOffset(18, 3)
                tooth.Rotation = i * 45
                tooth.BorderSizePixel = 0
                tooth.ZIndex = 6
                tooth.Parent = icon
                table.insert(fallback, tooth)
            end
        end
        icon.AnchorPoint = Vector2.new(0.5, 0.5)
        icon.Position = UDim2.fromScale(0.5, 0.5)
        icon.Size = UDim2.fromOffset(18, 18)
        icon.ZIndex = 6
        icon.Active = false
        icon.Parent = gear

        local winOpen = false
        local function paintGear(color)
            if gearAsset then
                TweenService:Create(icon, TWEEN_FAST, { ImageColor3 = color }):Play()
                return
            end
            for _, part in ipairs(fallback) do
                if part:IsA("UIStroke") then
                    part.Color = color
                else
                    part.BackgroundColor3 = color
                end
            end
        end
        gear.MouseEnter:Connect(function()
            paintGear(COLORS.text)
        end)
        gear.MouseLeave:Connect(function()
            paintGear(winOpen and COLORS.text or COLORS.muted)
        end)
        onRepaint(function()
            gear.BackgroundColor3 = COLORS.panel
            local color = winOpen and COLORS.text or COLORS.muted
            if gearAsset then
                icon.ImageColor3 = color
            else
                for _, part in ipairs(fallback) do
                    if part:IsA("UIStroke") then
                        part.Color = color
                    else
                        part.BackgroundColor3 = color
                    end
                end
            end
        end)
        paintGear(COLORS.muted)

        local function place()
            if not win.Visible then
                return
            end
            local fPos, fSize = frame.AbsolutePosition, frame.AbsoluteSize
            local view = gui.AbsoluteSize
            local onRight = fPos.X + fSize.X + GAP + WIN_W <= view.X
            win.AnchorPoint = Vector2.new(onRight and 0 or 1, 0)
            local x = onRight and (fPos.X + fSize.X + GAP) or (fPos.X - GAP)
            local y = math.clamp(fPos.Y, 0, math.max(0, view.Y - win.AbsoluteSize.Y))
            win.Position = UDim2.fromOffset(x, y)
        end
        frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
        frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
        win:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

        local run = 0
        local function setOpen(state)
            if state == winOpen then
                return
            end
            winOpen = state
            run = run + 1
            local this = run
            if state then
                win.Visible = true
                place()
                TweenService:Create(win, OPEN_INFO, { GroupTransparency = 0 }):Play()
                TweenService:Create(winScale, OPEN_INFO, { Scale = 1 }):Play()
            elseif win.Visible then
                local tween = TweenService:Create(win, CLOSE_INFO, { GroupTransparency = 1 })
                TweenService:Create(winScale, CLOSE_INFO, { Scale = 0.94 }):Play()
                tween.Completed:Connect(function()
                    if run == this then
                        win.Visible = false
                    end
                end)
                tween:Play()
            end
            paintGear(state and COLORS.text or COLORS.muted)
            TweenService:Create(icon, GEAR_TWEEN, { Rotation = state and 90 or 0 }):Play()
        end
        gear.Activated:Connect(function()
            uiState.playUiSound("click")
            setOpen(not winOpen)
        end)
        uiState.closeChangePovWindow = function()
            setOpen(false)
        end
        frame:GetPropertyChangedSignal("Visible"):Connect(function()
            if not frame.Visible then
                setOpen(false)
            end
        end)
        uiState.combatGroups.pvp:GetPropertyChangedSignal("Visible"):Connect(function()
            if not uiState.combatGroups.pvp.Visible then
                setOpen(false)
            end
        end)
    end

    if uiState.makeSlider then
        uiState.makeSlider(1, "POV lerp", 0.1, 20, 0.1,
            function() return uiState.povRotSpeed end,
            function(v) uiState.povRotSpeed = v end,
            speedText,
            function() end,
            "Camera rotation lerp speed. Lower = slower, heavier lag behind your real camera (1.0 is about 1 s, 0.5 about 2 s).",
            win)
        uiState.makeSlider(2, "POV aim lerp", 0, 20, 0.1,
            function() return uiState.povAimSpeed end,
            function(v) uiState.povAimSpeed = v end,
            function(v)
                if v <= 0 then
                    return "Off"
                end
                return speedText(v)
            end,
            function() end,
            "Lerp speed of the aim point sent to spectators. Off = aim is sent unsmoothed.",
            win)
        uiState.makeSlider(3, "POV turn speed", 0, 720, 10,
            function() return uiState.povTurnSpeed end,
            function(v) uiState.povTurnSpeed = v end,
            function(v)
                if v <= 0 then
                    return "Off"
                end
                return string.format("%d", math.floor(v + 0.5))
            end,
            function() end,
            "Max camera turn speed sent to spectators, in degrees per second. The bigger the camera rotation, the longer the lerp takes (180 deg at 90 = 2 s). Off = no limit.",
            win)
    end
    refreshSliders()

    -- potwierdzenie przy wylaczaniu
    local confirmModal
    do
        local modal = Instance.new("Frame")
        modal.Name = "ChangePovConfirm"
        modal.Size = UDim2.fromScale(1, 1)
        modal.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
        modal.BackgroundTransparency = 0.55
        modal.BorderSizePixel = 0
        modal.Visible = false
        modal.Active = true
        modal.ZIndex = 60
        modal.Parent = gui
        local dialog = Instance.new("Frame")
        dialog.Name = "Dialog"
        dialog.AnchorPoint = Vector2.new(0.5, 0.5)
        dialog.Position = UDim2.fromScale(0.5, 0.5)
        dialog.Size = UDim2.fromOffset(280, 160)
        dialog.BackgroundColor3 = COLORS.panel
        dialog.BorderSizePixel = 0
        dialog.ZIndex = 61
        dialog.Parent = modal
        addCorner(dialog, 10)
        local stroke = Instance.new("UIStroke")
        stroke.Color = COLORS.border
        stroke.Thickness = 1
        stroke.Parent = dialog
        local title = Instance.new("TextLabel")
        title.Position = UDim2.fromOffset(14, 12)
        title.Size = UDim2.new(1, -28, 0, 22)
        title.BackgroundTransparency = 1
        title.FontFace = FontKit.SemiBold
        title.TextSize = 16
        title.TextColor3 = COLORS.text
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.Text = "Are you sure?"
        title.ZIndex = 62
        title.Parent = dialog
        local subtitle = Instance.new("TextLabel")
        subtitle.Position = UDim2.fromOffset(14, 112)
        subtitle.Size = UDim2.new(1, -28, 0, 34)
        subtitle.BackgroundTransparency = 1
        subtitle.FontFace = FontKit.Medium
        subtitle.TextSize = 14
        subtitle.TextColor3 = COLORS.muted
        subtitle.TextXAlignment = Enum.TextXAlignment.Left
        subtitle.TextYAlignment = Enum.TextYAlignment.Top
        subtitle.TextWrapped = true
        subtitle.Text = "Turn this off only if you know what it does."
        subtitle.ZIndex = 62
        subtitle.Parent = dialog
        local cancelButton = Instance.new("TextButton")
        cancelButton.Name = "CancelDisable"
        cancelButton.Position = UDim2.fromOffset(14, 64)
        cancelButton.Size = UDim2.fromOffset(120, 30)
        cancelButton.BackgroundColor3 = COLORS.row
        cancelButton.BorderSizePixel = 0
        cancelButton.AutoButtonColor = false
        cancelButton.FontFace = FontKit.SemiBold
        cancelButton.TextSize = 16
        cancelButton.TextColor3 = COLORS.text
        cancelButton.Text = "Cancel"
        cancelButton.ZIndex = 62
        cancelButton.Parent = dialog
        addCorner(cancelButton, 6)
        addHover(cancelButton)
        addPressEffect(cancelButton)
        local disableButton = Instance.new("TextButton")
        disableButton.Name = "ConfirmDisable"
        disableButton.Position = UDim2.fromOffset(146, 64)
        disableButton.Size = UDim2.fromOffset(120, 30)
        disableButton.BackgroundColor3 = Color3.fromRGB(70, 32, 40)
        disableButton.BorderSizePixel = 0
        disableButton.AutoButtonColor = false
        disableButton.FontFace = FontKit.SemiBold
        disableButton.TextSize = 16
        disableButton.TextColor3 = Color3.fromRGB(255, 140, 150)
        disableButton.Text = "Disable"
        disableButton.ZIndex = 62
        disableButton.Parent = dialog
        addCorner(disableButton, 6)
        addHover(disableButton)
        addPressEffect(disableButton)
        onRepaint(function()
            dialog.BackgroundColor3 = COLORS.panel
            stroke.Color = COLORS.border
            title.TextColor3 = COLORS.text
            subtitle.TextColor3 = COLORS.muted
            cancelButton.BackgroundColor3 = COLORS.row
            cancelButton.TextColor3 = COLORS.text
            disableButton.BackgroundColor3 = Color3.fromRGB(70, 32, 40)
            disableButton.TextColor3 = Color3.fromRGB(255, 140, 150)
        end)
        cancelButton.Activated:Connect(function()
            modal.Visible = false
        end)
        disableButton.Activated:Connect(function()
            modal.Visible = false
            local on = setChangePov(false)
            notifyToggle("Change spectate-pov on", "Change spectate-pov off", on)
        end)
        confirmModal = modal
    end

    povButton.Activated:Connect(function()
        if uiState.changeSpectatePov then
            confirmModal.Visible = true
            return
        end
        local on = setChangePov(true)
        notifyToggle("Change spectate-pov on", "Change spectate-pov off", on)
    end)

    function uiState.blockSpectatePovUnload()
        confirmModal.Visible = false
        setChangePov(false)
        if uiState.closeChangePovWindow then
            uiState.closeChangePovWindow()
        end
    end

    -- domyslnie wlaczone (nie zapisuje sie); w tle, bo szukanie remote'a moze chwile potrwac
    task.spawn(function()
        setChangePov(true)
    end)
end)()
uiState.hlBlacklistButton.Activated:Connect(function()
    uiState.highlightBlacklist = not uiState.highlightBlacklist
    uiState.updateHlBlacklist(uiState.highlightBlacklist)
    saveBlacklist()
    notifyToggle("Blacklist highlight on", "Blacklist highlight off",
        uiState.highlightBlacklist)
            if not uiState.highlightBlacklist
        and not (roleEnabled or highlightAllEnabled)
    then
        clearRoleHighlights()
        clearNameGuis()
    end
    refreshRoleHighlights()
end)
hotkeyButton.Activated:Connect(function()
    hotkeyEnabled = not hotkeyEnabled
    updateHotkey(hotkeyEnabled)
    notifyToggle("Aim lock enabled", "Aim lock disabled", hotkeyEnabled)
    if not hotkeyEnabled then
        stopLock()
    end
end)
clickButton.Activated:Connect(function()
    autoClickEnabled = not autoClickEnabled
    updateClick(autoClickEnabled)
    notifyToggle("Auto Shoot enabled", "Auto Shoot disabled", autoClickEnabled)
end)
if uiState.aimBehindWallButton then
    uiState.aimBehindWallButton.Activated:Connect(function()
        uiState.aimBehindWall = not uiState.aimBehindWall
        if uiState.aimBehindWallUpdate then
            uiState.aimBehindWallUpdate(uiState.aimBehindWall)
        end
        notifyToggle(
            "Wall-Check on",
            "Wall-Check off",
            uiState.aimBehindWall
        )
    end)
end
inventoryButton.Activated:Connect(function()
    inventoryEnabled = not inventoryEnabled
    updateInventory(inventoryEnabled)
    notifyToggle("Inventories shown", "Inventories hidden", inventoryEnabled)
    if not inventoryEnabled then
        clearAllInventories()
    end
end)
scrapButton.Activated:Connect(function()
    scrapEnabled = not scrapEnabled
    updateScrap(scrapEnabled)
    notifyToggle("Scrap ESP on", "Scrap ESP off", scrapEnabled)
    if not scrapEnabled then
        clearScrapHighlights()
    end
end)
do
    local function setRank(state)
        showRank = state and true or false
        if uiState.rankUpdate then
            uiState.rankUpdate(showRank)
        end
        if uiState.refreshNameLabelsForAll then
            uiState.refreshNameLabelsForAll()
        end
        return showRank
    end
    local function setWins(state)
        showWins = state and true or false
        if uiState.winsUpdate then
            uiState.winsUpdate(showWins)
        end
        if uiState.refreshNameLabelsForAll then
            uiState.refreshNameLabelsForAll()
        end
        return showWins
    end
    local function setDevice(state)
        uiState.showDevice = state and true or false
        if uiState.deviceUpdate then
            uiState.deviceUpdate(uiState.showDevice)
        end
        if uiState.refreshNameLabelsForAll then
            uiState.refreshNameLabelsForAll()
        end
        return uiState.showDevice
    end
    local function setAge(state)
        uiState.showAge = state and true or false
        if uiState.ageUpdate then
            uiState.ageUpdate(uiState.showAge)
        end
        if uiState.refreshNameLabelsForAll then
            uiState.refreshNameLabelsForAll()
        end
        return uiState.showAge
    end
    local function setCell(state)
        uiState.showCell = state and true or false
        if uiState.cellUpdate then
            uiState.cellUpdate(uiState.showCell)
        end
        if uiState.refreshNameLabelsForAll then
            uiState.refreshNameLabelsForAll()
        end
        return uiState.showCell
    end
    uiState.cellSet = setCell
    uiState.rankSet = setRank
    uiState.winsSet = setWins
    uiState.deviceSet = setDevice
    uiState.ageSet = setAge
    uiState.rankButton.Activated:Connect(function()
        notifyToggle("Rank on", "Rank off", setRank(not showRank))
    end)
    uiState.winsButton.Activated:Connect(function()
        notifyToggle("Wins & Level on", "Wins & Level off", setWins(not showWins))
    end)
    uiState.deviceButton.Activated:Connect(function()
        notifyToggle("Device on", "Device off", setDevice(not uiState.showDevice))
    end)
    uiState.ageButton.Activated:Connect(function()
        notifyToggle("Account Age on", "Account Age off", setAge(not uiState.showAge))
    end)
    uiState.cellButton.Activated:Connect(function()
        notifyToggle("Assigned Cell on", "Assigned Cell off", setCell(not uiState.showCell))
    end)
end
uiState.minesSet = function(state)
    minesEnabled = state and true or false
    updateMines(minesEnabled)
    if uiState.gameMineUpdate then
        uiState.gameMineUpdate(minesEnabled)
    end
    if not minesEnabled then
        clearMineZones()
    end
    if uiState.finishZoneSync then
        uiState.finishZoneSync()
    end
    return minesEnabled
end
minesButton.Activated:Connect(function()
    local enabled = uiState.minesSet(not minesEnabled)
    notifyToggle("Mine field ESP on", "Mine field ESP off", minesEnabled)
end)
simonButton.Activated:Connect(function()
    simonEnabled = not simonEnabled
    updateSimon(simonEnabled)
    notifyToggle("Auto Simon enabled", "Auto Simon disabled", simonEnabled)
    if not simonEnabled then
        clearSimonBlocks()
        clearSeatBarrier()
        uiState.lastSimonText = nil
    elseif uiState.simonRefresh then
                uiState.simonRefresh()
    end
end)
uiState.spawnModelButton.Activated:Connect(function()
    local on = uiState.spawnModelToggle()
    notifyToggle("Spawn Model on", "Spawn Model off", on)
end)
antiLagButton.Activated:Connect(function()
    local on = uiState.antiLagToggle()
    updateAntiLag(on)
    notifyToggle("Anti Lag enabled", "Anti Lag disabled", on)
end)
;(function()
    local StarterGui = game:GetService("StarterGui")
    uiState.lbShow = {
        crew = true, wins = true, level = true, rank = true, rp = true,
        cash = true, lives = true, cell = true, age = true, device = true, chat = true,
        inventory = true, friends = true, blacklist = true,
    }
    uiState.lbPriority = uiState.lbPriority or "wins"
    if uiState.lbShowSaved then
        for key, value in pairs(uiState.lbShowSaved) do
            if uiState.lbShow[key] ~= nil then
                uiState.lbShow[key] = value
            end
        end
    end
    local MAX_COL_W = 240
    local FRIEND_COLOR = Color3.fromRGB(110, 230, 130)
    local BLACKLIST_COLOR = Color3.fromRGB(255, 150, 50)
    local COLUMNS = {
        { key = "people", name = "People", align = Enum.TextXAlignment.Left },
        { key = "crew", name = "Crew", align = Enum.TextXAlignment.Center },
        { key = "wins", name = "Wins", align = Enum.TextXAlignment.Center },
        { key = "level", name = "Level", align = Enum.TextXAlignment.Center },
        { key = "rank", name = "Rank", align = Enum.TextXAlignment.Center },
        { key = "rp", name = "RP", align = Enum.TextXAlignment.Center },
        { key = "cash", name = "Cash", align = Enum.TextXAlignment.Center },
        { key = "lives", name = "Lives", align = Enum.TextXAlignment.Center },
        { key = "cell", name = "Cell", align = Enum.TextXAlignment.Center },
        { key = "age", name = "Age (d)", align = Enum.TextXAlignment.Center },
        { key = "device", name = "Device", align = Enum.TextXAlignment.Center },
        { key = "chat", name = "Chat", align = Enum.TextXAlignment.Center },
        { key = "inventory", name = "Inventory", align = Enum.TextXAlignment.Left },
    }
    local function columnOn(index)
        local key = COLUMNS[index].key
        return key == "people" or uiState.lbShow[key] == true
    end
    local REFRESH_INTERVAL = 7
    local ROW_H = 24
    local MAX_SCROLL_H = 432
    local PAD = 8
    local COL_PAD = 10
    local ROW_SIZE, HEADER_SIZE = 13, 11
    local enabled = false
    local visible = true
    local refreshing = false
    local dirty = false
    local refresh
    local generation = 0
    local friendCache = {}
    local friendPending = {}
    local lbGui, panel, panelStroke, divider, headerFrame, headerCells, scroll
    uiState.lbBar = { H = 0, lines = {} } -- pasek z przyciskiem X i napisem usuniety
    local rows = {}
    local widths = {}
    local measureCache = {}
    local inputConn = nil
    local coreWasEnabled = false
    local function fmt(value)
        if value == nil then
            return "-"
        end
        if typeof(value) == "Instance" then
            return value.Name
        end
        if type(value) == "number" then
            if value % 1 == 0 then
                return tostring(math.floor(value))
            end
            return string.format("%.1f", value)
        end
        return tostring(value)
    end
    local function isFriend(targetPlayer)
        local userId = targetPlayer.UserId
        local entry = friendCache[userId]
        if (not entry or os.clock() - entry.at > 60) and not friendPending[userId] then
            friendPending[userId] = true
            task.spawn(function()
                local ok, result = pcall(function()
                    return player:IsFriendsWith(userId)
                end)
                friendPending[userId] = nil
                local old = friendCache[userId]
                local value = ok and result == true
                friendCache[userId] = { value = value, at = os.clock() }
                if enabled and (not old or old.value ~= value) then
                    task.defer(refresh)
                end
            end)
        end
        return entry ~= nil and entry.value
    end
    local SKULL = " \u{1F480}"
    local function fmtCash(value)
        if type(value) ~= "number" then
            return fmt(value)
        end
        local text = tostring(math.floor(value))
        local formatted = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
        return (formatted:gsub("^,", ""))
    end
    local EYE = " \u{1F441}\u{FE0F}"
    -- GameState buckets for the stats strip. Only InRound and Waiting are
    -- confirmed by this script; any other value is counted nowhere unless listed.
    uiState.lbStats = {
        H = 18,
        spectating = { Waiting = true, Spectating = true },
        dead = { Dead = true, Dying = true, Died = true, Eliminated = true, Out = true },
    }
    function uiState.lbReadState(targetPlayer)
        local state = uiState.readPlayerStat(targetPlayer, "GameState")
        if state == nil then
            return nil
        end
        return tostring(state)
    end
    local function stateIcon(state)
        if state == nil then
            return ""
        end
        if state == "Waiting" then
            return EYE
        elseif state ~= "InRound" then
            return SKULL
        end
        return ""
    end
    do
        local CHAT_YES = "\u{2705}"
        local CHAT_NO = "\u{274C}"
        local function readAgeChecked(targetPlayer)
            local okAttr, attr = pcall(function()
                return targetPlayer:GetAttribute("AgeChecked")
            end)
            if okAttr and attr ~= nil then
                return attr
            end
            local okProp, prop = pcall(function()
                return targetPlayer.AgeChecked
            end)
            if okProp and prop ~= nil then
                if typeof(prop) == "EnumItem" then
                    return prop.Name
                elseif typeof(prop) == "Instance" then
                    if prop:IsA("ValueBase") then
                        return prop.Value
                    end
                else
                    return prop
                end
            end
            local object = targetPlayer:FindFirstChild("AgeChecked", true)
            if object and object:IsA("ValueBase") then
                return object.Value
            end
            return nil
        end
        local chatDebugDone = false
        local function chatDebug()
            if chatDebugDone then
                return
            end
            chatDebugDone = true
            local found = {}
            for name, value in pairs(player:GetAttributes()) do
                local lower = string.lower(name)
                if lower:find("age") or lower:find("chat") then
                    found[#found + 1] = "attribute " .. name .. "=" .. tostring(value)
                end
            end
            for _, inst in ipairs(player:GetDescendants()) do
                local lower = string.lower(inst.Name)
                if lower:find("age") or lower:find("chat") then
                    local extra = inst:IsA("ValueBase") and ("=" .. tostring(inst.Value)) or ""
                    found[#found + 1] = inst.ClassName .. " " .. inst:GetFullName() .. extra
                end
            end
        end
        function uiState.lbChatText(targetPlayer)
            local value = readAgeChecked(targetPlayer)
            if value == nil and targetPlayer == player then
                chatDebug()
            end
            if value == true then
                return CHAT_YES
            elseif value == false then
                return CHAT_NO
            elseif value == nil then
                return "-"
            end
            local text = string.lower(tostring(value))
            if text == "checked" then
                return CHAT_YES
            elseif text == "unchecked" then
                return CHAT_NO
            end
            return tostring(value)
        end
    end
    local function inventoryText(targetPlayer)
        local counts, order = getToolCounts(targetPlayer)
        local parts = {}
        for _, name in ipairs(order) do
            parts[#parts + 1] = counts[name] > 1 and (name .. " x" .. counts[name]) or name
        end
        return #parts > 0 and table.concat(parts, ", ") or "-"
    end
    ;(function()
        local cache = {}
        local connections = {}
        local STATIC = {
            { "crew", "CrewTitleText", fmt },
            { "wins", "OwnWins", fmt },
            { "level", "Level", fmt },
            { "rank", "RankName", fmt },
            { "rp", "RankRP", fmt },
            { "cash", "OwnCash", fmtCash },
            { "cell", "AssignedCell", fmt },
            { "age", "AccountAge", fmt },
            { "device", "DeviceClass", fmt },
        }
        local NUM_STATS = {
            rp = "RankRP", wins = "OwnWins", level = "Level", cash = "OwnCash",
        }
        local function fillStatic(entry, targetPlayer)
            local texts = entry.texts
            for _, spec in ipairs(STATIC) do
                local key = spec[1]
                if texts[key] == nil or texts[key] == "-" then
                    texts[key] = spec[3](uiState.readPlayerStat(targetPlayer, spec[2]))
                end
            end
            if texts.chat == nil or texts.chat == "-" then
                texts.chat = uiState.lbChatText(targetPlayer)
            end
            if entry.rankName == nil then
                entry.rankName = uiState.readPlayerStat(targetPlayer, "RankName")
            end
            if entry.teamColor == nil then
                local team = targetPlayer.Team
                entry.teamColor = team and team.TeamColor.Color or nil
            end
            local nums = entry.nums
            for key, stat in pairs(NUM_STATS) do
                if nums[key] == nil then
                    nums[key] = uiState.readPlayerNumber(targetPlayer, stat)
                end
            end
            if nums.cell == nil then
                local raw = uiState.readPlayerStat(targetPlayer, "AssignedCell")
                if raw ~= nil then
                    nums.cell = tonumber(raw) or tonumber(tostring(raw):match("%d+"))
                end
            end
        end
        local function fillDynamic(entry, targetPlayer)
            entry.state = uiState.lbReadState(targetPlayer)
            entry.texts.people = targetPlayer.DisplayName .. stateIcon(entry.state)
            local lives = uiState.readPlayerNumber(targetPlayer, "Lives")
            entry.nums.lives = lives and math.floor(lives) or 0
            entry.texts.lives = tostring(entry.nums.lives)
            if uiState.lbShow.inventory then
                entry.texts.inventory = inventoryText(targetPlayer)
            else
                entry.texts.inventory = "-"
            end
            if uiState.lbPriority == "inventory" then
                local counts, order = getToolCounts(targetPlayer)
                local total = 0
                for _, name in ipairs(order) do
                    total += counts[name]
                end
                entry.invCount = total
            end
        end
        function uiState.lbEntry(targetPlayer)
            local entry = cache[targetPlayer]
            if not entry then
                entry = { player = targetPlayer, texts = {}, nums = {} }
                cache[targetPlayer] = entry
                fillStatic(entry, targetPlayer)
                fillDynamic(entry, targetPlayer)
            end
            return entry
        end
        function uiState.lbRefreshPlayer(targetPlayer)
            local entry = cache[targetPlayer]
            if not entry then
                uiState.lbEntry(targetPlayer)
                return
            end
            fillStatic(entry, targetPlayer)
            fillDynamic(entry, targetPlayer)
        end
        function uiState.lbTick()
            for _, targetPlayer in ipairs(Players:GetPlayers()) do
                uiState.lbRefreshPlayer(targetPlayer)
            end
        end
        function uiState.lbPaintHeader()
            if not headerCells then
                return
            end
            for index, column in ipairs(COLUMNS) do
                local label = headerCells[index]
                if label then
                    label.TextColor3 = column.key == uiState.lbPriority
                        and COLORS.accent or COLORS.muted
                end
            end
        end
        local function sortValue(entry, key)
            local value
            if key == "inventory" then
                value = entry.invCount
            else
                value = entry.nums[key]
            end
            if value == nil then
                return key == "cell" and math.huge or -math.huge
            end
            return value
        end
        function uiState.lbCompare(a, b)
            local key = uiState.lbPriority
            local av, bv = sortValue(a, key), sortValue(b, key)
            if av ~= bv then
                if key == "cell" then
                    return av < bv
                end
                return av > bv
            end
            return string.lower(a.player.DisplayName) < string.lower(b.player.DisplayName)
        end
        function uiState.lbClear()
            table.clear(cache)
        end
        local menuRoot = nil
        local function closeMenu()
            if menuRoot then
                menuRoot:Destroy()
                menuRoot = nil
            end
        end
        uiState.lbCloseMenu = closeMenu
        function uiState.lbConnect()
            uiState.lbDisconnect()
            connections[#connections + 1] = Players.PlayerAdded:Connect(function(newPlayer)
                for _, delay in ipairs({ 0, 1.5, 5 }) do
                    task.delay(delay, function()
                        if enabled and newPlayer.Parent == Players then
                            uiState.lbRefreshPlayer(newPlayer)
                            if refresh then
                                refresh()
                            end
                        end
                    end)
                end
            end)
            connections[#connections + 1] = Players.PlayerRemoving:Connect(function(leaving)
                cache[leaving] = nil
                task.delay(0.25, function()
                    if enabled and refresh then
                        refresh()
                    end
                end)
            end)
        end
        function uiState.lbDisconnect()
            for _, connection in ipairs(connections) do
                connection:Disconnect()
            end
            table.clear(connections)
            closeMenu()
        end
        local MENU_W, ITEM_H, HEAD_H, GAP, MENU_PAD = 176, 26, 20, 2, 6
        local function addMenuItem(menu, order, text, color, callback)
            local button = Instance.new("TextButton")
            button.Name = "Item" .. order
            button.LayoutOrder = order
            button.ZIndex = 52
            button.Size = UDim2.new(1, 0, 0, ITEM_H)
            button.BackgroundColor3 = COLORS.selected
            button.BackgroundTransparency = 1
            button.BorderSizePixel = 0
            button.AutoButtonColor = false
            button.FontFace = FontKit.Medium
            button.TextSize = 14
            button.TextColor3 = color
            button.TextXAlignment = Enum.TextXAlignment.Left
            button.Text = text
            local padding = Instance.new("UIPadding")
            padding.PaddingLeft = UDim.new(0, 8)
            padding.Parent = button
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 6)
            corner.Parent = button
            button.MouseEnter:Connect(function()
                button.BackgroundTransparency = 0.5
            end)
            button.MouseLeave:Connect(function()
                button.BackgroundTransparency = 1
            end)
            button.Activated:Connect(function()
                if uiState.playUiSound then
                    uiState.playUiSound("click")
                end
                closeMenu()
                callback()
            end)
            button.Parent = menu
        end
        function uiState.lbOpenMenu(row, target)
            closeMenu()
            if not (lbGui and panel) then
                return
            end
            local items = {}
            local blacklisted = isBlacklisted(target, true)
            items[#items + 1] = {
                blacklisted and "Remove from blacklist" or "Add to blacklist",
                blacklisted and COLORS.text or BLACKLIST_COLOR,
                function()
                    uiState.toggleBlacklistPlayer(target)
                    if refresh then
                        task.spawn(refresh)
                    end
                end,
            }
            local isTarget = uiState.getTargetPlayer() == target
            items[#items + 1] = {
                isTarget and "Clear Target" or "Set as Target",
                COLORS.text,
                function()
                    if isTarget then
                        uiState.setTargetPlayer(nil)
                        notify("Target cleared")
                    else
                        uiState.setTargetPlayer(target)
                        notify(target.DisplayName .. " set as target")
                    end
                end,
            }
            if not isFriend(target) then
                items[#items + 1] = {
                    "Send friend request",
                    FRIEND_COLOR,
                    function()
                        local ok = pcall(function()
                            StarterGui:SetCore("PromptSendFriendRequest", target)
                        end)
                        if not ok then
                            pcall(function()
                                player:RequestFriendship(target)
                            end)
                        end
                    end,
                }
            end
            local catcher = Instance.new("Frame")
            catcher.Name = "RowMenuCatcher"
            catcher.Position = UDim2.fromOffset(-4000, -4000)
            catcher.Size = UDim2.fromOffset(8000, 8000)
            catcher.BackgroundTransparency = 1
            catcher.BorderSizePixel = 0
            catcher.Active = true
            catcher.ZIndex = 50
            catcher.Parent = panel
            menuRoot = catcher
            catcher.InputBegan:Connect(function(input)
                local kind = input.UserInputType
                if kind == Enum.UserInputType.MouseButton1
                    or kind == Enum.UserInputType.MouseButton2
                    or kind == Enum.UserInputType.Touch
                then
                    closeMenu()
                end
            end)
            local height = MENU_PAD * 2 + HEAD_H + #items * (ITEM_H + GAP)
            local panelPos = panel.AbsolutePosition
            local view = lbGui.AbsoluteSize
            local absX = panelPos.X - MENU_W - 6
            if absX < 4 then
                absX = panelPos.X + 8
            end
            local absY = math.clamp(row.frame.AbsolutePosition.Y, 4, math.max(4, view.Y - height))
            local menu = Instance.new("Frame")
            menu.Name = "RowMenu"
            menu.Position = UDim2.fromOffset(4000 + absX - panelPos.X, 4000 + absY - panelPos.Y)
            menu.Size = UDim2.fromOffset(MENU_W, height)
            menu.BackgroundColor3 = COLORS.panel
            menu.BorderSizePixel = 0
            menu.Active = true
            menu.ZIndex = 51
            menu.Parent = catcher
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 8)
            corner.Parent = menu
            local stroke = Instance.new("UIStroke")
            stroke.Color = COLORS.border
            stroke.Thickness = 1
            stroke.Parent = menu
            local padding = Instance.new("UIPadding")
            padding.PaddingTop = UDim.new(0, MENU_PAD)
            padding.PaddingBottom = UDim.new(0, MENU_PAD)
            padding.PaddingLeft = UDim.new(0, MENU_PAD)
            padding.PaddingRight = UDim.new(0, MENU_PAD)
            padding.Parent = menu
            local layout = Instance.new("UIListLayout")
            layout.SortOrder = Enum.SortOrder.LayoutOrder
            layout.Padding = UDim.new(0, GAP)
            layout.Parent = menu
            local head = Instance.new("TextLabel")
            head.LayoutOrder = 0
            head.ZIndex = 52
            head.Size = UDim2.new(1, 0, 0, HEAD_H)
            head.BackgroundTransparency = 1
            head.FontFace = FontKit.Bold
            head.TextSize = 13
            head.TextColor3 = COLORS.muted
            head.TextXAlignment = Enum.TextXAlignment.Left
            head.TextTruncate = Enum.TextTruncate.AtEnd
            head.Text = target.DisplayName
                .. (target.Name ~= target.DisplayName and (" (@" .. target.Name .. ")") or "")
            local headPad = Instance.new("UIPadding")
            headPad.PaddingLeft = UDim.new(0, 8)
            headPad.Parent = head
            head.Parent = menu
            for index, item in ipairs(items) do
                addMenuItem(menu, index, item[1], item[2], item[3])
            end
            if uiState.applyUiOpacityTree then
                uiState.applyUiOpacityTree(menu)
            end
        end
        function uiState.lbRowStyle(row, hover)
            local frame = row.frame
            if row.player ~= nil and row.player == player then
                frame.BackgroundColor3 = COLORS.selected
                frame.BackgroundTransparency = 0.45
            elseif hover and row.player then
                frame.BackgroundColor3 = COLORS.rowHover
                frame.BackgroundTransparency = 0.25
            elseif (row.index or 0) % 2 == 0 then
                frame.BackgroundColor3 = COLORS.row
                frame.BackgroundTransparency = 0.72
            else
                frame.BackgroundTransparency = 1
            end
            if uiState.applyUiOpacityElement then
                uiState.applyUiOpacityElement(frame)
            end
        end
        function uiState.lbInitRow(row)
            local frame = row.frame
            frame.Active = true
            local team = Instance.new("Frame")
            team.Name = "TeamColor"
            team.AnchorPoint = Vector2.new(0, 0.5)
            team.Position = UDim2.new(0, PAD + 1, 0.5, 0)
            team.Size = UDim2.fromOffset(4, ROW_H - 10)
            team.BorderSizePixel = 0
            team.Visible = false
            team.Active = false
            team.ZIndex = 2
            local teamCorner = Instance.new("UICorner")
            teamCorner.CornerRadius = UDim.new(0, 2)
            teamCorner.Parent = team
            team.Parent = frame
            row.team = team
            frame.MouseEnter:Connect(function()
                if row.player and row.player ~= player then
                    uiState.lbRowStyle(row, true)
                end
            end)
            frame.MouseLeave:Connect(function()
                uiState.lbRowStyle(row, false)
            end)
            frame.InputBegan:Connect(function(input)
                local kind = input.UserInputType
                if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
                    local target = row.player
                    if target and target ~= player and target.Parent == Players then
                        uiState.lbOpenMenu(row, target)
                    end
                end
            end)
        end
    end)()
    local function cellColor(key, entry)
        if key == "wins" then
            return Color3.fromRGB(255, 216, 77)
        elseif key == "level" then
            return Color3.fromRGB(127, 216, 255)
        elseif key == "rank" then
            return entry.rankName ~= nil and uiState.rankColor(entry.rankName) or COLORS.muted
        elseif key == "crew" then
            return Color3.fromRGB(196, 176, 255)
        elseif key == "cash" then
            return Color3.fromRGB(120, 230, 150)
        elseif key == "lives" then
            return uiState.livesColor(entry.nums.lives or 0)
        elseif key == "cell" then
            return Color3.fromRGB(127, 224, 208)
        elseif key == "age" then
            return Color3.fromRGB(255, 184, 107)
        elseif key == "device" then
            return Color3.fromRGB(156, 242, 156)
        elseif key == "inventory" then
            return COLORS.muted
        end
        return COLORS.text
    end
    local function textWidth(text, size, face, tag)
        local key = size .. "|" .. (tag or "") .. "|" .. text
        local cached = measureCache[key]
        if cached then
            return cached
        end
        local bounds = FontKit.measure(text, size, face, Vector2.new(1000, 100))
        local width = math.ceil(bounds.X)
        measureCache[key] = width
        return width
    end
    uiState.lbStats.tiers = {
        { "PLAYERS", "ALIVE", "DEAD", "SPECTATING", "  \u{00B7}  " },
        { "PLAYERS", "ALIVE", "DEAD", "SPEC", " \u{00B7} " },
        { "P", "A", "D", "S", " \u{00B7} " },
    }
    function uiState.lbStats.render()
        local st = uiState.lbStats
        local statsLabel = st.label
        if not (statsLabel and panel) then
            return
        end
        local c = st.counts
        if not c then
            statsLabel.Text = ""
            return
        end
        local avail = panel.Size.X.Offset - PAD * 2 - COL_PAD * 2
        local values = { c.players, c.alive, c.dead, c.spectating }
        local tier = st.tiers[#st.tiers]
        for _, candidate in ipairs(st.tiers) do
            local parts = {}
            for i = 1, 4 do
                parts[i] = candidate[i] .. " " .. values[i]
            end
            if textWidth(table.concat(parts, candidate[5]), 11, FontKit.Medium, "stat") <= avail then
                tier = candidate
                break
            end
        end
        local numberColors = {
            COLORS.text,
            Color3.fromRGB(120, 230, 150),
            Color3.fromRGB(235, 110, 110),
            Color3.fromRGB(127, 216, 255),
        }
        local muted = COLORS.muted:ToHex()
        local parts = {}
        for i = 1, 4 do
            local dot = ""
            parts[i] = dot .. '<font color="#' .. muted .. '">' .. tier[i] .. '</font> <b><font color="#'
                .. numberColors[i]:ToHex() .. '">' .. values[i] .. "</font></b>"
        end
        statsLabel.Text = table.concat(parts, '<font color="#' .. muted .. '">' .. tier[5] .. "</font>")
    end
    local function makeCells(parent, header)
        local cells = {}
        for index, column in ipairs(COLUMNS) do
            local label = Instance.new("TextLabel")
            label.BackgroundTransparency = 1
            label.Size = UDim2.fromOffset(60, ROW_H)
            label.FontFace = header and FontKit.Bold or FontKit.Medium
            label.TextSize = header and HEADER_SIZE or ROW_SIZE
            label.TextXAlignment = column.align
            label.TextWrapped = false
            label.TextTruncate = Enum.TextTruncate.AtEnd
            label.TextColor3 = header and COLORS.muted or COLORS.text
            label.Text = header and column.name or ""
            local padding = Instance.new("UIPadding")
            padding.PaddingLeft = UDim.new(0, COL_PAD)
            padding.PaddingRight = UDim.new(0, COL_PAD)
            padding.Parent = label
            label.Parent = parent
            cells[index] = label
        end
        return cells
    end
    local function placeCells(cells)
        local x = PAD
        for index, label in ipairs(cells) do
            if columnOn(index) then
                label.Visible = true
                label.Position = UDim2.fromOffset(x, 0)
                label.Size = UDim2.fromOffset(widths[index], ROW_H)
                x += widths[index]
            else
                label.Visible = false
            end
        end
    end
    local function totalWidth()
        local total = PAD * 2
        for _, width in ipairs(widths) do
            total += width
        end
        return total
    end
    local function createRow(index)
        local frame = Instance.new("Frame")
        frame.Name = "Row" .. index
        frame.LayoutOrder = index
        frame.Size = UDim2.fromOffset(totalWidth(), ROW_H)
        frame.BackgroundColor3 = COLORS.selected
        frame.BackgroundTransparency = 1
        frame.BorderSizePixel = 0
        frame.Parent = scroll
        local rowCorner = Instance.new("UICorner")
        rowCorner.CornerRadius = UDim.new(0, 6)
        rowCorner.Parent = frame
        local row = { frame = frame, cells = makeCells(frame, false), index = index }
        uiState.lbRowStyle(row, false)
        rows[index] = row
        uiState.lbInitRow(row)
        return row
    end
    local function repaint()
        if not panel then
            return
        end
        panel.BackgroundColor3 = COLORS.panel
        panelStroke.Color = COLORS.border
        divider.BackgroundColor3 = COLORS.border
        if scroll then
            scroll.ScrollBarImageColor3 = COLORS.border
        end
        if uiState.lbStats.line then
            uiState.lbStats.line.BackgroundColor3 = COLORS.border
        end
        uiState.lbStats.render()
        if uiState.lbBar.paintX then
            uiState.lbBar.paintX(false)
        end
        if uiState.lbBar.title then
            uiState.lbBar.title.TextColor3 = COLORS.muted
        end
        uiState.lbPaintHeader()
        for _, row in ipairs(rows) do
            uiState.lbRowStyle(row, false)
            row.cells[1].TextColor3 = row.nameColor or COLORS.text
        end
    end
    onRepaint(repaint)
    local function build()
        lbGui = Instance.new("ScreenGui")
        lbGui.Name = "BetterLeaderboard"
        lbGui.ResetOnSpawn = false
        lbGui.DisplayOrder = 10
        local container = nil
        if type(gethui) == "function" then
            local ok, result = pcall(gethui)
            if ok and result then
                container = result
            end
        end
        lbGui.Parent = container or playerGui
        panel = Instance.new("Frame")
        panel.Name = "Panel"
        panel.AnchorPoint = Vector2.new(1, 0)
        panel.Position = UDim2.new(1, -10, 0, 10)
        panel.BackgroundColor3 = COLORS.panel
        panel.BackgroundTransparency = 0.08
        panel.BorderSizePixel = 0
        panel.Visible = visible
        panel.Parent = lbGui
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 12)
        corner.Parent = panel
        panelStroke = Instance.new("UIStroke")
        panelStroke.Color = COLORS.border
        panelStroke.Thickness = 1
        panelStroke.Transparency = 0.4
        panelStroke.Parent = panel
        headerFrame = Instance.new("Frame")
        headerFrame.Name = "Header"
        headerFrame.Position = UDim2.fromOffset(0, 3 + uiState.lbBar.H)
        headerFrame.BackgroundTransparency = 1
        headerFrame.Parent = panel
        headerCells = makeCells(headerFrame, true)
        divider = Instance.new("Frame")
        divider.Name = "Divider"
        divider.BackgroundColor3 = COLORS.border
        divider.BackgroundTransparency = 0.2
        divider.BorderSizePixel = 0
        divider.Position = UDim2.fromOffset(PAD, ROW_H + 3 + uiState.lbBar.H)
        divider.Parent = panel
        scroll = Instance.new("ScrollingFrame")
        scroll.Name = "Rows"
        scroll.Position = UDim2.fromOffset(0, ROW_H + 5 + uiState.lbBar.H)
        scroll.BackgroundTransparency = 1
        scroll.BorderSizePixel = 0
        scroll.ScrollBarThickness = 3
        scroll.ScrollBarImageColor3 = COLORS.border
        scroll.ScrollBarImageTransparency = 0.3
        scroll.CanvasSize = UDim2.new()
        scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
        scroll.Parent = panel
        local layout = Instance.new("UIListLayout")
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Parent = scroll
        local statsLabel = Instance.new("TextLabel")
        uiState.lbStats.label = statsLabel
        statsLabel.Name = "RoundStats"
        statsLabel.BackgroundTransparency = 1
        statsLabel.FontFace = FontKit.Medium
        statsLabel.TextSize = 12
        statsLabel.RichText = true
        statsLabel.TextXAlignment = Enum.TextXAlignment.Center
        statsLabel.TextTruncate = Enum.TextTruncate.AtEnd
        statsLabel.TextColor3 = COLORS.muted
        statsLabel.Text = ""
        statsLabel.Active = false
        local statsPad = Instance.new("UIPadding")
        statsPad.PaddingLeft = UDim.new(0, COL_PAD)
        statsPad.PaddingRight = UDim.new(0, COL_PAD)
        statsPad.Parent = statsLabel
        statsLabel.Parent = panel
        local statsLine = Instance.new("Frame")
        statsLine.Name = "RoundStatsLine"
        statsLine.BackgroundColor3 = COLORS.border
        statsLine.BackgroundTransparency = 0.2
        statsLine.BorderSizePixel = 0
        statsLine.Parent = panel
        uiState.lbStats.line = statsLine
        uiState.lbPanel = panel
        if uiState.applyUiOpacityTree then
            uiState.applyUiOpacityTree(panel)
        end
    end
    refresh = function()
        if not (enabled and panel and scroll) then
            return
        end
        if refreshing then
            dirty = true
            return
        end
        refreshing = true
        local myGeneration = generation
        pcall(function()
            if StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList) then
                StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
            end
        end)
        local list = {}
        for _, targetPlayer in ipairs(Players:GetPlayers()) do
            local entry = uiState.lbEntry(targetPlayer)
            if uiState.lbShow.blacklist and isBlacklisted(targetPlayer, true) then
                entry.tag = "blacklist"
            elseif uiState.lbShow.friends and targetPlayer ~= player
                and isFriend(targetPlayer)
            then
                entry.tag = "friend"
            else
                entry.tag = nil
            end
            list[#list + 1] = entry
        end
        table.sort(list, uiState.lbCompare)
        local newWidths = {}
        for index, column in ipairs(COLUMNS) do
            if columnOn(index) then
                local widest = textWidth(column.name, HEADER_SIZE, FontKit.Bold)
                for _, entry in ipairs(list) do
                    local bold = column.key == "people" and entry.player == player
                    widest = math.max(widest, textWidth(entry.texts[column.key], ROW_SIZE,
                        bold and FontKit.Bold or FontKit.Medium, bold and "b" or nil))
                end
                newWidths[index] = math.min(widest + COL_PAD * 2, MAX_COL_W)
            else
                newWidths[index] = 0
            end
        end
        if not (enabled and generation == myGeneration and panel and scroll) then
            refreshing = false
            return
        end
        widths = newWidths
        local total = totalWidth()
        for index, entry in ipairs(list) do
            local targetPlayer = entry.player
            local row = rows[index] or createRow(index)
            row.frame.Visible = true
            row.player = targetPlayer
            if row.team then
                if entry.teamColor then
                    row.team.BackgroundColor3 = entry.teamColor
                    row.team.Visible = true
                else
                    row.team.Visible = false
                end
            end
            row.frame.Size = UDim2.fromOffset(total, ROW_H)
            uiState.lbRowStyle(row, false)
            for column, definition in ipairs(COLUMNS) do
                row.cells[column].Text = entry.texts[definition.key]
                row.cells[column].TextColor3 = cellColor(definition.key, entry)
            end
            row.nameColor = entry.tag == "blacklist" and BLACKLIST_COLOR
                or entry.tag == "friend" and FRIEND_COLOR or nil
            row.cells[1].TextColor3 = row.nameColor or COLORS.text
            row.cells[1].FontFace = targetPlayer == player and FontKit.Bold or FontKit.Medium
            placeCells(row.cells)
        end
        for index = #list + 1, #rows do
            rows[index].frame.Visible = false
            rows[index].player = nil
        end
        placeCells(headerCells)
        uiState.lbPaintHeader()
        local alive, dead, spectating = 0, 0, 0
        for _, entry in ipairs(list) do
            local state = entry.state
            if state == "InRound" then
                alive += 1
            elseif state ~= nil and uiState.lbStats.spectating[state] then
                spectating += 1
            elseif state ~= nil and uiState.lbStats.dead[state] then
                dead += 1
            end
        end
        uiState.lbStats.counts = { players = #list, alive = alive, dead = dead, spectating = spectating }
        local scrollH = math.min(#list * ROW_H, MAX_SCROLL_H)
        headerFrame.Size = UDim2.fromOffset(total, ROW_H)
        divider.Size = UDim2.fromOffset(total - PAD * 2, 1)
        scroll.Size = UDim2.fromOffset(total, scrollH)
        local statH = uiState.lbStats.H
        panel.Size = UDim2.fromOffset(total, ROW_H + 5 + uiState.lbBar.H + scrollH + statH + 2)
        local statY = ROW_H + 5 + uiState.lbBar.H + scrollH
        uiState.lbStats.line.Position = UDim2.fromOffset(PAD, statY)
        uiState.lbStats.line.Size = UDim2.fromOffset(total - PAD * 2, 1)
        uiState.lbStats.label.Position = UDim2.fromOffset(PAD, statY + 1)
        uiState.lbStats.label.Size = UDim2.fromOffset(total - PAD * 2, statH - 1)
        uiState.lbStats.render()
        if uiState.applyUiOpacityTree then
            uiState.applyUiOpacityTree(panel)
        end
        panel.Visible = visible
        refreshing = false
        if dirty then
            dirty = false
            task.defer(refresh)
        end
    end
    local function setEnabled(state)
        state = state and true or false
        if state == enabled then
            return enabled
        end
        enabled = state
        generation += 1
        if enabled then
            local ok, current = pcall(function()
                return StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList)
            end)
            coreWasEnabled = ok and current or false
            refreshing = false
            dirty = false
            build()
            uiState.lbConnect()
            local myGeneration = generation
            task.spawn(function()
                while enabled and generation == myGeneration do
                    uiState.lbTick()
                    refresh()
                    task.wait(REFRESH_INTERVAL)
                end
            end)
            inputConn = UserInputService.InputBegan:Connect(function(input)
                if input.KeyCode == Enum.KeyCode.Tab
                    and not UserInputService:GetFocusedTextBox()
                then
                    visible = not visible
                    if uiState.lbCloseMenu then
                        uiState.lbCloseMenu()
                    end
                    if panel then
                        panel.Visible = visible
                    end
                    if visible then
                        task.spawn(refresh)
                    end
                end
            end)
        else
            if inputConn then
                inputConn:Disconnect()
                inputConn = nil
            end
            if lbGui then
                lbGui:Destroy()
                uiState.lbPanel = nil
                lbGui, panel, panelStroke, divider = nil, nil, nil, nil
                headerFrame, headerCells, scroll = nil, nil, nil
                uiState.lbStats.label, uiState.lbStats.counts, uiState.lbStats.line = nil, nil, nil
                uiState.lbBar.button, uiState.lbBar.title = nil, nil
                uiState.lbBar.paintX = nil
            end
            uiState.lbDisconnect()
            uiState.lbClear()
            table.clear(rows)
            table.clear(widths)
            refreshing = false
            if coreWasEnabled then
                pcall(function()
                    StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
                end)
            end
            coreWasEnabled = false
        end
        if uiState.betterLbUpdate then
            uiState.betterLbUpdate(enabled)
        end
        return enabled
    end
    uiState.betterLbSet = setEnabled
    ;(function()
        local WIN_W = 176
        local GAP = 8
        local OPEN_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        local CLOSE_INFO = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        local GEAR_TWEEN = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
        local win = Instance.new("CanvasGroup")
        win.Name = "LeaderboardSettingsWindow"
        win.Size = UDim2.new(0, WIN_W, 0, 0)
        win.AutomaticSize = Enum.AutomaticSize.Y
        win.BackgroundColor3 = COLORS.panel
        win.BorderSizePixel = 0
        win.GroupTransparency = 1
        win.Visible = false
        win.ZIndex = 2
        win.Parent = gui
        addCorner(win, 10)
        addStroke(win, 0.3)
        local winPad = Instance.new("UIPadding")
        winPad.PaddingTop = UDim.new(0, 6)
        winPad.PaddingBottom = UDim.new(0, 6)
        winPad.PaddingLeft = UDim.new(0, 6)
        winPad.PaddingRight = UDim.new(0, 6)
        winPad.Parent = win
        local winLayout = Instance.new("UIListLayout")
        winLayout.SortOrder = Enum.SortOrder.LayoutOrder
        winLayout.Padding = UDim.new(0, 3)
        winLayout.Parent = win
        local winScale = Instance.new("UIScale")
        winScale.Scale = 0.94
        winScale.Parent = win
        local title = Instance.new("TextLabel")
        title.Name = "Title"
        title.LayoutOrder = 0
        title.Size = UDim2.new(1, 0, 0, 20)
        title.BackgroundTransparency = 1
        title.FontFace = FontKit.Bold
        title.TextSize = 13
        title.TextColor3 = COLORS.muted
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.Text = "Leaderboard settings"
        title.ZIndex = 4
        title.Parent = win
        local titlePad = Instance.new("UIPadding")
        titlePad.PaddingLeft = UDim.new(0, 4)
        titlePad.Parent = title
        onRepaint(function()
            win.BackgroundColor3 = COLORS.panel
            title.TextColor3 = COLORS.muted
        end)
        local function addOption(name, order, key, description)
            local button, update = createToggle(
                name, order, uiState.lbShow[key], win, description, true
            )
            button.Activated:Connect(function()
                uiState.lbShow[key] = not uiState.lbShow[key]
                update(uiState.lbShow[key])
                saveBlacklist()
                if enabled then
                    task.spawn(function()
                        uiState.lbTick()
                        refresh()
                    end)
                end
            end)
        end
        addOption("Crew Title", 1, "crew", "Shows the player's CrewTitleText.")
        addOption("Wins", 2, "wins", "Shows the Wins column (OwnWins).")
        addOption("Level", 3, "level", "Shows the Level column.")
        addOption("Rank", 4, "rank", "Shows the Rank column (RankName).")
        addOption("RP", 5, "rp", "Shows the RP column (RankRP).")
        addOption("Cash", 6, "cash", "Shows the player's OwnCash.")
        addOption("Lives", 7, "lives", "Shows the player's Lives (same source as the Hearts highlight).")
        addOption("Cell", 8, "cell", "Shows the Cell column (AssignedCell).")
        addOption("Account Age", 9, "age", "Shows the account age in days.")
        addOption("Device", 10, "device", "Shows the player's DeviceClass.")
        addOption("Can Chat", 11, "chat", "Shows the Chat column (AgeChecked): \u{2705} Checked, \u{274C} Unchecked.")
        addOption("Inventory", 12, "inventory", "Shows the tools the player is carrying.")
        addOption("Friends", 13, "friends", "Colors the names of your Roblox friends green.")
        addOption("Blacklist", 14, "blacklist", "Colors the names of players on your blacklist orange.")
        ;(function()
            local ORDER = { "rp", "wins", "cell", "level", "cash", "inventory" }
            local NAMES = {
                rp = "RP", wins = "Wins", cell = "Cell",
                level = "Level", cash = "Cash", inventory = "Inventory",
            }
            local row = Instance.new("TextButton")
            row.Name = "PriorityRow"
            row.LayoutOrder = 15
            row.Size = UDim2.new(1, 0, 0, 24)
            row.BackgroundColor3 = COLORS.row
            row.BorderSizePixel = 0
            row.AutoButtonColor = false
            row.Text = ""
            row.ZIndex = 3
            row.Parent = win
            addCorner(row, 6)
            addHover(row)
            addPressEffect(row)
            local label = Instance.new("TextLabel")
            label.Size = UDim2.new(0.5, 0, 1, 0)
            label.Position = UDim2.fromOffset(9, 0)
            label.BackgroundTransparency = 1
            label.Text = "Priority"
            label.FontFace = FontKit.Medium
            label.TextSize = 13
            label.TextColor3 = COLORS.text
            label.TextXAlignment = Enum.TextXAlignment.Left
            label.ZIndex = 4
            label.Parent = row
            local value = Instance.new("TextLabel")
            value.AnchorPoint = Vector2.new(1, 0)
            value.Position = UDim2.new(1, -9, 0, 0)
            value.Size = UDim2.new(0.5, 0, 1, 0)
            value.BackgroundTransparency = 1
            value.FontFace = FontKit.SemiBold
            value.TextSize = 13
            value.TextColor3 = COLORS.accent
            value.TextXAlignment = Enum.TextXAlignment.Right
            value.ZIndex = 4
            value.Parent = row
            local function paint()
                value.Text = NAMES[uiState.lbPriority] or "Wins"
                row.BackgroundColor3 = COLORS.row
                label.TextColor3 = COLORS.text
                value.TextColor3 = COLORS.accent
            end
            paint()
            onRepaint(paint)
                        row.Activated:Connect(function()
                uiState.playUiSound("click")
                local index = table.find(ORDER, uiState.lbPriority) or 2
                uiState.lbPriority = ORDER[index % #ORDER + 1]
                paint()
                saveBlacklist()
                if enabled then
                    task.spawn(function()
                        uiState.lbTick()
                        refresh()
                    end)
                end
            end)
        end)()
        local function place()
            if not win.Visible then
                return
            end
            local fPos, fSize = frame.AbsolutePosition, frame.AbsoluteSize
            local view = gui.AbsoluteSize
            local onRight = fPos.X + fSize.X + GAP + WIN_W <= view.X
            win.AnchorPoint = Vector2.new(onRight and 0 or 1, 0)
            local x = onRight and (fPos.X + fSize.X + GAP) or (fPos.X - GAP)
            local y = math.clamp(fPos.Y, 0, math.max(0, view.Y - win.AbsoluteSize.Y))
            win.Position = UDim2.fromOffset(x, y)
        end
        frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
        frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
        win:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
        local run = 0
        local function windowSet(open)
            run += 1
            local this = run
            if open then
                win.Visible = true
                place()
                TweenService:Create(win, OPEN_INFO, { GroupTransparency = 0 }):Play()
                TweenService:Create(winScale, OPEN_INFO, { Scale = 1 }):Play()
            elseif win.Visible then
                local tween = TweenService:Create(win, CLOSE_INFO, { GroupTransparency = 1 })
                TweenService:Create(winScale, CLOSE_INFO, { Scale = 0.94 }):Play()
                tween.Completed:Connect(function()
                    if run == this then
                        win.Visible = false
                    end
                end)
                tween:Play()
            end
        end
        local toggleButton = uiState.betterLbButton
        local gear = Instance.new("TextButton")
        gear.Name = "LeaderboardSettingsButton"
        gear.AnchorPoint = Vector2.new(1, 0.5)
        gear.Position = UDim2.new(1, -49, 0.5, 0)
        gear.Size = UDim2.fromOffset(24, 24)
        gear.BackgroundColor3 = COLORS.panel
        gear.BorderSizePixel = 0
        gear.AutoButtonColor = false
        gear.Text = ""
        gear.ZIndex = 5
        gear.Parent = toggleButton
        addCorner(gear, 6)
        addPressEffect(gear)
                local icon
        local fallback = {}
        if uiState.gearAsset then
            icon = Instance.new("ImageLabel")
            icon.BackgroundTransparency = 1
            icon.Image = uiState.gearAsset
            icon.ScaleType = Enum.ScaleType.Fit
        else
            icon = Instance.new("Frame")
            icon.BackgroundTransparency = 1
            local ring = Instance.new("Frame")
            ring.AnchorPoint = Vector2.new(0.5, 0.5)
            ring.Position = UDim2.fromScale(0.5, 0.5)
            ring.Size = UDim2.fromOffset(12, 12)
            ring.BackgroundTransparency = 1
            ring.BorderSizePixel = 0
            ring.ZIndex = 5
            ring.Parent = icon
            addCorner(ring, 6, true)
            local ringStroke = Instance.new("UIStroke")
            ringStroke.Thickness = 3
            ringStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            ringStroke.Parent = ring
            table.insert(fallback, ringStroke)
            for i = 0, 3 do
                local tooth = Instance.new("Frame")
                tooth.AnchorPoint = Vector2.new(0.5, 0.5)
                tooth.Position = UDim2.fromScale(0.5, 0.5)
                tooth.Size = UDim2.fromOffset(18, 3)
                tooth.Rotation = i * 45
                tooth.BorderSizePixel = 0
                tooth.ZIndex = 5
                tooth.Parent = icon
                table.insert(fallback, tooth)
            end
        end
        icon.AnchorPoint = Vector2.new(0.5, 0.5)
        icon.Position = UDim2.fromScale(0.5, 0.5)
        icon.Size = UDim2.fromOffset(18, 18)
        icon.ZIndex = 5
        icon.Active = false
        icon.Parent = gear
        local open = false
        local function paintGear()
            local color = open and COLORS.text or COLORS.muted
            gear.BackgroundColor3 = COLORS.panel
            if uiState.gearAsset then
                icon.ImageColor3 = color
            else
                for _, part in ipairs(fallback) do
                    if part:IsA("UIStroke") then
                        part.Color = color
                    else
                        part.BackgroundColor3 = color
                    end
                end
            end
        end
        onRepaint(paintGear)
        paintGear()
        local function setOpen(state)
            if state == open then
                return
            end
            open = state
            if state and uiState.closeHlWindow then
                uiState.closeHlWindow()
            end
            windowSet(state)
            paintGear()
            TweenService:Create(icon, GEAR_TWEEN, { Rotation = state and 90 or 0 }):Play()
        end
        gear.Activated:Connect(function()
            uiState.playUiSound("click")
            setOpen(not open)
        end)
        function uiState.closeLeaderboardWindow()
            setOpen(false)
        end
        frame:GetPropertyChangedSignal("Visible"):Connect(function()
            if not frame.Visible then
                setOpen(false)
            end
        end)
        local gameGroup = uiState.visualsGroups.game
        gameGroup:GetPropertyChangedSignal("Visible"):Connect(function()
            if not gameGroup.Visible then
                setOpen(false)
            end
        end)
        if uiState.hlSettings then
            uiState.hlSettings:GetPropertyChangedSignal("Visible"):Connect(function()
                if uiState.hlSettings.Visible then
                    setOpen(false)
                end
            end)
        end
    end)()
    uiState.betterLbButton.Activated:Connect(function()
        local on = setEnabled(not enabled)
        uiState.lbEnabled = on
        saveBlacklist()
        notifyToggle("Better Leaderboard on", "Better Leaderboard off", on)
    end)
    if uiState.lbEnabledSaved then
        uiState.lbEnabled = true
        task.defer(setEnabled, true)
    end
end)()
do
    local function unloadAll()
        hotkeyEnabled = false
        stopLock()
        RunService:UnbindFromRenderStep("DUELS_AutoShoot")
        autoClickEnabled = false
        uiState.statsUnload()
        uiState.heartsUnload()
        uiState.linesUnload()
        inventoryEnabled = false
        clearAllInventories()
        roleEnabled = false
        highlightAllEnabled = false
        showRank = false
        showWins = false
        uiState.showDevice = false
        uiState.showAge = false
        uiState.showCell = false
        uiState.aimBehindWall = false
        clearRoleHighlights()
        uiState.beartrapHighlight = false
        if uiState.clearBeartrapHighlights then
            uiState.clearBeartrapHighlights()
        end
        clearHealthGuis()
        clearNameGuis()
        if uiState.clearAllNameStatWatchers then
            uiState.clearAllNameStatWatchers()
        end
        scrapEnabled = false
        clearScrapHighlights()
        objectNamesEnabled = false
        clearObjectNameLabels()
                        if uiState.finishZoneUnload then
            uiState.finishZoneUnload()
        end
        minesEnabled = false
        clearMineZones()
        simonEnabled = false
        if uiState.simonUnload then
            uiState.simonUnload()
        end
        clearSimonBlocks()
        clearSeatBarrier()
        uiState.lastSimonText = nil
        uiState.deathOrderAllWasOn = nil
        autoSplitSecondEnabled = false
        uiState.spawnModelSet(false)
        if uiState.blockSpectatePovUnload then
            uiState.blockSpectatePovUnload()
        end
        if uiState.antiRagdollUnload then
            uiState.antiRagdollUnload()
        end
        if uiState.autoPunchUnload then
            uiState.autoPunchUnload()
        end
        if uiState.rootSizeUnload then
            uiState.rootSizeUnload()
        end
        uiState.lightingUnload()
        if uiState.wardenTextUnload then
            uiState.wardenTextUnload()
        end
        if uiState.pushCdUnload then
            uiState.pushCdUnload()
        end
        if uiState.autoPromptUnload then
            uiState.autoPromptUnload()
        end
        if uiState.emoteWheelUnload then
            uiState.emoteWheelUnload()
        end
        if uiState.mazeEndUnload then
            uiState.mazeEndUnload()
        end
        if uiState.yardUnload then
            uiState.yardUnload()
        end
        if uiState.teamModeUnload then
            uiState.teamModeUnload()
        end
        if uiState.autoPitUnload then
            uiState.autoPitUnload()
        end
        if uiState.betterLbSet then
            uiState.betterLbSet(false)
        end
        gui:Destroy()
    end
    local function createUnloadModal()
        local modal = Instance.new("Frame")
    modal.Name = "UnloadConfirm"
    modal.Size = UDim2.fromScale(1, 1)
    modal.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    modal.BackgroundTransparency = 0.55
    modal.BorderSizePixel = 0
    modal.Visible = false
    modal.ZIndex = 40
    modal.Parent = gui
    local dialog = Instance.new("Frame")
    dialog.Name = "Dialog"
    dialog.AnchorPoint = Vector2.new(0.5, 0.5)
    dialog.Position = UDim2.fromScale(0.5, 0.5)
    dialog.Size = UDim2.fromOffset(220, 110)
    dialog.BackgroundColor3 = COLORS.panel
    dialog.BorderSizePixel = 0
    dialog.ZIndex = 41
    dialog.Parent = modal
    addCorner(dialog, 10)
    local dialogStroke = Instance.new("UIStroke")
    dialogStroke.Color = COLORS.border
    dialogStroke.Thickness = 1
    dialogStroke.Parent = dialog
    onRepaint(function()
        dialog.BackgroundColor3 = COLORS.panel
        dialogStroke.Color = COLORS.border
    end)
    local question = Instance.new("TextLabel")
    question.Size = UDim2.new(1, -20, 0, 40)
    question.Position = UDim2.fromOffset(10, 10)
    question.BackgroundTransparency = 1
    question.FontFace = FontKit.SemiBold
    question.TextSize = 16
    question.TextColor3 = COLORS.text
    question.Text = "Unload the script?"
    question.ZIndex = 42
    question.Parent = dialog
    local yesButton = Instance.new("TextButton")
    yesButton.Name = "ConfirmUnload"
    yesButton.Position = UDim2.fromOffset(12, 66)
    yesButton.Size = UDim2.fromOffset(92, 30)
    yesButton.BackgroundColor3 = Color3.fromRGB(70, 32, 40)
    yesButton.BorderSizePixel = 0
    yesButton.AutoButtonColor = false
    yesButton.FontFace = FontKit.SemiBold
    yesButton.TextSize = 14
    yesButton.TextColor3 = Color3.fromRGB(255, 140, 150)
    yesButton.Text = "Unload"
    yesButton.ZIndex = 42
    yesButton.Parent = dialog
    addCorner(yesButton, 6)
    addHover(yesButton)
    addPressEffect(yesButton)
    local cancelButton = Instance.new("TextButton")
    cancelButton.Name = "CancelUnload"
    cancelButton.Position = UDim2.fromOffset(116, 66)
    cancelButton.Size = UDim2.fromOffset(92, 30)
    cancelButton.BackgroundColor3 = COLORS.row
    cancelButton.BorderSizePixel = 0
    cancelButton.AutoButtonColor = false
    cancelButton.FontFace = FontKit.SemiBold
    cancelButton.TextSize = 14
    cancelButton.TextColor3 = COLORS.text
    cancelButton.Text = "Cancel"
    cancelButton.ZIndex = 42
    cancelButton.Parent = dialog
    addCorner(cancelButton, 6)
    addHover(cancelButton)
    addPressEffect(cancelButton)
    onRepaint(function()
        question.TextColor3 = COLORS.text
        cancelButton.BackgroundColor3 = COLORS.row
        cancelButton.TextColor3 = COLORS.text
    end)
    cancelButton.Activated:Connect(function()
        modal.Visible = false
    end)
    yesButton.Activated:Connect(function()
        modal.Visible = false
        unloadAll()
    end)
        function uiState.unloadRequest()
        modal.Visible = true
    end
    end
    createUnloadModal()
end
do
    local function createPresetsUI()
    local applyPreset
    local DEFAULTS = {
        aim = false, shoot = false, inventory = false,
        role = true, all = false, scrap = false,
        simon = true, objectNames = false, mines = false,
        antiLag = false, fullBright = false, split = false, manual = false,
        notifications = true, useBlacklist = true, teamMode = false,
        blockSpectatePov = true,
        fov = 120, hearts = false, lines = false,
        spawnModel = false, rank = false, wins = false, device = false, age = false, cell = false,
        aimBehindWall = false,
        aimPart = "Upper", aimDelay = 0,
        autoPit = false,
    }
    applyPreset = function(state)
        hotkeyEnabled = state.aim
        updateHotkey(hotkeyEnabled)
        if not hotkeyEnabled then
            stopLock()
        end
        autoClickEnabled = state.shoot
        updateClick(autoClickEnabled)
        if uiState.autoPitSet then
            uiState.autoPitSet(state.autoPit == true)
        end
        uiState.aimBehindWall = state.aimBehindWall and true or false
        if uiState.aimBehindWallUpdate then
            uiState.aimBehindWallUpdate(uiState.aimBehindWall)
        end
        if uiState.aimSettingsApply then
            uiState.aimSettingsApply(state.aimPart, state.aimDelay)
        end
        uiState.heartsSet(state.hearts)
        uiState.linesSet(state.lines)
        uiState.rankSet(state.rank)
        uiState.winsSet(state.wins)
        uiState.deviceSet(state.device)
        uiState.ageSet(state.age)
        uiState.cellSet(state.cell)
        inventoryEnabled = state.inventory
        updateInventory(inventoryEnabled)
        if not inventoryEnabled then
            clearAllInventories()
        end
        roleEnabled = state.role
        updateRole(roleEnabled)
        highlightAllEnabled = state.all
        updateAll(highlightAllEnabled)
        uiState.deathOrderAllWasOn = nil
        if uiState.hlMasterSync then
            uiState.hlMasterSync()
        end
        if roleEnabled or highlightAllEnabled then
            refreshRoleHighlights()
        else
            clearRoleHighlights()
            clearNameGuis()
            clearHealthGuis()
            if uiState.refreshHighlightDependents then
                uiState.refreshHighlightDependents()
            end
        end
        scrapEnabled = state.scrap
        updateScrap(scrapEnabled)
        if not scrapEnabled then
            clearScrapHighlights()
        end
        simonEnabled = state.simon
        updateSimon(simonEnabled)
        if not simonEnabled then
            clearSimonBlocks()
            clearSeatBarrier()
            uiState.lastSimonText = nil
        end
                if not state.keepObjectNames then
            objectNamesEnabled = false
            clearObjectNameLabels()
        end
        minesEnabled = state.mines
        updateMines(minesEnabled)
        if not minesEnabled then
            clearMineZones()
        end
        if uiState.finishZoneSync then
            uiState.finishZoneSync()
        end
        uiState.antiLagSet(state.antiLag)
        updateAntiLag(state.antiLag and true or false)
        uiState.fullBrightSet(state.fullBright)
        if uiState.fullBrightUpdate then
            uiState.fullBrightUpdate(state.fullBright and true or false)
        end
        if uiState.blockSpectatePovSet then
            uiState.blockSpectatePovSet(state.blockSpectatePov)
        end
        uiState.spawnModelSet(state.spawnModel)
        autoSplitSecondEnabled = state.split
        if uiState.splitUpdate then
            uiState.splitUpdate(state.split)
        end
        if uiState.setManual then
            uiState.setManual(state.manual)
        end
        notificationsEnabled = state.notifications
        if uiState.notificationsUpdate then
            uiState.notificationsUpdate(notificationsEnabled)
        end
        useBlacklist = state.useBlacklist
        if uiState.useBlacklistUpdate then
            uiState.useBlacklistUpdate(useBlacklist)
        end
        uiState.teamMode = state.teamMode == true
        if uiState.teamModeUpdate then
            uiState.teamModeUpdate(uiState.teamMode)
        end
        if uiState.rootSizeRefresh then
            uiState.rootSizeRefresh()
        end
        if state.fov and uiState.setFov then
            uiState.setFov(state.fov)
        end
    end
    local function preset(overrides)
        local state = {}
        for key, value in pairs(DEFAULTS) do
            state[key] = value
        end
        for key, value in pairs(overrides) do
            state[key] = value
        end
        return state
    end
    uiState.captureToggles = function()
        local function flag(getter)
            return getter ~= nil and getter() and true or false
        end
        return {
            aim = hotkeyEnabled and true or false,
            shoot = autoClickEnabled and true or false,
            inventory = inventoryEnabled and true or false,
            role = roleEnabled and true or false,
            all = highlightAllEnabled and true or false,
            scrap = scrapEnabled and true or false,
            simon = simonEnabled and true or false,
            mines = minesEnabled and true or false,
            split = autoSplitSecondEnabled and true or false,
            manual = splitManualMode and true or false,
            notifications = notificationsEnabled and true or false,
            useBlacklist = useBlacklist and true or false,
            teamMode = uiState.teamMode and true or false,
            blockSpectatePov = uiState.blockSpectatePov and true or false,
            aimBehindWall = uiState.aimBehindWall and true or false,
            rank = showRank and true or false,
            wins = showWins and true or false,
            device = uiState.showDevice and true or false,
            age = uiState.showAge and true or false,
            cell = uiState.showCell and true or false,
            hearts = flag(uiState.heartsGet),
            lines = flag(uiState.linesGet),
            antiLag = flag(uiState.antiLagGet),
            fullBright = flag(uiState.fullBrightGet),
            spawnModel = flag(uiState.spawnModelGet),
            autoPit = uiState.autoPitOn and true or false,
        }
    end
    -- Loads a config text and pushes it into the live UI (also used for load-on-startup).
    uiState.applyConfigText = function(text)
        local function step(fn)
            local ok, err = pcall(fn)
            if not ok then
                warn("[config] " .. tostring(err))
            end
        end
        step(function()
            uiState.parseConfigText(text)
        end)
        step(function()
            for _, slot in ipairs(COLOR_SLOTS) do
                if slot.swatch then
                    slot.swatch.BackgroundColor3 = slot.get()
                end
            end
            if uiState.bombTimerSwatch then
                uiState.bombTimerSwatch.BackgroundColor3 = uiState.bombTimerColor
            end
        end)
        step(function()
            local pairsToSync = {
                { uiState.hlShow, uiState.hlShowSaved },
                { uiState.simonOpts, uiState.simonOptsSaved },
                { uiState.lbShow, uiState.lbShowSaved },
            }
            for _, pair in ipairs(pairsToSync) do
                local live, saved = pair[1], pair[2]
                if live and saved then
                    for key, value in pairs(saved) do
                        if live[key] ~= nil then
                            live[key] = value
                        end
                    end
                end
            end
            if uiState.lbEnabledSaved ~= nil and uiState.betterLbSet then
                uiState.betterLbSet(uiState.lbEnabledSaved)
            end
        end)
        step(function()
            if uiState.setFov then
                uiState.setFov(uiState.fovRadius)
            end
            if uiState.aimSettingsApply then
                uiState.aimSettingsApply(uiState.aimPart, uiState.aimShootDelay)
            end
        end)
        step(function()
            uiState.setUiSounds(uiState.uiSoundsEnabled)
            if uiState.applyUiOpacity then
                uiState.applyUiOpacity()
            end
            if uiState.themeName then
                uiState.applyTheme(uiState.themeName, true)
            end
            if uiState.updateHlBlacklist then
                uiState.updateHlBlacklist(uiState.highlightBlacklist)
            end
        end)
        step(function()
            if uiState.refreshKeybinds then
                uiState.refreshKeybinds()
            end
            if uiState.autoPitSet then
                uiState.autoPitSet(uiState.autoPitOn)
            end
            -- Synchronizacja UI/logiki togglow wczytanych z save'a (parseConfigText ustawia tylko zmienne)
            if uiState.rootShowUpdate then
                uiState.rootShowUpdate(uiState.rootShow ~= false)
            end
            if uiState.emoteWheelSet then
                uiState.emoteWheelSet(uiState.emoteWheel == true)
            end
            if uiState.autoPromptSet then
                uiState.autoPromptSet(uiState.autoPrompt == true)
            end
            if uiState.wardenTextSet then
                uiState.wardenTextSet(uiState.wardenText ~= false)
            end
            if uiState.ragdollTimeSet then
                uiState.ragdollTimeSet(uiState.ragdollTimeOn ~= false)
            end
            if uiState.rootSizeSet then
                uiState.rootSizeSet(uiState.rootSizeOn == true)
            end
            if uiState.pushCdSet then
                uiState.pushCdSet(uiState.pushCd == true)
            end
            if uiState.panelX and uiState.panelY then
                frame.Position = UDim2.fromOffset(uiState.panelX, uiState.panelY)
            end
        end)
        step(function()
            local pending = uiState.pendingToggles
            if pending then
                local state = {}
                for key, value in pairs(DEFAULTS) do
                    state[key] = value
                end
                for key, value in pairs(uiState.captureToggles()) do
                    state[key] = value
                end
                for key, value in pairs(pending) do
                    state[key] = value
                end
                state.fov = uiState.fovRadius
                state.aimPart = uiState.aimPart
                state.aimDelay = uiState.aimShootDelay
                state.keepObjectNames = true
                applyPreset(state)
            end
            uiState.pendingToggles = nil
        end)
        step(function()
            if refreshSavedBlacklist then
                refreshSavedBlacklist()
            end
            if refreshPlayerList then
                refreshPlayerList()
            end
            if uiState.refreshNameLabelsForAll then
                uiState.refreshNameLabelsForAll()
            end
            if refreshRoleHighlights then
                refreshRoleHighlights()
            end
            if clearScrapHighlights and not scrapEnabled then
                clearScrapHighlights()
            end
        end)
        saveBlacklist()
    end
        local resetButton = Instance.new("TextButton")
    resetButton.Name = "ResetDefaultsButton"
    resetButton.LayoutOrder = 8
    resetButton.Size = UDim2.new(1, 0, 0, 26)
    resetButton.BackgroundColor3 = COLORS.row
    resetButton.BorderSizePixel = 0
    resetButton.AutoButtonColor = false
    resetButton.FontFace = FontKit.SemiBold
    resetButton.TextSize = 14
    resetButton.TextColor3 = COLORS.text
    resetButton.Text = "Reset to defaults"
    resetButton.ZIndex = 3
    resetButton.Parent = groups.config
    addCorner(resetButton, 6)
    addStroke(resetButton, 0.3)
    addHover(resetButton)
    addPressEffect(resetButton)
    onRepaint(function()
        resetButton.BackgroundColor3 = COLORS.row
        resetButton.TextColor3 = COLORS.text
    end)
        resetButton.Activated:Connect(function()
        -- Globalny reset: pierwsze klikniecie uzbraja, drugie faktycznie resetuje.
        if not resetButton:GetAttribute("ResetArmed") then
            resetButton:SetAttribute("ResetArmed", true)
            resetButton.Text = "Click again to confirm"
            if uiState.notify then
                uiState.notify("Reset: click again to confirm", COLORS.muted)
            end
            task.delay(3.5, function()
                if resetButton and resetButton.Parent then
                    resetButton:SetAttribute("ResetArmed", false)
                    resetButton.Text = "Reset to defaults"
                end
            end)
            return
        end
        resetButton:SetAttribute("ResetArmed", false)
        resetButton.Text = "Reset to defaults"
        applyPreset(preset({}))
        setColorForKey("knife", Color3.fromRGB(255, 60, 60))
        setColorForKey("gun", Color3.fromRGB(255, 80, 200))
        setColorForKey("bomb", Color3.fromRGB(170, 90, 255))
        setColorForKey("bombtimer", Color3.fromRGB(170, 90, 255))
        setColorForKey("seeker", Color3.fromRGB(255, 150, 0))
        setColorForKey("yard", Color3.fromRGB(0, 230, 140))
        setColorForKey("forcefield", Color3.fromRGB(60, 150, 255))
        setColorForKey("scrap", Color3.fromRGB(255, 230, 80))
        setColorForKey("all", Color3.fromRGB(235, 235, 255))
        setColorForKey("blacklist", Color3.fromRGB(255, 220, 0))
        for _, slot in ipairs(COLOR_SLOTS) do
            if slot.swatch then
                slot.swatch.BackgroundColor3 = slot.get()
            end
        end
        if uiState.setFov then
            uiState.setFov(120)
        end
        uiState.ragdollTime = 0.5
        uiState.knockbackReduce = 1
        if uiState.rootSizeSet then
            uiState.rootSizeSet(false)
        end
        if uiState.ragdollTimeSet then
            uiState.ragdollTimeSet(true)
        end
        uiState.resetThemeSliders()
        if uiState.emoteWheelSet then
            uiState.emoteWheelSet(false)
        end
        if uiState.autoPitSet then
            uiState.autoPitSet(false)
        end
        uiState.uiKey = Enum.KeyCode.RightShift
        uiState.unlockKey = Enum.KeyCode.R
        uiState.aimKey = Enum.UserInputType.MouseButton2
        uiState.spawnKey = Enum.KeyCode.Z
        uiState.emoteKey = Enum.KeyCode.LeftAlt
        uiState.hlKey = nil
        uiState.panelX = nil
        uiState.panelY = nil
        frame.Position = UDim2.new(0, 12, 0.5, -math.floor(uiState.panelH / 2))
        if uiState.refreshKeybinds then
            uiState.refreshKeybinds()
        end
        if refreshRoleHighlights then
            refreshRoleHighlights()
        end
        if clearScrapHighlights then
            clearScrapHighlights()
        end
        saveBlacklist()
        notify("Reset to defaults", COLORS.accent)
    end)
            local settingsPresetButton = Instance.new("TextButton")
    settingsPresetButton.Name = "SettingsPresetButton"
    settingsPresetButton.LayoutOrder = 9
    settingsPresetButton.Size = UDim2.new(1, 0, 0, 26)
    settingsPresetButton.BackgroundColor3 = COLORS.row
    settingsPresetButton.BorderSizePixel = 0
    settingsPresetButton.AutoButtonColor = false
    settingsPresetButton.FontFace = FontKit.SemiBold
    settingsPresetButton.TextSize = 14
    settingsPresetButton.TextColor3 = COLORS.text
    settingsPresetButton.Text = "Settings preset"
    settingsPresetButton.ZIndex = 3
    settingsPresetButton.Parent = groups.config
    addCorner(settingsPresetButton, 6)
    addStroke(settingsPresetButton, 0.3)
    addHover(settingsPresetButton)
    addPressEffect(settingsPresetButton)
    onRepaint(function()
        settingsPresetButton.BackgroundColor3 = COLORS.row
        settingsPresetButton.TextColor3 = COLORS.text
    end)
    settingsPresetButton.Activated:Connect(function()
                setColorForKey("knife", Color3.fromRGB(255, 60, 60))
        setColorForKey("gun", Color3.fromRGB(255, 80, 200))
        setColorForKey("bomb", Color3.fromRGB(170, 90, 255))
        setColorForKey("bombtimer", Color3.fromRGB(170, 90, 255))
        setColorForKey("seeker", Color3.fromRGB(255, 150, 0))
        setColorForKey("yard", Color3.fromRGB(0, 230, 140))
        setColorForKey("forcefield", Color3.fromRGB(60, 150, 255))
        setColorForKey("scrap", Color3.fromRGB(255, 230, 80))
        setColorForKey("all", Color3.fromRGB(169, 169, 169))
        setColorForKey("blacklist", Color3.fromRGB(90, 230, 90))
        for _, slot in ipairs(COLOR_SLOTS) do
            if slot.swatch then
                slot.swatch.BackgroundColor3 = slot.get()
            end
        end
                uiState.highlightBlacklist = false
        if uiState.updateHlBlacklist then
            uiState.updateHlBlacklist(false)
        end
        uiState.setUiSounds(true)
        uiState.applyTheme("Mauve", true)
        if uiState.setFov then
            uiState.setFov(257)
        end
        uiState.uiKey = Enum.KeyCode.RightShift
        uiState.unlockKey = Enum.KeyCode.R
        uiState.aimKey = Enum.UserInputType.MouseButton2
        uiState.spawnKey = Enum.KeyCode.Z
        uiState.emoteKey = Enum.KeyCode.LeftAlt
        uiState.hlKey = nil
        if uiState.refreshKeybinds then
            uiState.refreshKeybinds()
        end
        uiState.panelX, uiState.panelY = 93, 415
        frame.Position = UDim2.fromOffset(93, 415)
                table.clear(blacklist)
        if refreshSavedBlacklist then
            refreshSavedBlacklist()
        end
        if refreshPlayerList then
            refreshPlayerList()
        end
                if not roleEnabled and not highlightAllEnabled then
            clearRoleHighlights()
            clearNameGuis()
        end
        if refreshRoleHighlights then
            refreshRoleHighlights()
        end
        if clearScrapHighlights then
            clearScrapHighlights()
        end
        saveBlacklist()
        notify("Settings preset applied", COLORS.accent)
    end)
    end
    createPresetsUI()
end
roleButton.Activated:Connect(function()
    if uiState.hlMasterOn == false then
        return     end
    roleEnabled = not roleEnabled
    updateRole(roleEnabled)
    notifyToggle("Danger only on", "Danger only off", roleEnabled)
    if roleEnabled or highlightAllEnabled then
        refreshRoleHighlights()
    else
        clearRoleHighlights()
        clearNameGuis()
        clearHealthGuis()
        if uiState.refreshHighlightDependents then
            uiState.refreshHighlightDependents()
        end
    end
end)
allButton.Activated:Connect(function()
    if uiState.hlMasterOn == false then
        return     end
    highlightAllEnabled = not highlightAllEnabled
    updateAll(highlightAllEnabled)
    notifyToggle("Highlight All on", "Highlight All off", highlightAllEnabled)
    if highlightAllEnabled then
        refreshRoleHighlights()
    elseif roleEnabled then
        clearHealthGuis()
        refreshRoleHighlights()
    else
        clearHealthGuis()
        clearRoleHighlights()
        clearNameGuis()
        if uiState.refreshHighlightDependents then
            uiState.refreshHighlightDependents()
        end
    end
end)
do
    local saved = { role = true, all = false }
    local function setMaster(on)
        if on == uiState.hlMasterOn then
            return
        end
        uiState.hlMasterOn = on
        uiState.hlMasterUpdate(on)
        if on then
            roleEnabled = saved.role
            highlightAllEnabled = saved.all
                        if not roleEnabled and not highlightAllEnabled then
                roleEnabled = true
            end
            updateRole(roleEnabled)
            updateAll(highlightAllEnabled)
            uiState.hlRepaintPills()
            refreshRoleHighlights()
        else
            saved.role = roleEnabled
            saved.all = highlightAllEnabled
            roleEnabled = false
            highlightAllEnabled = false
            updateRole(false)
            updateAll(false)
            uiState.hlRepaintPills()
            clearRoleHighlights()
            clearNameGuis()
            clearHealthGuis()
            if uiState.refreshHighlightDependents then
                uiState.refreshHighlightDependents()
            end
        end
    end
    function uiState.hlToggleMaster()
        setMaster(not uiState.hlMasterOn)
        notifyToggle("Highlights enabled", "Highlights disabled", uiState.hlMasterOn)
    end
    uiState.hlMasterButton.Activated:Connect(uiState.hlToggleMaster)
        function uiState.hlMasterSync()
        if roleEnabled or highlightAllEnabled then
            uiState.hlMasterOn = true
            uiState.hlMasterUpdate(true)
            uiState.hlRepaintPills()
        end
    end
end
;(function()
    local MIN_SCALE = 0.86     local SHOW_TIME = 0.28
    local HIDE_TIME = 0.2
    local progress = Instance.new("NumberValue")     progress.Value = frame.Visible and 1 or 0
    local shown = frame.Visible
    uiState.uiHidden = not shown
    local shownPosition = frame.Position
        local panelScale = Instance.new("UIScale")
    panelScale.Parent = frame
    local shadowScales = {}
    for _, child in ipairs(gui:GetChildren()) do
        if child.Name:match("^Shadow%d+$") then
            local shadowScale = Instance.new("UIScale")
            shadowScale.Parent = child
            table.insert(shadowScales, shadowScale)
        end
    end
    local originals = {}     local currentTween = nil
    local function collect()
        table.clear(originals)
        local function add(inst, prop)
            local value = inst[prop]
            if value < 1 then
                table.insert(originals, { inst, prop, value })
            end
        end
        local function scan(inst)
            if inst:IsA("GuiObject") then
                add(inst, "BackgroundTransparency")
                if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
                    add(inst, "TextTransparency")
                elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
                    add(inst, "ImageTransparency")
                end
            elseif inst:IsA("UIStroke") then
                add(inst, "Transparency")
            end
        end
        for _, descendant in ipairs(frame:GetDescendants()) do
            scan(descendant)
        end
                for _, child in ipairs(gui:GetChildren()) do
            if child.Name:match("^Shadow%d+$") then
                scan(child)
            end
        end
    end
    local function apply(value, skipFade)
        local scale = MIN_SCALE + (1 - MIN_SCALE) * value
        local base = uiState.baseScale or 1
        panelScale.Scale = scale * base
        for _, shadowScale in ipairs(shadowScales) do
            shadowScale.Scale = scale * base
        end
                        frame.Position = UDim2.new(
            shownPosition.X.Scale,
            shownPosition.X.Offset + frame.Size.X.Offset * base * (1 - scale) / 2,
            shownPosition.Y.Scale,
            shownPosition.Y.Offset + frame.Size.Y.Offset * base * (1 - scale) / 2
        )
        local fade = 1 - math.clamp(value, 0, 1)
        if skipFade then
            return
        end
        for _, entry in ipairs(originals) do
            local inst, prop, original = entry[1], entry[2], entry[3]
            pcall(function()
                inst[prop] = original + (1 - original) * fade
            end)
        end
    end
    progress.Changed:Connect(apply)
    -- MOBILE: skaluje panel, zeby miescil sie na malym ekranie (telefon)
    uiState.baseScale = 1
    uiState.uiSize = uiState.uiSize or 1 -- 1 = pelny rozmiar (najostrzejszy tekst); ustawiane suwakiem "UI scale"
    local function updateBaseScale()
        local cam = workspace.CurrentCamera
        if not cam then
            return
        end
        local vp = cam.ViewportSize
        local w, h = frame.Size.X.Offset, frame.Size.Y.Offset
        if w <= 0 or h <= 0 then
            return
        end
        local fit = math.min((vp.X - 16) / w, (vp.Y - 16) / h)
        local base = math.clamp(math.min(fit, uiState.uiSize or 1), 0.4, 1.25)
        if progress.Value >= 0.999 then
            shownPosition = frame.Position
        end
        uiState.baseScale = base
        shownPosition = UDim2.fromOffset(
            math.clamp(shownPosition.X.Offset, 0, math.max(0, vp.X - w * base)),
            math.clamp(shownPosition.Y.Offset, 0, math.max(0, vp.Y - h * base))
        )
        -- Przy w pelni widocznym panelu nie nadpisujemy przezroczystosci "oryginalami":
        -- zmiana rozmiaru (np. zwijanie sidebaru) cofala fade tekstow zakladek.
        apply(progress.Value, progress.Value >= 0.999)
    end
    uiState.updateBaseScale = updateBaseScale
    updateBaseScale()
    frame:GetPropertyChangedSignal("Size"):Connect(updateBaseScale)
    do
        local function hookCamera()
            local cam = workspace.CurrentCamera
            if cam then
                cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateBaseScale)
            end
        end
        hookCamera()
        workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
            hookCamera()
            updateBaseScale()
        end)
    end
    local function setShown(state)
        if state == shown then
            return
        end
        shown = state
        uiState.uiHidden = not state
        if currentTween then
            currentTween:Cancel()
        end
        if not state then
            for _, resetHover in ipairs(uiState.titleHoverResets or {}) do
                resetHover()
            end
                        if progress.Value >= 0.999 then
                shownPosition = frame.Position
                collect()
            end
            pcall(hidePalette)
            if uiState.closeHlWindow then
                uiState.closeHlWindow()
            end
            if uiState.closeAimWindow then
                uiState.closeAimWindow()
            end
            if uiState.closeSimonWindow then
                uiState.closeSimonWindow()
            end
            if uiState.closeChangePovWindow then
                uiState.closeChangePovWindow()
            end
            if uiState.closeLeaderboardWindow then
                uiState.closeLeaderboardWindow()
            end
        else
            frame.Visible = true
            if #originals == 0 then
                collect()
            end
        end
        currentTween = TweenService:Create(
            progress,
            TweenInfo.new(
                state and SHOW_TIME or HIDE_TIME,
                state and Enum.EasingStyle.Back or Enum.EasingStyle.Quad,
                state and Enum.EasingDirection.Out or Enum.EasingDirection.In
            ),
            { Value = state and 1 or 0 }
        )
        local thisTween = currentTween
        thisTween.Completed:Connect(function(playbackState)
            if playbackState == Enum.PlaybackState.Completed and not shown then
                frame.Visible = false
                frame.Position = shownPosition
            end
        end)
        thisTween:Play()
    end
    UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if uiState.capturing then
            return
        end
        if input.KeyCode == uiState.uiKey and not gameProcessed then
            if gui.Parent then
                setShown(not shown)
            end
        end
    end)
    function uiState.toggleUi()
        if gui.Parent then
            setShown(not shown)
        end
    end
    -- MOBILE: przycisk otwierajacy / zamykajacy menu (tylko na urzadzeniach z dotykiem)
    if UserInputService.TouchEnabled then
        local SIZE = 44
        local menuButton = Instance.new("ImageButton")
        menuButton.Name = "MobileMenuButton"
        menuButton.AnchorPoint = Vector2.new(0, 0)
        menuButton.Size = UDim2.fromOffset(SIZE, SIZE)
        menuButton.Position = UDim2.fromOffset(12, 64)
        menuButton.BackgroundColor3 = COLORS.panel
        menuButton.BackgroundTransparency = 0.1
        menuButton.AutoButtonColor = false
        menuButton.BorderSizePixel = 0
        menuButton.Image = uiState.logoImage and uiState.logoImage.Image or ""
        menuButton.ScaleType = Enum.ScaleType.Fit
        menuButton.ZIndex = 60
        menuButton:SetAttribute("NoTheme", true)
        menuButton.Parent = gui
        local mbCorner = Instance.new("UICorner")
        mbCorner.CornerRadius = UDim.new(0, 12)
        mbCorner.Parent = menuButton
        local mbPad = Instance.new("UIPadding")
        mbPad.PaddingTop = UDim.new(0, 5)
        mbPad.PaddingBottom = UDim.new(0, 5)
        mbPad.PaddingLeft = UDim.new(0, 5)
        mbPad.PaddingRight = UDim.new(0, 5)
        mbPad.Parent = menuButton
        local mbStroke = Instance.new("UIStroke")
        mbStroke.Color = COLORS.border
        mbStroke.Thickness = 1
        mbStroke.Parent = menuButton
        onRepaint(function()
            menuButton.BackgroundColor3 = COLORS.panel
            mbStroke.Color = COLORS.border
        end)
        -- tap = pokaz/ukryj menu, przeciagniecie = przesun przycisk
        local pressInput, pressPos, startPos, moved = nil, nil, nil, false
        menuButton.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch
                or input.UserInputType == Enum.UserInputType.MouseButton1
            then
                pressInput = input
                pressPos = input.Position
                startPos = menuButton.Position
                moved = false
            end
        end)
        UserInputService.InputChanged:Connect(function(input)
            if pressInput and (input == pressInput
                or input.UserInputType == Enum.UserInputType.MouseMovement)
            then
                local delta = input.Position - pressPos
                if moved or delta.Magnitude > 8 then
                    moved = true
                    local cam = workspace.CurrentCamera
                    local vp = cam and cam.ViewportSize or Vector2.new(800, 400)
                    menuButton.Position = UDim2.fromOffset(
                        math.clamp(startPos.X.Offset + delta.X, 0, math.max(0, vp.X - SIZE)),
                        math.clamp(startPos.Y.Offset + delta.Y, 0, math.max(0, vp.Y - SIZE))
                    )
                end
            end
        end)
        UserInputService.InputEnded:Connect(function(input)
            if pressInput and input == pressInput then
                pressInput = nil
                if not moved then
                    uiState.toggleUi()
                end
            end
        end)
    end
end)()
do
    local bindRows = {}
    local function keyName(keyCode)
        if not keyCode then
            return "?"
        end
        local name = keyCode.Name
        return name:gsub("(%l)(%u)", "%1 %2")
    end
    local function refresh()
        uiState.refreshKeyBoxes()
        for field, row in pairs(bindRows) do
            row.button.Text = "[ " .. keyName(uiState[field]) .. " ]"
            row.button.TextColor3 = uiState.capturing == field
                and COLORS.accent or COLORS.muted
        end
    end
    local function addBindRow(field, title, order)
        local row = Instance.new("Frame")
        row.Name = field .. "Row"
        row.LayoutOrder = order
        row.Size = UDim2.new(1, 0, 0, 26)
        row.BackgroundColor3 = COLORS.row
        row.BorderSizePixel = 0
        row.ZIndex = 3
        row.Parent = groups.config
        addCorner(row, 6)
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(0.58, 0, 1, 0)
        label.Position = UDim2.fromOffset(8, 0)
        label.BackgroundTransparency = 1
        label.FontFace = FontKit.Medium
        label.TextSize = 13
        label.TextColor3 = COLORS.text
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Text = title
        label.ZIndex = 4
        label.Parent = row
        local button = Instance.new("TextButton")
        button.Name = "BindButton"
        button.AnchorPoint = Vector2.new(1, 0.5)
        button.Position = UDim2.new(1, -6, 0.5, 0)
        button.Size = UDim2.new(0, 82, 0, 20)
        button.BackgroundColor3 = COLORS.panel
        button.BorderSizePixel = 0
        button.AutoButtonColor = false
        button.FontFace = FontKit.SemiBold
        button.TextSize = 12
        button.TextColor3 = COLORS.muted
        button.ZIndex = 4
        button.Parent = row
        addCorner(button, 5)
        addStroke(button, 0.4)
        addHover(button)
        addPressEffect(button)
        bindRows[field] = { button = button }
        button.Activated:Connect(function()
            uiState.capturing = field
            button.Text = "[ ... ]"
            button.TextColor3 = COLORS.accent
            notify("Press a key to rebind (" .. title .. ")")
        end)
            end
    addBindRow("uiKey", "Show / Hide UI", 1)
    addBindRow("unlockKey", "Unlock Input", 2)
    function uiState.refreshKeybinds()
        refresh()
    end
    refresh()
end
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if uiState.capturing then
        return
    end
    if input.KeyCode == uiState.uiKey then
                return
    end
        if uiState.matchesBind(input, uiState.aimKey)
        and (input.UserInputType ~= Enum.UserInputType.Keyboard or not gameProcessed)
    then
        toggleLock()
        return
    end
        if input.KeyCode == uiState.unlockKey and not gameProcessed then
        clearSimonBlocks()
        notify("Unlocked Input")
    end
        if uiState.matchesBind(input, uiState.hlKey)
        and (input.UserInputType ~= Enum.UserInputType.Keyboard or not gameProcessed)
        and uiState.hlToggleMaster
    then
        uiState.hlToggleMaster()
        return
    end
        if uiState.matchesBind(input, uiState.spawnKey) and not gameProcessed then
        local on = uiState.spawnModelToggle()
        notifyToggle("Spawn Model on", "Spawn Model off", on)
    end
end)
UserInputService.InputBegan:Connect(function(input)
    if not uiState.capturing then
        return
    end
    local field = uiState.capturing
    uiState.capturing = nil
    uiState.bindCaptureAt = os.clock()
    local bind = nil
    local clear = false
    if input.KeyCode == Enum.KeyCode.Escape then
        bind = nil     elseif uiState.clearableKeys[field]
        and (input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete)
    then
        clear = true     elseif input.KeyCode ~= Enum.KeyCode.Unknown then
        bind = input.KeyCode
    elseif uiState.mouseBindFields[field]
        and (input.UserInputType == Enum.UserInputType.MouseButton2
            or input.UserInputType == Enum.UserInputType.MouseButton3)
    then
        bind = input.UserInputType     end
    if clear then
        uiState[field] = nil
        saveBlacklist()
        notify("Key cleared")
    elseif bind then
        uiState[field] = bind
        saveBlacklist()
        notify("Key rebound")
    end
    if uiState.refreshKeybinds then
        uiState.refreshKeybinds()
    end
end)
;(function()
local function sendPress(x, y, pressed)
    VirtualInputManager:SendMouseButtonEvent(x, y, 0, pressed, game, 0)
end
local function hasShootTool()
    local character = player.Character
    local pistolInHand = false
    if character then
        for _, item in ipairs(character:GetChildren()) do
            if item:IsA("Tool") then
                local name = item.Name:lower()
                if name == "knife" then
                    return true
                elseif name == "pistol" then
                    pistolInHand = true
                end
            end
        end
    end
    if pistolInHand then
        return true
    end
    local backpack = player:FindFirstChildOfClass("Backpack")
    if backpack then
        for _, item in ipairs(backpack:GetChildren()) do
            if item:IsA("Tool") and item.Name:lower() == "pistol" then
                return true
            end
        end
    end
    return false
end
local function autoClick()
    local character = player.Character
    local humanoid = lockedHumanoid
        local shouldShoot = autoClickEnabled
        and lockActive
        and targetVisibleNow
        and lockedTarget ~= nil
        and character ~= nil
        and humanoid ~= nil
        and humanoid.Health > 0
        and not hasIgnoredHealth(humanoid)
    if not shouldShoot then
        uiState.aimShootSince = nil
        return
    end
    if not hasShootTool() then
        uiState.aimShootSince = nil
        return
    end
        local targetCharacter = lockedTarget.Parent
    if not targetCharacter
        or not canSeeTarget(targetCharacter, character, lockedTarget)
    then
        uiState.aimShootSince = nil
        return
    end
    local camera = workspace.CurrentCamera
    if not camera then
        uiState.aimShootSince = nil
        return
    end
            if uiState.aimOnTarget == false then
        uiState.aimShootSince = nil
        return
    end
            if uiState.aimShootDelay > 0 then
        local now = os.clock()
        if uiState.aimShootSince == nil or uiState.aimShootTarget ~= lockedTarget then
            uiState.aimShootSince = now
            uiState.aimShootTarget = lockedTarget
        end
        if (now - uiState.aimShootSince) * 1000 < uiState.aimShootDelay then
            return
        end
    else
        uiState.aimShootSince = nil
    end
    local viewport = camera.ViewportSize
    local x, y = viewport.X / 2, viewport.Y / 2
    sendPress(x, y, true)
    sendPress(x, y, false)
end
RunService:UnbindFromRenderStep("DUELS_AutoShoot")
RunService:BindToRenderStep(
    "DUELS_AutoShoot",
    Enum.RenderPriority.Camera.Value + 11,
    autoClick
)
end)()
;(function()
local active = true
local heartsEnabled = true
local lifeGuis = {}    local connections = {}
local livesWatched = {}
local refreshHearts
local function bindLivesValue(targetPlayer)
    local value = targetPlayer:FindFirstChild("Lives")
    if not value then
        local leaderstats = targetPlayer:FindFirstChild("leaderstats")
        if leaderstats then
            value = leaderstats:FindFirstChild("Lives")
        end
    end
    if not (value and value:IsA("ValueBase")) then
        return
    end
    if livesWatched[targetPlayer] == value then
        return
    end
    livesWatched[targetPlayer] = value
    table.insert(connections, value.Changed:Connect(function()
        if active and refreshHearts then
            refreshHearts(targetPlayer)
        end
    end))
        if active and refreshHearts then
        refreshHearts(targetPlayer)
    end
end
local function watchHumanoid(targetPlayer, humanoid)
    humanoid.Died:Connect(function()
        if not active then
            return
        end
        if refreshHearts then
            refreshHearts(targetPlayer)
        end
    end)
end
local function watchPlayer(targetPlayer)
    bindLivesValue(targetPlayer)
    table.insert(connections, targetPlayer.ChildAdded:Connect(function(child)
        if child.Name == "Lives" or child.Name == "leaderstats" then
            bindLivesValue(targetPlayer)
        end
    end))
    table.insert(
        connections,
        targetPlayer:GetAttributeChangedSignal("Lives"):Connect(function()
            if active and refreshHearts then
                refreshHearts(targetPlayer)
            end
        end)
    )
    local function onCharacter(character)
        local humanoid = character:WaitForChild("Humanoid", 10)
        if humanoid and active then
            watchHumanoid(targetPlayer, humanoid)
        end
        task.spawn(function()
            character:WaitForChild("HumanoidRootPart", 10)
            if refreshHearts then
                refreshHearts(targetPlayer)
            end
        end)
    end
    table.insert(connections, targetPlayer.CharacterAdded:Connect(function(character)
        task.spawn(onCharacter, character)
    end))
    if targetPlayer.Character then
        task.spawn(onCharacter, targetPlayer.Character)
    end
end
for _, existing in ipairs(Players:GetPlayers()) do
    watchPlayer(existing)
end
table.insert(connections, Players.PlayerAdded:Connect(watchPlayer))
local function destroyLifeGui(targetPlayer)
    local data = lifeGuis[targetPlayer]
    if data then
        data.gui:Destroy()
        lifeGuis[targetPlayer] = nil
    end
    livesWatched[targetPlayer] = nil
end
local function clearLifeGuis()
    for targetPlayer in pairs(lifeGuis) do
        destroyLifeGui(targetPlayer)
    end
end
table.insert(connections, Players.PlayerRemoving:Connect(destroyLifeGui))
local function createLifeGui(targetPlayer)
    local slot = uiState.tag.slot(targetPlayer, "Lives", 3)
    local text = Instance.new("TextLabel")
    text.Name = "Text"
    text.AutomaticSize = Enum.AutomaticSize.XY
    text.Size = UDim2.fromOffset(0, 0)
    text.FontFace = FontKit.SemiBold
    text.TextSize = 12
    text.TextColor3 = Color3.fromRGB(255, 130, 130)
    text.TextStrokeColor3 = Color3.new(0, 0, 0)
    text.TextStrokeTransparency = 0.3
    text.TextXAlignment = Enum.TextXAlignment.Center
    text.Text = "Lives: 0"
    text.Parent = slot.frame
    uiState.tag.styleChip(text, 5, 0)
    local data = { gui = slot, text = text, last = nil }
    lifeGuis[targetPlayer] = data
    return data
end
refreshHearts = function(targetPlayer)
    local character = targetPlayer ~= player and targetPlayer.Character
    local humanoid = character
        and character:FindFirstChildOfClass("Humanoid")
    local head = character and (
        character:FindFirstChild("Head")
        or character:FindFirstChild("HumanoidRootPart")
    )
    local lives = uiState.readPlayerNumber(targetPlayer, "Lives")
    local count = lives and math.floor(lives) or 0
    local label = "Lives: " .. tostring(count)
    if active and heartsEnabled
        and humanoid and head
        and humanoid.Health > 0
        and nameGuis[targetPlayer] ~= nil         and not isBlacklisted(targetPlayer)
        and not hasIgnoredHealth(humanoid)
    then
        local data = lifeGuis[targetPlayer] or createLifeGui(targetPlayer)
        data.gui.Adornee = head
        if data.last ~= label then
            data.text.Text = label
            data.text.TextColor3 = uiState.livesColor(count)
            data.last = label
        end
    else
        destroyLifeGui(targetPlayer)
    end
end
local function refreshAllHearts()
    for _, targetPlayer in ipairs(Players:GetPlayers()) do
        refreshHearts(targetPlayer)
    end
end
function uiState.heartsSet(state)
    heartsEnabled = state and true or false
    if uiState.heartsUpdate then
        uiState.heartsUpdate(heartsEnabled)
    end
    if heartsEnabled then
        refreshAllHearts()
    else
        clearLifeGuis()
    end
    return heartsEnabled
end
function uiState.heartsGet()
    return heartsEnabled
end
function uiState.heartsToggle()
    return uiState.heartsSet(not heartsEnabled)
end
uiState.refreshHeartsForAll = refreshAllHearts
function uiState.heartsUnload()
    active = false
    heartsEnabled = false
    clearLifeGuis()
    for _, connection in ipairs(connections) do
        connection:Disconnect()
    end
    table.clear(connections)
    table.clear(livesWatched)
end
uiState.heartsButton.Activated:Connect(function()
    local on = uiState.heartsToggle()
    notifyToggle("Hearts on", "Hearts off", on)
end)
refreshAllHearts()
end)()
; (function()
    local linesEnabled = false
    local active = true
        local lines = {}
    local linesFolder = nil
    local localAttachment = nil
    local function getLinesFolder()
        if not linesFolder or not linesFolder.Parent then
            linesFolder = Instance.new("Folder")
            linesFolder.Name = "AtropineShowLines"
            linesFolder.Parent = workspace
        end
        return linesFolder
    end
            local function getPlayerFromAdornee(adornee)
        local current = adornee
        while current and current ~= workspace do
            if current:IsA("Model") then
                local owner = Players:GetPlayerFromCharacter(current)
                if owner then
                    return owner
                end
            end
            current = current.Parent
        end
        return nil
    end
        local function getHighlightColor(targetPlayer)
        for adornee, highlight in pairs(roleHighlights) do
            if adornee and adornee.Parent
                and getPlayerFromAdornee(adornee) == targetPlayer
            then
                return highlight.FillColor
            end
        end
        return nil
    end
                    local LINE_SAT_BOOST = 1.35
    local function vibrantColor(color)
        local r, g, b = color.R, color.G, color.B
        local avg = (r + g + b) / 3
        return Color3.new(
            math.clamp(avg + (r - avg) * LINE_SAT_BOOST, 0, 1),
            math.clamp(avg + (g - avg) * LINE_SAT_BOOST, 0, 1),
            math.clamp(avg + (b - avg) * LINE_SAT_BOOST, 0, 1)
        )
    end
    local function newAttachment(name, root)
        local att = Instance.new("Attachment")
        att.Name = name
        att.Position = Vector3.new(0, 1, 0)         att.Parent = root
        return att
    end
    local function ensureLocalAttachment(root)
        if localAttachment and localAttachment.Parent == root then
            return localAttachment
        end
        if localAttachment then
            pcall(function() localAttachment:Destroy() end)
        end
        localAttachment = newAttachment("ShowLinesOrigin", root)
        return localAttachment
    end
    local function ensureTargetAttachment(data, root)
        if data.attachment and data.attachment.Parent == root then
            return data.attachment
        end
        if data.attachment then
            pcall(function() data.attachment:Destroy() end)
        end
        data.attachment = newAttachment("ShowLinesTarget", root)
        return data.attachment
    end
    local function destroyLine(targetPlayer)
        local data = lines[targetPlayer]
        if data then
            if data.beam then
                pcall(function() data.beam:Destroy() end)
            end
            if data.attachment then
                pcall(function() data.attachment:Destroy() end)
            end
            lines[targetPlayer] = nil
        end
    end
    local function clearLines()
        for targetPlayer in pairs(lines) do
            destroyLine(targetPlayer)
        end
        if localAttachment then
            pcall(function() localAttachment:Destroy() end)
            localAttachment = nil
        end
        if linesFolder then
            pcall(function() linesFolder:Destroy() end)
            linesFolder = nil
        end
    end
    local function updateLines()
        local character = player.Character
        local myRoot = character and character:FindFirstChild("HumanoidRootPart")
        if not linesEnabled or not myRoot then
            clearLines()
            return
        end
        local origin = ensureLocalAttachment(myRoot)
                local wanted = {}
        for _, otherPlayer in ipairs(Players:GetPlayers()) do
            if otherPlayer ~= player and not isBlacklisted(otherPlayer) then
                local otherCharacter = otherPlayer.Character
                local root = otherCharacter
                    and otherCharacter:FindFirstChild("HumanoidRootPart")
                local humanoid = otherCharacter
                    and otherCharacter:FindFirstChildOfClass("Humanoid")
                local color = getHighlightColor(otherPlayer)
                if color and root and humanoid and humanoid.Health > 0
                    and not hasIgnoredHealth(humanoid)
                then
                    wanted[otherPlayer] = { color = color, root = root }
                end
            end
        end
                for targetPlayer in pairs(lines) do
            if not wanted[targetPlayer] then
                destroyLine(targetPlayer)
            end
        end
                for targetPlayer, info in pairs(wanted) do
            local data = lines[targetPlayer]
            if not data then
                local targetAtt = newAttachment("ShowLinesTarget", info.root)
                local beam = Instance.new("Beam")
                beam.Name = "ShowLine_" .. targetPlayer.Name
                beam.Attachment0 = origin
                beam.Attachment1 = targetAtt
                beam.FaceCamera = true
                beam.Width0 = 0.09
                beam.Width1 = 0.09
                beam.LightEmission = 0                 beam.LightInfluence = 0
                beam.Parent = getLinesFolder()
                data = { beam = beam, attachment = targetAtt, color = nil }
                lines[targetPlayer] = data
            else
                data.beam.Attachment0 = origin
                data.beam.Attachment1 = ensureTargetAttachment(data, info.root)
            end
                                    if data.color ~= info.color then
                data.color = info.color
                data.beam.Color = ColorSequence.new(vibrantColor(info.color))
            end
        end
    end
            local function refreshLines()
        if not active or not linesEnabled then
            return
        end
        updateLines()
    end
    uiState.refreshLinesForAll = refreshLines
            function uiState.refreshHighlightDependents()
        if uiState.healthRefreshAll then
            uiState.healthRefreshAll()
        end
        if uiState.refreshHeartsForAll then
            uiState.refreshHeartsForAll()
        end
        if uiState.refreshLinesForAll then
            uiState.refreshLinesForAll()
        end
    end
    function uiState.linesSet(state)
        linesEnabled = state and true or false
        if uiState.linesUpdate then
            uiState.linesUpdate(linesEnabled)
        end
        if linesEnabled then
            refreshLines()
        else
            clearLines()
        end
        return linesEnabled
    end
    function uiState.linesGet()
        return linesEnabled
    end
    function uiState.linesToggle()
        return uiState.linesSet(not linesEnabled)
    end
    local lineConnections = {}
    local function watchLinePlayer(targetPlayer)
        if targetPlayer == player then
            return
        end
        table.insert(lineConnections, targetPlayer.CharacterAdded:Connect(function()
            task.defer(refreshLines)
        end))
        table.insert(lineConnections, targetPlayer.CharacterRemoving:Connect(function()
            task.defer(refreshLines)
        end))
    end
    for _, otherPlayer in ipairs(Players:GetPlayers()) do
        watchLinePlayer(otherPlayer)
    end
    table.insert(lineConnections, Players.PlayerAdded:Connect(function(otherPlayer)
        watchLinePlayer(otherPlayer)
        task.defer(refreshLines)
    end))
    table.insert(lineConnections, Players.PlayerRemoving:Connect(function()
        task.defer(refreshLines)
    end))
        table.insert(lineConnections, player.CharacterAdded:Connect(function()
        task.defer(refreshLines)
    end))
    table.insert(lineConnections, player.CharacterRemoving:Connect(function()
        task.defer(refreshLines)
    end))
    function uiState.linesUnload()
        active = false
        linesEnabled = false
        clearLines()
        for _, connection in ipairs(lineConnections) do
            connection:Disconnect()
        end
        table.clear(lineConnections)
    end
    uiState.linesButton.Activated:Connect(function()
        local on = uiState.linesToggle()
        notifyToggle("3D Lines on", "3D Lines off", on)
    end)
end)()
; (function()
    local inFinishZone = false
    local simonWasOnBeforeZone = false     local rootConn = nil
    local tracking = false                 local active = true
    local connections = {}
                local function wantTracking()
        return active and (minesEnabled or inFinishZone)
    end
    local function getFinishPart()
        local arena = workspace:FindFirstChild("MinefieldArena")
        if not arena then
            return nil
        end
        local part = arena:FindFirstChild("FinishFloor")
        if part and (part:IsA("BasePart") or part:IsA("Model")) then
            return part
        end
        return nil
    end
    local function isInFinishZone(position)
        local part = getFinishPart()
        if not part or not position then
            return false
        end
        local cf, size
        if part:IsA("BasePart") then
            cf, size = part.CFrame, part.Size
        else
            local ok, bboxCf, bboxSize = pcall(function()
                return part:GetBoundingBox()
            end)
            if not ok or not bboxCf then
                return false
            end
            cf, size = bboxCf, bboxSize
        end
                        local localPos = cf:Inverse() * position
        return math.abs(localPos.X) <= size.X / 2
            and math.abs(localPos.Z) <= size.Z / 2
    end
        local syncTracking
            local function checkZone(forceOutside)
        if not active or not wantTracking() then
            return
        end
        local character = player.Character
        local root = character
            and character:FindFirstChild("HumanoidRootPart")
        local inside = forceOutside and false
            or isInFinishZone(root and root.Position)
        if inside == inFinishZone then
            return
        end
        inFinishZone = inside
        if inside then
                        simonWasOnBeforeZone = simonEnabled
            if simonEnabled then
                simonEnabled = false
                updateSimon(false)
                clearSimonBlocks()
                clearSeatBarrier()
                uiState.lastSimonText = nil
            end
            if minesEnabled then
                minesEnabled = false
                updateMines(false)
                clearMineZones()
            end
            notify("Finish reached: Auto Simon + Mine field ESP off",
                Color3.fromRGB(255, 180, 80))
        else
                                    if simonWasOnBeforeZone and not simonEnabled then
                simonEnabled = true
                updateSimon(true)
                if uiState.simonRefresh then
                    uiState.simonRefresh()
                end
                notify("Auto Simon back on", Color3.fromRGB(80, 220, 120))
            end
            simonWasOnBeforeZone = false
        end
                syncTracking()
    end
    local function detachRoot()
        if rootConn then
            rootConn:Disconnect()
            rootConn = nil
        end
    end
            syncTracking = function()
        if not active then
            return
        end
        local want = wantTracking()
        if want == tracking then
            return
        end
        tracking = want
        if not want then
            detachRoot()
            return
        end
        local character = player.Character
        if not character then
            return
        end
        task.spawn(function()
            local root = character:WaitForChild("HumanoidRootPart", 10)
            if not root or not active or not tracking then
                return
            end
            detachRoot()
            rootConn = root:GetPropertyChangedSignal("Position"):Connect(checkZone)
            checkZone()         end)
    end
        uiState.finishZoneSync = syncTracking
    table.insert(connections, player.CharacterAdded:Connect(function()
        inFinishZone = false
        simonWasOnBeforeZone = false
        tracking = false         syncTracking()
    end))
    table.insert(connections, player.CharacterRemoving:Connect(function()
                checkZone(true)
        tracking = false
        syncTracking()
        detachRoot()
    end))
        table.insert(connections, workspace.DescendantAdded:Connect(function(inst)
        if inst.Name == "FinishFloor" or inst.Name == "MinefieldArena" then
            task.defer(checkZone)
        end
    end))
        syncTracking()
    function uiState.finishZoneUnload()
        active = false
        tracking = false
        detachRoot()
        for _, connection in ipairs(connections) do
            connection:Disconnect()
        end
        table.clear(connections)
    end
end)()
;(function()
    local function sameColor(a, b)
        return math.abs(a.R - b.R) < 0.004
            and math.abs(a.G - b.G) < 0.004
            and math.abs(a.B - b.B) < 0.004
    end
    -- idempotentne: rzedy juz splaszczone maja BackgroundTransparency = 1 i sa pomijane
    function uiState.flattenGroupRows()
    for _, content in ipairs(gui:GetDescendants()) do
        if content.Name == "GroupContent" and content:IsA("Frame") then
            for _, child in ipairs(content:GetChildren()) do
                if child:IsA("GuiObject")
                    and child.BackgroundTransparency < 1
                    and sameColor(child.BackgroundColor3, COLORS.row)
                then
                    child.BackgroundTransparency = 1
                    child:SetAttribute("Flat", true)
                    local hasList = false
                    for _, extra in ipairs(child:GetChildren()) do
                        if extra:IsA("UIGradient") or extra:IsA("UIStroke") then
                            extra:Destroy()
                        elseif extra:IsA("UIListLayout") then
                            hasList = true                         end
                    end
                                                                                                    if not hasList then
                        local tint = Instance.new("Frame")
                        tint.Name = "RowTint"
                        tint.Size = UDim2.fromScale(1, 1)
                        tint.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
                        tint.BackgroundTransparency = 0
                        tint.BorderSizePixel = 0
                        tint.Active = false
                        tint.ZIndex = child.ZIndex
                        tint:SetAttribute("NoTheme", true)
                        tint.Parent = child
                        local tintCorner = Instance.new("UICorner")
                        tintCorner.CornerRadius = UDim.new(0, math.floor(6 * uiState.cornerScale + 0.5))
                        tintCorner.Parent = tint
                        local tintFade = Instance.new("UIGradient")
                        tintFade.Rotation = 90
                        tintFade.Transparency = NumberSequence.new({
                            NumberSequenceKeypoint.new(0, 0.82),
                            NumberSequenceKeypoint.new(1, 0.7),
                        })
                        tintFade.Parent = tint
                    end
                end
            end
        end
    end
    end
    uiState.flattenGroupRows()
end)()
-- ====== AUTO PIT (Color Drop) ======
;(function()
    local LocalPlayer = player
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local TICK = 0.1
    local CLEAR_WEIGHT = 100 -- im wyzsze, tym bardziej woli kafel daleko od dziur (kosztem dluzszej drogi)
    local NEIGH = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
    local PALETTE = {
        { name = "RED", tile = Color3.fromRGB(190, 48, 42), ui = Color3.fromRGB(235, 72, 60) },
        { name = "BLUE", tile = Color3.fromRGB(40, 92, 200), ui = Color3.fromRGB(80, 140, 255) },
        { name = "GREEN", tile = Color3.fromRGB(48, 150, 66), ui = Color3.fromRGB(70, 205, 100) },
        { name = "YELLOW", tile = Color3.fromRGB(255, 135, 0), ui = Color3.fromRGB(255, 196, 40) },
    }

    local targetColor = nil
    local lastGoalKey = nil
    local shiftHeld = false
    local moving = false
    local alive = true
    local connections = {}

    local function setShift(v)
        if v == shiftHeld then
            return
        end
        shiftHeld = v
        pcall(function()
            VirtualInputManager:SendKeyEvent(v, Enum.KeyCode.LeftShift, false, game)
        end)
    end

    local function colorDistance(a, b)
        return (a.R - b.R) ^ 2 + (a.G - b.G) ^ 2 + (a.B - b.B) ^ 2
    end

    local function paletteOf(c)
        local best, bestD = nil, math.huge
        for _, p in ipairs(PALETTE) do
            local d = colorDistance(c, p.tile)
            if d < bestD then
                best, bestD = p, d
            end
        end
        return bestD <= 0.05 and best or nil
    end

    -- ====== wykrywanie docelowego koloru ======
    local function parseColor(v, depth)
        depth = depth or 0
        local t = typeof(v)
        if t == "string" then
            local up = v:upper()
            for _, p in ipairs(PALETTE) do
                if up:find(p.name, 1, true) then
                    return p
                end
            end
        elseif t == "Color3" then
            local p = paletteOf(v)
            if p then
                return p
            end
            for _, q in ipairs(PALETTE) do
                if colorDistance(v, q.ui) <= 0.05 then
                    return q
                end
            end
        elseif t == "table" and depth < 3 then
            for _, x in pairs(v) do
                local p = parseColor(x, depth + 1)
                if p then
                    return p
                end
            end
        end
        return nil
    end

    local function onRemote(remoteName, ...)
        local args = table.pack(...)
        local action = args[1]
        if remoteName == "ColorDropFX" and action == "reset" then
            targetColor = nil
        end
        local isFxNoise = action == "crack" or action == "shrink" or action == "drop"
            or action == "restore" or action == "reset"
        if isFxNoise or not remoteName:lower():find("color") then
            return
        end
        for i = 1, args.n do
            local p = parseColor(args[i])
            if p then
                targetColor = p
                return
            end
        end
    end

    task.spawn(function()
        local ok, folder = pcall(function()
            return ReplicatedStorage:WaitForChild("Remotes", 10):WaitForChild("Game", 10)
        end)
        if not ok or not folder or not alive then
            return
        end
        for _, remote in ipairs(folder:GetChildren()) do
            if remote:IsA("RemoteEvent") then
                table.insert(connections, remote.OnClientEvent:Connect(function(...)
                    onRemote(remote.Name, ...)
                end))
            end
        end
    end)

    local function scanAttributes()
        for _, holder in ipairs({ workspace, LocalPlayer }) do
            for k, v in pairs(holder:GetAttributes()) do
                local lk = k:lower()
                if (lk:find("color") or lk:find("target") or lk:find("call") or lk:find("safe"))
                    and k ~= "ColorDropActive" and k ~= "ColorDropCrumble" and k ~= "ColorBlindShapes"
                then
                    local p = parseColor(v)
                    if p then
                        targetColor = p
                        return
                    end
                end
            end
        end
    end

    -- ====== arena ======
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Include

    local tilesFolder, tileList, tileListAt = nil, {}, 0
    local function getTileList()
        local arena = workspace:FindFirstChild("ColorDropArena")
        local tiles = arena and arena:FindFirstChild("Tiles")
        if tiles ~= tilesFolder or os.clock() - tileListAt > 2 then
            tilesFolder, tileListAt = tiles, os.clock()
            tileList = {}
            if tiles then
                for _, t in ipairs(tiles:GetChildren()) do
                    if t:IsA("BasePart") then
                        table.insert(tileList, t)
                    end
                end
            end
        end
        return tilesFolder, tileList
    end

    local function getCrackedSet()
        local set = {}
        local fx = workspace:FindFirstChild("ColorDropLocalFX")
        if fx then
            for _, c in ipairs(fx:GetChildren()) do
                if c:IsA("SelectionBox") and c.Name == "Crack" and c.Adornee then
                    set[c.Adornee] = true
                end
            end
        end
        return set
    end

    -- ====== szukanie drogi i ruch ======
    local function walkStep(hrp, hum, list, cracked, under, center, pitchX, pitchZ)
        local origin = center.Position
        local map, idxOf = {}, {}
        for _, t in ipairs(list) do
            local gx = math.floor((t.Position.X - origin.X) / pitchX + 0.5)
            local gz = math.floor((t.Position.Z - origin.Z) / pitchZ + 0.5)
            map[gx .. "," .. gz] = t
            idxOf[t] = { gx, gz }
        end

        local startTile = under or center
        local s = idxOf[startTile]
        if not s then
            return
        end
        local startKey = s[1] .. "," .. s[2]

        local function safe(t)
            return t.Transparency < 0.99 and not cracked[t]
        end
        local function isTarget(t)
            return targetColor ~= nil and paletteOf(t.Color) == targetColor
        end

        -- odleglosc (w kaflach) od najblizszej dziury / pekajacego / zlego koloru / krawedzi mapy
        local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
        for _, ij in pairs(idxOf) do
            minX, maxX = math.min(minX, ij[1]), math.max(maxX, ij[1])
            minZ, maxZ = math.min(minZ, ij[2]), math.max(maxZ, ij[2])
        end
        local clear, cq, ch = {}, {}, 1
        for key, t in pairs(map) do
            if not (safe(t) and (not targetColor or isTarget(t))) then
                clear[key] = 0
                table.insert(cq, idxOf[t])
            end
        end
        while ch <= #cq do
            local c = cq[ch]
            ch += 1
            local d = clear[c[1] .. "," .. c[2]]
            for ddx = -1, 1 do
                for ddz = -1, 1 do
                    local nx, nz = c[1] + ddx, c[2] + ddz
                    local nk = nx .. "," .. nz
                    if map[nk] and clear[nk] == nil then
                        clear[nk] = d + 1
                        table.insert(cq, { nx, nz })
                    end
                end
            end
        end

        -- jeden BFS: najlepszy kafel celu oraz (awaryjnie) najblizszy bezpieczny
        local visited = { [startKey] = true }
        local parent, dist = {}, { [startKey] = 0 }
        local queue, head = { { s[1], s[2] } }, 1
        local bestKey, bestScore, anySafeKey
        while head <= #queue do
            local cur = queue[head]
            head += 1
            local key = cur[1] .. "," .. cur[2]
            local tile = map[key]
            if tile and safe(tile) then
                anySafeKey = anySafeKey or key
                if isTarget(tile) then
                    local edge = math.min(cur[1] - minX, maxX - cur[1], cur[2] - minZ, maxZ - cur[2]) + 1
                    local score = math.min(clear[key] or 99, edge) * CLEAR_WEIGHT - dist[key]
                    if key == lastGoalKey then
                        score += 1.5 -- histereza, zeby nie skakal miedzy celami
                    end
                    if not bestScore or score > bestScore then
                        bestScore, bestKey = score, key
                    end
                end
            end
            for _, n in ipairs(NEIGH) do
                local nx, nz = cur[1] + n[1], cur[2] + n[2]
                local nk = nx .. "," .. nz
                local nt = map[nk]
                if nt and not visited[nk] and safe(nt) then
                    visited[nk] = true
                    parent[nk] = key
                    dist[nk] = dist[key] + 1
                    table.insert(queue, { nx, nz })
                end
            end
        end

        local startBad = not safe(startTile)
        if bestKey then
            lastGoalKey = bestKey
        end
        local goalKey = bestKey or (startBad and anySafeKey) or nil
        if not goalKey then
            setShift(false)
            return
        end

        -- juz stoimy na celu i nie peka: stan na srodku kafla
        if goalKey == startKey and not startBad then
            setShift(false)
            local tp = startTile.Position
            local off = Vector3.new(tp.X - hrp.Position.X, 0, tp.Z - hrp.Position.Z).Magnitude
            if off > 0.6 then
                moving = true
                hum:MoveTo(Vector3.new(tp.X, hrp.Position.Y, tp.Z))
            else
                hum:MoveTo(hrp.Position)
                moving = false
            end
            return
        end

        local step = goalKey
        while parent[step] and parent[step] ~= startKey do
            step = parent[step]
        end
        local dest = map[step].Position
        setShift(true)
        moving = true
        hum:MoveTo(Vector3.new(dest.X, hrp.Position.Y, dest.Z))
    end

    local function stopMoving()
        setShift(false)
        if not moving then
            return
        end
        moving = false
        local character = LocalPlayer.Character
        local hum = character and character:FindFirstChildOfClass("Humanoid")
        local hrp = character and character:FindFirstChild("HumanoidRootPart")
        if hum and hrp then
            hum:MoveTo(hrp.Position)
        end
    end

    local function tick()
        scanAttributes()
        if workspace:GetAttribute("ColorDropActive") ~= true
            or LocalPlayer:GetAttribute("IsEliminated") == true
        then
            setShift(false)
            moving = false
            return
        end

        local character = LocalPlayer.Character
        local hrp = character and character:FindFirstChild("HumanoidRootPart")
        local hum = character and character:FindFirstChildOfClass("Humanoid")
        local folder, list = getTileList()
        if not (hrp and hum and folder) then
            setShift(false)
            return
        end

        rayParams.FilterDescendantsInstances = { folder }
        local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -12, 0), rayParams)
        local under = hit and hit.Instance or nil

        local center, centerDist = nil, math.huge
        for _, t in ipairs(list) do
            local dx, dz = t.Position.X - hrp.Position.X, t.Position.Z - hrp.Position.Z
            local d = math.sqrt(dx * dx + dz * dz)
            if d < centerDist then
                center, centerDist = t, d
            end
        end
        if not center then
            setShift(false)
            return
        end

        -- rozstaw kafelkow (z odstepami)
        local pitchX, pitchZ = math.huge, math.huge
        local cp = center.Position
        for _, t in ipairs(list) do
            if t ~= center then
                local dx, dz = math.abs(t.Position.X - cp.X), math.abs(t.Position.Z - cp.Z)
                if dz < 0.5 and dx > 0.1 and dx < pitchX then
                    pitchX = dx
                end
                if dx < 0.5 and dz > 0.1 and dz < pitchZ then
                    pitchZ = dz
                end
            end
        end
        if pitchX == math.huge then
            pitchX = math.max(center.Size.X, 0.1)
        end
        if pitchZ == math.huge then
            pitchZ = math.max(center.Size.Z, 0.1)
        end

        walkStep(hrp, hum, list, getCrackedSet(), under, center, pitchX, pitchZ)
    end

    -- ====== UI ======
    local button, update = createToggle(
        "Auto Pit", 1, uiState.autoPitOn == true, uiState.gameGroups.thePit,
        "Color Drop: walks to the safest tile of the called color and sprints there."
    )

    function uiState.autoPitSet(state)
        uiState.autoPitOn = state and true or false
        update(uiState.autoPitOn)
        if not uiState.autoPitOn then
            stopMoving()
        end
        return uiState.autoPitOn
    end

    function uiState.autoPitUnload()
        alive = false
        uiState.autoPitOn = false
        stopMoving()
        for _, connection in ipairs(connections) do
            connection:Disconnect()
        end
        table.clear(connections)
    end

    button.Activated:Connect(function()
        local on = uiState.autoPitSet(not uiState.autoPitOn)
        saveBlacklist()
        notifyToggle("Auto Pit on", "Auto Pit off", on)
    end)

    task.spawn(function()
        while alive do
            task.wait(TICK)
            if alive and uiState.autoPitOn then
                local ok, err = pcall(tick)
                if not ok then
                    setShift(false)
                    warn("[Auto Pit] " .. tostring(err))
                end
            end
        end
    end)

    if uiState.flattenGroupRows then
        uiState.flattenGroupRows()
    end
    uiState.autoPitSet(uiState.autoPitOn)
end)()
do
    local ProximityPromptService = game:GetService("ProximityPromptService")
    local TARGET_TEXT = "pick up"
    local RETRIGGER_DELAY = 0.25
    local shown = {}
    local lastFired = setmetatable({}, { __mode = "k" })
    local shownConn, hiddenConn, loopConn = nil, nil, nil

    local function matches(prompt)
        local text = prompt.ActionText
        if type(text) ~= "string" then
            return false
        end
        return text:lower():match("^%s*(.-)%s*$") == TARGET_TEXT
    end
    local function trigger(prompt)
        if fireproximityprompt then
            fireproximityprompt(prompt)
        else
            prompt:InputHoldBegin()
            task.wait(prompt.HoldDuration)
            prompt:InputHoldEnd()
        end
    end
    local function step()
        local now = os.clock()
        for prompt in pairs(shown) do
            if not prompt.Parent then
                shown[prompt] = nil
            elseif prompt.Enabled and matches(prompt)
                and now - (lastFired[prompt] or 0) >= RETRIGGER_DELAY then
                lastFired[prompt] = now
                task.spawn(pcall, trigger, prompt)
            end
        end
    end
    function uiState.autoPromptSet(state)
        state = state and true or false
        uiState.autoPrompt = state
        if state and not loopConn then
            shownConn = ProximityPromptService.PromptShown:Connect(function(prompt)
                shown[prompt] = true
            end)
            hiddenConn = ProximityPromptService.PromptHidden:Connect(function(prompt)
                shown[prompt] = nil
            end)
            loopConn = RunService.Heartbeat:Connect(step)
        elseif not state and loopConn then
            uiState.autoPromptUnload()
        end
        if uiState.autoPromptUpdate then
            uiState.autoPromptUpdate(state)
        end
        return state
    end
    function uiState.autoPromptUnload()
        if shownConn then shownConn:Disconnect() shownConn = nil end
        if hiddenConn then hiddenConn:Disconnect() hiddenConn = nil end
        if loopConn then loopConn:Disconnect() loopConn = nil end
        shown = {}
    end
    uiState.autoPromptButton.Activated:Connect(function()
        local on = uiState.autoPromptSet(not uiState.autoPrompt)
        saveBlacklist()
        notifyToggle("Auto Pick Ups on", "Auto Pick Ups off", on)
    end)
    uiState.autoPromptSet(uiState.autoPrompt)
end

do
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local COOLDOWN = 0.7
    local wheel = nil
    local inputConn = nil
    local charConn = nil
    local lastAt = -10
    local token = 0
    -- Custom Emote Wheel UI (zamiennik wheela z gry; w razie bledu spada do oryginalnego)
    local EmoteWheelUI = (function()
        -- EmoteWheelUI v2: custom replacement for ReplicatedStorage.EmoteWheel.Wheel
        -- API identical to the game's module: IsOpen(), Show(callback), Hide()
        -- callback(id): id = emoteId, "" = stop, nil = closed without choosing
        --
        -- Usage: local wheel = EmoteWheelUI.new({ colors = function() return COLORS end })
        --   colors: returns a table with panel / row / rowHover / accent / text / muted (script theme)

        local Players = game:GetService("Players")
        local UserInputService = game:GetService("UserInputService")
        local ContextActionService = game:GetService("ContextActionService")
        local RunService = game:GetService("RunService")
        local TweenService = game:GetService("TweenService")
        local ReplicatedStorage = game:GetService("ReplicatedStorage")
        local HttpService = game:GetService("HttpService")

        local M = {}

        local PER_PAGE = 8
        local FAV_SLOTS = 3
        local FAV_FILE = "atropine_emote_favorites.json"
        local DANGER = Color3.fromRGB(235, 90, 105)

        local TI = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        local TI_OPEN = TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
        local TI_CLOSE = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

        local NUM_KEYS = {
            [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4,
            [Enum.KeyCode.Five] = 5, [Enum.KeyCode.Six] = 6, [Enum.KeyCode.Seven] = 7, [Enum.KeyCode.Eight] = 8,
            [Enum.KeyCode.KeypadOne] = 1, [Enum.KeyCode.KeypadTwo] = 2, [Enum.KeyCode.KeypadThree] = 3,
            [Enum.KeyCode.KeypadFour] = 4, [Enum.KeyCode.KeypadFive] = 5, [Enum.KeyCode.KeypadSix] = 6,
            [Enum.KeyCode.KeypadSeven] = 7, [Enum.KeyCode.KeypadEight] = 8,
        }

        local function tween(obj, props, info)
            TweenService:Create(obj, info or TI, props):Play()
        end

        local function make(class, props, children)
            local obj = Instance.new(class)
            local parent = nil
            for k, v in pairs(props) do
                if k == "Parent" then
                    parent = v
                else
                    obj[k] = v
                end
            end
            for _, child in ipairs(children or {}) do
                child.Parent = obj
            end
            if parent then
                obj.Parent = parent
            end
            return obj
        end

        local function round(parent, radius)
            return make("UICorner", { CornerRadius = radius or UDim.new(1, 0), Parent = parent })
        end

        local function usingPad()
            if UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
                return true
            end
            return UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled
        end

        function M.new(opts)
            opts = opts or {}

            local LocalPlayer = Players.LocalPlayer
            local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
            local wheelFolder = ReplicatedStorage:FindFirstChild("EmoteWheel")
            local Rig = wheelFolder and wheelFolder:FindFirstChild("Rig")
            local Config = require(ReplicatedStorage:WaitForChild("CustomizationConfig"))
            local GetState = ReplicatedStorage:WaitForChild("Customization"):WaitForChild("GetState")

            local self = {}

            -- gui refs
            local gui, backdrop, root, scaleObj, disc, hub
            local viewport, worldModel, nameLabel, subLabel
            local pagerLabel, prevBtn, nextBtn, hintLabel
            local favPanel, favTitle
            local favButtons = {}
            local themed = {} -- { inst, prop, key }

            -- state
            local emotes, byId = {}, {}
            local builtAt = -1000
            local page, pages = 1, 1
            local slots = {}
            local hovered = nil
            local favHover = nil
            local isOpen, busy = false, false
            local callback = nil
            local renderConn, wheelConn = nil, nil
            local padVec = nil
            local hintToken = 0

            -- preview
            local previewToken = 0
            local previewRig, previewCam, previewTrack, previewId = nil, nil, nil, nil

            ---------------------------------------------------------------- theme
            local function theme()
                local c = nil
                if opts.colors then
                    local ok, r = pcall(opts.colors)
                    if ok and type(r) == "table" then
                        c = r
                    end
                end
                c = c or {}
                return {
                    panel = c.panel or Color3.fromRGB(18, 16, 26),
                    row = c.row or Color3.fromRGB(30, 27, 42),
                    rowHover = c.rowHover or Color3.fromRGB(43, 38, 60),
                    accent = c.accent or Color3.fromRGB(160, 110, 255),
                    text = c.text or Color3.fromRGB(241, 237, 251),
                    muted = c.muted or Color3.fromRGB(144, 135, 172),
                }
            end

            local function reg(inst, prop, key)
                table.insert(themed, { inst, prop, key })
                local t = theme()
                inst[prop] = t[key]
            end

            local function applyTheme()
                local t = theme()
                for _, e in ipairs(themed) do
                    if e[1] and e[1].Parent then
                        e[1][e[2]] = t[e[3]]
                    end
                end
            end

            ---------------------------------------------------------------- favorites (saved to a file)
            local favs = {} -- [1..3] = emoteId

            local function loadFavs()
                if type(isfile) ~= "function" or type(readfile) ~= "function" then
                    return
                end
                pcall(function()
                    if isfile(FAV_FILE) then
                        local data = HttpService:JSONDecode(readfile(FAV_FILE))
                        if type(data) == "table" then
                            for k, v in pairs(data) do
                                local i = tonumber(k)
                                if i and i >= 1 and i <= FAV_SLOTS then
                                    favs[i] = v
                                end
                            end
                        end
                    end
                end)
            end

            local function saveFavs()
                if type(writefile) ~= "function" then
                    return
                end
                pcall(function()
                    local data = {}
                    for i = 1, FAV_SLOTS do
                        if favs[i] ~= nil then
                            data[tostring(i)] = favs[i]
                        end
                    end
                    writefile(FAV_FILE, HttpService:JSONEncode(data))
                end)
            end

            local function favIndexOf(id)
                for i = 1, FAV_SLOTS do
                    if favs[i] ~= nil and favs[i] == id then
                        return i
                    end
                end
                return nil
            end

            loadFavs()

            ---------------------------------------------------------------- data
            local function loadEmotes()
                local owned, wheelCfg = {}, nil
                pcall(function()
                    local state = GetState:InvokeServer()
                    if type(state) == "table" then
                        if type(state.owned) == "table" then
                            owned = state.owned
                        end
                        if type(state.wheel) == "table" then
                            wheelCfg = state.wheel
                        end
                    end
                end)

                local available = {}
                byId = {}
                for _, e in ipairs(Config.Emotes or {}) do
                    local free = (e.price or 0) <= 0 and not e.vipOnly and not e.personal
                    if free or owned[e.id] == true then
                        table.insert(available, e)
                        byId[e.id] = e
                    end
                end

                local list = {}
                if wheelCfg and #wheelCfg > 0 then
                    for _, id in ipairs(wheelCfg) do
                        if byId[id] and #list < 100 then
                            table.insert(list, byId[id])
                        end
                    end
                end
                if #list == 0 then
                    list = available
                end

                emotes = list
                builtAt = os.clock()
                pages = math.max(1, math.ceil(#emotes / PER_PAGE))
                page = math.clamp(page, 1, pages)
            end

            ---------------------------------------------------------------- preview
            local function clearPreview()
                previewToken += 1
                if previewTrack then
                    pcall(function() previewTrack:Stop(0) end)
                    previewTrack = nil
                end
                if previewRig then
                    previewRig:Destroy()
                    previewRig = nil
                end
                if previewCam then
                    previewCam:Destroy()
                    previewCam = nil
                end
                previewId = nil
                if viewport then
                    viewport.Visible = false
                    viewport.CurrentCamera = nil
                end
            end

            local function setPreview(emote)
                if not emote then
                    clearPreview()
                    return
                end
                if previewId == emote.id then
                    return
                end
                clearPreview()
                previewId = emote.id

                local animId = emote.data and emote.data.animId
                if not (Rig and worldModel and type(animId) == "string" and animId ~= "") then
                    return
                end

                local token = previewToken
                task.delay(0.06, function()
                    if token ~= previewToken or not isOpen then
                        return
                    end
                    local rig = Rig:Clone()
                    rig.Parent = worldModel

                    local cam = Instance.new("Camera")
                    cam.Parent = worldModel
                    local pivot = rig:GetPivot()
                    local camPos = (pivot * CFrame.new(0, 0, -100)).Position
                    cam.CFrame = CFrame.new(camPos, pivot.Position)
                    cam.FieldOfView = 4
                    viewport.CurrentCamera = cam

                    previewRig, previewCam = rig, cam

                    local hum = rig:FindFirstChildOfClass("Humanoid")
                    local animator = hum and hum:FindFirstChildOfClass("Animator")
                    if animator then
                        local anim = Instance.new("Animation")
                        anim.AnimationId = animId
                        local ok, track = pcall(function()
                            return animator:LoadAnimation(anim)
                        end)
                        if ok and track then
                            track.Looped = true
                            track:Play()
                            previewTrack = track
                            track.Stopped:Connect(function()
                                if token ~= previewToken or not isOpen then
                                    return
                                end
                                task.wait(0.4)
                                if token == previewToken and isOpen then
                                    pcall(function() track:Play() end)
                                end
                            end)
                        end
                    end
                    viewport.Visible = true
                end)
            end

            ---------------------------------------------------------------- hub / hover
            local function resetHub()
                local t = theme()
                nameLabel.Text = #emotes == 0 and "No emotes" or "EMOTES"
                nameLabel.Position = UDim2.fromScale(0.5, 0.45)
                subLabel.Position = UDim2.fromScale(0.5, 0.6)
                subLabel.Text = #emotes == 0 and "" or "hover an emote"
                tween(hub, { BackgroundColor3 = t.panel })
            end

            local function showInHub(emote, sub)
                local t = theme()
                nameLabel.Text = tostring(emote.name or emote.id)
                nameLabel.Position = UDim2.fromScale(0.5, 0.74)
                subLabel.Position = UDim2.fromScale(0.5, 0.91)
                subLabel.Text = sub
                tween(hub, { BackgroundColor3 = t.accent:Lerp(t.panel, 0.82) })
                setPreview(emote)
            end

            local function refreshFavUI()
                local t = theme()
                for i = 1, FAV_SLOTS do
                    local b = favButtons[i]
                    local emote = favs[i] ~= nil and byId[favs[i]] or nil
                    b.emote = emote
                    if emote then
                        b.label.Text = tostring(emote.name or emote.id)
                        b.label.TextColor3 = t.text
                    else
                        b.label.Text = "Empty"
                        b.label.TextColor3 = t.muted
                    end
                end
                for _, s in ipairs(slots) do
                    s.star.Visible = favIndexOf(s.emote.id) ~= nil
                end
            end

            local function setHover(i)
                if hovered == i then
                    return
                end
                local t = theme()

                local old = slots[hovered]
                if old then
                    tween(old.frame, {
                        Size = UDim2.fromScale(old.scale, old.scale),
                        BackgroundColor3 = t.row,
                    })
                end

                hovered = i
                local new = slots[i]
                if new then
                    tween(new.frame, {
                        Size = UDim2.fromScale(new.scale * 1.12, new.scale * 1.12),
                        BackgroundColor3 = t.accent:Lerp(t.row, 0.45),
                    })
                    local isFav = favIndexOf(new.emote.id) ~= nil
                    showInHub(new.emote, ("%d / %d   %s"):format(i, #slots, isFav and "★ favorite" or ""))
                elseif favHover then
                    showInHub(favHover, "★ favorite")
                else
                    resetHub()
                    setPreview(nil)
                end
            end

            local function clearSlots()
                for _, s in ipairs(slots) do
                    s.frame:Destroy()
                end
                slots = {}
                hovered = nil
            end

            local function updateHint()
                if usingPad() then
                    hintLabel.Text = "RIGHT STICK pick    A play    B close    LB/RB pages"
                else
                    hintLabel.Text = "1–8 pick  ·  ←/→ or scroll: pages  ·  right-click: favorite"
                end
            end

            local function flashHint(text)
                hintToken += 1
                local token = hintToken
                hintLabel.Text = text
                task.delay(2.2, function()
                    if token == hintToken and hintLabel and hintLabel.Parent then
                        updateHint()
                    end
                end)
            end

            local function updatePager()
                pagerLabel.Text = ("%d / %d"):format(page, pages)
                local multi = pages > 1
                prevBtn.Visible = multi
                nextBtn.Visible = multi
                pagerLabel.Visible = multi
                updateHint()
            end

            local function buildPage(animate)
                clearSlots()
                clearPreview()
                local t = theme()

                local first = (page - 1) * PER_PAGE + 1
                local last = math.min(page * PER_PAGE, #emotes)
                local n = math.max(last - first + 1, 0)
                local cs = math.clamp(1.5 / math.max(n, 6), 0.12, 0.19)

                for i = 1, n do
                    local e = emotes[first + i - 1]
                    local deg = 360 / n * (i - 1)
                    local rad = math.rad(deg)
                    local pos = UDim2.fromScale(0.5 + math.sin(rad) * 0.37, 0.5 - math.cos(rad) * 0.37)
                    local startScale = animate and cs * 0.8 or cs

                    local frame = make("Frame", {
                        Name = tostring(e.id),
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = pos,
                        Size = UDim2.fromScale(startScale, startScale),
                        BackgroundColor3 = t.row,
                        BorderSizePixel = 0,
                        ZIndex = 3,
                        Parent = root,
                    })
                    round(frame)

                    make("TextLabel", {
                        BackgroundTransparency = 1,
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromScale(0.5, 0.17),
                        Size = UDim2.fromScale(0.3, 0.17),
                        Font = Enum.Font.GothamBold,
                        TextScaled = true,
                        TextColor3 = t.muted,
                        Text = tostring(i),
                        ZIndex = 4,
                        Parent = frame,
                    })

                    make("TextLabel", {
                        BackgroundTransparency = 1,
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromScale(0.5, 0.52),
                        Size = UDim2.fromScale(0.74, 0.36),
                        Font = Enum.Font.GothamMedium,
                        TextScaled = true,
                        TextWrapped = true,
                        TextColor3 = t.text,
                        Text = tostring(e.name or e.id),
                        ZIndex = 4,
                        Parent = frame,
                    }, {
                        make("UITextSizeConstraint", { MaxTextSize = 14, MinTextSize = 7 }),
                    })

                    local star = make("TextLabel", {
                        BackgroundTransparency = 1,
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromScale(0.5, 0.82),
                        Size = UDim2.fromScale(0.3, 0.17),
                        Font = Enum.Font.GothamBold,
                        TextScaled = true,
                        TextColor3 = t.accent,
                        Text = "★",
                        Visible = favIndexOf(e.id) ~= nil,
                        ZIndex = 4,
                        Parent = frame,
                    })

                    if animate then
                        tween(frame, { Size = UDim2.fromScale(cs, cs) })
                    end

                    slots[i] = { frame = frame, star = star, scale = cs, emote = e, deg = deg }
                end

                resetHub()
                updatePager()
            end

            ---------------------------------------------------------------- close / pages / pick
            local function unbind()
                pcall(function() ContextActionService:UnbindAction("AtropineWheelKeys") end)
                pcall(function() ContextActionService:UnbindAction("AtropineWheelStick") end)
            end

            local function close(result)
                if not isOpen then
                    return
                end
                isOpen = false
                unbind()
                if renderConn then
                    renderConn:Disconnect()
                    renderConn = nil
                end
                if wheelConn then
                    wheelConn:Disconnect()
                    wheelConn = nil
                end
                clearPreview()
                hovered = nil
                favHover = nil
                padVec = nil
                LocalPlayer:SetAttribute("EmoteWheelOpen", nil)

                if gui then
                    tween(scaleObj, { Scale = 0.94 }, TI_CLOSE)
                    task.delay(0.13, function()
                        if not isOpen and gui then
                            gui.Enabled = false
                        end
                    end)
                end

                local f = callback
                callback = nil
                if f then
                    task.spawn(f, result)
                end
            end

            local function toggleFavorite(emote)
                local idx = favIndexOf(emote.id)
                if idx then
                    favs[idx] = nil
                    flashHint("Removed from favorites")
                else
                    local free = nil
                    for i = 1, FAV_SLOTS do
                        if favs[i] == nil or byId[favs[i]] == nil then
                            free = i
                            break
                        end
                    end
                    if not free then
                        flashHint("Favorites full – right-click a favorite to remove it")
                        return
                    end
                    favs[free] = emote.id
                    flashHint("Added to favorites (slot " .. free .. ")")
                end
                saveFavs()
                refreshFavUI()
                -- refresh hub text for the hovered emote
                local cur = slots[hovered]
                if cur then
                    local isFav = favIndexOf(cur.emote.id) ~= nil
                    subLabel.Text = ("%d / %d   %s"):format(hovered, #slots, isFav and "★ favorite" or "")
                end
            end

            local function sectorFromVector(dx, dy)
                local n = #slots
                if n == 0 then
                    return nil
                end
                local ang = math.deg(math.atan2(dx, dy)) % 360
                local step = 360 / n
                return (math.floor((ang + step / 2) / step) % n) + 1
            end

            local function update()
                if not (isOpen and root) then
                    return
                end
                local idx = nil
                if UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
                    if padVec then
                        idx = sectorFromVector(padVec.X, padVec.Y)
                    end
                elseif not favHover then
                    local m = UserInputService:GetMouseLocation()
                    local size = root.AbsoluteSize
                    local c = root.AbsolutePosition + size / 2
                    local dx, dy = m.X - c.X, -(m.Y - c.Y)
                    local dist = math.sqrt(dx * dx + dy * dy)
                    if dist > size.X * 0.19 and dist < size.X * 0.52 then
                        idx = sectorFromVector(dx, dy)
                    end
                end
                setHover(idx)
            end

            local function changePage(d)
                if not isOpen or pages < 2 then
                    return
                end
                page = (page - 1 + d) % pages + 1
                buildPage(true)
                update()
            end

            local function onKeys(_, state, input)
                if state ~= Enum.UserInputState.Begin then
                    return Enum.ContextActionResult.Sink
                end
                local kc = input.KeyCode
                if kc == Enum.KeyCode.Left or kc == Enum.KeyCode.ButtonL1 then
                    changePage(-1)
                elseif kc == Enum.KeyCode.Right or kc == Enum.KeyCode.ButtonR1 then
                    changePage(1)
                elseif kc == Enum.KeyCode.ButtonA then
                    local s = slots[hovered]
                    if s then
                        close(s.emote.id)
                    end
                elseif kc == Enum.KeyCode.ButtonB then
                    close(nil)
                else
                    local n = NUM_KEYS[kc]
                    if n and slots[n] then
                        close(slots[n].emote.id)
                    end
                end
                return Enum.ContextActionResult.Sink
            end

            local function onStick(_, _, input)
                local p = input.Position
                if math.sqrt(p.X * p.X + p.Y * p.Y) < 0.35 then
                    padVec = nil
                else
                    padVec = Vector2.new(p.X, p.Y)
                end
                return Enum.ContextActionResult.Sink
            end

            ---------------------------------------------------------------- build gui
            local function pill(parent, text, width, order, danger)
                local btn = make("TextButton", {
                    AutoButtonColor = false,
                    Size = UDim2.fromOffset(width, 26),
                    BorderSizePixel = 0,
                    Font = Enum.Font.GothamBold,
                    TextSize = 13,
                    Text = text,
                    LayoutOrder = order,
                    ZIndex = 5,
                })
                round(btn)
                reg(btn, "BackgroundColor3", "row")
                if danger then
                    btn.TextColor3 = DANGER
                else
                    reg(btn, "TextColor3", "text")
                end
                btn.MouseEnter:Connect(function()
                    tween(btn, { BackgroundColor3 = theme().rowHover })
                end)
                btn.MouseLeave:Connect(function()
                    tween(btn, { BackgroundColor3 = theme().row })
                end)
                btn.Parent = parent
                return btn
            end

            local function resize()
                local cam = workspace.CurrentCamera
                local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
                local s = math.clamp(math.min(vp.X, vp.Y) * 0.66, 300, 560)
                root.Size = UDim2.fromOffset(s, s)
            end

            local function buildFavPanel()
                favPanel = make("Frame", {
                    Name = "Favorites",
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(0, -10, 0.5, 0),
                    Size = UDim2.fromOffset(132, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 0.25,
                    BorderSizePixel = 0,
                    Active = true,
                    ZIndex = 4,
                    Parent = root,
                }, {
                    make("UIListLayout", {
                        SortOrder = Enum.SortOrder.LayoutOrder,
                        Padding = UDim.new(0, 5),
                    }),
                    make("UIPadding", {
                        PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
                        PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
                    }),
                })
                round(favPanel, UDim.new(0, 12))
                reg(favPanel, "BackgroundColor3", "panel")

                favTitle = make("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 16),
                    Font = Enum.Font.GothamBold,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Text = "★  Favorite emotes",
                    LayoutOrder = 0,
                    ZIndex = 5,
                    Parent = favPanel,
                })
                reg(favTitle, "TextColor3", "accent")

                for i = 1, FAV_SLOTS do
                    local b = make("TextButton", {
                        AutoButtonColor = false,
                        Size = UDim2.new(1, 0, 0, 32),
                        BorderSizePixel = 0,
                        Text = "",
                        LayoutOrder = i,
                        ZIndex = 5,
                        Parent = favPanel,
                    })
                    round(b, UDim.new(0, 8))
                    reg(b, "BackgroundColor3", "row")

                    local num = make("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(8, 0),
                        Size = UDim2.new(0, 12, 1, 0),
                        Font = Enum.Font.GothamBold,
                        TextSize = 11,
                        Text = tostring(i),
                        ZIndex = 6,
                        Parent = b,
                    })
                    reg(num, "TextColor3", "muted")

                    local label = make("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(24, 0),
                        Size = UDim2.new(1, -30, 1, 0),
                        Font = Enum.Font.GothamMedium,
                        TextSize = 12,
                        TextWrapped = true,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        Text = "Empty",
                        ZIndex = 6,
                        Parent = b,
                    })

                    local entry = { button = b, label = label, emote = nil }
                    favButtons[i] = entry

                    b.MouseEnter:Connect(function()
                        tween(b, { BackgroundColor3 = theme().rowHover })
                        if entry.emote then
                            favHover = entry.emote
                            setHover(nil)
                            showInHub(entry.emote, "★ favorite " .. i)
                        end
                    end)
                    b.MouseLeave:Connect(function()
                        tween(b, { BackgroundColor3 = theme().row })
                        if favHover == entry.emote then
                            favHover = nil
                            if not slots[hovered] then
                                resetHub()
                                setPreview(nil)
                            end
                        end
                    end)
                    b.Activated:Connect(function()
                        if entry.emote then
                            close(entry.emote.id)
                        end
                    end)
                    b.MouseButton2Click:Connect(function()
                        if favs[i] ~= nil then
                            favs[i] = nil
                            saveFavs()
                            if favHover == entry.emote then
                                favHover = nil
                                resetHub()
                                setPreview(nil)
                            end
                            refreshFavUI()
                            flashHint("Slot " .. i .. " cleared")
                        end
                    end)
                end

                local note = make("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 24),
                    Font = Enum.Font.Gotham,
                    TextSize = 10,
                    TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextYAlignment = Enum.TextYAlignment.Top,
                    Text = "Right-click an emote on the wheel to add it. Right-click a slot to clear.",
                    LayoutOrder = 10,
                    ZIndex = 5,
                    Parent = favPanel,
                })
                reg(note, "TextColor3", "muted")
            end

            local function ensureGui()
                if gui and gui.Parent then
                    return
                end
                themed = {}
                favButtons = {}

                gui = make("ScreenGui", {
                    Name = "AtropineEmoteWheel",
                    ResetOnSpawn = false,
                    IgnoreGuiInset = true,
                    DisplayOrder = 50,
                    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
                    Enabled = false,
                    Parent = PlayerGui,
                })

                -- invisible click catcher (no screen dimming)
                backdrop = make("TextButton", {
                    Name = "ClickCatcher",
                    Text = "",
                    AutoButtonColor = false,
                    Size = UDim2.fromScale(1, 1),
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    ZIndex = 1,
                    Parent = gui,
                })
                backdrop.Activated:Connect(function()
                    local s = slots[hovered]
                    if s then
                        close(s.emote.id)
                    else
                        close(nil)
                    end
                end)
                backdrop.MouseButton2Click:Connect(function()
                    local s = slots[hovered]
                    if s then
                        toggleFavorite(s.emote)
                    end
                end)

                root = make("Frame", {
                    Name = "Root",
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.new(0.5, 0, 0.5, -18),
                    Size = UDim2.fromOffset(440, 440),
                    BackgroundTransparency = 1,
                    ZIndex = 2,
                    Parent = gui,
                })
                scaleObj = make("UIScale", { Parent = root })

                disc = make("Frame", {
                    Name = "Disc",
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(0.5, 0.5),
                    Size = UDim2.fromScale(0.74, 0.74),
                    BackgroundTransparency = 0.35,
                    BorderSizePixel = 0,
                    ZIndex = 1,
                    Parent = root,
                })
                round(disc)
                reg(disc, "BackgroundColor3", "panel")

                hub = make("Frame", {
                    Name = "Hub",
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(0.5, 0.5),
                    Size = UDim2.fromScale(0.34, 0.34),
                    BackgroundTransparency = 0.03,
                    BorderSizePixel = 0,
                    ZIndex = 2,
                    Parent = root,
                })
                round(hub)
                reg(hub, "BackgroundColor3", "panel")

                viewport = make("ViewportFrame", {
                    Size = UDim2.fromScale(1, 1),
                    BackgroundTransparency = 1,
                    Ambient = Color3.fromRGB(190, 190, 200),
                    LightColor = Color3.fromRGB(255, 255, 255),
                    Visible = false,
                    ZIndex = 3,
                    Parent = hub,
                })
                round(viewport)
                worldModel = make("WorldModel", { Parent = viewport })

                nameLabel = make("TextLabel", {
                    BackgroundTransparency = 1,
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(0.5, 0.45),
                    Size = UDim2.fromScale(0.82, 0.2),
                    Font = Enum.Font.GothamBold,
                    TextScaled = true,
                    TextStrokeColor3 = Color3.new(0, 0, 0),
                    TextStrokeTransparency = 0.6,
                    Text = "EMOTES",
                    ZIndex = 6,
                    Parent = hub,
                }, {
                    make("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 9 }),
                })
                reg(nameLabel, "TextColor3", "text")

                subLabel = make("TextLabel", {
                    BackgroundTransparency = 1,
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(0.5, 0.6),
                    Size = UDim2.fromScale(0.7, 0.1),
                    Font = Enum.Font.Gotham,
                    TextScaled = true,
                    TextStrokeColor3 = Color3.new(0, 0, 0),
                    TextStrokeTransparency = 0.7,
                    Text = "",
                    ZIndex = 6,
                    Parent = hub,
                }, {
                    make("UITextSizeConstraint", { MaxTextSize = 12, MinTextSize = 7 }),
                })
                reg(subLabel, "TextColor3", "muted")

                buildFavPanel()

                -- bottom bar: pages + stop
                local bar = make("Frame", {
                    Name = "Bar",
                    AnchorPoint = Vector2.new(0.5, 0),
                    Position = UDim2.new(0.5, 0, 1, 2),
                    Size = UDim2.fromOffset(220, 26),
                    BackgroundTransparency = 1,
                    Active = true,
                    ZIndex = 4,
                    Parent = root,
                }, {
                    make("UIListLayout", {
                        FillDirection = Enum.FillDirection.Horizontal,
                        HorizontalAlignment = Enum.HorizontalAlignment.Center,
                        VerticalAlignment = Enum.VerticalAlignment.Center,
                        SortOrder = Enum.SortOrder.LayoutOrder,
                        Padding = UDim.new(0, 6),
                    }),
                })

                prevBtn = pill(bar, "‹", 28, 1)
                pagerLabel = make("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromOffset(46, 26),
                    Font = Enum.Font.GothamMedium,
                    TextSize = 12,
                    Text = "1 / 1",
                    LayoutOrder = 2,
                    ZIndex = 5,
                    Parent = bar,
                })
                reg(pagerLabel, "TextColor3", "muted")
                nextBtn = pill(bar, "›", 28, 3)
                local stopBtn = pill(bar, "STOP", 56, 4, true)

                prevBtn.Activated:Connect(function() changePage(-1) end)
                nextBtn.Activated:Connect(function() changePage(1) end)
                stopBtn.Activated:Connect(function() close("") end)

                hintLabel = make("TextLabel", {
                    BackgroundTransparency = 1,
                    AnchorPoint = Vector2.new(0.5, 0),
                    Position = UDim2.new(0.5, 0, 1, 32),
                    Size = UDim2.fromOffset(520, 16),
                    Font = Enum.Font.Gotham,
                    TextSize = 12,
                    Text = "",
                    ZIndex = 4,
                    Parent = root,
                })
                reg(hintLabel, "TextColor3", "muted")
            end

            ---------------------------------------------------------------- API
            function self.IsOpen()
                return isOpen
            end

            function self.Show(cb)
                if isOpen or busy then
                    return
                end
                busy = true
                local ok, err = pcall(function()
                    ensureGui()
                    if os.clock() - builtAt > 30 then
                        loadEmotes()
                    end
                end)
                busy = false
                if not ok then
                    warn("[EmoteWheelUI] " .. tostring(err))
                    return
                end
                if isOpen then
                    return
                end

                callback = cb
                isOpen = true
                padVec = nil
                hovered = nil
                favHover = nil
                LocalPlayer:SetAttribute("EmoteWheelOpen", true)

                applyTheme()
                resize()
                buildPage(false)
                refreshFavUI()

                scaleObj.Scale = 0.9
                gui.Enabled = true
                tween(scaleObj, { Scale = 1 }, TI_OPEN)

                local keyList = {
                    Enum.KeyCode.Left, Enum.KeyCode.Right,
                    Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1,
                }
                for kc in pairs(NUM_KEYS) do
                    table.insert(keyList, kc)
                end
                pcall(function()
                    ContextActionService:BindActionAtPriority(
                        "AtropineWheelKeys", onKeys, false,
                        Enum.ContextActionPriority.High.Value, table.unpack(keyList)
                    )
                    ContextActionService:BindActionAtPriority(
                        "AtropineWheelStick", onStick, false,
                        Enum.ContextActionPriority.High.Value, Enum.KeyCode.Thumbstick2
                    )
                end)

                wheelConn = UserInputService.InputChanged:Connect(function(input)
                    if input.UserInputType == Enum.UserInputType.MouseWheel then
                        changePage(input.Position.Z > 0 and -1 or 1)
                    end
                end)
                renderConn = RunService.RenderStepped:Connect(update)
            end

            function self.Hide()
                close(nil)
            end

            function self.Destroy()
                close(nil)
                if gui then
                    gui:Destroy()
                    gui = nil
                end
            end

            return self
        end

        return M

    end)()
    local function loadWheel()
        if wheel then
            return wheel
        end
        if not uiState.emoteWheelClassic then
            local okNew, custom = pcall(function()
                return EmoteWheelUI.new({ colors = function() return COLORS end })
            end)
            if okNew and custom then
                wheel = custom
                return wheel
            end
            warn("[Atropine] custom emote wheel failed, using game wheel: " .. tostring(custom))
        end
        local folder = ReplicatedStorage:FindFirstChild("EmoteWheel")
        local module = folder and folder:FindFirstChild("Wheel")
        if not module then
            return nil
        end
        local ok, result = pcall(require, module)
        if ok and type(result) == "table" then
            wheel = result
        end
        return wheel
    end
    local remoteCache = {}
    local setIdentity = setthreadidentity or set_thread_identity or setidentity
        or setthreadcontext or (syn and syn.set_thread_identity)
    local function elevate()
        if setIdentity then
            pcall(setIdentity, 8)
        end
    end
    local function getRemote(name)
        local cached = remoteCache[name]
        if cached and cached.Parent then
            return cached
        end
        local folder = ReplicatedStorage:FindFirstChild("Customization")
        local remote = folder and folder:FindFirstChild(name)
        if not remote then
            remote = ReplicatedStorage:FindFirstChild(name, true)
        end
        remoteCache[name] = remote
        return remote
    end
    local function duelBlocked()
        return workspace:GetAttribute("ObbyDuelActive") == true
            and workspace:GetAttribute("ObbyDuelDone") ~= true
            and player:GetAttribute("Duelist") == true
    end
    local function stopEmote()
        token += 1
        local stop = getRemote("StopEmote")
        if stop then
            stop:FireServer()
        end
    end
    local function playEmote(emoteId)
        local play = getRemote("PlayEmote")
        if not play then
            pcall(uiState.notify, "Free Emote Wheel: PlayEmote remote not found", Color3.fromRGB(255, 90, 90))
            return
        end
        if player:GetAttribute("Emoting") == true then
            local stop = getRemote("StopEmote")
            if stop then
                stop:FireServer()
            end
        end
        token += 1
        local myToken = token
        local delay = math.max(0, COOLDOWN - (os.clock() - lastAt))
        task.delay(delay, function()
            if token ~= myToken or not uiState.emoteWheel then
                return
            end
            lastAt = os.clock()
            play:FireServer(emoteId)
        end)
    end
    local function onEmoteChosen(emoteId)
        elevate()
        if emoteId == nil then
            return
        elseif emoteId == "" then
            stopEmote()
        else
            playEmote(emoteId)
        end
    end
    local function onInput(input, gameProcessed)
        if uiState.capturing or os.clock() - (uiState.bindCaptureAt or -10) < 0.2 then
            return
        end
        if not uiState.matchesBind(input, uiState.emoteKey) then
            return
        end
        if input.UserInputType == Enum.UserInputType.Keyboard and gameProcessed then
            return
        end
        local w = loadWheel()
        if not w then
            pcall(uiState.notify, "Free Emote Wheel: game wheel module not found", Color3.fromRGB(255, 90, 90))
            return
        end
        if w.IsOpen() then
            w.Hide()
            return
        end
        if duelBlocked() or player:GetAttribute("IsEliminated") then
            return
        end
        w.Show(onEmoteChosen)
    end
    local function onCharacter()
        token += 1
        if wheel and wheel.IsOpen() then
            wheel.Hide()
        end
    end
    function uiState.emoteWheelSet(state)
        state = state and true or false
        uiState.emoteWheel = state
        if state then
            if not inputConn then
                inputConn = UserInputService.InputBegan:Connect(onInput)
            end
            if not charConn then
                charConn = player.CharacterAdded:Connect(onCharacter)
            end
        else
            if inputConn then
                inputConn:Disconnect()
                inputConn = nil
            end
            if charConn then
                charConn:Disconnect()
                charConn = nil
            end
            token += 1
        end
        if uiState.emoteWheelUpdate then
            local ok = pcall(uiState.emoteWheelUpdate, state)
            if not ok then
                pcall(uiState.emoteWheelUpdate, state, true)
            end
        end
        if not state and wheel then
            task.defer(function()
                pcall(function()
                    if wheel.IsOpen() then
                        wheel.Hide()
                    end
                end)
            end)
        end
        return state
    end
    function uiState.emoteWheelUnload()
        uiState.emoteWheelSet(false)
    end
    uiState.emoteWheelButton.Activated:Connect(function()
        local on = uiState.emoteWheelSet(not uiState.emoteWheel)
        saveBlacklist()
        notifyToggle("Free Emote Wheel on", "Free Emote Wheel off", on)
    end)
    uiState.emoteWheelSet(uiState.emoteWheel == true)
end


-- Yard: danger highlight taggera (Workspace.YardTaggerGlow.Adornee) + blokada Auto Simon gdy ja jestem taggerem
do
    local YARD_END_TEXT = "this concludes the yard."
    local YARD_AVOID_TEXT = "simon says avoid the taggers."
    local conns = {}
    uiState.yardActive = false
    uiState.yardSimonBlock = false
    local function adorneeToCharacter(adornee)
        local cur = adornee
        while cur and cur ~= workspace do
            if Players:GetPlayerFromCharacter(cur) then
                return cur
            end
            cur = cur.Parent
        end
        local plr = Players:FindFirstChild(adornee.Name)
        return plr and plr:IsA("Player") and plr.Character or nil
    end
    -- wszystkie Workspace.YardTaggerGlow (moze byc kilka) -> { [character] = true }
    function uiState.yardTaggers()
        local result = {}
        pcall(function()
            for _, child in ipairs(workspace:GetChildren()) do
                if child.Name:lower():find("^yardtaggerglow") then
                    local adornee = child.Adornee
                    local character = adornee and adorneeToCharacter(adornee)
                    if character then
                        result[character] = true
                    end
                end
            end
        end)
        return result
    end
    local startYardLoop -- zdefiniowane nizej (potrzebuje onYardEnd)
    local function onCatch()
        uiState.yardActive = true
        startYardLoop()
        task.delay(0.2, function()
            if not uiState.yardActive then
                return
            end
            local taggers = uiState.yardTaggers()
            if player.Character and taggers[player.Character] and not uiState.yardSimonBlock then
                uiState.yardSimonBlock = true
                pcall(notify, "Yard tagger: Auto Simon paused until the yard ends", Color3.fromRGB(255, 190, 60))
            end
            if gui.Parent and refreshRoleHighlights then
                refreshRoleHighlights()
            end
        end)
    end
    local function onYardEnd()
        local wasBlocked = uiState.yardSimonBlock
        uiState.yardActive = false
        uiState.yardSimonBlock = false
        if wasBlocked then
            pcall(notify, "Yard ended: Auto Simon resumed", Color3.fromRGB(80, 220, 120))
        end
        if gui.Parent and refreshRoleHighlights then
            refreshRoleHighlights()
        end
    end
    -- Sprawdzane przy kazdej komendzie Simona: blokada trwa tylko, gdy YardTaggerGlow
    -- faktycznie wskazuje na moja postac (niezaleznie od tego, czy yard sie "skonczyl").
    function uiState.yardBlockCheck()
        if not uiState.yardSimonBlock then
            return false
        end
        local taggers = uiState.yardTaggers()
        if player.Character and taggers[player.Character] then
            return true
        end
        onYardEnd()
        return false
    end
    -- Petla yarda: startuje razem z eventem YardFX "catch" i konczy sie, gdy moj
    -- YardTaggerGlow zniknie (blokada zdejmowana). Poza yardem nic sie nie kreci.
    local loopRunning = false
    startYardLoop = function()
        if loopRunning then
            return
        end
        loopRunning = true
        task.spawn(function()
            local startedAt = os.clock()
            local mySeen = false
            local missingSince = nil
            while loopRunning and gui.Parent do
                task.wait(0.25)
                local taggers = uiState.yardTaggers()
                local mine = player.Character and taggers[player.Character]
                if mine then
                    mySeen = true
                    missingSince = nil
                elseif mySeen then
                    -- glow byl na mnie i zniknal -> koniec yarda
                    missingSince = missingSince or os.clock()
                    if os.clock() - missingSince >= 0.3 then
                        onYardEnd()
                        break
                    end
                elseif os.clock() - startedAt >= 1.5 then
                    -- nie jestem taggerem -> petla niepotrzebna
                    break
                end
                -- yard zakonczony z zewnatrz (tekst Wardena) -> petla tez konczy prace
                if mySeen and not uiState.yardSimonBlock and os.clock() - startedAt > 0.5 then
                    break
                end
            end
            loopRunning = false
        end)
    end
    task.spawn(function()
        local ok, fx = pcall(function()
            return game:GetService("ReplicatedStorage")
                :WaitForChild("Remotes", 10)
                :WaitForChild("Game", 10)
                :WaitForChild("YardFX", 10)
        end)
        if ok and fx then
            table.insert(conns, fx.OnClientEvent:Connect(function(kind)
                if kind == "catch" then
                    onCatch()
                end
            end))
        end
    end)
    task.spawn(function()
        local ok, remote = pcall(function()
            return game:GetService("ReplicatedStorage")
                :WaitForChild("Remotes", 10)
                :WaitForChild("Simon", 10)
                :WaitForChild("WardenAnnounce", 10)
        end)
        if ok and remote then
            table.insert(conns, remote.OnClientEvent:Connect(function(arg1, arg2, arg3)
                -- tekst komunikatu: argument 3, a gdy go nie ma - argument 1
                local raw = type(arg3) == "string" and arg3
                    or (type(arg1) == "string" and arg1 or nil)
                if arg2 == false or not raw then
                    return
                end
                local text = raw:lower():match("^%s*(.-)%s*$")
                if text == YARD_END_TEXT then
                    onYardEnd()
                elseif text == YARD_AVOID_TEXT then
                    -- jedno odswiezenie danger highlightu YardTaggerGlow
                    task.delay(0.2, function()
                        if gui.Parent and refreshRoleHighlights then
                            refreshRoleHighlights()
                        end
                    end)
                end
            end))
        end
    end)
    function uiState.yardUnload()
        loopRunning = false
        for _, c in ipairs(conns) do
            c:Disconnect()
        end
        conns = {}
        uiState.yardActive = false
        uiState.yardSimonBlock = false
    end
end

-- Maze: komunikat "this concludes the maze." wylacza Maze ESP
do
    local MAZE_END_TEXT = "this concludes the maze"
    local mazeConn = nil
    task.spawn(function()
        local ok, remote = pcall(function()
            return game:GetService("ReplicatedStorage")
                :WaitForChild("Remotes", 10)
                :WaitForChild("Simon", 10)
                :WaitForChild("WardenAnnounce", 10)
        end)
        if ok and remote then
            mazeConn = remote.OnClientEvent:Connect(function(arg1, arg2, arg3)
                local raw = type(arg3) == "string" and arg3
                    or (type(arg1) == "string" and arg1 or nil)
                if arg2 == false or not raw then
                    return
                end
                local text = raw:lower():match("^%s*(.-)%s*$")
                if text:find(MAZE_END_TEXT, 1, true) and uiState.mazeMapOn
                    and uiState.mazeMapSet
                then
                    uiState.mazeMapSet(false)
                    pcall(notify, "Maze ended: Maze ESP off", Color3.fromRGB(255, 190, 60))
                end
            end)
        end
    end)
    function uiState.mazeEndUnload()
        if mazeConn then
            mazeConn:Disconnect()
            mazeConn = nil
        end
    end
end

-- Warden Announce: tekst na ekranie (argument 3), gdy argument 2 == true
do
    if uiState.wardenText == nil then
        uiState.wardenText = wardenTextEnabled
    end

    local label = Instance.new("TextLabel")
    label.Name = "WardenAnnounceText"
    label.AnchorPoint = Vector2.new(0.5, 0.5)
    label.Position = UDim2.fromScale(0.5, 0.26)
    label.Size = UDim2.fromOffset(0, 0)
    label.AutomaticSize = Enum.AutomaticSize.XY
    label.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    label.BackgroundTransparency = 0.45
    label.BorderSizePixel = 0
    label.FontFace = FontKit.Bold
    label.TextSize = 54
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    label.TextStrokeTransparency = 0.4
    label.TextWrapped = true
    label.Text = ""
    label.Visible = false
    label.ZIndex = 50
    label.Parent = gui
    local labelPad = Instance.new("UIPadding")
    labelPad.PaddingTop = UDim.new(0, 10)
    labelPad.PaddingBottom = UDim.new(0, 10)
    labelPad.PaddingLeft = UDim.new(0, 22)
    labelPad.PaddingRight = UDim.new(0, 22)
    labelPad.Parent = label
    local labelCorner = Instance.new("UICorner")
    labelCorner.CornerRadius = UDim.new(0, 10)
    labelCorner.Parent = label
    local labelLimit = Instance.new("UISizeConstraint")
    labelLimit.MaxSize = Vector2.new(1000, 400)
    labelLimit.Parent = label

    local button, update = createToggle(
        "Simon Text", 24, uiState.wardenText, uiState.combatGroups.main,
        "Shows the Warden announcement text on screen, just above the center."
    )

    local DISPLAY_TIME = 6
    local token = 0
    local conn = nil
    local waiting = false

    local function show(text)
        token = token + 1
        local mine = token
        label.Text = string.upper(text)
        label.Visible = true
        task.delay(DISPLAY_TIME, function()
            if token == mine then
                label.Visible = false
            end
        end)
    end

    local function onAnnounce(arg1, arg2, arg3)
        if not uiState.wardenText then
            return
        end
        if arg2 == true and type(arg3) == "string" and arg3:match("%S") then
            show(arg3)
        end
    end

    local function connect()
        if conn or waiting then
            return
        end
        waiting = true
        task.spawn(function()
            local ok, remote = pcall(function()
                return game:GetService("ReplicatedStorage")
                    :WaitForChild("Remotes", 10)
                    :WaitForChild("Simon", 10)
                    :WaitForChild("WardenAnnounce", 10)
            end)
            waiting = false
            if ok and remote and not conn and uiState.wardenText then
                conn = remote.OnClientEvent:Connect(onAnnounce)
            elseif not ok or not remote then
            end
        end)
    end

    local function disconnect()
        if conn then
            conn:Disconnect()
            conn = nil
        end
        token = token + 1
        label.Visible = false
    end

    function uiState.wardenTextSet(state)
        state = state and true or false
        uiState.wardenText = state
        if state then
            connect()
        else
            disconnect()
        end
        update(state)
        return state
    end

    -- "Fake Announcement": powiadomienie TYLKO gdy arg2 == false (niezalezne od toggla Warden Text)
    local fakeConn = nil
    task.spawn(function()
        local ok, remote = pcall(function()
            return game:GetService("ReplicatedStorage")
                :WaitForChild("Remotes", 10)
                :WaitForChild("Simon", 10)
                :WaitForChild("WardenAnnounce", 10)
        end)
        if ok and remote then
            fakeConn = remote.OnClientEvent:Connect(function(arg1, arg2, arg3)
                if simonEnabled and arg2 == false then
                    notify("Fake Announcement", Color3.fromRGB(255, 85, 85))
                end
            end)
        end
    end)

    function uiState.wardenTextUnload()
        disconnect()
        if fakeConn then
            fakeConn:Disconnect()
            fakeConn = nil
        end
        label:Destroy()
    end

    button.Activated:Connect(function()
        local on = uiState.wardenTextSet(not uiState.wardenText)
        saveBlacklist()
        notifyToggle("Simon Text on", "Simon Text off", on)
    end)
    uiState.wardenTextSet(uiState.wardenText)
end

-- Push Cooldowns: licznik 30s nad glowa gracza po uzyciu Push
-- Czas ostatniego uzycia bierzemy z atrybutu Player._LastPushAt (czas Unix, tak samo jak BombFuseEnd).
-- (korzysta ze wspolnego stosu tagow uiState.tag, wiec nie nachodzi na Name / Health / Lives / Inventory)
do
    local COOLDOWN = 30
    local REFRESH_INTERVAL = 1
    local PUSH_COLOR = Color3.fromRGB(220, 80, 80)

    local on = false
    local perPlayer = {}
    local conns = {}
    local loopToken = 0

    local function removeSlot(data)
        if data.slot then
            pcall(function()
                data.slot:Destroy()
            end)
            data.slot = nil
            data.label = nil
        end
    end

    -- _LastPushAt to czas Unix; GetServerTimeNow jest z nim zgodny.
    -- Gdyby roznica wygladala nierealnie, probujemy os.time() (jak przy Bomb Timer).
    local function remainingFor(target)
        local lastPush = target:GetAttribute("_LastPushAt")
        if type(lastPush) ~= "number" then
            return nil
        end
        local maxRemaining = COOLDOWN + 5
        local r = lastPush + COOLDOWN - workspace:GetServerTimeNow()
        if r > maxRemaining or r < -5 then
            local alt = lastPush + COOLDOWN - os.time()
            if alt <= maxRemaining and alt >= -5 then
                r = alt
            end
        end
        return r
    end

    local function render(target)
        local data = perPlayer[target]
        if not data then
            return
        end
        local remaining = remainingFor(target)
        if not remaining or remaining <= 0 then
            removeSlot(data)
            return
        end
        local character = target.Character
        local head = character and character:FindFirstChild("Head")
        if not head then
            removeSlot(data)
            return
        end
        if not data.slot or not data.slot.frame.Parent then
            data.slot = uiState.tag.slot(target, "PushCd", 0)
            local label = Instance.new("TextLabel")
            label.Name = "PushCd"
            label.AutomaticSize = Enum.AutomaticSize.XY
            label.Size = UDim2.fromOffset(0, 0)
            label.FontFace = FontKit.SemiBold
            label.TextSize = 13
            label.TextColor3 = PUSH_COLOR
            label.TextStrokeColor3 = Color3.new(0, 0, 0)
            label.TextStrokeTransparency = 0.3
            label.TextXAlignment = Enum.TextXAlignment.Center
            label.Text = ""
            label.Parent = data.slot.frame
            uiState.tag.styleChip(label, 5, 1)
            data.label = label
        end
        data.slot.Adornee = head
        data.label.Text = "PUSH: " .. math.ceil(remaining) .. "s"
    end

    local function setupPlayer(target)
        if perPlayer[target] then
            return
        end
        local data = {}
        perPlayer[target] = data
        data.charConn = target.CharacterAdded:Connect(function()
            removeSlot(data)
        end)
    end

    local function dropPlayer(target)
        local data = perPlayer[target]
        if not data then
            return
        end
        if data.charConn then
            data.charConn:Disconnect()
        end
        removeSlot(data)
        perPlayer[target] = nil
    end

    local function enable()
        if on then
            return
        end
        on = true
        for _, target in ipairs(Players:GetPlayers()) do
            setupPlayer(target)
        end
        table.insert(conns, Players.PlayerAdded:Connect(setupPlayer))
        table.insert(conns, Players.PlayerRemoving:Connect(dropPlayer))
        loopToken = loopToken + 1
        local mine = loopToken
        task.spawn(function()
            while on and loopToken == mine do
                for target in pairs(perPlayer) do
                    render(target)
                end
                task.wait(REFRESH_INTERVAL)
            end
        end)
    end

    local function disable()
        on = false
        loopToken = loopToken + 1
        for _, conn in ipairs(conns) do
            conn:Disconnect()
        end
        conns = {}
        for target in pairs(perPlayer) do
            dropPlayer(target)
        end
    end

    local button, update = createToggle(
        "Push Cooldowns", 20, uiState.pushCd or false, uiState.visualsGroups.players,
        "Shows a 30s Push cooldown timer above players who just pushed (stacks with name / health labels)."
    )
    function uiState.pushCdSet(state)
        uiState.pushCd = state and true or false
        update(uiState.pushCd)
        if uiState.pushCd then
            enable()
        else
            disable()
        end
        return uiState.pushCd
    end
    function uiState.pushCdUnload()
        uiState.pushCd = false
        disable()
    end
    button.Activated:Connect(function()
        local state = uiState.pushCdSet(not uiState.pushCd)
        saveBlacklist()
        notifyToggle("Push Cooldowns on", "Push Cooldowns off", state)
    end)
    -- toggle powstaje po glownym przejsciu stylizujacym grupy: splaszcz go tak samo jak reszte
    if uiState.flattenGroupRows then
        uiState.flattenGroupRows()
    end
    uiState.pushCdSet(uiState.pushCd)
end
;(function()
    local saved = uiState.hlShowSaved or {}
    uiState.hlShow = {}
    for key, value in pairs(saved) do
        uiState.hlShow[key] = value
    end
    local pending = false
    local function scheduleSave()
        if pending then
            return
        end
        pending = true
        task.delay(0.3, function()
            pending = false
            saveBlacklist()
        end)
    end
    local setters = {
        hearts = uiState.heartsSet,
        lines = uiState.linesSet,
        rank = uiState.rankSet,
        wins = uiState.winsSet,
        device = uiState.deviceSet,
        age = uiState.ageSet,
        cell = uiState.cellSet,
    }
    for key, setter in pairs(setters) do
        local value = saved[key]
        if value ~= nil and type(setter) == "function" then
            pcall(setter, value)
        end
    end
    if saved.inventory ~= nil then
        inventoryEnabled = saved.inventory and true or false
        updateInventory(inventoryEnabled)
        if not inventoryEnabled then
            clearAllInventories()
        end
    end
    local function track(updateName, key)
        local original = uiState[updateName]
        if type(original) ~= "function" then
            return
        end
        uiState[updateName] = function(state, ...)
            original(state, ...)
            uiState.hlShow[key] = state and true or false
            scheduleSave()
        end
    end
    track("heartsUpdate", "hearts")
    track("linesUpdate", "lines")
    track("rankUpdate", "rank")
    track("winsUpdate", "wins")
    track("deviceUpdate", "device")
    track("ageUpdate", "age")
    track("cellUpdate", "cell")
    inventoryButton.Activated:Connect(function()
        task.defer(function()
            uiState.hlShow.inventory = inventoryEnabled and true or false
            scheduleSave()
        end)
    end)
end)()
player.CharacterAdded:Connect(function()
    stopLock()
end)

-- ============================================================
-- AUTO 1v1: PlayerGui.LivesHUD.StatusRow.<Frame @ 123,43>.TextLabel
-- gdy Text zmieni sie na "2" -> uiState.run1v1()
-- ============================================================
;(function()
    local TARGET_X, TARGET_Y = 123, 43
    local TOLERANCE = 1
    local alive = true
    uiState.auto1v1Enabled = true -- ustaw na false, zeby wylaczyc auto-trigger

    local function near(a, b)
        return math.abs(a - b) <= TOLERANCE
    end

    -- w StatusRow sa 3 Frame: wybieramy ten na pozycji 123,43
    -- (sprawdzamy zarowno Position.Offset jak i AbsolutePosition)
    local function isTargetFrame(f)
        if not f:IsA("Frame") then
            return false
        end
        local pos = f.Position
        if near(pos.X.Offset, TARGET_X) and near(pos.Y.Offset, TARGET_Y) then
            return true
        end
        local abs = f.AbsolutePosition
        return near(abs.X, TARGET_X) and near(abs.Y, TARGET_Y)
    end

    local function findLivesLabel()
        local playerGui = player:FindFirstChild("PlayerGui")
        local hud = playerGui and playerGui:FindFirstChild("LivesHUD")
        local row = hud and hud:FindFirstChild("StatusRow")
        if not row then
            return nil
        end
        for _, child in ipairs(row:GetChildren()) do
            if isTargetFrame(child) then
                local label = child:FindFirstChild("TextLabel")
                if label and label:IsA("TextLabel") then
                    return label
                end
            end
        end
        return nil
    end

    local function trigger()
        if not uiState.auto1v1Enabled or not uiState.run1v1 then
            return
        end
        -- humanoidy/postacie moga sie jeszcze aktualizowac -> probujemy do ~3 s
        task.spawn(function()
            for _ = 1, 15 do
                if not alive then
                    return
                end
                if uiState.run1v1(true) then
                    return
                end
                task.wait(0.2)
            end
            notify("No 1v1 opponent found")
        end)
    end

    task.spawn(function()
        while alive do
            local label = findLivesLabel()
            if label then
                local lastText = label.Text
                local conn = label:GetPropertyChangedSignal("Text"):Connect(function()
                    local text = label.Text:gsub("^%s+", ""):gsub("%s+$", "")
                    if text == "2" and text ~= lastText then
                        trigger()
                    end
                    lastText = text
                end)
                -- HUD moze zostac odtworzony (respawn / nowa runda) -> szukamy od nowa
                while alive and label.Parent and label:IsDescendantOf(game) do
                    task.wait(0.5)
                end
                conn:Disconnect()
            else
                task.wait(0.5)
            end
        end
    end)

    local origUnload = uiState.statsUnload
    uiState.statsUnload = function(...)
        alive = false
        if origUnload then
            return origUnload(...)
        end
    end
end)()

-- ============================================================
-- BOMB TIMER: odliczanie po prawej stronie ekranu dla kazdego, kto ma
-- HotPotatoBomb (atrybut BombFuseEnd = czas Unix konca lontu).
-- Kilka bomb naraz: najblizszy koniec = duzy licznik, reszta pod spodem.
-- ============================================================
;(function()
    local SCAN_INTERVAL = 0.25
    local DANGER_TIME = 10 -- ponizej tylu sekund tekst robi sie czerwony
    local MAX_EXTRA_ROWS = 6
    local WHITE = Color3.fromRGB(255, 255, 255)
    local RED = Color3.fromRGB(255, 70, 70)
    -- stan (domyslnie true) i kolor wczytywane z configu; przelacznik w Visuals > Game
    local bombInfoButton, updateBombInfo = createToggle(
        "Bomb Timer", 8, uiState.bombTimerEnabled, uiState.visualsGroups.game,
        "Shows the countdown and owner label for every player holding a HotPotatoBomb.")

    local colorRow = Instance.new("Frame")
    colorRow.Name = "BombTimerColorRow"
    colorRow.LayoutOrder = 9
    colorRow.Size = UDim2.new(1, 0, 0, 22)
    colorRow.BackgroundColor3 = COLORS.row
    colorRow.BorderSizePixel = 0
    colorRow.ZIndex = 3
    colorRow.Parent = uiState.visualsGroups.game
    uiState.bindDependent(bombInfoButton, { colorRow })
    addCorner(colorRow, 6)
    addHover(colorRow)
    local colorLabel = Instance.new("TextLabel")
    colorLabel.Size = UDim2.new(1, -60, 1, 0)
    colorLabel.Position = UDim2.fromOffset(10, 0)
    colorLabel.BackgroundTransparency = 1
    colorLabel.FontFace = FontKit.Medium
    colorLabel.TextSize = 14
    colorLabel.TextColor3 = COLORS.text
    colorLabel.TextXAlignment = Enum.TextXAlignment.Left
    colorLabel.Text = "Bomb Timer color"
    colorLabel.ZIndex = 4
    colorLabel.Parent = colorRow
    local colorSwatch = Instance.new("TextButton")
    colorSwatch.Name = "Swatch"
    colorSwatch.AnchorPoint = Vector2.new(1, 0.5)
    colorSwatch.Position = UDim2.new(1, -6, 0.5, 0)
    colorSwatch.Size = UDim2.fromOffset(40, 20)
    colorSwatch.BackgroundColor3 = uiState.bombTimerColor
    colorSwatch.BorderSizePixel = 0
    colorSwatch.Text = ""
    colorSwatch.AutoButtonColor = false
    colorSwatch.ZIndex = 4
    colorSwatch.Parent = colorRow
    addCorner(colorSwatch, 10, true)
    local colorStroke = Instance.new("UIStroke")
    colorStroke.Color = COLORS.border
    colorStroke.Thickness = 1
    colorStroke.Parent = colorSwatch
        uiState.bombTimerSwatch = colorSwatch
    local timerSlot = {
        name = "Bomb Timer color",
        get = function() return uiState.bombTimerColor end,
        set = function(color) uiState.bombTimerColor = color end,
        swatch = colorSwatch,
    }
    local function refreshColorRow()
        local dim = not uiState.bombTimerEnabled
        colorLabel.TextTransparency = dim and 0.55 or 0
        colorSwatch.BackgroundTransparency = dim and 0.6 or 0
    end
    refreshColorRow()
    onRepaint(function()
        colorRow.BackgroundColor3 = COLORS.row
        colorLabel.TextColor3 = COLORS.text
        colorStroke.Color = COLORS.border
    end)
    colorSwatch.Activated:Connect(function()
        if paletteFrame.Visible and paletteSlot == timerSlot then
            hidePalette()
        else
            if uiState.closeRgbPicker then
                uiState.closeRgbPicker()
            end
            showPalette(timerSlot, colorSwatch)
        end
    end)
    -- te wiersze powstaja po glownym przebiegu "flatten", wiec splaszcz je teraz (ciemny panel jak reszta)
    if uiState.flattenGroupRows then
        uiState.flattenGroupRows()
    end
    bombInfoButton.Activated:Connect(function()
        uiState.bombTimerEnabled = not uiState.bombTimerEnabled
        updateBombInfo(uiState.bombTimerEnabled)
        refreshColorRow()
        saveBlacklist()
        notifyToggle("Bomb Timer on", "Bomb Timer off", uiState.bombTimerEnabled)
    end)

    local holder = Instance.new("Frame")
    holder.Name = "BombTimer"
    holder.AnchorPoint = Vector2.new(1, 0.5)
    holder.Position = UDim2.new(1, -24, 0.5, 0)
    holder.Size = UDim2.fromOffset(320, 0)
    holder.AutomaticSize = Enum.AutomaticSize.Y
    holder.BackgroundTransparency = 1
    holder.Active = false
    holder.Visible = false
    holder.ZIndex = 200
    holder.Parent = gui
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    layout.Padding = UDim.new(0, 2)
    layout.Parent = holder

    -- glowny licznik (najblizszy koniec)
    local main = Instance.new("Frame")
    main.LayoutOrder = 0
    main.Size = UDim2.new(1, 0, 0, 74)
    main.BackgroundTransparency = 1
    main.Active = false
    main.ZIndex = 200
    main.Parent = holder

    local timeLabel = Instance.new("TextLabel")
    timeLabel.Size = UDim2.new(1, 0, 0, 52)
    timeLabel.BackgroundTransparency = 1
    timeLabel.FontFace = FontKit.Bold
    timeLabel.TextSize = 46
    timeLabel.TextColor3 = WHITE
    timeLabel.TextXAlignment = Enum.TextXAlignment.Right
    timeLabel.TextStrokeTransparency = 0.35
    timeLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    timeLabel.ZIndex = 201
    timeLabel.Parent = main

    local infoLabel = Instance.new("TextLabel")
    infoLabel.Position = UDim2.fromOffset(0, 52)
    infoLabel.Size = UDim2.new(1, 0, 0, 22)
    infoLabel.BackgroundTransparency = 1
    infoLabel.FontFace = FontKit.SemiBold
    infoLabel.TextSize = 16
    infoLabel.TextXAlignment = Enum.TextXAlignment.Right
    infoLabel.TextStrokeTransparency = 0.5
    infoLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    infoLabel.ZIndex = 201
    infoLabel.Parent = main

    -- pozostale bomby (mniejsze wiersze)
    local extraRows = {}
    for i = 1, MAX_EXTRA_ROWS do
        local row = Instance.new("TextLabel")
        row.Name = "Extra" .. i
        row.LayoutOrder = i
        row.Size = UDim2.new(1, 0, 0, 26)
        row.BackgroundTransparency = 1
        row.FontFace = FontKit.Bold
        row.TextSize = 20
        row.RichText = true
        row.TextXAlignment = Enum.TextXAlignment.Right
        row.TextColor3 = WHITE
        row.TextStrokeTransparency = 0.4
        row.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        row.Visible = false
        row.ZIndex = 201
        row.Parent = holder
        extraRows[i] = row
    end

    local bombs = {} -- { tool = Tool, owner = Player }
    local lastScan = 0

    local function scanBombs()
        local found = {}
        for _, p in ipairs(Players:GetPlayers()) do
            for _, container in ipairs({ p.Character, p:FindFirstChildOfClass("Backpack") }) do
                if container then
                    for _, item in ipairs(container:GetDescendants()) do
                        if item.Name:lower() == "hotpotatobomb"
                            and item:GetAttribute("BombFuseEnd") ~= nil
                        then
                            table.insert(found, { tool = item, owner = p })
                        end
                    end
                end
            end
        end
        bombs = found
    end

    -- BombFuseEnd to czas Unix; GetServerTimeNow jest z nim zgodny.
    -- Gdyby roznica wygladala nierealnie, probujemy os.time().
    local function remainingFor(tool)
        local fuseEnd = tool:GetAttribute("BombFuseEnd")
        if type(fuseEnd) ~= "number" then
            return nil
        end
        local fuse = tool:GetAttribute("BombFuse")
        local maxRemaining = (type(fuse) == "number" and fuse or 300) + 5
        local r = fuseEnd - workspace:GetServerTimeNow()
        if r > maxRemaining or r < -5 then
            local alt = fuseEnd - os.time()
            if alt <= maxRemaining and alt >= -5 then
                r = alt
            end
        end
        return r
    end

    local function formatTime(t)
        if t >= 60 then
            return string.format("%d:%02d", math.floor(t / 60), math.floor(t % 60))
        elseif t >= DANGER_TIME then
            return string.format("%d", math.ceil(t))
        end
        return string.format("%.1f", t)
    end

    local function esc(str)
        str = str:gsub("&", "&amp;")
        str = str:gsub("<", "&lt;")
        str = str:gsub(">", "&gt;")
        return str
    end

    local function ownerName(p)
        return p == player and "YOU" or p.DisplayName
    end

    local conn = RunService.Heartbeat:Connect(function()
        if not uiState.bombTimerEnabled then
            holder.Visible = false
            return
        end
        local now = os.clock()
        if now - lastScan >= SCAN_INTERVAL then
            lastScan = now
            scanBombs()
        end

        -- jedna pozycja na gracza (najblizszy koniec), posortowane rosnaco
        local perOwner = {}
        for _, entry in ipairs(bombs) do
            if entry.tool.Parent then
                local r = remainingFor(entry.tool)
                if r and r > 0 then
                    local cur = perOwner[entry.owner]
                    if not cur or r < cur.remaining then
                        perOwner[entry.owner] = { owner = entry.owner, remaining = r }
                    end
                end
            end
        end
        local list = {}
        for _, v in pairs(perOwner) do
            table.insert(list, v)
        end
        table.sort(list, function(a, b)
            return a.remaining < b.remaining
        end)

        if #list == 0 then
            holder.Visible = false
            return
        end
        holder.Visible = true
        local bombColor = uiState.bombTimerColor

        local first = list[1]
        timeLabel.Text = formatTime(first.remaining)
        timeLabel.TextColor3 = first.remaining <= DANGER_TIME and RED or WHITE
        infoLabel.TextColor3 = bombColor
        infoLabel.Text = "Bomb: " .. ownerName(first.owner)

        local hex = bombColor:ToHex()
        for i = 1, MAX_EXTRA_ROWS do
            local row = extraRows[i]
            local item = list[i + 1]
            if item then
                row.Visible = true
                row.TextColor3 = item.remaining <= DANGER_TIME and RED or WHITE
                row.Text = '<font color="#' .. hex .. '">' .. esc(ownerName(item.owner))
                    .. "</font>  " .. formatTime(item.remaining)
            else
                row.Visible = false
            end
        end
    end)

    local origUnload = uiState.statsUnload
    uiState.statsUnload = function(...)
        conn:Disconnect()
        holder:Destroy()
        if origUnload then
            return origUnload(...)
        end
    end
end)()


--------------------------------------------------
-- CONFIG MANAGER (Settings tab: save / load / delete / export / import / load on startup)
--------------------------------------------------
-- A config is the same data the script already persists (colors, UI, keybinds,
-- blacklist) plus a snapshot of the feature toggles. Files: SJN7_Configs/<name>.cfg
-- Export string: "SJN7CFG1:" .. base64(name .. "\n" .. config text)
;(function()
    local FOLDER = "SJN7_Configs"
    local AUTOLOAD_FILE = FOLDER .. "/_autoload.txt"
    local CFG_PREFIX = "SJN7CFG1:"

    local group = uiState.createGroup("Config Manager", -1, true)

    local hasFS = type(writefile) == "function" and type(readfile) == "function"
        and type(isfile) == "function" and type(listfiles) == "function"
        and type(delfile) == "function" and type(isfolder) == "function"
        and type(makefolder) == "function"

    local function makeLabel(order, text)
        local label = Instance.new("TextLabel")
        label.LayoutOrder = order
        label.Size = UDim2.new(1, 0, 0, 22)
        label.BackgroundTransparency = 1
        label.Font = Enum.Font.BuilderSans
        label.TextSize = 12
        label.TextColor3 = COLORS.muted
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextTruncate = Enum.TextTruncate.AtEnd
        label.Text = text
        label.ZIndex = 4
        label.Parent = group
        onRepaint(function()
            label.TextColor3 = COLORS.muted
        end)
        return label
    end

    if not hasFS then
        makeLabel(1, "Needs writefile / readfile / listfiles - not available in this executor.")
        return
    end

    uiState.ensureDir(FOLDER)
    uiState.ensureDir(uiState.EXPORT_DIR)
    uiState.ensureDir(uiState.IMPORT_DIR)

    --------------------------------------------------
    -- storage
    --------------------------------------------------
    local function cleanName(text)
        local t = tostring(text or "")
        t = t:gsub("[^%w _%-%.]", "")
        t = t:match("^%s*(.-)%s*$") or ""
        return t:sub(1, 40)
    end

    local function pathFor(name)
        return FOLDER .. "/" .. name .. ".cfg"
    end

    local function fileExists(path)
        local ok, result = pcall(isfile, path)
        return ok and result == true
    end

    local function sortKey(name)
        return (name:lower():gsub("%d+", function(d)
            return string.rep("0", math.max(0, 8 - #d)) .. d
        end))
    end

    local function listConfigs()
        local names = {}
        local ok, files = pcall(listfiles, FOLDER)
        if ok and type(files) == "table" then
            for _, path in ipairs(files) do
                local name = tostring(path):match("([^/\\]+)%.cfg$")
                if name then
                    names[#names + 1] = name
                end
            end
        end
        table.sort(names, function(a, b)
            return sortKey(a) < sortKey(b)
        end)
        return names
    end

    local function readAutoload()
        if not fileExists(AUTOLOAD_FILE) then
            return nil
        end
        local ok, text = pcall(readfile, AUTOLOAD_FILE)
        if not ok or type(text) ~= "string" then
            return nil
        end
        local name = cleanName(text)
        if name ~= "" and fileExists(pathFor(name)) then
            return name
        end
        return nil
    end

    local function writeAutoload(name)
        if name then
            pcall(writefile, AUTOLOAD_FILE, name)
        elseif fileExists(AUTOLOAD_FILE) then
            pcall(delfile, AUTOLOAD_FILE)
        end
    end

    local function saveConfig(name)
        return (pcall(writefile, pathFor(name), uiState.buildConfigText(true)))
    end

    local function loadConfig(name)
        if not fileExists(pathFor(name)) then
            return false
        end
        local ok, text = pcall(readfile, pathFor(name))
        if not ok or type(text) ~= "string" or not uiState.applyConfigText then
            return false
        end
        return (pcall(uiState.applyConfigText, text))
    end

    local function deleteConfig(name)
        if fileExists(pathFor(name)) then
            pcall(delfile, pathFor(name))
        end
        if readAutoload() == nil and fileExists(AUTOLOAD_FILE) then
            writeAutoload(nil)
        end
    end

    local function exportString(name)
        if not fileExists(pathFor(name)) then
            return nil
        end
        local ok, text = pcall(readfile, pathFor(name))
        if not ok or type(text) ~= "string" then
            return nil
        end
        return CFG_PREFIX .. uiState.b64enc(name .. "\n" .. text)
    end

    -- returns the stored name, or nil when the string is not a valid config
    local function importConfigString(str)
        local raw = uiState.b64dec(str:sub(#CFG_PREFIX + 1))
        local name, text = raw:match("^([^\n]*)\n(.*)$")
        if not name or not text or #text > 400000 then
            return nil
        end
        if not (text:find("[color]", 1, true) or text:find("[ui]", 1, true)) then
            return nil
        end
        name = cleanName(name)
        if name == "" then
            name = "Imported"
        end
        local final, n = name, 2
        while fileExists(pathFor(final)) do
            final = name .. " (" .. n .. ")"
            n += 1
        end
        if not pcall(writefile, pathFor(final), text) then
            return nil
        end
        return final
    end

    --------------------------------------------------
    -- UI
    --------------------------------------------------
    local nameBox = Instance.new("TextBox")
    nameBox.Name = "ConfigName"
    nameBox.LayoutOrder = 1
    nameBox.Size = UDim2.new(1, 0, 0, 28)
    nameBox.BackgroundColor3 = COLORS.option
    nameBox.BorderSizePixel = 0
    nameBox.Font = Enum.Font.BuilderSans
    nameBox.TextSize = 13
    nameBox.TextColor3 = COLORS.text
    nameBox.PlaceholderText = "Config name"
    nameBox.PlaceholderColor3 = COLORS.muted
    nameBox.TextXAlignment = Enum.TextXAlignment.Left
    nameBox.ClearTextOnFocus = false
    nameBox.Text = ""
    nameBox.ZIndex = 4
    nameBox.Parent = group
    addCorner(nameBox, 6)
    addStroke(nameBox, 0.4)
    do
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 8)
        pad.PaddingRight = UDim.new(0, 8)
        pad.Parent = nameBox
    end
    onRepaint(function()
        nameBox.BackgroundColor3 = COLORS.option
        nameBox.TextColor3 = COLORS.text
        nameBox.PlaceholderColor3 = COLORS.muted
    end)

    local function makeButtonRow(order, labels, tooltips)
        local row = Instance.new("Frame")
        row.LayoutOrder = order
        row.Size = UDim2.new(1, 0, 0, 28)
        row.BackgroundTransparency = 1
        row.ZIndex = 3
        row.Parent = group
        local count = #labels
        local buttons = {}
        for i, text in ipairs(labels) do
            local button = Instance.new("TextButton")
            button.Position = UDim2.new((i - 1) / count, i == 1 and 0 or 2, 0, 0)
            button.Size = UDim2.new(1 / count, -2, 1, 0)
            button.BackgroundColor3 = COLORS.option
            button.BorderSizePixel = 0
            button.AutoButtonColor = false
            button.FontFace = FontKit.SemiBold
            button.TextSize = 14
            button.TextColor3 = COLORS.text
            button.Text = text
            button.ZIndex = 4
            button.Parent = row
            addCorner(button, 6)
            addStroke(button, 0.4)
            addPressEffect(button)
            if tooltips and tooltips[i] then
                            end
            buttons[i] = button
        end
        onRepaint(function()
            for _, button in ipairs(buttons) do
                button.BackgroundColor3 = COLORS.option
            end
        end)
        return buttons
    end

    local mainButtons = makeButtonRow(2, { "Save", "Load", "Delete" }, {
        "Save the current settings, colors, keybinds and toggles under this name (overwrites).",
        "Load this config and apply it right away.",
        "Delete this config. Click twice to confirm.",
    })
    local saveBtn, loadBtn, deleteBtn = mainButtons[1], mainButtons[2], mainButtons[3]
    local deleteColor = Color3.fromRGB(255, 125, 135)
    deleteBtn.TextColor3 = deleteColor

    local listFrame = Instance.new("ScrollingFrame")
    listFrame.Name = "ConfigList"
    listFrame.LayoutOrder = 3
    listFrame.Size = UDim2.new(1, 0, 0, 104)
    listFrame.BackgroundColor3 = COLORS.option
    listFrame.BorderSizePixel = 0
    listFrame.ZIndex = 4
    listFrame.ScrollingDirection = Enum.ScrollingDirection.Y
    listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
    listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    listFrame.ScrollBarThickness = 3
    listFrame.ScrollBarImageColor3 = COLORS.accent
    listFrame.ScrollBarImageTransparency = 0.3
    listFrame.Parent = group
    addCorner(listFrame, 6)
    do
        local layout = Instance.new("UIListLayout")
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Padding = UDim.new(0, 3)
        layout.Parent = listFrame
        local pad = Instance.new("UIPadding")
        pad.PaddingTop = UDim.new(0, 4)
        pad.PaddingBottom = UDim.new(0, 4)
        pad.PaddingLeft = UDim.new(0, 4)
        pad.PaddingRight = UDim.new(0, 8)
        pad.Parent = listFrame
    end
    onRepaint(function()
        listFrame.BackgroundColor3 = COLORS.option
        listFrame.ScrollBarImageColor3 = COLORS.accent
    end)

    local transferButtons = makeButtonRow(4, { "Export", "Import", "Startup: Off" }, {
        "Copy this config as a shareable string (also saved to " .. uiState.EXPORT_DIR .. ").",
        "Import from the box below, the clipboard, or .txt files in " .. uiState.IMPORT_DIR .. ".",
        "Load the selected config automatically every time the script starts.",
    })
    local exportBtn, importBtn, startupBtn = transferButtons[1], transferButtons[2], transferButtons[3]

    local importBox = Instance.new("TextBox")
    importBox.Name = "ConfigImportBox"
    importBox.LayoutOrder = 5
    importBox.Size = UDim2.new(1, 0, 0, 28)
    importBox.BackgroundColor3 = COLORS.option
    importBox.BorderSizePixel = 0
    importBox.Font = Enum.Font.BuilderSans
    importBox.TextSize = 12
    importBox.TextColor3 = COLORS.text
    importBox.PlaceholderText = "Paste an exported config string (or leave empty to use the clipboard)"
    importBox.PlaceholderColor3 = COLORS.muted
    importBox.TextXAlignment = Enum.TextXAlignment.Left
    importBox.TextTruncate = Enum.TextTruncate.AtEnd
    importBox.ClearTextOnFocus = false
    importBox.Text = ""
    importBox.ZIndex = 4
    importBox.Parent = group
    addCorner(importBox, 6)
    addStroke(importBox, 0.4)
    do
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 8)
        pad.PaddingRight = UDim.new(0, 8)
        pad.Parent = importBox
    end
    onRepaint(function()
        importBox.BackgroundColor3 = COLORS.option
        importBox.TextColor3 = COLORS.text
        importBox.PlaceholderColor3 = COLORS.muted
    end)

    local statusLabel = makeLabel(6, "Idle")
    local function setStatus(text)
        statusLabel.Text = text
    end

    --------------------------------------------------
    -- list + state
    --------------------------------------------------
    local autoloadName = readAutoload()
    local refreshList

    local function currentName()
        return cleanName(nameBox.Text)
    end

    local function refreshStartup()
        local name = currentName()
        local on = name ~= "" and autoloadName == name
        startupBtn.Text = on and "Startup: On" or "Startup: Off"
        startupBtn.TextColor3 = on and Color3.fromRGB(120, 255, 150) or COLORS.text
    end
    onRepaint(refreshStartup)

    refreshList = function()
        for _, child in ipairs(listFrame:GetChildren()) do
            if child:IsA("GuiObject") then
                child:Destroy()
            end
        end
        local names = listConfigs()
        if #names == 0 then
            local empty = Instance.new("TextLabel")
            empty.LayoutOrder = 1
            empty.Size = UDim2.new(1, 0, 0, 26)
            empty.BackgroundTransparency = 1
            empty.Font = Enum.Font.BuilderSans
            empty.TextSize = 12
            empty.TextColor3 = COLORS.muted
            empty.Text = "No configs yet - type a name and press Save"
            empty.ZIndex = 5
            empty.Parent = listFrame
            return
        end
        local selected = currentName()
        for i, name in ipairs(names) do
            local row = Instance.new("TextButton")
            row.LayoutOrder = i
            row.Size = UDim2.new(1, 0, 0, 26)
            row.BackgroundColor3 = name == selected and COLORS.rowHover or COLORS.row
            row.BorderSizePixel = 0
            row.AutoButtonColor = false
            row.FontFace = FontKit.Medium
            row.TextSize = 14
            row.TextColor3 = COLORS.text
            row.TextXAlignment = Enum.TextXAlignment.Left
            row.TextTruncate = Enum.TextTruncate.AtEnd
            row.Text = (name == autoloadName and "★  " or "") .. name
            row.ZIndex = 5
            row.Parent = listFrame
            addCorner(row, 5)
            addPressEffect(row)
            local pad = Instance.new("UIPadding")
            pad.PaddingLeft = UDim.new(0, 8)
            pad.Parent = row
            row.Activated:Connect(function()
                nameBox.Text = name
            end)
        end
    end

    nameBox:GetPropertyChangedSignal("Text"):Connect(function()
        refreshStartup()
        refreshList()
    end)

    --------------------------------------------------
    -- actions
    --------------------------------------------------
    saveBtn.Activated:Connect(function()
        local name = currentName()
        if name == "" then
            setStatus("Type a name first")
            return
        end
        local existed = fileExists(pathFor(name))
        if saveConfig(name) then
            setStatus((existed and "Updated '" or "Saved '") .. name .. "'")
            if notify then
                pcall(notify, "Config saved: " .. name)
            end
        else
            setStatus("Save failed")
        end
        refreshList()
    end)

    loadBtn.Activated:Connect(function()
        local name = currentName()
        if name == "" or not fileExists(pathFor(name)) then
            setStatus("Pick a saved config to load")
            return
        end
        if loadConfig(name) then
            setStatus("Loaded '" .. name .. "'")
            if notify then
                pcall(notify, "Config loaded: " .. name)
            end
        else
            setStatus("Load failed: '" .. name .. "'")
        end
    end)

    local deleteArmed = 0
    deleteBtn.Activated:Connect(function()
        local name = currentName()
        if name == "" or not fileExists(pathFor(name)) then
            setStatus("Pick a saved config to delete")
            return
        end
        if deleteArmed ~= 0 then
            deleteArmed = 0
            deleteConfig(name)
            if autoloadName == name then
                autoloadName = nil
                writeAutoload(nil)
            end
            deleteBtn.Text = "Delete"
            deleteBtn.TextColor3 = deleteColor
            setStatus("Deleted '" .. name .. "'")
            refreshStartup()
            refreshList()
            return
        end
        deleteArmed = os.clock()
        local mine = deleteArmed
        deleteBtn.Text = "Sure?"
        deleteBtn.TextColor3 = Color3.fromRGB(255, 70, 80)
        task.delay(2.5, function()
            if deleteArmed == mine and deleteBtn.Parent then
                deleteArmed = 0
                deleteBtn.Text = "Delete"
                deleteBtn.TextColor3 = deleteColor
            end
        end)
    end)

    startupBtn.Activated:Connect(function()
        local name = currentName()
        if name == "" or not fileExists(pathFor(name)) then
            setStatus("Pick a saved config first")
            return
        end
        if autoloadName == name then
            autoloadName = nil
            writeAutoload(nil)
            setStatus("Startup load off")
        else
            autoloadName = name
            writeAutoload(name)
            setStatus("'" .. name .. "' loads on startup")
        end
        refreshStartup()
        refreshList()
    end)

    exportBtn.Activated:Connect(function()
        local name = currentName()
        local str = name ~= "" and exportString(name) or nil
        if not str then
            setStatus("Pick a saved config to export")
            return
        end
        local fileName = name .. ".txt"
        uiState.ensureDir(uiState.EXPORT_DIR)
        local savedFile = (pcall(writefile, uiState.EXPORT_DIR .. "/" .. fileName, str))
        local copied = uiState.clipSet(str)
        if copied and savedFile then
            setStatus("Exported '" .. name .. "': copied + " .. uiState.EXPORT_DIR .. "/" .. fileName)
        elseif copied then
            setStatus("Exported '" .. name .. "': copied to clipboard")
        elseif savedFile then
            importBox.Text = str
            setStatus("Exported '" .. name .. "' to " .. uiState.EXPORT_DIR .. "/" .. fileName)
        else
            setStatus("Export failed")
        end
    end)

    importBtn.Activated:Connect(function()
        local sources = {}
        local boxText = importBox.Text:match("^%s*(.-)%s*$")
        if boxText ~= "" then
            sources[1] = { text = boxText }
        else
            local clip = uiState.clipGet()
            if clip then
                clip = clip:match("^%s*(.-)%s*$")
                if clip:sub(1, #CFG_PREFIX) == CFG_PREFIX then
                    sources[#sources + 1] = { text = clip }
                end
            end
            for _, file in ipairs(uiState.readImportFiles({ CFG_PREFIX })) do
                sources[#sources + 1] = file
            end
        end
        if #sources == 0 then
            setStatus("Nothing to import: paste a string, copy one, or use " .. uiState.IMPORT_DIR)
            return
        end
        local imported, failed = {}, 0
        for _, source in ipairs(sources) do
            local name = source.text:sub(1, #CFG_PREFIX) == CFG_PREFIX
                and importConfigString(source.text) or nil
            if name then
                imported[#imported + 1] = name
                if source.path then
                    pcall(delfile, source.path)
                end
            else
                failed += 1
            end
        end
        if #imported > 0 then
            importBox.Text = ""
            nameBox.Text = imported[#imported]
            setStatus("Imported " .. table.concat(imported, ", ") .. (failed > 0 and (" (" .. failed .. " invalid)") or ""))
        else
            setStatus("Import failed: invalid config string")
        end
        refreshList()
    end)

    refreshStartup()
    refreshList()

    -- load on startup: runs once the whole UI above exists
    if autoloadName then
        task.defer(function()
            task.wait(0.3)
            if uiState.applyConfigText and loadConfig(autoloadName) then
                setStatus("Loaded '" .. autoloadName .. "' on startup")
                nameBox.Text = autoloadName
            end
        end)
    end
end)()
