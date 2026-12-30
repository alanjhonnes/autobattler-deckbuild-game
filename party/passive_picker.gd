extends OptionButton

const Setup = preload("res://party/party_setup.gd")
const Inspect = preload("res://app/inspect.gd")

func _init(setup: Setup, hero: String, changed: Callable) -> void:
	name = "Passive"
	fit_to_longest_item = false
	add_theme_font_size_override("font_size", 14)
	var options := setup.passive_options(hero)
	var passive := setup.equipped_passive(hero)
	if not passive:
		passive = setup.builds[hero].primary.passive
	for title in setup.passive_labels(hero):
		add_icon_item(Inspect.Content.SkillStats.texture("Passive"),title)
	for i in range(1, options.size()):
		get_popup().set_item_tooltip(i, setup.passive_for_copy(options[i]).describe())
	select(options.find(setup.passive_slots.get(hero, "")))
	Inspect.hint(self, passive.title, passive.describe())
	item_selected.connect(func(index: int):
		if setup.equip_passive(hero, options[index]):
			changed.call())
