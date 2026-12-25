extends RefCounted

const BIOMES := ["Verdant Forest", "Ashlands", "Arcane Ruins"]
const GUARDIANS := ["Thorn Matron", "Ember Regent", "Veil Keeper"]
const MODS := ["Accelerated Corruption", "Elite Dominion", "Scarcity", "Ancient Power", "Unstable World"]
const DETAILS := ["20% less exploration", "More elite patrols", "Fewer camps", "Stronger guardians", "Earlier local corruption"]
const DIFFICULTY := ["Normal","Hard","Nightmare"]
const VERSION := 1
var sites: Array[Dictionary] = []
var limit: int
var boss: int
var world_seed: int
var mods: Array
var difficulty: int
var offset: float
var biome_shift: int
var land := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var passes := {}
var bridges: Array[PackedVector2Array] = []

func stream(tag: String) -> RandomNumberGenerator:
  var rng := RandomNumberGenerator.new()
  rng.seed = ("%d/%s" % [world_seed,tag]).hash()
  return rng

static func budget(count: int, mode: int, flags: Array) -> int:
  return ceili((count-1) * [0.6,0.5,0.4][mode] * (0.8 if 0 in flags else 1.0) - 0.000001)

func generate(value: int, count: int, mode: int, flags: Array) -> void:
  world_seed = value
  boss = count
  mods = flags.duplicate()
  difficulty = mode
  limit = budget(count,mode,flags)
  land.seed = stream("relief").randi_range(1,2000000000)
  land.frequency = 0.082
  detail.seed = stream("basins").randi_range(1,2000000000)
  detail.frequency = 0.16
  var rng := stream("graph")
  offset = rng.randf_range(-PI,PI)
  biome_shift = stream("biomes").randi_range(0,2)
  sites.clear()
  passes.clear()
  bridges.clear()
  # Four staggered bands. Equal angular ordering keeps radial trails from crossing.
  var rings: Array = []
  for band in 4:
    var row: Array[int] = []
    var n := count / 4 + int(band < count % 4)
    for i in n:
      var a := offset + TAU * (i + rng.randf_range(-0.15,0.15) + 0.2*(band%2)) / n
      var pos := Vector2.from_angle(a) * (29.0 - 7*band + rng.randf_range(-1.1,1.1))
      if river(pos)<1.05:
        var across := sin(a-river_angle(pos.length()))
        var shift := (1.1-absf(across)*pos.length())/pos.length()
        pos = pos.rotated(shift*signf(across*cos(a-river_angle(pos.length()))))
      row.append(sites.size())
      sites.append(_site(pos,"Battle"))
    rings.append(row)
  sites.append(_site(Vector2.ZERO,"Boss"))
  for band in 4:
    var row: Array = rings[band]
    for i in row.size():
      var id: int = row[i]
      _link(id,row[(i+1)%row.size()])
      if band == 3:
        if i % 2 == 0:
          _link(id,boss)
        continue
      var inner: Array = rings[band+1]
      var closest: int = inner[0]
      for other in inner:
        if sites[id].pos.distance_squared_to(sites[other].pos) < sites[id].pos.distance_squared_to(sites[closest].pos):
          closest = other
      if i == 0 or i % 2 == 1 or rng.randf() < 0.65:
        _link(id,closest)
    if band < 3 and not rings[band+1][0] in sites[row[0]].links:
      _link(row[0],rings[band+1][0])
  sites[0].kind = "Sanctuary"
  var draw := stream("locations")
  for i in range(1,count):
    var roll := draw.randi_range(0,99)
    if roll < (30 if 1 in flags else 14):
      sites[i].kind = "Elite"
    elif roll < 37:
      sites[i].kind = "Treasure"
    elif roll < 46:
      sites[i].kind = "Event"
    elif roll < 55:
      sites[i].kind = "Recruitment"
    elif roll < 64 and not 2 in flags:
      sites[i].kind = "Camp"
  # Reserve an optional guardian in each biome, outside the direct spoke.
  for region in 3:
    var candidates := []
    for band in [2,1,0]:
      for id in rings[band]:
        if id != rings[band][0] and sites[id].region == region:
          candidates.append(id)
      if not candidates.is_empty():
        break
    var chosen: int = candidates[draw.randi_range(0,candidates.size()-1)]
    sites[chosen].kind = "Boss"
  sites[1].kind = "Battle"
  sites[rings[0][-1]].kind = "Treasure"
  sites[rings[1][0]].kind = "Battle"
  sites[rings[2][0]].kind = "Battle"
  sites[rings[3][0]].kind = "Elite"
  sites[[rings[1][0],rings[2][0],rings[3][0]][draw.randi_range(0,2)]].kind = "Recruitment"
  for j in 3:
    sites[rings[3][j+1]].kind = ["Camp","Event","Elite"][j]
  if not 2 in flags:
    sites[2].kind = "Camp"

func _site(pos: Vector2, kind: String) -> Dictionary:
  return {"pos":pos,"kind":kind,"links":[],"region":biome(pos),"arrival":arrival(pos)}

func _link(a: int,b: int) -> void:
  sites[a].links.append(b)
  sites[b].links.append(a)

func biome(p: Vector2) -> int:
  var angle := p.angle() - offset + 0.42 + 0.32*land.get_noise_2dv(p)
  return (floori(fposmod(angle,TAU)*3.0/TAU)+biome_shift)%3

# Sample the relief along the ray from the citadel. Positive travel cost
# makes the front advance continuously, with ridges resisting its spread.
func arrival(p: Vector2) -> float:
  var cost := 0.0
  for i in range(1,9):
    cost += 1.0 + land.get_noise_2dv(p*i/8.0)*0.95
  return clampf(cost*p.length()/272.0*(0.74 if 4 in mods else 1.0),0,1)

func river(p: Vector2) -> float:
  var r := p.length()
  return absf(sin(p.angle()-river_angle(r)))*r

func river_angle(r: float) -> float:
  return offset+0.65+0.13*sin(r*0.28+offset)+0.12*land.get_noise_1d(r)

# Compute the trail once per visible edge. Prefer a nearby saddle to climbing
# a peak. Quantized samples also lower the terrain along the selected pass.
func trail(a: int,b: int) -> PackedVector2Array:
  var start: Vector2 = sites[a].pos
  var end: Vector2 = sites[b].pos
  var axis := (end-start).normalized().orthogonal()
  var path := PackedVector2Array()
  var bend := 0.0
  var cost := INF
  for amount in [0.0,-0.65,0.65,-1.3,1.3]:
    var total := absf(amount)
    for k in range(1,10):
      var p: Vector2 = start.lerp(end,k*0.1)+axis*sin(PI*k*0.1)*amount
      total += maxf(0,raw_height(p)-1.8)+float(river(p)<0.8)
    if total < cost:
      cost = total
      bend = amount
  var steps := ceili(start.distance_to(end)*4)
  for k in steps+1:
    var t := float(k)/steps
    var q := start.lerp(end,t)+axis*sin(PI*t)*bend
    path.append(q)
    passes[Vector2i((q/0.68).round())] = true
  # Span actual changes of bank, leaving trails alongside the river alone.
  for i in range(1,path.size()):
    var p := path[i]
    var prev := path[i-1]
    if p.length() < 3.8 or sin(p.angle()-river_angle(p.length()))*sin(prev.angle()-river_angle(prev.length())) >= 0:
      continue
    var first := i-1
    var last := i
    while first > 0 and river(path[first]) < 0.82:
      first -= 1
    while last < steps and river(path[last]) < 0.82:
      last += 1
    bridges.append(PackedVector2Array([path[first],path[last]]))
  return path

func elevation(p: Vector2) -> float:
  var h := raw_height(p)
  if passes.has(Vector2i((p/0.68).round())):
    h = minf(h,1.95)
  return h

func raw_height(p: Vector2) -> float:
  var r := p.length()
  var noise := land.get_noise_2dv(p)
  var ridge := pow(maxf(0,noise+0.22),2)*8.5
  var top := 1.4 + ridge + 0.48*detail.get_noise_2dv(p)
  var channel := smoothstep(0.38,1.55,river(p)) if r > 3 else 1.0
  var coast := smoothstep(31,38,r+noise*3)
  return lerpf(lerpf(0.47-r*0.016,top,channel),-1.6,coast)

func tier(threat: int) -> int:
  return mini(4,threat*4/limit)

func corrupted(id: int, threat: int) -> bool:
  return id != boss and sites[id].kind in ["Battle","Elite","Boss"] and sites[id].arrival <= float(threat)/limit

func distance(id: int, cleared: Array) -> int:
  if id in cleared:
    return 0
  var result := 3
  for neighbor in sites[id].links:
    if neighbor in cleared:
      return 1
    for next in sites[neighbor].links:
      if next in cleared:
        result = 2
  return result

func title(id: int) -> String:
  if id == boss:
    return "Heart of Corruption"
  return GUARDIANS[sites[id].region] if sites[id].kind == "Boss" else sites[id].kind

func layout() -> Array:
  var records := []
  for site in sites:
    records.append([site.kind,site.region,site.pos.x,site.pos.y,site.arrival,site.links.duplicate()])
  return records

# Saves retain the generated topology. A generator change must not silently
# move a player to a different route or turn a visited camp into a battle.
func matches_layout(records: Array) -> bool:
  if sites.size() != records.size():
    return false
  for i in records.size():
    var row = records[i]
    var site := sites[i]
    if not row is Array or row.size()!=6 or row[0]!=site.kind or row[1]!=site.region:
      return false
    for j in [2,3,4]:
      if typeof(row[j]) not in [TYPE_INT,TYPE_FLOAT]:
        return false
    if not site.pos.is_equal_approx(Vector2(row[2],row[3])) or not is_equal_approx(site.arrival,row[4]):
      return false
    if not row[5] is Array or row[5].size()!=site.links.size():
      return false
    for k in site.links.size():
      if site.links[k]!=row[5][k]:
        return false
  return true
