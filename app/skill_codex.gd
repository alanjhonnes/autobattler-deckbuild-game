extends "res://app/screen.gd"

signal back
const Knowledge = preload("res://app/skill_knowledge.gd")
const Library = preload("res://party/skill_library.gd")
const Inspect = preload("res://app/inspect.gd")
const Actor = preload("res://combat/view/pixel_actor.gd")
const ACTIVATION := ["Weapon","Spell","Instant"]
const STATES := ["All states","Discovered","Undiscovered","New"]
const SORTS := ["Profession","Alphabetical","Discovery","Energy cost","Cooldown"]
var knowledge: Knowledge
var tips := Inspect.new()
var search := LineEdit.new()
var filters: Array[OptionButton] = []
var groups: Array[StringName] = [&""]
var weapons: Array[WeaponDefinition] = []
var profession: StringName = &""
var selected: StringName = &""
var visible_ids: Array[StringName] = []
var navigation := Control.new()
var scroll := ScrollContainer.new()
var rows := Control.new()
var detail := ScrollContainer.new()
var body := VBoxContainer.new()
var right := 0.
var row_width := 0.
var step := 0.
var templates: Dictionary


func _ready() -> void:
  templates = knowledge.catalog.playable()
  if knowledge.known:
    selected = knowledge.known.front()
  for option in knowledge.catalog.professions:
    groups.append(option.id)
    for weapon in option.weapons:
      if weapon not in weapons:
        weapons.append(weapon)
  groups.append(&"Shared")
  add_child(tips)
  tips.pinned.connect(_on_pin)
  button(self,"Back","‹   Main menu",Rect2(28,26,146,46),back.emit)
  search.name = "Search"
  search.placeholder_text = "Search skills, effects or attributes"
  search.clear_button_enabled = true
  search.add_theme_stylebox_override("normal",frame(PANEL,EDGE))
  search.add_theme_stylebox_override("focus",frame(PANEL,GOLD))
  for mode in ["normal","focus"]:
    var box_style := search.get_theme_stylebox(mode)
    box_style.content_margin_left = 12
    box_style.content_margin_right = 10
  search.text_changed.connect(func(_value): _filter())
  add_child(search)
  var names := ["All weapons","No requirement"]
  for weapon in weapons:
    names.append(weapon.title)
  for choices in [STATES,["All interactions"]+Library.INTERACTIONS.slice(1),["All activations"]+ACTIVATION,names,SORTS]:
    var picker := OptionButton.new()
    picker.name = ["Discovery","Interaction","Activation","Weapon","Sort"][filters.size()]
    for choice in choices:
      picker.add_item(choice)
    style(picker)
    picker.add_theme_font_size_override("font_size",15)
    picker.item_selected.connect(func(_index): _filter())
    filters.append(picker)
    add_child(picker)
  button(self,"Clear","Clear filters",Rect2(0,0,130,42),_clear)
  navigation.name = "Professions"
  add_child(navigation)
  scroll.name = "Results"
  rows.name = "Rows"
  detail.name = "Details"
  body.add_theme_constant_override("separation",6)
  for container in [scroll,detail]:
    container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    container.follow_focus = true
    add_child(container)
  scroll.add_child(rows)
  detail.add_child(body)
  get_viewport().size_changed.connect(_layout)
  _layout()
  $Back.grab_focus()


func _layout() -> void:
  fit_screen(864,1360)
  right = size.x-clampf(size.x*.32,430,600)
  step = (size.y-276)/groups.size()
  navigation.position = Vector2(40,211)
  navigation.size = Vector2(248,step*groups.size())
  scroll.position = Vector2(328,211)
  scroll.size = Vector2(right-357,size.y-276)
  row_width = scroll.size.x-18
  detail.position = Vector2(right+20,211)
  detail.size = Vector2(size.x-right-62,size.y-276)
  body.custom_minimum_size.x = detail.size.x-18
  var x := size.x-158
  $Clear.position = Vector2(x,99)
  for i in range(filters.size()-1,-1,-1):
    var width: float = [166,171,162,204,173][i]
    x -= width+10
    filters[i].position = Vector2(x,99)
    filters[i].size = Vector2(width,42)
  search.position = Vector2(28,99)
  search.size = Vector2(x-38,42)
  _navigation()
  _refresh()


func _empty(node: Node) -> void:
  for child in node.get_children():
    node.remove_child(child)
    child.queue_free()


func _navigation() -> void:
  _empty(navigation)
  for i in groups.size():
    var key := groups[i]
    var title := "All skills" if not key else ("Shared" if key == &"Shared" else knowledge.catalog.find_profession(key).title)
    var b := button(navigation,"All" if not key else String(key),"",Rect2(0,i*step,248,step-7),_category.bind(key))
    if templates.has(key):
      var actor := Actor.new()
      actor.profile = templates[key].appearance
      actor.weapon = templates[key].equipment
      actor.scale = Vector2.ONE*.32
      actor.position = Vector2(30,step*.5+17)
      b.add_child(actor)
    else:
      caption(b,"✦" if key else "◈",Rect2(18,step*.5-23,38,34),GOLD,25)
    caption(b,title,Rect2(65,step*.5-25,130,26),IVORY,17,true)
    b.draw.connect(_progress_bar.bind(b,key))
    var count := caption(b,"",Rect2(181,step*.5-25,54,26),MUTED,14)
    count.name = "Count"
    count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
  _update_counts()


func _progress_bar(b: Button, key: StringName) -> void:
  var c := knowledge.progress(key)
  var start := Vector2(65,step*.5+10)
  b.draw_rect(Rect2(start,Vector2(169,4)),EDGE)
  b.draw_rect(Rect2(start,Vector2(169*c.x/float(maxi(1,c.y)),4)),GOLD if c.x == c.y else MINT)


func _update_counts() -> void:
  for i in groups.size():
    var key := groups[i]
    var b := navigation.get_child(i) as Button
    style(b,false,key == profession)
    b.queue_redraw()
    var count := knowledge.progress(key)
    var total := b.get_node("Count") as Label
    total.text = "%d / %d" % [count.x,count.y]
    total.add_theme_color_override("font_color",GOLD if count.x == count.y else MINT)
  queue_redraw()


func _category(key: StringName) -> void:
  if profession != key:
    preload("res://app/screen.gd").enter(scroll,"tab")
  profession = key
  _update_counts()
  _filter()


func _clear(id: StringName = &"") -> void:
  search.text = ""
  for f in filters:
    f.select(0)
  profession = &""
  selected = id
  _update_counts()
  _filter()
  if id:
    _select(id)


func _filter() -> void:
  scroll.scroll_vertical = 0
  _refresh()


func _accept(id: StringName, rule: SkillRule) -> bool:
  var skill := rule.skill
  if profession and knowledge.group(skill) != profession:
    return false
  match filters[0].selected:
    1:
      if not knowledge.is_discovered(id): return false
    2:
      if knowledge.is_discovered(id): return false
    3:
      if not knowledge.is_new(id): return false
  if filters[2].selected and skill.timing != filters[2].selected-1:
    return false
  var w := filters[3].selected
  if (w == 1 and skill.weapon) or (w > 1 and skill.weapon != weapons[w-2]):
    return false
  return Library.matches(skill,Library.Content.summary(skill,rule),search.text,filters[1].selected)


func _order(skill: SkillDefinition) -> float:
  match filters[4].selected:
    0: return groups.find(knowledge.group(skill))
    2: return 0 if knowledge.is_new(skill.id) else (1 if knowledge.is_discovered(skill.id) else 2)
    3: return skill.energy_cost
    4: return skill.cooldown
  return 0


func _before(left: StringName, right_id: StringName) -> bool:
  var a := knowledge.entries[left].skill
  var b := knowledge.entries[right_id].skill
  return a.title.naturalnocasecmp_to(b.title)<0 if _order(a)==_order(b) else _order(a)<_order(b)


func _info(id: StringName) -> Dictionary:
  var rule := knowledge.entries[id]
  var data := Library.Content.describe(rule.skill,null,rule,false)
  data.extra = "Discovered   ·   Base values" if knowledge.is_discovered(id) else _hint(id)
  data.codex_id = id
  return data


func _hint(id: StringName) -> String:
  return knowledge.catalog.discovery_hints.get(id,"Use %s successfully in battle to discover it. Practice allows all skills." % knowledge.entries[id].skill.title)


func _refresh() -> void:
  _empty(rows)
  visible_ids.clear()
  for id in knowledge.entries:
    if _accept(id,knowledge.entries[id]):
      visible_ids.append(id)
  visible_ids.sort_custom(_before)
  if selected not in visible_ids:
    selected = visible_ids.front() if visible_ids else &""
  var columns := maxi(1,floori(row_width/500.))
  var width := floorf(row_width/columns)
  for i in visible_ids.size():
    var id := visible_ids[i]
    var skill := knowledge.entries[id].skill
    var info := _info(id)
    var bounds := Rect2((i%columns)*width,floori(i/float(columns))*74,width-6,68)
    var item := Library.row(self,rows,String(id),bounds,_select.bind(id),skill,info.body,true)
    var known := knowledge.is_discovered(id)
    if not known:
      item.get_node("Icon").modulate = Color(.65,.69,.78,.78)
      item.get_node("Title").add_theme_color_override("font_color",Color("b8c5d8"))
    var state := "NEW" if knowledge.is_new(id) else ("✓  Known" if known else "Undiscovered")
    var tag := caption(item,state,Rect2(bounds.size.x-137,6,122,23),GOLD if knowledge.is_new(id) else (MINT if known else MUTED),14)
    tag.name = "State"
    tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    if not known:
      var lock := Control.new()
      lock.position = Vector2(bounds.size.x-126,17)
      lock.mouse_filter = MOUSE_FILTER_IGNORE
      item.add_child(lock)
      lock.draw.connect(func():
        lock.draw_arc(Vector2(0,-1),4,PI,TAU,12,MUTED,2,true)
        lock.draw_rect(Rect2(-6,-1,12,8),MUTED)
        lock.draw_circle(Vector2(0,2),1.5,DEEP))
    var group := knowledge.group(skill)
    var tint: Color = templates[group].appearance.tint if templates.has(group) else GOLD
    caption(item,skill.profession.title if skill.profession else "Shared",Rect2(72,46,84,20),tint,13)
    Library.Content.SkillStats.summary(item,info.metrics,Vector2(157,45))
    Inspect.bind(item,info)
  rows.custom_minimum_size = Vector2(row_width,ceilf(visible_ids.size()/float(columns))*74)
  if visible_ids.is_empty():
    caption(rows,"No matching skills. Try clearing filters.",Rect2(10,15,row_width-20,38),MUTED,17)
  _details()


func _select(id: StringName) -> void:
  selected = id
  if knowledge.is_new(id):
    knowledge.mark_inspected(id)
    _update_counts()
    if filters[0].selected == 3 or filters[4].selected == 2:
      # Keep the inspected skill open when it leaves the New results.
      _refresh()
      selected = id
    else:
      var tag := rows.get_node(String(id)+"/State") as Label
      tag.text = "✓  Known"
      tag.add_theme_color_override("font_color",MINT)
  _details()
  if rows.has_node(String(id)):
    var item := rows.get_node(String(id)) as Button
    item.grab_focus()
    _reveal.call_deferred(id)


func _reveal(id: StringName) -> void:
  # Filter changes resize the scroll range during the container layout pass.
  if not is_inside_tree(): return
  await get_tree().process_frame
  if is_inside_tree() and selected == id and rows.has_node(String(id)):
    var item := rows.get_node(String(id)) as Button
    var top := item.position.y
    var bottom := top+item.size.y
    if top < scroll.scroll_vertical or bottom > scroll.scroll_vertical+scroll.size.y:
      scroll.scroll_vertical = maxi(0,roundi(top-(scroll.size.y-item.size.y)*.5))


func _text(value: String, color: Color, px := 16) -> void:
  var line := Label.new()
  line.text = value
  line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
  line.add_theme_color_override("font_color",color)
  line.add_theme_font_size_override("font_size",px)
  body.add_child(line)


func _section(title: String, value: String) -> void:
  if value.is_empty(): return
  body.add_child(HSeparator.new())
  _text(title,GOLD,13)
  _text(value,IVORY)


func _scaling(skill: SkillDefinition) -> String:
  var lines := PackedStringArray()
  for binding in skill.bindings():
    if binding.parameter.formula:
      lines.append(binding.label() + binding.parameter.rule_text())
      for term in binding.parameter.formula.terms:
        if not term.scaling: continue
        for attribute in term.scaling.weights:
          var gain: float = term.scaling.gain * term.scaling.weights[attribute]
          var growth := "%+.3f" % gain if term.scaling_mode == FormulaTerm.ScalingMode.FIXED else "%+.2f%%" % (gain * 100)
          lines.append("%s   %s per rank on %s" % [attribute,growth,term.describe()])
    var scaling := binding.rule
    if not scaling: continue
    var value := binding.label()
    for attr in scaling.weights:
      var percent: float = scaling.gain*scaling.weights[attr]*100
      lines.append("%s   %+.1f%% %s per rank" % [attr,percent,value])
  return "\n".join(lines)


func _details() -> void:
  for item in rows.get_children():
    if item is Button: style(item,false,StringName(item.name)==selected)
  _empty(body)
  detail.scroll_vertical = 0
  queue_redraw()
  if not selected: return
  var rule := knowledge.entries[selected]
  var skill := rule.skill
  var info := _info(selected)
  var head := Control.new()
  head.custom_minimum_size.y = 67
  body.add_child(head)
  Library.icon(head,skill,Vector2(32,34),1.48)
  caption(head,skill.title,Rect2(78,1,344,36),IVORY,24,true)
  caption(head,info.kind,Rect2(78,36,335,26),skill.visual.tint,15)
  _text(info.extra,MINT if knowledge.is_discovered(selected) else GOLD,15)
  Library.Content.SkillStats.details(body,info.metrics)
  var target := skill.targeting.label(skill.targets_ally)
  if not target:
    target = "Self" if skill.targeting.pattern == TargetSelector.Pattern.SELF else ("One ally" if skill.targets_ally else "One enemy")
  var effects := PackedStringArray()
  for effect in skill.effects:
    effects.append(effect.describe())
  var types := SkillTypeRegistry.labels(skill.type_flags)
  if types: effects.insert(0,"Types: " + types)
  _section(ACTIVATION[skill.timing].to_upper()+"   /   "+target.to_upper()," · ".join(effects))
  _section("AUTOMATIC USE",rule.describe() if rule.describe() else "When ready and a valid target is available.")
  _section("ATTRIBUTES   /   RANK 0",_scaling(skill))
  _section("STATUS EFFECTS",info.glossary)
  var pin := button(body,"Pin","Pin for comparison",Rect2(),_pin)
  pin.custom_minimum_size.y = 42
  var links := HFlowContainer.new()
  links.name = "Links"
  for other in knowledge.entries.values():
    if not Library.related(skill,other.skill): continue
    var link := button(links,"Link_"+String(other.skill.id),"  "+other.skill.title+"  →  ",Rect2(),_clear.bind(other.skill.id))
    link.custom_minimum_size.y = 34
  if links.get_child_count():
    _text("RELATED SKILLS",GOLD,13)
    body.add_child(links)
  else:
    links.free()


func _pin() -> void:
  tips.pin_snapshot(_info(selected),body.get_node("Pin"))


func _on_pin(info: Dictionary) -> void:
  var id: StringName = info.codex_id
  if knowledge.is_new(id):
    knowledge.mark_inspected(id)
    _update_counts()
    _refresh.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
  if event.is_action_pressed("ui_cancel"):
    if search.has_focus(): search.release_focus()
    else: back.emit()
    get_viewport().set_input_as_handled()


func _draw() -> void:
  box(0,0,size.x,size.y,Color("0b1220"))
  box(0,0,size.x,84,DEEP)
  label(196,59,"Skill Codex",32,IVORY,true)
  var count := knowledge.progress()
  var ratio := count.x/float(maxi(1,count.y))
  label(size.x-446,39,"%d / %d discovered" % [count.x,count.y],18,IVORY,true)
  label(size.x-118,39,"%d%%" % roundi(100*ratio),18,GOLD,false,86,HORIZONTAL_ALIGNMENT_RIGHT)
  box(size.x-446,55,414,6,EDGE)
  box(size.x-446,55,414*ratio,6,GOLD)
  for panel in [Rect2(28,159,272,size.y-213),Rect2(314,159,right-328,size.y-213),Rect2(right,159,size.x-right-28,size.y-213)]:
    draw_style_box(frame(PANEL,EDGE),panel)
  label(44,192,"Professions",20,IVORY,true)
  label(330,192,"Skill library",20,IVORY,true)
  label(right-285,191,"%d results    ·    Sort by %s" % [visible_ids.size(),SORTS[filters[4].selected].to_lower()],14,MUTED,false,250,HORIZONTAL_ALIGNMENT_RIGHT)
  label(right+20,192,"Skill details",20,IVORY,true)
  label(30,size.y-20,"Discovery save failed. Progress may be lost." if knowledge.save_error else "Select a skill to inspect it.    Alt   Glossary     ·     Alt + P   Pin comparison",15,ROSE if knowledge.save_error else MUTED)
  label(size.x-242,size.y-20,"Esc    /    Main menu",15,MUTED,false,210,HORIZONTAL_ALIGNMENT_RIGHT)
