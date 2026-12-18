--sound request receival
local function handleSound(message, itemIdentifier)
	local clientCharacterID = tostring(message.ReadString())
	for _, character in pairs(Character.CharacterList) do
		if tostring(character.ID) == clientCharacterID then
			NTCS.HF.GiveItem(character, itemIdentifier)
			break
		end
	end
end

Networking.Receive("NTCS_Eyes.PlayScannerSound", function(message, client)
	handleSound(message, "misc_sfx_selfscan")
end)

Networking.Receive("NTCS_Eyes.PlayScannerSoundFail", function(message, client)
	handleSound(message, "misc_sfx_fail")
end)

Networking.Receive("NTCS_Eyes.PlayBeepSound", function(message, client)
	handleSound(message, "misc_sfx_beep")
end)

--config request receival
Networking.Receive("NTCS_Eyes.GetConfigValue", function(message, client)
	local reply = Networking.Start("NTCS_Eyes.SendConfigValue")
	reply.WriteString(tostring(NTCS.Config.Get("NTCS_Eyes_lightBoost", 0)))
	Networking.Send(reply, client.Connection)
end)
