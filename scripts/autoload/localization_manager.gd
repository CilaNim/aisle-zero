extends Node

signal language_changed(locale: String)

const SETTINGS_PATH: String = "user://settings.cfg"
const SUPPORTED_LOCALES: Array[String] = ["ru", "en"]

var current_locale: String = "ru"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_translations()
	_load_saved_locale()
	TranslationServer.set_locale(current_locale)


func _register_translations() -> void:
	for loc: String in SUPPORTED_LOCALES:
		var tr_obj: Translation = Translation.new()
		tr_obj.locale = loc
		var dict: Dictionary = TranslationsData.RU if loc == "ru" else TranslationsData.EN
		for k: Variant in dict.keys():
			tr_obj.add_message(str(k), str(dict[k]))
		TranslationServer.add_translation(tr_obj)


func _load_saved_locale() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		current_locale = "ru"
		return
	var saved: String = str(cfg.get_value("settings", "language", "ru"))
	current_locale = saved if (saved in SUPPORTED_LOCALES) else "ru"


func _save_locale() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("settings", "language", current_locale)
	cfg.save(SETTINGS_PATH)


func set_language(locale: String) -> void:
	var clean: String = locale.to_lower()
	if not (clean in SUPPORTED_LOCALES):
		clean = "ru"
	if current_locale == clean:
		TranslationServer.set_locale(clean)
		return
	current_locale = clean
	TranslationServer.set_locale(current_locale)
	_save_locale()
	language_changed.emit(current_locale)


func toggle_language() -> void:
	set_language("en" if current_locale == "ru" else "ru")


func t(key: String, args: Array = []) -> String:
	var raw: String = str(TranslationServer.translate(key))
	if args.is_empty():
		return raw
	return raw % args


func get_missing_keys() -> Array[String]:
	var missing: Array[String] = []
	for k: Variant in TranslationsData.RU.keys():
		var ks: String = str(k)
		if not TranslationsData.EN.has(ks) or str(TranslationsData.EN[ks]).is_empty():
			missing.append("EN:" + ks)
		if str(TranslationsData.RU[ks]).is_empty():
			missing.append("RU:" + ks)
	for k: Variant in TranslationsData.EN.keys():
		var ks: String = str(k)
		if not TranslationsData.RU.has(ks):
			missing.append("RU:" + ks)
	return missing
