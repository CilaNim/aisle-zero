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
