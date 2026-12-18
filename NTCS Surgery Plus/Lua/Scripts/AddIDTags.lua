TagsToAdd = { "id_medic", "id_medical", "id_medicaldoctor", "med" }

function upgradeIDCard(instance, ptable)
	local item = instance.item
	if item.HasTag("jobid:surgeon") then
		local updated = false

		-- jobid:medicaldoctor is no longer added: a card must have only one jobid tag
		-- (see IdCardJobTag.lua). Access checks accept id_medical / med instead.

		for i in TagsToAdd do
			if not item.HasTag(i) then
				item.AddTag(i)
				updated = true
			end
		end

		if updated and SERVER then
			Networking.CreateEntityEvent(
				item,
				Item.ChangePropertyEventData(item.SerializableProperties[Identifier("Tags")], item)
			)
		end
	end
end

-- jobid:surgeon
--id_medicaldoctor or jobid:medicaldoctor or id_medic
Hook.Patch("Barotrauma.Items.Components.IdCard", "OnItemLoaded", upgradeIDCard, Hook.HookMethodType.After)

Hook.Patch("Barotrauma.Items.Components.IdCard", "Initialize", upgradeIDCard, Hook.HookMethodType.After)
