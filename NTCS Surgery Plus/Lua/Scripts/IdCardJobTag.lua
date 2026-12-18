-- Older versions of AddIDTags.lua gave surgeon cards a second job tag,
-- jobid:medicaldoctor. When someone wears another person's card with their face
-- hidden, the game reads the card's tags into a table for the disguise, and two
-- jobid tags crash the game. Those cards are still in saves, so remove the extra tag
-- when a card loads.
--
-- This runs on the server and on every client, and each machine cleans its own copy.
-- New cards will only have the surgeon jobid and should be unaffected by this hook

Hook.Patch("Barotrauma.Items.Components.IdCard", "OnItemLoaded", function(instance, ptable)
	local item = instance.item
	if item.HasTag("jobid:surgeon") and item.HasTag("jobid:medicaldoctor") then
		item.RemoveTag(Identifier("jobid:medicaldoctor"))
	end
end, Hook.HookMethodType.After)
