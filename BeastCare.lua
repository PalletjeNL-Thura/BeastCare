local ADDON_NAME = "BeastCare"
local ADDON_AUTHOR = "ThuraNL (PalletjeNL)"

local DEFAULT_SETTINGS = {
    warningsEnabled = true,
    soundEnabled = true,
    mendWindowEnabled = true,
    warningInterval = 20,
}

local function GetAddonVersion()
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        return C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "Unknown"
    end

    if GetAddOnMetadata then
        return GetAddOnMetadata(ADDON_NAME, "Version") or "Unknown"
    end

    return "Unknown"
end

local ADDON_VERSION = GetAddonVersion()

local function PrintMessage(message)
    DEFAULT_CHAT_FRAME:AddMessage(
        string.format("|cff33ff99%s:|r %s", ADDON_NAME, message)
    )
end

local function GetSettings()
    if type(BeastCareDB) ~= "table" then
        BeastCareDB = {}
    end

    for setting, defaultValue in pairs(DEFAULT_SETTINGS) do
        if BeastCareDB[setting] == nil then
            BeastCareDB[setting] = defaultValue
        end
    end

    return BeastCareDB
end

local function FormatNumber(number)
    return BreakUpLargeNumbers(number or 0)
end

-- WoW Forever exposes pet status APIs through C_PetInfo.
local function GetPetInfoResults(apiName)
    if not C_PetInfo or type(C_PetInfo[apiName]) ~= "function" then
        return nil
    end

    local results = { pcall(C_PetInfo[apiName]) }
    if not results[1] then
        return nil
    end

    table.remove(results, 1)
    return results
end

local function GetHappinessText()
    local values = GetPetInfoResults("GetPetHappiness")
    local happiness = values and values[1]
    if type(happiness) ~= "number" then
        return "Unavailable"
    end

    local happinessLabels = {
        [1] = "Unhappy",
        [2] = "Content",
        [3] = "Happy",
    }

    return happinessLabels[happiness] or "Unknown"
end

local function GetPetLoyaltyText()
    local values = GetPetInfoResults("GetPetLoyalty")
    local text = values and values[1]
    if type(text) == "string" and text ~= "" then
        return text
    end

    -- Compatibility fallback if this client exposes only the legacy function.
    if type(GetPetLoyalty) == "function" then
        local success, legacyText = pcall(GetPetLoyalty)
        if success and type(legacyText) == "string" and legacyText ~= "" then
            return legacyText
        end
    end
    return nil
end

local function GetLoyaltyInfo()
    local loyaltyText = GetPetLoyaltyText()
    if not loyaltyText then
        return nil, nil
    end

    local loyaltyLevel, loyaltyName = string.match(
        loyaltyText,
        "%(Loyalty Level (%d+)%)%s*(.+)"
    )
    if not loyaltyLevel then
        loyaltyLevel, loyaltyName = string.match(
            loyaltyText,
            "[Ll]evel%s*(%d+)%s*[-:]?%s*(.*)"
        )
    end

    loyaltyLevel = tonumber(loyaltyLevel)
    if loyaltyName == "" then
        loyaltyName = nil
    end
    return loyaltyLevel, loyaltyName
end

local function GetLoyaltyText()
    return GetPetLoyaltyText() or "Unavailable"
end

local function GetPetFamily()
    if not UnitExists("pet") then
        return "Unknown"
    end

    return UnitCreatureFamily("pet") or "Unknown"
end

local function GetPetFoodTypesText()
    if not UnitExists("pet") then
        return "Unknown"
    end

    local values = GetPetInfoResults("GetPetFoodTypes")
    local returnedFoodTypes = values and values[1]
    if type(returnedFoodTypes) ~= "table" then
        return "Unavailable"
    end

    local validFoodTypes = {}
    for _, foodType in pairs(returnedFoodTypes) do
        if type(foodType) == "string" and foodType ~= "" then
            table.insert(validFoodTypes, foodType)
        end
    end

    if #validFoodTypes == 0 then
        return "Unknown"
    end

    return table.concat(validFoodTypes, ", ")
end

local function PrintStatusLine(label, value)
    PrintMessage(string.format(
        "|cff9fc5e8%s:|r |cffffffff%s|r",
        label,
        tostring(value)
    ))
end

local function PrintHelpLine(command, description)
    PrintMessage(string.format(
        "|cff9fc5e8%s|r |cffffffff- %s|r",
        command,
        description
    ))
end

local ShowAbilityReport
local ShowStatusReport

local function ShowPetStatus()
    if not UnitExists("pet") then
        PrintMessage("No active pet detected.")
        return
    end

    local petName = UnitName("pet") or "Unknown"
    local petFamily = GetPetFamily()
    local petLevel = UnitLevel("pet") or 0
    local currentHealth = UnitHealth("pet") or 0
    local maximumHealth = UnitHealthMax("pet") or 0

    local currentExperience = 0
    local maximumExperience = 0
    if GetPetExperience then
        currentExperience, maximumExperience = GetPetExperience()
    end

    local availableTrainingPoints = nil
    local trainingValues = GetPetInfoResults("GetPetTrainingPoints")
    local totalTrainingPoints = trainingValues and trainingValues[1]
    local spentTrainingPoints = trainingValues and trainingValues[2]
    if type(totalTrainingPoints) == "number"
        and type(spentTrainingPoints) == "number"
    then
        availableTrainingPoints = totalTrainingPoints - spentTrainingPoints
    end

    local lines = {
        "|cff00aaffPet Status|r",
        string.format("|cffffffff%s|r - %s, level %d", petName, petFamily, petLevel),
        " ",
        string.format(
            "|cff9fc5e8Health:|r |cffffffff%s / %s|r",
            FormatNumber(currentHealth),
            FormatNumber(maximumHealth)
        ),
    }

    if maximumExperience and maximumExperience > 0 then
        local experiencePercent = math.ceil(
            currentExperience / maximumExperience * 100
        )
        table.insert(lines, string.format(
            "|cff9fc5e8Experience:|r |cffffffff%s / %s (%d%%)|r",
            FormatNumber(currentExperience),
            FormatNumber(maximumExperience),
            experiencePercent
        ))
    elseif GetPetExperience then
        table.insert(lines, "|cff9fc5e8Experience:|r |cffffffffNo experience available|r")
    else
        table.insert(lines, "|cff9fc5e8Experience:|r |cffffffffUnavailable|r")
    end

    if availableTrainingPoints ~= nil then
        table.insert(lines, string.format(
            "|cff9fc5e8Training Points:|r |cffffffff%s|r",
            tostring(availableTrainingPoints)
        ))
    else
        table.insert(lines, "|cff9fc5e8Training Points:|r |cffffffffUnavailable|r")
    end

    table.insert(lines, "|cff9fc5e8Happiness:|r |cffffffff" .. GetHappinessText() .. "|r")
    table.insert(lines, "|cff9fc5e8Food types:|r |cffffffff" .. GetPetFoodTypesText() .. "|r")
    table.insert(lines, "|cff9fc5e8Loyalty:|r |cffffffff" .. GetLoyaltyText() .. "|r")

    ShowStatusReport(lines)
end

local function ShowSettings()
    local settings = GetSettings()

    local warningsStatus = settings.warningsEnabled and "Enabled" or "Disabled"
    local soundStatus = settings.soundEnabled and "Enabled" or "Disabled"
    local mendTimerStatus = settings.mendWindowEnabled and "Enabled" or "Disabled"

    PrintMessage("|cff00aaffSettings|r")
    PrintStatusLine("Warnings", warningsStatus)
    PrintStatusLine("Sound", soundStatus)
    PrintStatusLine("Mend Pet timer", mendTimerStatus)
    PrintStatusLine(
        "Warning interval",
        string.format("%d seconds", settings.warningInterval)
    )
end


-- Ability guide helpers.
-- Beast Training must be open for GetTrainerServiceInfo to return
-- the Hunter's currently unlocked ranks.

local function NormalizeAbilityName(name)
    if type(name) ~= "string" then
        return ""
    end

    name = string.lower(name)
    name = string.gsub(name, "[^%w]", "")

    return name
end

local function GetAbilityRankKey(name, rank)
    return NormalizeAbilityName(name) .. ":" .. tostring(rank)
end

local function GetTrainerAbilityRanks()
    local unlocked = {}

    if type(GetNumTrainerServices) ~= "function"
        or type(GetTrainerServiceInfo) ~= "function"
    then
        return unlocked, false
    end

    local success, serviceCount = pcall(GetNumTrainerServices)
    if not success or type(serviceCount) ~= "number" or serviceCount <= 0 then
        return unlocked, false
    end

    local database = BeastCare and BeastCare.Abilities
    if type(database) ~= "table" then
        return unlocked, true
    end

    local function ExtractRank(text, allowTrailingNumber)
        if type(text) ~= "string" then
            return nil
        end

        -- Prefer an explicit rank label to avoid mistaking pet level/cost for rank.
        local rank = tonumber(string.match(text, "[Rr]ank%s*(%d+)"))
        if rank then
            return rank
        end

        -- Some client builds return a bare rank string such as "1".
        if string.match(text, "^%s*%d+%s*$") then
            return tonumber(text)
        end

        -- Only accept a trailing number from the service name itself.
        if allowTrailingNumber then
            return tonumber(string.match(text, "(%d+)%s*$"))
        end

        return nil
    end

    local function FindAbilityKey(serviceName)
        if type(serviceName) ~= "string" then
            return nil
        end

        local normalizedService = NormalizeAbilityName(serviceName)
        for abilityKey, ability in pairs(database) do
            local normalizedAbility = NormalizeAbilityName(ability.name)
            if normalizedService == normalizedAbility
                or string.match(
                    normalizedService,
                    "^" .. normalizedAbility .. "rank%d+$"
                )
            then
                return abilityKey
            end
        end

        return nil
    end

    for index = 1, serviceCount do
        local infoSuccess, name, status, _, requiredLevel, rankText =
            pcall(GetTrainerServiceInfo, index)

        if infoSuccess and type(name) == "string" then
            local abilityKey = FindAbilityKey(name)
            local rank = ExtractRank(rankText, false) or ExtractRank(name, true)

            -- If the name contains a rank suffix, use that rank and strip the
            -- suffix for the ability-name lookup.
            if not abilityKey then
                local baseName = string.gsub(
                    name,
                    "%s*[Rr]ank%s*%d+%s*$",
                    ""
                )
                abilityKey = FindAbilityKey(baseName)
            end

            if abilityKey and rank then
                local ability = database[abilityKey]
                local rankExists = false
                for _, rankData in ipairs(ability.ranks or {}) do
                    if rankData.rank == rank then
                        rankExists = true
                        break
                    end
                end

                if rankExists then
                    unlocked[GetAbilityRankKey(ability.name, rank)] = {
                        name = ability.name,
                        rank = rank,
                        status = status,
                        requiredLevel = requiredLevel,
                    }
                end
            end
        end
    end

    return unlocked, true
end


local function GetPetSpellbookRanks()
    local trained = {}

    if not C_SpellBook
        or type(C_SpellBook.GetSpellBookItemInfo) ~= "function"
        or not Enum
        or not Enum.SpellBookSpellBank
        or not Enum.SpellBookSpellBank.Pet
    then
        return trained
    end

    local petSpellBank = Enum.SpellBookSpellBank.Pet

    for slot = 1, 100 do
        local success, info = pcall(
            C_SpellBook.GetSpellBookItemInfo,
            slot,
            petSpellBank
        )

        if success and type(info) == "table" and info.spellID then
            local databaseEntry

            if BeastCare.AbilityBySpellID then
                databaseEntry = BeastCare.AbilityBySpellID[info.spellID]
            end

            if databaseEntry
                and databaseEntry.name
                and databaseEntry.rank
            then
                local key = GetAbilityRankKey(
                    databaseEntry.name,
                    databaseEntry.rank
                )

                trained[key] = {
                    spellID = info.spellID,
                    name = databaseEntry.name,
                    rank = databaseEntry.rank,
                    isPassive = info.isPassive,
                }
            end
        end
    end

    return trained
end

local function PetFamilyCanLearnAbility(ability, petFamily)
    if not ability or type(ability.learnedBy) ~= "table" then
        return false
    end

    if petFamily == "Unknown" then
        return false
    end

    for _, family in ipairs(ability.learnedBy) do
        if family == petFamily then
            return true
        end
    end

    return false
end

local function FormatTameSource(source)
    if type(source) ~= "table" then
        return "Unknown tame source"
    end

    local description = string.format(
        "%s (%s, level %s) - %s",
        tostring(source.creature or "Unknown creature"),
        tostring(source.family or "unknown family"),
        tostring(source.level or "unknown"),
        tostring(source.zone or "unknown zone")
    )

    return description
end

local abilityReportWindow
local abilityReportText
local abilityReportContent

local function GetAbilityReportWindow()
    if abilityReportWindow then
        return abilityReportWindow
    end

    local window = CreateFrame("Frame", "BeastCareAbilityReportWindow", UIParent, "BasicFrameTemplateWithInset")
    window:SetSize(790, 600)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetClampedToScreen(true)
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)

    if window.TitleText then
        window.TitleText:SetText("BeastCare - Pet Ability Guide")
    end

    local scrollFrame = CreateFrame(
        "ScrollFrame",
        "BeastCareAbilityReportScrollFrame",
        window,
        "UIPanelScrollFrameTemplate"
    )
    scrollFrame:SetPoint("TOPLEFT", window, "TOPLEFT", 18, -42)
    scrollFrame:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -36, 18)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetWidth(718)
    content:SetHeight(1)
    scrollFrame:SetScrollChild(content)

    local text = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    text:SetWidth(700)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    text:SetWordWrap(true)
    text:SetSpacing(2)

    abilityReportWindow = window
    abilityReportText = text
    abilityReportContent = content
    window.scrollFrame = scrollFrame
    return window
end

local statusReportTexts = {}

ShowAbilityReport = function(lines, title)
    local window = GetAbilityReportWindow()
    if window.TitleText then
        window.TitleText:SetText(title or "BeastCare - Pet Ability Guide")
    end
    for _, lineText in ipairs(statusReportTexts) do
        lineText:Hide()
    end
    abilityReportText:Show()
    abilityReportText:SetText(table.concat(lines, "\n"))
    abilityReportContent:SetHeight(math.max(1, abilityReportText:GetStringHeight() + 8))
    window:Show()
    window:Raise()
    window.scrollFrame:SetVerticalScroll(0)
end

ShowStatusReport = function(lines)
    local window = GetAbilityReportWindow()
    if window.TitleText then
        window.TitleText:SetText("BeastCare - Pet Status")
    end

    abilityReportText:SetText("")
    abilityReportText:Hide()

    local yOffset = 0
    for index, line in ipairs(lines) do
        local lineText = statusReportTexts[index]
        if not lineText then
            lineText = abilityReportContent:CreateFontString(
                nil,
                "ARTWORK",
                "GameFontHighlightSmall"
            )
            lineText:SetWidth(700)
            lineText:SetJustifyH("LEFT")
            lineText:SetJustifyV("TOP")
            lineText:SetWordWrap(true)
            lineText:SetSpacing(2)
            statusReportTexts[index] = lineText
        end

        lineText:ClearAllPoints()
        lineText:SetPoint("TOPLEFT", abilityReportContent, "TOPLEFT", 0, -yOffset)
        lineText:SetText(line)
        lineText:Show()

        -- Status rows are short; fixed row spacing avoids inspecting the
        -- protected display string to measure its height.
        yOffset = yOffset + 20
    end

    for index = #lines + 1, #statusReportTexts do
        statusReportTexts[index]:Hide()
    end

    abilityReportContent:SetHeight(math.max(1, yOffset + 8))
    window:Show()
    window:Raise()
    window.scrollFrame:SetVerticalScroll(0)
end

local function AddTameRecommendations(lines, rankData)
    local recommendations = rankData.recommendedSources

    if type(recommendations) == "table" then
        local found = false
        for _, faction in ipairs({ "Alliance", "Horde" }) do
            local source = recommendations[faction]
            if type(source) == "table" then
                table.insert(lines, string.format(
                    "      |cff9fc5e8%s:|r %s",
                    faction,
                    FormatTameSource(source)
                ))
                found = true
            end
        end
        if found then
            return
        end
    end

    if type(rankData.sources) == "table" and #rankData.sources > 0 then
        table.insert(lines, "      Tame: " .. FormatTameSource(rankData.sources[1]))
    elseif rankData.noKnownSource then
        table.insert(lines, "      No known tame source.")
    else
        table.insert(lines, "      Tame source not recorded.")
    end
end

local function AddRankToSection(lines, ability, rankData, state, currentPetLevel)
    local detail = string.format(
        "Pet level %d | %d TP",
        rankData.petLevel or 0,
        rankData.trainingCost or 0
    )

    local stateText, stateColor
    if state == "missing" then
        stateText, stateColor = "Hunter has not learned this rank", "|cffff9933"
    elseif state == "pet_knows_unlearned" then
        stateText, stateColor = "Pet knows it; Hunter has not learned it", "|cffff9933"
    elseif state == "unlocked_future" then
        stateText, stateColor = "Unlocked; pet needs more levels", "|cffffff00"
    elseif state == "unlocked" then
        stateText, stateColor = "Ready to train", "|cffffff00"
    elseif state == "trained" then
        stateText, stateColor = "Already trained", "|cff55ff55"
    elseif state == "future" then
        stateText, stateColor = "Pet level too low", "|cffaaaaaa"
    else
        stateText, stateColor = "No known tame source", "|cffaaaaaa"
    end

    table.insert(lines, string.format(
        "  |cffffffff%s - Rank %d|r  %s%s|r  |cffaaaaaa%s|r",
        ability.name,
        rankData.rank,
        stateColor,
        stateText,
        detail
    ))

    if state == "missing" then
        AddTameRecommendations(lines, rankData)
    elseif state == "pet_knows_unlearned" then
        table.insert(lines, "      Let your pet use this ability in combat so your Hunter can learn it.")
    elseif state == "unlocked_future" then
        table.insert(lines, string.format(
            "      Your pet is level %d; this rank requires level %d.",
            currentPetLevel or 0,
            rankData.petLevel or 0
        ))
        table.insert(lines, "      Train it at Beast Training once your pet reaches that level.")
    elseif state == "unlocked" then
        table.insert(lines, "      Train this rank onto your pet at Beast Training.")
    elseif state == "no_source" then
        table.insert(lines, "      No known tame source.")
    end
end

local function ShowPetAbilities(showOnlyMissing)
    if not UnitExists("pet") then
        PrintMessage("No active pet detected.")
        return
    end

    if type(BeastCare.Abilities) ~= "table" then
        PrintMessage("Ability database is not available. Check .toc load order.")
        return
    end

    local unlocked, trainerIsOpen = GetTrainerAbilityRanks()
    if not trainerIsOpen then
        PrintMessage("Open Beast Training first, then run /bc abilities again.")
        return
    end

    local petName = UnitName("pet") or "Unknown"
    local petFamily = GetPetFamily()
    local petLevel = UnitLevel("pet") or 0
    local trained = GetPetSpellbookRanks()
    local sections = {
        missing = {},
        pet_knows_unlearned = {},
        trained = {},
        future = {},
        no_source = {},
        unlocked_future = {},
        unlocked = {},
    }
    local abilityKeys = {}

    for abilityKey in pairs(BeastCare.Abilities) do
        table.insert(abilityKeys, abilityKey)
    end
    table.sort(abilityKeys)

    for _, abilityKey in ipairs(abilityKeys) do
        local ability = BeastCare.Abilities[abilityKey]
        if PetFamilyCanLearnAbility(ability, petFamily) then
            for _, rankData in ipairs(ability.ranks or {}) do
                local rankKey = GetAbilityRankKey(ability.name, rankData.rank)
                local hunterUnlocked = unlocked[rankKey] ~= nil
                local petHasRank = trained[rankKey] ~= nil
                local petLevelTooLow = petLevel < (rankData.petLevel or 0)
                local state

                if petHasRank and not hunterUnlocked then
                    -- Pet spellbook knowledge and Hunter training knowledge are
                    -- different. The Hunter learns this rank after the pet uses it.
                    state = "pet_knows_unlearned"
                elseif petHasRank then
                    state = "trained"
                elseif hunterUnlocked and petLevelTooLow then
                    state = "unlocked_future"
                elseif hunterUnlocked then
                    state = "unlocked"
                elseif petLevelTooLow then
                    state = "future"
                elseif rankData.noKnownSource then
                    state = "no_source"
                else
                    state = "missing"
                end

                if not showOnlyMissing
                    or state == "missing"
                    or state == "pet_knows_unlearned"
                    or state == "unlocked_future"
                    or state == "unlocked"
                then
                    table.insert(sections[state], {
                        ability = ability,
                        rankData = rankData,
                        currentPetLevel = petLevel,
                    })
                end
            end
        end
    end

    local lines = {
        string.format("|cff00aaff%s|r", showOnlyMissing and "Abilities to Learn or Train" or "Pet Ability Guide"),
        string.format("|cffffffff%s|r - %s, level %d", petName, petFamily, petLevel),
        " ",
    }
    local sectionOrder = {
        { key = "missing", title = "Hunter Must Learn - Tame a Source" },
        { key = "pet_knows_unlearned", title = "Learn from Your Pet in Combat" },
        { key = "trained", title = "Already Trained on Pet" },
        { key = "future", title = "Pet Level Too Low" },
        { key = "no_source", title = "No Known Tame Source" },
        { key = "unlocked_future", title = "Hunter Knows Rank - Pet Needs More Levels" },
        { key = "unlocked", title = "Ready to Train at Beast Training" },
    }
    local shown = 0

    for _, section in ipairs(sectionOrder) do
        local entries = sections[section.key]
        if #entries > 0 then
            if shown > 0 then
                table.insert(lines, " ")
            end
            table.insert(lines, "|cff9fc5e8" .. section.title .. "|r")
            for _, entry in ipairs(entries) do
                AddRankToSection(
                    lines,
                    entry.ability,
                    entry.rankData,
                    section.key,
                    entry.currentPetLevel
                )
            end
            shown = shown + 1
        end
    end

    if shown == 0 then
        table.insert(lines, showOnlyMissing
            and "No abilities currently need taming or training."
            or "No matching abilities found for this pet family.")
    end

    ShowAbilityReport(lines)
end

local function ShowHelp()
    PrintMessage("|cff00aaffCommands|r")

    PrintHelpLine("/bc status", "Show active pet status.")
    PrintHelpLine(
        "/bc abilities",
        "Show tame-learned abilities for the active pet."
    )
    PrintHelpLine(
        "/bc inspect",
        "Show the name and family of a selected player's pet."
    )
    PrintHelpLine("/bc settings", "Show current BeastCare settings.")
    PrintHelpLine("/bc options", "Open BeastCare options.")
    PrintHelpLine("/bc menu", "Open or close the BeastCare command menu.")
    PrintHelpLine("/bc interval 20", "Set warning interval.")
    PrintHelpLine("/bc warnings on/off", "Enable or disable feeding warnings.")
    PrintHelpLine("/bc sound on/off", "Enable or disable warning sounds.")
    PrintHelpLine(
        "/bc feedwindow reset",
        "Reset Feed Pet Effect window position."
    )
    PrintHelpLine(
        "/bc mendwindow reset",
        "Reset Mend Pet window position."
    )
end

local function ShowPetWarning(message)
    local settings = GetSettings()

    if not settings.warningsEnabled then
        return
    end

    RaidNotice_AddMessage(
        RaidWarningFrame,
        message,
        ChatTypeInfo["RAID_WARNING"]
    )

    if settings.soundEnabled then
        if SOUNDKIT and SOUNDKIT.RAID_WARNING then
            PlaySound(SOUNDKIT.RAID_WARNING, "Master")
        else
            PlaySound("RaidWarning", "Master")
        end
    end
end

local function ShowLoyaltyAnnouncement(message)
    local settings = GetSettings()

    UIErrorsFrame:AddMessage(message, 1.0, 0.82, 0.0, 1.0)

    if settings.soundEnabled then
        if SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_OPEN then
            PlaySound(SOUNDKIT.IG_QUEST_LIST_OPEN, "Master")
        else
            PlaySound("igQuestListOpen", "Master")
        end
    end
end

local frame = CreateFrame("Frame")

frame.lastHappinessWarning = nil
frame.lastWarningTime = nil
frame.lastPetGUID = nil
frame.lastLoyaltyLevel = nil

-- Creates a movable window for an active pet aura.
local function CreateBuffTimerWindow(frameName, title, titleColor)
    local window = CreateFrame("Frame", frameName, UIParent)

    window:SetSize(210, 50)
    window:SetFrameStrata("MEDIUM")
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetClampedToScreen(true)
    window:Hide()

    window.background = window:CreateTexture(nil, "BACKGROUND")
    window.background:SetAllPoints()
    window.background:SetColorTexture(0, 0, 0, 0.75)

    window.icon = window:CreateTexture(nil, "ARTWORK")
    window.icon:SetSize(38, 38)
    window.icon:SetPoint("LEFT", window, "LEFT", 6, 0)

    window.title = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    window.title:SetPoint("TOPLEFT", window.icon, "TOPRIGHT", 8, -3)
    window.title:SetText(title)
    window.title:SetTextColor(
        titleColor[1],
        titleColor[2],
        titleColor[3]
    )

    window.timer = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    window.timer:SetPoint("BOTTOMLEFT", window.icon, "BOTTOMRIGHT", 8, 4)
    window.timer:SetText("")

    return window
end

local feedWindow = CreateBuffTimerWindow(
    "BeastCareFeedWindow",
    "Feed Pet Effect",
    { 1.0, 0.82, 0.0 }
)

local mendWindow = CreateBuffTimerWindow(
    "BeastCareMendWindow",
    "Mend Pet",
    { 0.35, 0.85, 1.0 }
)

local function SaveWindowPosition(window, settingName)
    local point, _, relativePoint, xOffset, yOffset = window:GetPoint(1)

    GetSettings()[settingName] = {
        point = point,
        relativePoint = relativePoint,
        xOffset = xOffset,
        yOffset = yOffset,
    }
end

local function SetDefaultWindowPosition(window, xOffset, yOffset)
    window:ClearAllPoints()
    window:SetPoint("CENTER", UIParent, "CENTER", xOffset, yOffset)
end

local function LoadWindowPosition(window, settingName, xOffset, yOffset)
    local position = GetSettings()[settingName]

    if not position then
        SetDefaultWindowPosition(window, xOffset, yOffset)
        return
    end

    window:ClearAllPoints()
    window:SetPoint(
        position.point or "CENTER",
        UIParent,
        position.relativePoint or "CENTER",
        position.xOffset or xOffset,
        position.yOffset or yOffset
    )
end

feedWindow:SetScript("OnDragStart", function(self)
    self:StartMoving()
end)

feedWindow:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SaveWindowPosition(self, "feedWindowPosition")
end)

mendWindow:SetScript("OnDragStart", function(self)
    self:StartMoving()
end)

mendWindow:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SaveWindowPosition(self, "mendWindowPosition")
end)

local function ResetFeedWindowPosition()
    GetSettings().feedWindowPosition = nil
    SetDefaultWindowPosition(feedWindow, 0, -180)
end

local function ResetMendWindowPosition()
    GetSettings().mendWindowPosition = nil
    SetDefaultWindowPosition(mendWindow, 0, -240)
end

local function ResetHappinessWarningState()
    frame.lastHappinessWarning = nil
    frame.lastWarningTime = nil
end

local function ResetLoyaltyTracking()
    frame.lastPetGUID = nil
    frame.lastLoyaltyLevel = nil
end

local function CheckPetHappiness()
    local settings = GetSettings()

    if not UnitExists("pet") or UnitIsDeadOrGhost("pet") then
        ResetHappinessWarningState()
        return
    end

    if UnitAffectingCombat("player") or UnitAffectingCombat("pet") then
        ResetHappinessWarningState()
        return
    end

    local happinessValues = GetPetInfoResults("GetPetHappiness")
    local happiness = happinessValues and happinessValues[1]
    if type(happiness) ~= "number" then
        return
    end

    if happiness ~= 1 and happiness ~= 2 then
        ResetHappinessWarningState()
        return
    end

    local currentTime = GetTime()
    local happinessChanged = frame.lastHappinessWarning ~= happiness
    local warningDue = not frame.lastWarningTime
        or (currentTime - frame.lastWarningTime >= settings.warningInterval)

    if not happinessChanged and not warningDue then
        return
    end

    frame.lastHappinessWarning = happiness
    frame.lastWarningTime = currentTime

    if happiness == 2 then
        ShowPetWarning("BEASTCARE: PET IS CONTENT - FEED IT PLEASE!")
    elseif happiness == 1 then
        ShowPetWarning("BEASTCARE: PET IS UNHAPPY - FEED IT NOW!")
    end
end

local function CheckPetLoyalty()
    if not UnitExists("pet") then
        ResetLoyaltyTracking()
        return
    end

    local petGUID = UnitGUID("pet")
    local loyaltyLevel, loyaltyName = GetLoyaltyInfo()

    if not petGUID or not loyaltyLevel or not loyaltyName then
        return
    end

    if frame.lastPetGUID ~= petGUID then
        frame.lastPetGUID = petGUID
        frame.lastLoyaltyLevel = loyaltyLevel

        PrintMessage(string.format(
            "Tracking %s at Loyalty Level %d - %s.",
            UnitName("pet") or "pet",
            loyaltyLevel,
            loyaltyName
        ))
        return
    end

    if not frame.lastLoyaltyLevel then
        frame.lastLoyaltyLevel = loyaltyLevel
        return
    end

    if loyaltyLevel > frame.lastLoyaltyLevel then
        local petName = UnitName("pet") or "Your pet"
        local message = string.format(
            "%s reached Loyalty Level %d - %s!",
            petName,
            loyaltyLevel,
            loyaltyName
        )

        PrintMessage(message)
        ShowLoyaltyAnnouncement(message)
    end

    frame.lastLoyaltyLevel = loyaltyLevel
end

local function GetPetAuraByName(auraName, allowRankSuffix)
    if not UnitExists("pet") then
        return nil
    end

    if not C_UnitAuras
        or type(C_UnitAuras.GetAuraDataByIndex) ~= "function"
    then
        return nil
    end

    for index = 1, 40 do
        local success, auraData = pcall(
            C_UnitAuras.GetAuraDataByIndex,
            "pet",
            index,
            "HELPFUL"
        )

        if not success then
            return nil
        end
        if auraData == nil then
            break
        end

        if type(auraData) == "table" then
            local auraNameFound = auraData.name
            local matchesAura = auraNameFound == auraName

            if allowRankSuffix and type(auraNameFound) == "string" then
                matchesAura = string.find(
                    auraNameFound,
                    "^" .. auraName
                ) ~= nil
            end

            if matchesAura then
                return auraData.icon,
                    auraData.duration,
                    auraData.expirationTime
            end
        end
    end

    return nil
end

local function UpdateBuffTimerWindow(window, auraName, allowRankSuffix)
    local icon, duration, expirationTime = GetPetAuraByName(
        auraName,
        allowRankSuffix
    )

    if not icon then
        window:Hide()
        return
    end

    window.icon:SetTexture(icon)

    local remainingTime = 0

    if expirationTime and expirationTime > 0 then
        remainingTime = math.max(0, math.ceil(expirationTime - GetTime()))
    elseif duration and duration > 0 then
        remainingTime = math.ceil(duration)
    end

    if remainingTime > 0 then
        window.timer:SetText(
            string.format("%d seconds remaining", remainingTime)
        )
    else
        window.timer:SetText("Active")
    end

    window:Show()
end

-- Options panel
local optionsPanel = CreateFrame("Frame", "BeastCareOptionsPanel", UIParent)

optionsPanel.name = ADDON_NAME

optionsPanel.title = optionsPanel:CreateFontString(
    nil,
    "ARTWORK",
    "GameFontNormalLarge"
)
optionsPanel.title:SetPoint("TOPLEFT", optionsPanel, "TOPLEFT", 16, -16)
optionsPanel.title:SetText("BeastCare")

optionsPanel.subtitle = optionsPanel:CreateFontString(
    nil,
    "ARTWORK",
    "GameFontHighlightSmall"
)
optionsPanel.subtitle:SetPoint(
    "TOPLEFT",
    optionsPanel.title,
    "BOTTOMLEFT",
    0,
    -8
)
optionsPanel.subtitle:SetText(
    "Hunter pet-care tools for Burning Crusade Anniversary."
)

optionsPanel.warningCheckbox = CreateFrame(
    "CheckButton",
    "BeastCareWarningsCheckbox",
    optionsPanel,
    "InterfaceOptionsCheckButtonTemplate"
)
optionsPanel.warningCheckbox:SetPoint(
    "TOPLEFT",
    optionsPanel.subtitle,
    "BOTTOMLEFT",
    -2,
    -22
)

optionsPanel.warningCheckbox.label = optionsPanel.warningCheckbox:CreateFontString(
    nil,
    "ARTWORK",
    "GameFontNormal"
)
optionsPanel.warningCheckbox.label:SetPoint(
    "LEFT",
    optionsPanel.warningCheckbox,
    "RIGHT",
    2,
    1
)
optionsPanel.warningCheckbox.label:SetText("Enable feeding warnings")

optionsPanel.soundCheckbox = CreateFrame(
    "CheckButton",
    "BeastCareSoundCheckbox",
    optionsPanel,
    "InterfaceOptionsCheckButtonTemplate"
)
optionsPanel.soundCheckbox:SetPoint(
    "TOPLEFT",
    optionsPanel.warningCheckbox,
    "BOTTOMLEFT",
    0,
    -8
)

optionsPanel.soundCheckbox.label = optionsPanel.soundCheckbox:CreateFontString(
    nil,
    "ARTWORK",
    "GameFontNormal"
)
optionsPanel.soundCheckbox.label:SetPoint(
    "LEFT",
    optionsPanel.soundCheckbox,
    "RIGHT",
    2,
    1
)
optionsPanel.soundCheckbox.label:SetText("Enable warning sounds")

optionsPanel.mendWindowCheckbox = CreateFrame(
    "CheckButton",
    "BeastCareMendWindowCheckbox",
    optionsPanel,
    "InterfaceOptionsCheckButtonTemplate"
)
optionsPanel.mendWindowCheckbox:SetPoint(
    "TOPLEFT",
    optionsPanel.soundCheckbox,
    "BOTTOMLEFT",
    0,
    -8
)
optionsPanel.mendWindowCheckbox.label =
    optionsPanel.mendWindowCheckbox:CreateFontString(
        nil,
        "ARTWORK",
        "GameFontNormal"
    )
optionsPanel.mendWindowCheckbox.label:SetPoint(
    "LEFT",
    optionsPanel.mendWindowCheckbox,
    "RIGHT",
    2,
    1
)
optionsPanel.mendWindowCheckbox.label:SetText("Show Mend Pet timer")

optionsPanel.intervalLabel = optionsPanel:CreateFontString(
    nil,
    "ARTWORK",
    "GameFontNormal"
)
optionsPanel.intervalLabel:SetPoint(
    "TOPLEFT",
    optionsPanel.mendWindowCheckbox,
    "BOTTOMLEFT",
    2,
    -30
)
optionsPanel.intervalLabel:SetText("Warning interval")

optionsPanel.intervalValue = optionsPanel:CreateFontString(
    nil,
    "ARTWORK",
    "GameFontHighlight"
)
optionsPanel.intervalValue:SetPoint(
    "LEFT",
    optionsPanel.intervalLabel,
    "RIGHT",
    12,
    0
)

optionsPanel.intervalSlider = CreateFrame(
    "Slider",
    "BeastCareIntervalSlider",
    optionsPanel,
    "OptionsSliderTemplate"
)
optionsPanel.intervalSlider:SetPoint(
    "TOPLEFT",
    optionsPanel.intervalLabel,
    "BOTTOMLEFT",
    0,
    -20
)
optionsPanel.intervalSlider:SetWidth(300)
optionsPanel.intervalSlider:SetMinMaxValues(5, 60)
optionsPanel.intervalSlider:SetValueStep(1)
optionsPanel.intervalSlider:SetObeyStepOnDrag(true)

_G[optionsPanel.intervalSlider:GetName() .. "Low"]:SetText("5 seconds")
_G[optionsPanel.intervalSlider:GetName() .. "High"]:SetText("60 seconds")
_G[optionsPanel.intervalSlider:GetName() .. "Text"]:SetText("")

optionsPanel.resetFeedButton = CreateFrame(
    "Button",
    "BeastCareResetFeedWindowButton",
    optionsPanel,
    "UIPanelButtonTemplate"
)
optionsPanel.resetFeedButton:SetSize(260, 24)
optionsPanel.resetFeedButton:SetPoint(
    "TOPLEFT",
    optionsPanel.intervalSlider,
    "BOTTOMLEFT",
    0,
    -35
)
optionsPanel.resetFeedButton:SetText(
    "Reset Feed Pet Effect Window Position"
)

optionsPanel.resetMendButton = CreateFrame(
    "Button",
    "BeastCareResetMendWindowButton",
    optionsPanel,
    "UIPanelButtonTemplate"
)
optionsPanel.resetMendButton:SetSize(260, 24)
optionsPanel.resetMendButton:SetPoint(
    "TOPLEFT",
    optionsPanel.resetFeedButton,
    "BOTTOMLEFT",
    0,
    -8
)
optionsPanel.resetMendButton:SetText("Reset Mend Pet Window Position")

optionsPanel.helpText = optionsPanel:CreateFontString(
    nil,
    "ARTWORK",
    "GameFontHighlightSmall"
)
optionsPanel.helpText:SetPoint(
    "TOPLEFT",
    optionsPanel.resetMendButton,
    "BOTTOMLEFT",
    0,
    -22
)
optionsPanel.helpText:SetText(
    "Use /bc menu or the minimap button for quick commands."
)

local function UpdateOptionsPanel()
    local settings = GetSettings()

    optionsPanel.isRefreshing = true

    optionsPanel.warningCheckbox:SetChecked(settings.warningsEnabled)
    optionsPanel.soundCheckbox:SetChecked(settings.soundEnabled)
    optionsPanel.mendWindowCheckbox:SetChecked(settings.mendWindowEnabled)
    optionsPanel.intervalSlider:SetValue(settings.warningInterval)
    optionsPanel.intervalValue:SetText(
        string.format("%d seconds", settings.warningInterval)
    )

    optionsPanel.isRefreshing = false
end

optionsPanel.warningCheckbox:SetScript("OnClick", function(self)
    GetSettings().warningsEnabled = self:GetChecked() and true or false
    ResetHappinessWarningState()
end)

optionsPanel.soundCheckbox:SetScript("OnClick", function(self)
    GetSettings().soundEnabled = self:GetChecked() and true or false
end)

optionsPanel.mendWindowCheckbox:SetScript("OnClick", function(self)
    local enabled = self:GetChecked() and true or false

    GetSettings().mendWindowEnabled = enabled

    if not enabled then
        mendWindow:Hide()
    end
end)

optionsPanel.intervalSlider:SetScript("OnValueChanged", function(_, value)
    if optionsPanel.isRefreshing then
        return
    end

    local interval = math.floor(value + 0.5)

    GetSettings().warningInterval = interval
    optionsPanel.intervalValue:SetText(
        string.format("%d seconds", interval)
    )

    ResetHappinessWarningState()
end)

optionsPanel.resetFeedButton:SetScript("OnClick", function()
    ResetFeedWindowPosition()
    PrintMessage("Feed Pet Effect window position reset.")
end)

optionsPanel.resetMendButton:SetScript("OnClick", function()
    ResetMendWindowPosition()
    PrintMessage("Mend Pet window position reset.")
end)

optionsPanel:SetScript("OnShow", function()
    UpdateOptionsPanel()
end)

local function RegisterOptionsPanel()
    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(
            optionsPanel,
            ADDON_NAME
        )

        Settings.RegisterAddOnCategory(category)
        optionsPanel.category = category
        return
    end

    if InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(optionsPanel)
    end
end

local function OpenOptionsPanel()
    UpdateOptionsPanel()

    if optionsPanel.category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(optionsPanel.category.ID)
        return
    end

    if InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(optionsPanel)
        return
    end

    PrintMessage("Unable to open the Options panel in this client.")
end

local commandMenu
local minimapButton

local function ToggleCommandMenu()
    if not commandMenu then
        return
    end
    if commandMenu:IsShown() then
        commandMenu:Hide()
    else
        commandMenu:Show()
        commandMenu:Raise()
    end
end

local function CreateBeastCareCommandMenu()
    if commandMenu then
        return
    end

    local menu = CreateFrame(
        "Frame",
        "BeastCareCommandMenu",
        UIParent,
        "BasicFrameTemplateWithInset"
    )
    menu:SetSize(250, 210)
    menu:SetPoint("CENTER")
    menu:SetFrameStrata("DIALOG")
    menu:SetMovable(true)
    menu:EnableMouse(true)
    menu:RegisterForDrag("LeftButton")
    menu:SetClampedToScreen(true)
    menu:SetScript("OnDragStart", menu.StartMoving)
    menu:SetScript("OnDragStop", menu.StopMovingOrSizing)
    if menu.TitleText then
        menu.TitleText:SetText("BeastCare Commands")
    end

    local function AddMenuButton(name, label, yOffset, callback)
        local button = CreateFrame("Button", name, menu, "UIPanelButtonTemplate")
        button:SetSize(205, 26)
        button:SetPoint("TOP", menu, "TOP", 0, yOffset)
        button:SetText(label)
        button:SetScript("OnClick", callback)
        return button
    end

    AddMenuButton("BeastCareMenuStatus", "Pet Status", -38, ShowPetStatus)
    AddMenuButton("BeastCareMenuAbilities", "Pet Abilities", -70, function()
        ShowPetAbilities(false)
    end)
    AddMenuButton("BeastCareMenuInspect", "Inspect Target Pet", -102, function()
        if BeastCare and BeastCare.InspectTargetPet then
            BeastCare.InspectTargetPet()
        else
            PrintMessage("Pet Inspect module is not available.")
        end
    end)
    AddMenuButton("BeastCareMenuOptions", "BeastCare Options", -134, OpenOptionsPanel)

    local hint = menu:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOM", menu, "BOTTOM", 0, 12)
    hint:SetText("Drag this window to move it.")

    commandMenu = menu
end

local function UpdateMinimapButtonPosition()
    if not minimapButton or not Minimap then
        return
    end

    local settings = GetSettings()
    local angle = math.rad(settings.minimapButtonAngle or 225)
    local radius = 80
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint(
        "CENTER",
        Minimap,
        "CENTER",
        math.cos(angle) * radius,
        math.sin(angle) * radius
    )
end

local function CreateBeastCareMinimapButton()
    if minimapButton or not Minimap then
        return
    end

    local button = CreateFrame("Button", "BeastCareMinimapButton", Minimap)
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:EnableMouse(true)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetMovable(true)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(132162)
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    button.icon = icon

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\Minimap\MiniMap-TrackingBorder")
    border:SetAllPoints(button)

    button.isDragging = false
    button:SetScript("OnDragStart", function(self)
        self.isDragging = true
        self:SetScript("OnUpdate", function(dragButton)
            if not Minimap or not GetCursorPosition then
                return
            end
            local centerX, centerY = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local cursorX, cursorY = GetCursorPosition()
            cursorX, cursorY = cursorX / scale, cursorY / scale
            local dx, dy = cursorX - centerX, cursorY - centerY
            local angle = math.atan2(dy, dx)
            local radius = 80
            dragButton:ClearAllPoints()
            dragButton:SetPoint(
                "CENTER",
                Minimap,
                "CENTER",
                math.cos(angle) * radius,
                math.sin(angle) * radius
            )
            GetSettings().minimapButtonAngle = math.deg(angle)
        end)
    end)
    button:SetScript("OnDragStop", function(self)
        self.isDragging = false
        self:SetScript("OnUpdate", nil)
        self.suppressNextClick = true
        C_Timer.After(0, function()
            if self then
                self.suppressNextClick = false
            end
        end)
    end)
    button:SetScript("OnClick", function(self, mouseButton)
        if self.suppressNextClick then
            return
        end
        if mouseButton == "RightButton" then
            OpenOptionsPanel()
        elseif mouseButton == "LeftButton" then
            ToggleCommandMenu()
        end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("BeastCare")
        GameTooltip:AddLine("Left-click: commands", 1, 1, 1)
        GameTooltip:AddLine("Right-click: options", 1, 1, 1)
        GameTooltip:AddLine("Drag: move button", 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    minimapButton = button
    UpdateMinimapButtonPosition()
end

local function InitializeBeastCareMenu()
    CreateBeastCareCommandMenu()
    CreateBeastCareMinimapButton()
end

-- Timers
local elapsedSinceLastCheck = 0
local elapsedSinceBuffCheck = 0

frame:SetScript("OnUpdate", function(_, elapsed)
    elapsedSinceLastCheck = elapsedSinceLastCheck + elapsed
    elapsedSinceBuffCheck = elapsedSinceBuffCheck + elapsed

    if elapsedSinceLastCheck >= 1 then
        elapsedSinceLastCheck = 0

        CheckPetHappiness()
        CheckPetLoyalty()
    end

    if elapsedSinceBuffCheck >= 0.25 then
        elapsedSinceBuffCheck = 0

        UpdateBuffTimerWindow(
            feedWindow,
            "Feed Pet Effect",
            false
        )

        if GetSettings().mendWindowEnabled then
            UpdateBuffTimerWindow(
                mendWindow,
                "Mend Pet",
                true
            )
        else
            mendWindow:Hide()
        end
    end
end)

SLASH_BEASTCARE1 = "/beastcare"
SLASH_BEASTCARE2 = "/bc"

SlashCmdList["BEASTCARE"] = function(message)
    message = string.lower(message or "")
    message = string.match(message, "^%s*(.-)%s*$")

    local command, argument = string.match(message, "^(%S*)%s*(.-)%s*$")

    command = command or ""
    argument = argument or ""

    if command == "abilities" then
        ShowPetAbilities(false)
        return
    end

    if command == "status" then
        ShowPetStatus()
        return
    end

    if command == "inspect" then
        if BeastCare and BeastCare.InspectTargetPet then
            BeastCare.InspectTargetPet()
        else
            PrintMessage("Pet Inspect module is not available.")
        end

        return
    end

    if command == "settings" then
        ShowSettings()
        return
    end

    if command == "options" then
        OpenOptionsPanel()
        return
    end

    if command == "menu" then
        if not commandMenu then
            InitializeBeastCareMenu()
        end
        ToggleCommandMenu()
        return
    end

    if command == "feedwindow" then
        if argument == "reset" then
            ResetFeedWindowPosition()
            PrintMessage("Feed Pet Effect window position reset.")
            return
        end

        PrintMessage(
            "Use |cffffffff/bc feedwindow reset|r to reset the window position."
        )
        return
    end

    if command == "mendwindow" then
        if argument == "reset" then
            ResetMendWindowPosition()
            PrintMessage("Mend Pet window position reset.")
            return
        end

        PrintMessage(
            "Use |cffffffff/bc mendwindow reset|r to reset the window position."
        )
        return
    end

    if command == "interval" then
        local interval = tonumber(argument)

        if not interval or interval < 5 or interval > 60 then
            PrintMessage("Choose an interval between 5 and 60 seconds.")
            return
        end

        GetSettings().warningInterval = math.floor(interval)
        ResetHappinessWarningState()

        PrintMessage(string.format(
            "Warning interval set to |cffffffff%d seconds|r.",
            GetSettings().warningInterval
        ))
        return
    end

    if command == "warnings" then
        if argument == "on" then
            GetSettings().warningsEnabled = true
            ResetHappinessWarningState()
            PrintMessage("Warnings enabled.")
            return
        end

        if argument == "off" then
            GetSettings().warningsEnabled = false
            ResetHappinessWarningState()
            PrintMessage("Warnings disabled.")
            return
        end

        PrintMessage(
            "Use |cffffffff/bc warnings on|r or |cffffffff/bc warnings off|r."
        )
        return
    end

    if command == "sound" then
        if argument == "on" then
            GetSettings().soundEnabled = true
            PrintMessage("Warning sound enabled.")
            return
        end

        if argument == "off" then
            GetSettings().soundEnabled = false
            PrintMessage("Warning sound disabled.")
            return
        end

        PrintMessage(
            "Use |cffffffff/bc sound on|r or |cffffffff/bc sound off|r."
        )
        return
    end

    if command == "help" then
        ShowHelp()
        return
    end

    PrintMessage(string.format(
        "v%s by %s is running.",
        ADDON_VERSION,
        ADDON_AUTHOR
    ))
    PrintMessage("Type |cffffffff/bc help|r for available commands.")
end

frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("UNIT_HAPPINESS")

frame:SetScript("OnEvent", function(self, event, unit)
    if event == "PLAYER_ENTERING_WORLD" then
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")

        GetSettings()

        LoadWindowPosition(
            feedWindow,
            "feedWindowPosition",
            0,
            -180
        )

        LoadWindowPosition(
            mendWindow,
            "mendWindowPosition",
            0,
            -240
        )

        RegisterOptionsPanel()
        InitializeBeastCareMenu()

        PrintMessage(string.format(
            "v%s by %s loaded.",
            ADDON_VERSION,
            ADDON_AUTHOR
        ))

        if UnitExists("pet") then
            PrintMessage("Active pet detected.")
        else
            PrintMessage("No active pet detected.")
        end

        return
    end

    if event == "UNIT_HAPPINESS" and unit == "pet" then
        CheckPetHappiness()
    end
end)
