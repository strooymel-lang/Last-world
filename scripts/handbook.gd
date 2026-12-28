extends RefCounted
# Внутриигровой справочник. Цены, рецепты и требования берутся из данных игры,
# здесь только пояснения — числа нигде не дублируются.

const Villager := preload("res://scripts/villager.gd")
const SECTIONS := ["Жители", "Стройка", "Стража", "Ресурсы", "Хозяйство"]


static func build(game, box: VBoxContainer, section: int) -> void:
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 6)
	box.add_child(tabs)
	for i in SECTIONS.size():
		var b: Button = game._btn(SECTIONS[i], func():
			game.book_section = i
			game._build_hints(), 0, "BtnGo" if i == section else "BtnMenu")
		tabs.add_child(b)
	for c in cards(game, section):
		box.add_child(_card(game, c))


static func cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost:
		parts.append("%s %d" % [G.RES_NAME.get(k, k), int(cost[k])])
	return ", ".join(parts)


static func missing(world, cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost:
		var lack: int = int(cost[k]) - world.get_stock(str(k))
		if lack > 0:
			parts.append("%s %d" % [G.RES_NAME.get(k, k), lack])
	return "" if parts.is_empty() else "не хватает: " + ", ".join(parts)


static func source(res: String) -> String:
	var from: Array = []
	for t in G.OBJ:
		if G.OBJ[t].res == res and not from.has(G.OBJ[t].name):
			from.append(G.OBJ[t].name)
	for r in G.RECIPES:
		if r.out.has(res):
			from.append("изготовить (%s): %s" % [G.STATION_NAME[r.st], cost_text(r["in"])])
	if res in ["stone", "iron", "coal"]:
		from.append(str(G.BUILD.mine.name))
	var extra := {"grain": "урожай фермы", "meat": "охота", "fish": "рыбалка", "berries": "теплица", "medicine": "теплица"}
	if extra.has(res):
		from.append(extra[res])
	return "руины и пещеры" if from.is_empty() else ", ".join(from)


static func sources(cost: Dictionary) -> String:
	var lines: Array = []
	for k in cost:
		lines.append("%s — %s" % [G.RES_NAME.get(k, k), source(str(k))])
	return "\n".join(lines)


static func has_building(world, type: String) -> bool:
	for b in world.buildings.values():
		if b.type == type and b.done:
			return true
	return false


static func cards(game, section: int) -> Array:
	var w = game.world
	var out: Array = []
	match section:
		0:
			for p in G.PROF_ORDER:
				if p == "none":
					continue
				var need := ""
				var block := ""
				var step := "Откройте «Жители», выберите человека и назначьте профессию."
				if G.is_fighter(p):
					need = "Казарма ур. %d"%(G.RECRUITS.find(p)+1)
					if not w.can_train(p):
						block = "Нужна "+need
						step = G.BUILD.barracks.desc
				elif p == "farmer":
					need = "Ферма"
					if not has_building(w, "farm"):
						block = "нет фермы"
						step = "Постройте ферму, затем назначьте фермера."
				elif p == "miner":
					need = "Топор и кирка ускоряют работу (мастерская)"
				var count: int = w.villagers.filter(func(v): return v.alive and v.prof == p).size()
				out.append({"icon": "ch_%s_0" % ("guard" if G.is_fighter(p) else p), "person": true, "name": "%s · сейчас %d" % [G.PROF_NAME[p], count],
					"about": G.PROF_DESC[p], "need": need, "block": block, "next": step})
		1:
			for k in G.BUILD_ORDER:
				var info: Dictionary = G.BUILD[k]
				var cost: Dictionary = G.build_cost(k)
				var level: int = int(info.get("lvl", 1))
				var need := "%s · %d с" % [cost_text(cost), 4 * int(info.time)]
				if level > 1:
					need += " · Ратуша ур. %d" % level
				if k == "mine":
					need += " · только на горной породе"
				var block := ""
				if level > w.hall_level():
					block = "нужна Ратуша уровня %d" % level
				elif k == "townhall" and w.has_hall():
					block = "ратуша уже есть"
				else:
					block = missing(w, cost)
				var about: String = info.desc
				if k == "townhall":
					for l in G.HALL_UP:
						about += "\nУровень %d: %s, жителей %d." % [l, cost_text(G.HALL_UP[l].cost), int(G.HALL_UP[l].pop)]
				elif w.UPGRADABLE.has(k):
					about += "\nУлучшение: %s (цена растёт с уровнем)." % cost_text(w.upgrade_cost({"type": k, "lvl": 1}))
				out.append({"icon": str(info.tex), "name": info.name, "about": about, "need": need, "where": sources(cost),
					"block": block, "next": "Нажмите «Стройка», выберите место и назначьте строителя."})
		2:
			for p in G.WARRIOR:
				var s: Dictionary = G.WARRIOR[p]
				out.append({"icon": "ch_guard_0", "person": true, "name": G.PROF_NAME[p],
					"about": "%s. Урон %d, удар раз в %.1f с, дальность %d кл." % [G.PROF_DESC[p], int(s.dmg), s.cd, maxi(1, int(round(s.reach / 32.0)))],
					"need": "Казарма ур. %d"%(G.RECRUITS.find(p)+1), "block": "" if w.can_train(p) else "Повысьте уровень казармы",
					"next": "За уровень приходит один боец. Дополнительных бойцов назначайте через «Жители»."})
			out.append({"icon": "i_iron", "name": "Ремонт брони", "about": "Воин сам идёт чинить броню, когда она сильно повреждена.",
				"need": cost_text(Villager.ARMOR_COST), "where": sources(Villager.ARMOR_COST), "block": missing(w, Villager.ARMOR_COST), "next": "Держите запас на складе."})
			out.append({"icon": "i_wood", "name": "Стрелы", "about": "Лучник носит до %d стрел и пополняет колчан сам." % Villager.ARROW_MAX,
				"need": cost_text(Villager.ARROW_COST), "where": sources(Villager.ARROW_COST), "block": missing(w, Villager.ARROW_COST), "next": "Держите запас дерева."})
			for k in ["wall", "gate", "tower"]:
				out.append({"icon": str(G.BUILD[k].tex), "name": G.BUILD[k].name, "about": G.BUILD[k].desc,
					"need": cost_text(G.build_cost(k)), "block": missing(w, G.build_cost(k)), "next": "Замкните периметр и поставьте башни у ворот."})
		3:
			for res in G.RES_ORDER:
				var uses: Array = []
				for k in G.BUILD_ORDER:
					if G.BUILD[k].cost.has(res):
						uses.append(G.BUILD[k].name)
				for r in G.RECIPES:
					if r["in"].has(res):
						uses.append(r.name)
				if G.FOOD_VAL.has(res):
					uses.push_front("еда")
				out.append({"icon": "i_" + res, "name": "%s · на складах %d" % [G.RES_NAME[res], w.get_stock(res)],
					"about": "Нужно для: " + (", ".join(uses) if not uses.is_empty() else "снаряжения и торговли"), "where": source(res)})
		4:
			out.append({"icon": "b_farm", "name": "Поле", "about": "Фермер сеет. Разгоняйте ворон и нажмите «Собрать зерно» у спелого поля. Зерно поступит на склад.",
				"need": cost_text(G.build_cost("farm")), "block": "" if has_building(w, "farm") else "фермы ещё нет",
				"next": "Назначьте фермера. На 3-м уровне у посевов появится мельница."})
			out.append({"icon": "b_pen", "name": "Загон и скот", "about": "Пастух приводит в загон овец и баранов, до %d голов. Охотник берёт оттуда лишних, когда мало еды." % w.PEN_ROOM,
				"need": cost_text(G.build_cost("pen")), "block": "" if has_building(w, "pen") else "загона ещё нет",
				"where": "Стройка: «Загон». Пастухом работает фермер или добытчик.", "next": "Постройте загон рядом с посёлком."})
			out.append({"icon": "b_farm", "name": "Зима", "about": "На мёрзлой земле поля не растут. Теплица работает и зимой, расходуя дерево.",
				"next": "Сделайте запас еды до холодов."})
			out.append({"icon": "i_bread", "name": "Хлеб", "about": "Самая сытная еда, готовится у костра.",
				"need": cost_text(G.RECIPES.filter(func(r): return r.id == "bread")[0]["in"]), "where": source("grain"),
				"next": "Закажите хлеб в «Крафте»."})
			out.append({"icon": "i_meat", "name": "Овцы и бараны", "about": "Охотник добывает мясо, когда еды мало. Баран бодается, если на него напасть.",
				"need": "Охотник", "next": "Назначьте охотника во вкладке «Жители»."})
	return out


static func _card(game, c: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var icon := TextureRect.new()
	var art: Texture2D = G.tex(str(c.icon))
	if art != null and (c.get("person", false) or str(c.icon) == "b_campfire"):
		var cut := AtlasTexture.new()
		cut.atlas = art
		cut.region = Rect2(0, 0, art.get_width() / 4.0, art.get_height() / (4.0 if c.get("person", false) else 1.0))
		art = cut
	icon.texture = art
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(56, 56)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var text := "[color=#ffd98a]%s[/color]\n%s" % [c.name, c.about]
	for pair in [["need", "Нужно"], ["where", "Где взять"], ["block", "[color=#ff9d8a]Сейчас нельзя[/color]"], ["next", "Дальше"]]:
		var value: String = str(c.get(pair[0], ""))
		if value != "":
			text += "\n[color=#a7dbcc]%s:[/color] %s" % [pair[1], value]
	row.add_child(game._rich(text, 16))
	return panel
