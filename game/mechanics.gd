extends RefCounted
## Read-only consumers call build() once outside the combat loop. No change to simulation or AI.
const Catalog = preload("res://game/mechanic_catalog.gd")
const Heroes = preload("res://heroes_db.gd")
const Items = preload("res://items_db.gd")
const Runes = preload("res://game/runes_db.gd")
const Passive = preload("res://game/passive.gd")
const Maps = preload("res://game/maps.gd")
const STATUS := ["direct", "wire", "engine"]
const RELATIONS := ["provides", "requires", "counters", "countered_by", "benefits", "costs"]
const ANSWERS := {
	"cleanse":"slow silence root taunt grievous expose charged mark armor_break",
	"strong_cleanse":"stun", "unslow":"slow", "silence":"cast charge", "taunt":"charge",
	"root":"moving", "stun":"attack charge cast", "barrier":"basic_hit damage", "dr":"phys magic pure",
	"invuln":"spell attack", "def":"phys", "res":"magic", "grievous":"heal barrier",
}

static func _words(s: String) -> Array:
	return Array(s.split(" ", false))

static func _add(a: Array, values: Array) -> void:
	for value in values:
		if not a.has(value):
			a.append(value)

static func register_term(book: Dictionary, id: String, term: Dictionary) -> bool:
	if not id.is_valid_identifier() or book.terms.has(id) or not _valid_term(term):
		return false
	book.terms[id] = term.duplicate(true)
	return true

static func _valid_term(term) -> bool:
	if not term is Dictionary or term.get("status") not in STATUS:
		return false
	for field in ["name", "axis", "source", "observation"]:
		if not term.get(field) is String or term[field].strip_edges().is_empty():
			return false
	return true

static func _row(name: String, source: String) -> Dictionary:
	return {"name":name, "source":source, "provides":[], "requires":[], "counters":[], "countered_by":[],
		"benefits":[], "costs":[], "limits":"", "metrics":[], "cadence":{}, "operations":[]}

static func _answers(row: Dictionary) -> void:
	for value in row.provides:
		if ANSWERS.has(value):
			_add(row.counters, _words(ANSWERS[value]))

static func _row_errors(book: Dictionary, id: String, row) -> Array:
	var errors := []
	if id.is_empty() or not row is Dictionary:
		return ["invalid record " + id]
	for key in ["name", "source", "limits"]:
		if not row.get(key) is String or row[key].strip_edges().is_empty():
			errors.append(id + " missing " + key)
	for key in RELATIONS:
		if not row.get(key) is Array:
			errors.append(id + " invalid " + key)
			continue
		var seen := {}
		for term in row[key]:
			var entry = book.terms.get(term)
			if seen.has(term) or not _valid_term(entry) or entry.status != "direct":
				errors.append("%s %s unresolved/duplicate %s" % [id, key, term])
			elif key == "benefits" and entry.axis != "attribute":
				errors.append(id + " invalid attribute " + term)
			seen[term] = true
	for key in ["provides", "metrics"]:
		if not row.get(key) is Array or row[key].is_empty():
			errors.append(id + " empty " + key)
	if not row.get("operations") is Array or not row.get("cadence") is Dictionary or row.cadence.is_empty():
		errors.append(id + " missing operations or cadence")
	return errors

## Extension records must use supported terms and cannot replace an existing record.
static func register_record(book: Dictionary, id: String, row: Dictionary) -> bool:
	if book.records.has(id) or not _row_errors(book, id, row).is_empty():
		return false
	book.records[id] = row.duplicate(true)
	return true

static func _effects(row: Dictionary, effects: Array, path := "effects") -> void:
	for i in effects.size():
		var e: Dictionary = effects[i]
		var op: String = e["do"]
		if op in ["fx", "sfx", "shake"]:
			continue
		var here := "%s[%d]" % [path, i]
		var work := {"path":here}
		for k in e:
			if k not in ["then", "each", "col"]:
				work[k] = e[k]
		row.operations.append(work.duplicate(true))
		match op:
			"damage":
				_add(row.provides, ["spell", "damage", "skill_hit", e.get("dtype", "magic")])
			"buff":
				_add(row.provides, [e["id"]])
			"cleanse":
				_add(row.provides, ["cleanse"])
				if e.get("strong", false):
					_add(row.provides, ["strong_cleanse"])
			"barrier":
				_add(row.provides, ["barrier", "shield"])
			"banish":
				_add(row.provides, ["banish", "invuln"])
			"zone":
				_add(row.provides, ["zone", "pulse"])
				if e.get("follow", false):
					_add(row.provides, ["follow"])
			"shot":
				_add(row.provides, ["shot"])
				if e.get("pierce", false):
					_add(row.provides, ["pierce"])
			_:
				_add(row.provides, [op])
		if op in ["stun", "root", "silence", "taunt", "pull"]:
			_add(row.provides, ["control"])
		if op in ["damage", "heal", "barrier"]:
			_add(row.benefits, ["pow"])
		for a in ["atk", "hp"]:
			if (e.get("amt") is Dictionary and e["amt"].has(a)) or e.has("amt_" + a):
				_add(row.benefits, [a])
		for f in ["on", "at"]:
			if e.has(f):
				_add(row.provides, [e[f]])
		for nested in ["then", "each"]:
			if e.has(nested):
				_effects(row, e[nested], here + "." + nested)

static func _basic(hero: Dictionary) -> Dictionary:
	var row := _row("普攻", "hero.gd#_fire_attack")
	row.provides = ["attack", "basic_hit", "phys", "melee" if hero.melee else "ranged"]
	row.benefits = _words("atk as ls range ms" if hero.melee else "atk as ls range pspd")
	row.limits = "扇面朝向与贴身距离" if hero.melee else "弹道可走位躲开，墙体阻挡"
	row.metrics = ["atk_fired", "atk_hit", "by_atk"]
	row.cadence = {"base_interval":hero.stats.interval, "windup":hero.atk_point, "backswing":hero.backswing}
	row.operations = [{"range":hero.range, "arc":hero.get("arc", 0), "speed":hero.proj_speed}]
	return row

## Pass live hero.sdef[slot] for the tuned data including patched nested effects.
## Values are definitions, not final damage predictions or dynamic remaining cooldowns.
static func skill(hid: String, slot: String, st: Dictionary) -> Dictionary:
	var row := _row(st.name, "heroes_db.gd#HEROES." + hid + ".skills." + slot)
	row.metrics = ["by_" + slot]
	if st.has("rule"):
		var key: String = st.rule
		var cfg: Array = Catalog.RULES.get(key, [])
		if cfg.is_empty():
			return row
		row.rule = key
		row.provides = _words(cfg[0])
		row.requires = _words(cfg[1])
		row.countered_by = _words(cfg[2])
		row.benefits = _words(cfg[3])
		row.metrics = ["e_proc"] + _words(cfg[4])
		row.limits = cfg[5]
		row.cadence = {"icd":st.icd, "window":st.get("window", 0), "duration":st.get("dur", 0)}
		row.costs = ["internal_cd"]
		row.hooks = Passive.LISTEN.get(key, []).duplicate()
		if key in Passive.ATTACK_RULES:
			row.hooks.append("basic_hit")
		if key == "fault":
			row.hooks.append("break")
		row.operations = [st.duplicate(true)]
		if "spell" in row.provides:
			_add(row.provides, ["damage", "skill_hit"])
		row.runtime = "game/passive.gd"
	else:
		if st.type != "passive":
			row.provides = ["cast", "cast_" + slot, st.ind]
			row.costs = ["mana"]
			row.benefits = ["cdr", "mana", "mpr"]
			row.cadence = {"cooldown":st.cd, "mana":st.mana, "windup":st.get("cast_point", 0.15)}
			row.limits = "施法前摇、法力、冷却和落点限制"
			row.cast_range = st.get("range", 0)
			if st.has("charge"):
				row.cadence.charge = st.charge.duplicate()
				_add(row.provides, ["charge"])
				_add(row.countered_by, ["silence", "stun", "taunt"])
		if st.has("effects"):
			row.runtime = "kit_data.gd#_do"
			_effects(row, st.effects)
		elif Catalog.CUSTOM.has(hid):
			var custom: Array = Catalog.CUSTOM[hid][slot]
			row.runtime = "kit_" + hid + ".gd"
			_add(row.provides, _words(custom[0]))
			_add(row.benefits, _words(custom[1]))
			row.limits = custom[2]
			if "spell" in row.provides and slot != "e":
				_add(row.provides, ["skill_hit"])
			row.operations = [st.duplicate(true)]
			if slot == "e":
				row.requires = ["basic_hit", "mark"] if hid == "blade" else ["basic_hit"]
				row.cadence = {"trigger":"mark_hit_or_slash"} if hid == "blade" else {"every":4, "after_cast":true}
			elif hid == "drift" and slot == "q":
				row.requires = ["charged"]
		if "heal" in row.provides:
			row.metrics.append("heal_done")
		if "shot" in row.provides:
			_add(row.metrics, ["shot_fired", "shot_hit"])
		if "delay" in row.provides:
			_add(row.metrics, ["tele_hit"])
	_answers(row)
	return row

static func item(id: String) -> Dictionary:
	var it: Dictionary = Items.DB[id]
	var row := _row(it.name, "items_db.gd#DB." + id)
	row.costs = ["gold", "slot", "branch"]
	row.limits = "同族占一格，升级替换前级。%s" % it.note
	row.cadence = {"equipped":true, "special":it.special.duplicate(true)}
	row.shop = {"family":it.fam, "level":it.lv, "from":it.from, "to":it.to.duplicate(), "step":it.step, "total":it.cost}
	row.metrics = ["by_item", "taken_phys", "taken_magic", "heal_done"]
	row.stats = it.stats.duplicate()
	_add(row.provides, it.stats.keys())
	for k in it.special:
		var desc: Array = Catalog.SPECIAL.get(k, [])
		if desc.is_empty():
			continue
		var op := {"field":k, "value":row.cadence.special[k], "source":desc[3],
			"provides":_words(desc[0]), "requires":_words(desc[1]), "counters":_words(desc[2])}
		if k == "aura":
			_add(op.provides, it.special[k].keys())
		for f in ["provides", "requires", "counters"]:
			_add(row[f], op[f])
		row.operations.append(op)
	_answers(row)
	return row

static func build() -> Dictionary:
	var book := {"schema":1, "terms":{}, "records":{}, "heroes":{}, "errors":[]}
	for group in Catalog.GROUPS:
		for id in group[4]:
			var term := {"name":group[4][id], "axis":group[0], "status":group[1], "source":group[2], "observation":group[3]}
			if not register_term(book, id, term):
				book.errors.append("invalid or duplicate term " + id)
	for route in Catalog.ROUTES:
		for key in _words(Catalog.ROUTES[route]):
			if not book.terms.has(key):
				book.errors.append("unknown source route " + key)
				continue
			book.terms[key].source = route
	for id in Heroes.ORDER:
		var hero: Dictionary = Heroes.HEROES[id]
		var profile := {"role":hero.role, "title":hero.title, "name":hero.short, "stats":hero.stats.duplicate(),
			"skills":[], "benefits":[], "signatures":[], "shard":hero.get("shard_note", ""), "scepter":hero.get("scepter_note", "")}
		for sig in Runes.SIGNATURES:
			if Runes.SIGNATURES[sig].hero == id:
				profile.signatures.append(sig)
		for slot in ["atk", "w", "q", "e", "r"]:
			var path: String = "hero/" + id + "/" + slot
			var row := _basic(hero) if slot == "atk" else skill(id, slot, hero.skills[slot])
			book.records[path] = row
			profile.skills.append(path)
			_add(profile.benefits, row.benefits)
		book.heroes[id] = profile
	for id in Items.ORDER:
		book.records["item/" + id] = item(id)
	return book

## Return evidence, never a pick score. A link is neither a guaranteed proc nor a sufficient condition.
static func links(provider: Dictionary, consumer: Dictionary) -> Dictionary:
	var result := {"supports":[], "counters":[], "benefits":[]}
	for term in provider.provides:
		if term in consumer.requires:
			_add(result.supports, [term])
		if term in consumer.benefits:
			_add(result.benefits, [term])
		if term in consumer.countered_by:
			_add(result.counters, [term])
	for term in provider.counters:
		if term in consumer.provides or term in consumer.requires:
			_add(result.counters, [term])
	return result

static func find(book: Dictionary, relation: String, term: String, prefix := "") -> Array:
	var out := []
	if relation not in RELATIONS or not book.terms.has(term):
		return out
	for key in book.records:
		if key.begins_with(prefix) and term in book.records[key][relation]:
			out.append(key)
	return out

## Draft / tactical inspection only. Preserve role, source and target-side distinctions.
## No strength weights. Never read concealed in-match information.
static func context(book: Dictionary, map_id: String, allies: Array, enemies: Array) -> Dictionary:
	if not Maps.MAPS.has(map_id):
		return {}
	var m: Dictionary = Maps.MAPS[map_id]
	var facts := {"id":map_id, "mechanic":m.mechanic, "long_map":map_id in Maps.GM_ORDER, "cover":m.get("cover", false)}
	for feature in ["pillars", "walls", "brush", "breaks", "water", "zones"]:
		facts[feature] = m[feature].size() if m.has(feature) else 0
	var result := {"map":facts, "ally":{}, "enemy":{}}
	for side in ["ally", "enemy"]:
		var group: Array = allies if side == "ally" else enemies
		for hid in group:
			if not book.heroes.has(hid) or result[side].has(hid):
				return {}
			var profile: Dictionary = book.heroes[hid]
			var evidence := {"role":profile.role, "provides":{}, "requires":{}, "counters":{}}
			for path in profile.skills:
				for rel in ["provides", "requires", "counters"]:
					for term in book.records[path][rel]:
						if not evidence[rel].has(term):
							evidence[rel][term] = []
						evidence[rel][term].append(path)
			result[side][hid] = evidence
	return result

## Supply a delta of counters for the same actor and window as seconds. No inference of unobserved hits.
static func observe(stats: Dictionary, seconds: float) -> Dictionary:
	if seconds <= 0.0:
		return {}
	var n := float(stats.get("e_proc", 0))
	var out := {"seconds":seconds, "triggers":n, "per_min":60.0 * n / seconds, "per_trigger":{}}
	for key in ["by_e", "e_mana", "e_heal", "e_shield", "e_root", "e_surf"]:
		out[key] = float(stats.get(key, 0))
		if n > 0.0:
			out.per_trigger[key] = out[key] / n
	return out

## Godot reads JSON numbers as floats. Preserve type distinctions for strings and bools,
## and compare numeric leaves, including nested special arrays and attribute dictionaries.
static func _equal(a, b) -> bool:
	if a is float or a is int:
		return (b is float or b is int) and absf(float(a) - float(b)) < 0.000000001
	if typeof(a) != typeof(b):
		return false
	if a is Dictionary:
		if a.size() != b.size():
			return false
		for key in a:
			if not b.has(key) or not _equal(a[key], b[key]):
				return false
		return true
	if a is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _equal(a[i], b[i]):
				return false
		return true
	return a == b

static func validate(book: Dictionary) -> Array:
	if book.get("schema") != 1 or not book.get("records") is Dictionary or not book.get("terms") is Dictionary or not book.get("heroes") is Dictionary:
		return ["invalid schema"]
	if not book.get("errors") is Array:
		return ["invalid diagnostics"]
	var errors: Array = book.errors.duplicate()
	for group in Catalog.GROUPS:
		for id in group[4]:
			if not _valid_term(book.terms.get(id)) or book.terms[id].status != group[1]:
				errors.append("missing or reclassified " + id)
	for key in book.terms:
		if not str(key).is_valid_identifier() or not _valid_term(book.terms[key]):
			errors.append("invalid term " + str(key))
	for key in book.records:
		errors.append_array(_row_errors(book, str(key), book.records[key]))
	for id in Heroes.ORDER:
		var prefix: String = "hero/" + id + "/"
		if not book.heroes.has(id) or not book.heroes[id] is Dictionary or not book.heroes[id].get("skills") is Array or book.heroes[id].get("role") != Heroes.HEROES[id].role or not _equal(book.heroes[id].get("stats"), Heroes.HEROES[id].stats):
			errors.append("hero mismatch " + id)
			continue
		for slot in ["atk", "w", "q", "e", "r"]:
			var path: String = prefix + slot
			var row = book.records.get(path)
			if not row is Dictionary or path not in book.heroes[id].get("skills", []):
				errors.append("missing " + path)
				continue
			if slot == "atk":
				if not _equal(row, _basic(Heroes.HEROES[id])):
					errors.append("attack drift " + path)
				continue
			var st: Dictionary = Heroes.HEROES[id].skills[slot]
			if not _equal(row, skill(id, slot, st)):
				errors.append("skill data drift " + path)
			if row.get("name") != st.name or not row.has("runtime"):
				errors.append("unmapped " + path)
			if st.has("rule"):
				var key: String = st.rule
				if not Catalog.RULES.has(key) or not Passive.LISTEN.has(key) or row.get("rule") != key or not row.get("cadence") is Dictionary or row.cadence.get("icd", 0) != st.icd or st.icd <= 0:
					errors.append("unbound passive " + path)
				if not row.get("hooks") is Array or row.hooks.is_empty():
					errors.append("missing events " + path)
				else:
					for hook in row.hooks:
						if not _valid_term(book.terms.get(hook)) or book.terms[hook].status != "direct":
							errors.append("unknown hook " + path)
	for id in Items.ORDER:
		var path: String = "item/" + id
		var row = book.records.get(path)
		var raw: Dictionary = Items.DB[id]
		if not row is Dictionary or not row.get("operations") is Array or not row.get("shop") is Dictionary:
			errors.append("missing " + path)
			continue
		if not _equal(row.get("stats"), raw.stats) or row.shop.get("family") != raw.fam or row.shop.get("total") != raw.cost or row.shop.get("from") != raw.from or row.shop.get("to") != raw.to:
			errors.append("item tree drift " + path)
		if not _equal(row, item(id)):
			errors.append("item data drift " + path)
		if row.operations.size() != raw.special.size():
			errors.append("special coverage " + path)
		for op in row.operations:
			if not op is Dictionary or not raw.special.has(op.get("field")) or not Catalog.SPECIAL.has(op.field) or not _equal(raw.special[op.field], op.get("value")):
				errors.append("unmapped special " + path)
				continue
			for field in ["provides", "requires", "counters"]:
				if not row.get(field) is Array or not op.get(field) is Array:
					errors.append("bad operation " + path)
					continue
				for term in op[field]:
					if not term in row[field]:
						errors.append("unbound " + path + "." + str(term))
	return errors
