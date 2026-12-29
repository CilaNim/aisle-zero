class_name ShiftTaskCatalog
extends RefCounted

# 50 unique contracts across all 11 active task types (ZERO vent pressure quests)
const CONTRACTS: Array[Dictionary] = [
	{"id": "contract_01", "type": "box", "task_id": "box_a14", "ru": "Груз [A-14]: сканер -> приёмник", "en": "Cargo [A-14]: scan -> chute"},
	{"id": "contract_02", "type": "box", "task_id": "box_b07", "ru": "Груз [B-07]: сканер -> приёмник", "en": "Cargo [B-07]: scan -> chute"},
	{"id": "contract_03", "type": "box", "task_id": "box_c03", "ru": "Груз [C-03]: сканер -> приёмник", "en": "Cargo [C-03]: scan -> chute"},
	{"id": "contract_04", "type": "box", "task_id": "box_d11", "ru": "Груз [D-11]: сканер -> приёмник", "en": "Cargo [D-11]: scan -> chute"},
	{"id": "contract_05", "type": "box", "task_id": "box_a14", "ru": "Сверка партии #14 (A-14)", "en": "Verify batch #14 (A-14)"},
	{"id": "contract_06", "type": "fuse", "task_id": "fuse_1", "ru": "Щиток #1: свести провода", "en": "Fuse Box #1: match wires"},
	{"id": "contract_07", "type": "fuse", "task_id": "fuse_2", "ru": "Щиток #2: свести провода", "en": "Fuse Box #2: match wires"},
	{"id": "contract_08", "type": "fuse", "task_id": "fuse_3", "ru": "Щиток #3: свести провода", "en": "Fuse Box #3: match wires"},
	{"id": "contract_09", "type": "fuse", "task_id": "fuse_1", "ru": "Резервный контур света #1", "en": "Auxiliary light bus #1"},
	{"id": "contract_10", "type": "fuse", "task_id": "fuse_2", "ru": "Фазовая линия сектора B", "en": "Sector B phase line"},
	{"id": "contract_11", "type": "optical_relay", "task_id": "relay_1", "ru": "Опт. реле #1: 3 фазы луча", "en": "Optical Relay #1: 3 stages"},
	{"id": "contract_12", "type": "optical_relay", "task_id": "relay_2", "ru": "Опт. реле #2: юстировка", "en": "Optical Relay #2: align beam"},
	{"id": "contract_13", "type": "optical_relay", "task_id": "relay_3", "ru": "Опт. реле #3: калибровка", "en": "Optical Relay #3: calibrate"},
	{"id": "contract_14", "type": "optical_relay", "task_id": "relay_1", "ru": "Синхронизация лазера #1", "en": "Laser sync node #1"},
	{"id": "contract_15", "type": "optical_relay", "task_id": "relay_2", "ru": "Стабилизация оптики #2", "en": "Optics stabilizer #2"},
	{"id": "contract_16", "type": "upload", "task_id": "upload_sec", "ru": "Терминал SEC: загрузка логов", "en": "Terminal SEC: upload logs"},
	{"id": "contract_17", "type": "upload", "task_id": "upload_pack", "ru": "Терминал PACK: телеметрия", "en": "Terminal PACK: telemetry"},
	{"id": "contract_18", "type": "upload", "task_id": "upload_cold", "ru": "Терминал COLD: дамп ядра", "en": "Terminal COLD: core dump"},
	{"id": "contract_19", "type": "upload", "task_id": "upload_sec", "ru": "Пакет аудита VECTRA-A", "en": "VECTRA-A audit packet"},
	{"id": "contract_20", "type": "upload", "task_id": "upload_pack", "ru": "Выгрузка архива смены #08", "en": "Shift #08 archive uplink"},
	{"id": "contract_21", "type": "gen", "task_id": "gen_breaker", "ru": "Генератор BRK: 3 рывка", "en": "Generator BRK: 3 pulls"},
	{"id": "contract_22", "type": "gen", "task_id": "gen_packing", "ru": "Генератор PACK: 3 рывка", "en": "Generator PACK: 3 pulls"},
	{"id": "contract_23", "type": "gen", "task_id": "gen_breaker", "ru": "Аварийный пуск подстанции", "en": "Emergency substation crank"},
	{"id": "contract_24", "type": "gen", "task_id": "gen_packing", "ru": "Прокрутка дизеля сект. E", "en": "East sector diesel crank"},
	{"id": "contract_25", "type": "beacon", "task_id": "beacon_a", "ru": "Маяк A: найти -> резать провода", "en": "Beacon A: find -> cut wires"},
	{"id": "contract_26", "type": "beacon", "task_id": "beacon_b", "ru": "Маяк B: найти -> резать провода", "en": "Beacon B: find -> cut wires"},
	{"id": "contract_27", "type": "beacon", "task_id": "beacon_c", "ru": "Маяк C: найти -> резать провода", "en": "Beacon C: find -> cut wires"},
	{"id": "contract_28", "type": "beacon", "task_id": "beacon_a", "ru": "Монтаж ретранслятора ALPHA", "en": "Mount ALPHA relay beacon"},
	{"id": "contract_29", "type": "beacon", "task_id": "beacon_b", "ru": "Калибровка узла BETA", "en": "Calibrate BETA beacon node"},
	{"id": "contract_30", "type": "clamp", "task_id": "clamp_1", "ru": "Хомут криотрубы #1", "en": "Cryo pipe clamp #1"},
	{"id": "contract_31", "type": "clamp", "task_id": "clamp_2", "ru": "Хомут криотрубы #2", "en": "Cryo pipe clamp #2"},
	{"id": "contract_32", "type": "clamp", "task_id": "clamp_1", "ru": "Герметизация контура #1", "en": "Seal cryo line #1"},
	{"id": "contract_33", "type": "clamp", "task_id": "clamp_2", "ru": "Перехват утечки хладагента", "en": "Stop coolant rupture"},
	{"id": "contract_34", "type": "signal_tap", "task_id": "signal_tap_1", "ru": "Перехват сигнала #1", "en": "Signal tap #1"},
	{"id": "contract_35", "type": "signal_tap", "task_id": "signal_tap_2", "ru": "Перехват сигнала #2", "en": "Signal tap #2"},
	{"id": "contract_36", "type": "signal_tap", "task_id": "signal_tap_1", "ru": "Снять частоту UNIT-00 #1", "en": "Capture UNIT-00 band #1"},
	{"id": "contract_37", "type": "signal_tap", "task_id": "signal_tap_2", "ru": "Декод несущей #2", "en": "Decode carrier wave #2"},
	{"id": "contract_38", "type": "mag_safe", "task_id": "mag_safe_1", "ru": "Сейф #1 (нужна ключ-карта)", "en": "Mag Safe #1 (keycard)"},
	{"id": "contract_39", "type": "mag_safe", "task_id": "mag_safe_2", "ru": "Сейф #2 (нужна ключ-карта)", "en": "Mag Safe #2 (keycard)"},
	{"id": "contract_40", "type": "mag_safe", "task_id": "mag_safe_1", "ru": "Вскрытие архива #1", "en": "Unlock archive vault #1"},
	{"id": "contract_41", "type": "mag_safe", "task_id": "mag_safe_2", "ru": "Вскрытие архива #2", "en": "Unlock archive vault #2"},
	{"id": "contract_42", "type": "bio_canister", "task_id": "bio_canister_1", "ru": "Био-капсула #1 -> приёмник", "en": "Bio Canister #1 -> chute"},
	{"id": "contract_43", "type": "bio_canister", "task_id": "bio_canister_2", "ru": "Био-капсула #2 -> приёмник", "en": "Bio Canister #2 -> chute"},
	{"id": "contract_44", "type": "bio_canister", "task_id": "bio_canister_1", "ru": "Хрупкий образец BIO-A", "en": "Fragile sample BIO-A"},
	{"id": "contract_45", "type": "bio_canister", "task_id": "bio_canister_2", "ru": "Доставка штамма BIO-B", "en": "Deliver strain BIO-B"},
	{"id": "contract_46", "type": "black_box", "task_id": "black_box_1", "ru": "Чёрный ящик #1: сброс", "en": "Black Box #1: wipe"},
	{"id": "contract_47", "type": "black_box", "task_id": "black_box_2", "ru": "Чёрный ящик #2: сброс", "en": "Black Box #2: wipe"},
	{"id": "contract_48", "type": "black_box", "task_id": "black_box_1", "ru": "Стирание самописца #1", "en": "Purge flight recorder #1"},
	{"id": "contract_49", "type": "black_box", "task_id": "black_box_2", "ru": "Стирание самописца #2", "en": "Purge flight recorder #2"},
	{"id": "contract_50", "type": "optical_relay", "task_id": "relay_3", "ru": "Финальный луч сектора COLD", "en": "Final COLD sector beam"},
]


static func get_all_contracts() -> Array[Dictionary]:
	return CONTRACTS


static func get_all_tasks() -> Array[Dictionary]:
	return CONTRACTS


static func get_contract_count() -> int:
	return CONTRACTS.size()


static func get_contract(contract_id: String) -> Dictionary:
	for c: Dictionary in CONTRACTS:
		if str(c["id"]) == contract_id:
			return c
	return {}


static func get_contract_label(contract_id: String, locale: String = "ru") -> String:
	var c: Dictionary = get_contract(contract_id)
	if c.is_empty():
		return ""
	return str(c.get("en" if locale == "en" else "ru", c["ru"]))


static func pick_contract_for_task(task_id: String, task_type: String, rng: RandomNumberGenerator) -> Dictionary:
	var matches: Array[Dictionary] = []
	for c: Dictionary in CONTRACTS:
		if str(c["task_id"]) == task_id and str(c["type"]) == task_type:
			matches.append(c)
	if matches.is_empty():
		for c: Dictionary in CONTRACTS:
			if str(c["type"]) == task_type:
				matches.append(c)
	if matches.is_empty():
		return {}
	return matches[rng.randi_range(0, matches.size() - 1)]
