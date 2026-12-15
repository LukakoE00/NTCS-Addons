-- Taps into Neurotrauma-CS's NPC 'SpeakAboutIssues' patch, to register additional affliction dialogue.
-- Bots call out these conditions over the radio like they do for base NT afflictions.
-- Voicelines are read from localization keys "npcdialogsym.<identifier>_<n>".

local SpeakAboutIssues = LuaUserData.CreateStatic("Neurotrauma.SpeakAboutIssuesPatch", false)

-- Order = priority
local SpeakAfflictions = {
    -- AffIdentifier  MinStrength  #OfLines
    { "necfasc",        1,          3 },
    { "abscess",        1,          3 },
    { "pusgreen",       1,          3 },
    { "pusyellow",      1,          3 },
}

-- Entries are appended after NT's base list, earlier ones are reported first.
for _, Entry in ipairs(SpeakAfflictions) do
    SpeakAboutIssues.AddAfflictionToSpeakAbout(Entry[1], Entry[2], Entry[3])
end
