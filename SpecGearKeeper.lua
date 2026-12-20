-- Spec Gear Keeper
-- Stores "equipment set name -> specialization index" per character and
-- re-applies it after login, because the game sometimes forgets it.

local ADDON_NAME = ...
local PREFIX = "|cff33ff99SpecGearKeeper|r: "

local frame = CreateFrame("Frame")
local restoring = false
local restoreDone = false
local pendingAfterCombat = false

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

local function GetDB()
    SpecGearKeeperDB = SpecGearKeeperDB or {}
    SpecGearKeeperDB.sets = SpecGearKeeperDB.sets or {}
    return SpecGearKeeperDB
end

local function GetSetName(setID)
    local name = C_EquipmentSet.GetEquipmentSetInfo(setID)
    return name
end

local function SpecName(specIndex)
    local _, name = GetSpecializationInfo(specIndex)
    return name or tostring(specIndex)
end

-- Remember every assignment the game currently reports.
-- Only adds/updates entries; never removes (a missing assignment may be the bug itself).
local function CaptureCurrent()
    local db = GetDB()
    local setIDs = C_EquipmentSet.GetEquipmentSetIDs()
    if not setIDs then return end
    for _, setID in ipairs(setIDs) do
        local name = GetSetName(setID)
        local spec = C_EquipmentSet.GetEquipmentSetAssignedSpec(setID)
        if name and spec then
            db.sets[name] = spec
        end
    end
end

-- Track changes made by the player in the Equipment Manager menu.
hooksecurefunc(C_EquipmentSet, "AssignSpecToEquipmentSet", function(setID, specIndex)
    if restoring then return end
    local name = GetSetName(setID)
    if not name then return end
    local db = GetDB()
    -- One set per spec: drop other sets that pointed at this spec.
    for otherName, otherSpec in pairs(db.sets) do
        if otherSpec == specIndex and otherName ~= name then
            db.sets[otherName] = nil
        end
    end
    db.sets[name] = specIndex
end)

hooksecurefunc(C_EquipmentSet, "UnassignEquipmentSetSpec", function(setID)
    if restoring then return end
    local name = GetSetName(setID)
    if name then
        GetDB().sets[name] = nil
    end
end)

local function Restore(verbose)
    if InCombatLockdown() then
        pendingAfterCombat = true
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        return false
    end

    local setIDs = C_EquipmentSet.GetEquipmentSetIDs()
    if not setIDs or #setIDs == 0 then
        return false -- sets not loaded yet
    end

    local db = GetDB()
    local byName = {}
    for _, setID in ipairs(setIDs) do
        local name = GetSetName(setID)
        if name then byName[name] = setID end
    end

    local fixed = 0
    restoring = true
    for name, spec in pairs(db.sets) do
        local setID = byName[name]
        if setID and spec <= GetNumSpecializations() then
            local current = C_EquipmentSet.GetEquipmentSetAssignedSpec(setID)
            if current ~= spec then
                C_EquipmentSet.AssignSpecToEquipmentSet(setID, spec)
                fixed = fixed + 1
            end
        end
    end
    restoring = false

    -- Pick up assignments that exist in game but are not stored yet.
    CaptureCurrent()

    if fixed > 0 or verbose then
        Print(("restored %d spec assignment(s)."):format(fixed))
    end
    restoreDone = true
    return true
end

local function TryRestoreWithRetries()
    local attempts = 0
    local function attempt()
        attempts = attempts + 1
        if restoreDone then return end
        if not Restore(false) and attempts < 10 and not pendingAfterCombat then
            C_Timer.After(2, attempt)
        end
    end
    C_Timer.After(2, attempt)
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("EQUIPMENT_SETS_CHANGED")
frame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then GetDB() end
    elseif event == "PLAYER_LOGIN" then
        TryRestoreWithRetries()
    elseif event == "EQUIPMENT_SETS_CHANGED" then
        if not restoreDone then
            Restore(false)
        elseif not restoring then
            CaptureCurrent()
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        if pendingAfterCombat then
            pendingAfterCombat = false
            Restore(false)
        end
    end
end)

SLASH_SPECGEARKEEPER1 = "/sgk"
SlashCmdList.SPECGEARKEEPER = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    local db = GetDB()
    if msg == "restore" then
        Restore(true)
    elseif msg == "save" then
        wipe(db.sets)
        CaptureCurrent()
        Print("saved current assignments.")
    elseif msg == "reset" then
        wipe(db.sets)
        Print("cleared stored assignments.")
    else
        local any = false
        for name, spec in pairs(db.sets) do
            Print(("%s -> %s"):format(name, SpecName(spec)))
            any = true
        end
        if not any then Print("nothing stored yet. Assign sets to specs once, or type /sgk save.") end
        Print("commands: /sgk, /sgk save, /sgk restore, /sgk reset")
    end
end
