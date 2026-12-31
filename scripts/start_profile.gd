extends RefCounted

static func compact(android: bool, bits32: bool, physical: int) -> bool:
	return android and (bits32 or physical <= 4 * 1024 * 1024 * 1024)

static func defaults(options: Dictionary, small: bool, saved: bool) -> void:
	if small and not saved:
		for key in ["quality", "detail", "motion", "light"]:
			options[key] = 0

static func simple_menu(small: bool, detail: int) -> bool:
	return small and detail == 0
