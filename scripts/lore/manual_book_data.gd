class_name ManualBookData
extends RefCounted

const PAGES: Array[Dictionary] = [
	{
		"id": "story_place",
		"tab_key": "manual_tab_1",
		"title_key": "manual_p1_title",
		"left_heading_key": "manual_p1_l_hdr",
		"left_body_key": "manual_p1_l_body",
		"right_heading_key": "manual_p1_r_hdr",
		"right_body_key": "manual_p1_r_body",
		"margin_note_author_key": "manual_p1_note_author",
		"margin_note_key": "manual_p1_note_body",
	},
	{
		"id": "story_shifts",
		"tab_key": "manual_tab_2",
		"title_key": "manual_p2_title",
		"left_heading_key": "manual_p2_l_hdr",
		"left_body_key": "manual_p2_l_body",
		"right_heading_key": "manual_p2_r_hdr",
		"right_body_key": "manual_p2_r_body",
		"margin_note_author_key": "manual_p2_note_author",
		"margin_note_key": "manual_p2_note_body",
	},
	{
		"id": "tasks_all",
		"tab_key": "manual_tab_3",
		"title_key": "manual_p3_title",
		"left_heading_key": "manual_p3_l_hdr",
		"left_body_key": "manual_p3_l_body",
		"right_heading_key": "manual_p3_r_hdr",
		"right_body_key": "manual_p3_r_body",
		"margin_note_author_key": "manual_p3_note_author",
		"margin_note_key": "manual_p3_note_body",
	},
	{
		"id": "monster_stealth",
		"tab_key": "manual_tab_4",
		"title_key": "manual_p4_title",
		"left_heading_key": "manual_p4_l_hdr",
		"left_body_key": "manual_p4_l_body",
		"right_heading_key": "manual_p4_r_hdr",
		"right_body_key": "manual_p4_r_body",
		"margin_note_author_key": "manual_p4_note_author",
		"margin_note_key": "manual_p4_note_body",
	},
	{
		"id": "drone_vents_post",
		"tab_key": "manual_tab_5",
		"title_key": "manual_p5_title",
		"left_heading_key": "manual_p5_l_hdr",
		"left_body_key": "manual_p5_l_body",
		"right_heading_key": "manual_p5_r_hdr",
		"right_body_key": "manual_p5_r_body",
		"margin_note_author_key": "manual_p5_note_author",
		"margin_note_key": "manual_p5_note_body",
	},
	{
		"id": "coop_cctv_voice",
		"tab_key": "manual_tab_6",
		"title_key": "manual_p6_title",
		"left_heading_key": "manual_p6_l_hdr",
		"left_body_key": "manual_p6_l_body",
		"right_heading_key": "manual_p6_r_hdr",
		"right_body_key": "manual_p6_r_body",
		"margin_note_author_key": "manual_p6_note_author",
		"margin_note_key": "manual_p6_note_body",
	},
	{
		"id": "progression_mutators",
		"tab_key": "manual_tab_7",
		"title_key": "manual_p7_title",
		"left_heading_key": "manual_p7_l_hdr",
		"left_body_key": "manual_p7_l_body",
		"right_heading_key": "manual_p7_r_hdr",
		"right_body_key": "manual_p7_r_body",
		"margin_note_author_key": "manual_p7_note_author",
		"margin_note_key": "manual_p7_note_body",
	},
	{
		"id": "controls_rules",
		"tab_key": "manual_tab_8",
		"title_key": "manual_p8_title",
		"left_heading_key": "manual_p8_l_hdr",
		"left_body_key": "manual_p8_l_body",
		"right_heading_key": "manual_p8_r_hdr",
		"right_body_key": "manual_p8_r_body",
		"margin_note_author_key": "manual_p8_note_author",
		"margin_note_key": "manual_p8_note_body",
	},
]


static func get_pages() -> Array[Dictionary]:
	return PAGES.duplicate(true)


static func get_page_count() -> int:
	return PAGES.size()


static func get_page(index: int) -> Dictionary:
	var clamped: int = clampi(index, 0, PAGES.size() - 1)
	return PAGES[clamped].duplicate(true)


const MECHANICS_GUIDE_PAGES: Array[Dictionary] = [
	{
		"id": "guide_cargo_delivery",
		"tab_key": "guide_tab_1",
		"title_key": "guide_p1_title",
		"left_heading_key": "guide_p1_l_hdr",
		"left_body_key": "guide_p1_l_body",
		"right_heading_key": "guide_p1_r_hdr",
		"right_body_key": "guide_p1_r_body",
		"margin_note_author_key": "guide_p1_note_author",
		"margin_note_key": "guide_p1_note_body",
	},
	{
		"id": "guide_warehouse_systems",
		"tab_key": "guide_tab_2",
		"title_key": "guide_p2_title",
		"left_heading_key": "guide_p2_l_hdr",
		"left_body_key": "guide_p2_l_body",
		"right_heading_key": "guide_p2_r_hdr",
		"right_body_key": "guide_p2_r_body",
		"margin_note_author_key": "guide_p2_note_author",
		"margin_note_key": "guide_p2_note_body",
	},
	{
		"id": "guide_flashlight_stealth",
		"tab_key": "guide_tab_3",
		"title_key": "guide_p3_title",
		"left_heading_key": "guide_p3_l_hdr",
		"left_body_key": "guide_p3_l_body",
		"right_heading_key": "guide_p3_r_hdr",
		"right_body_key": "guide_p3_r_body",
		"margin_note_author_key": "guide_p3_note_author",
		"margin_note_key": "guide_p3_note_body",
	},
	{
		"id": "guide_coop_cctv",
		"tab_key": "guide_tab_4",
		"title_key": "guide_p4_title",
		"left_heading_key": "guide_p4_l_hdr",
		"left_body_key": "guide_p4_l_body",
		"right_heading_key": "guide_p4_r_hdr",
		"right_body_key": "guide_p4_r_body",
		"margin_note_author_key": "guide_p4_note_author",
		"margin_note_key": "guide_p4_note_body",
	},
]


static func get_guide_pages() -> Array[Dictionary]:
	return MECHANICS_GUIDE_PAGES.duplicate(true)


static func get_guide_page_count() -> int:
	return MECHANICS_GUIDE_PAGES.size()


static func get_guide_page(index: int) -> Dictionary:
	var clamped: int = clampi(index, 0, MECHANICS_GUIDE_PAGES.size() - 1)
	return MECHANICS_GUIDE_PAGES[clamped].duplicate(true)


static func format_platform_text(raw: String, platform_router: Node = null) -> String:
	var pr: Node = platform_router
	if pr == null:
		var ml: SceneTree = Engine.get_main_loop() as SceneTree
		if ml != null and ml.root != null:
			pr = ml.root.get_node_or_null("PlatformRouter")
	if pr == null:
		return raw
	var out: String = raw
	var tokens: Dictionary = {
		"{ACT}": "act", "{DROP}": "drop", "{THROW}": "throw",
		"{FLASH}": "flash", "{UV}": "uv", "{PULSE}": "pulse",
		"{CRANK}": "crank", "{CROUCH}": "crouch", "{SPRINT}": "sprint",
		"{BREATH}": "breath", "{PEEK}": "peek", "{PEEK_L}": "peek_l",
		"{PEEK_R}": "peek_r", "{PTT}": "ptt", "{MOVE}": "move",
		"{LOOK}": "look", "{TASKS}": "tasks", "{BOOK}": "book",
		"{PAUSE}": "pause", "{TURN_PAGE}": "turn_page", "{JUMP_PAGE}": "jump_page",
	}
	for tok: String in tokens.keys():
		if out.find(tok) != -1:
			out = out.replace(tok, str(pr.call("get_action_hint", str(tokens[tok]))))
	if pr.has_method("is_mobile") and bool(pr.call("is_mobile")):
		out = str(pr.call("sanitize_mobile_text", out))
	return out
