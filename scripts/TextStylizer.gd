# res://scripts/TextStylizer.gd
# Formats dialogue with bold/color highlights for hints & mechanics, and computes
# per-boss / per-line typewriter speeds and punctuation pauses.
extends RefCounted

const RULES: Array = [
	# Longer / multi-word phrases come first so two-pass tokenization never nests tags.
	["Heavy-Duty Tape Gun", "#ffd84d"],
	["Repaired CEO Keycard", "#ffd84d"],
	["Manager's Coffee", "#ffd84d"],
	["BitCoins", "#ffd84d"],
	["BitCoin", "#ffd84d"],
	["Cracked Keycard", "#ffd84d"],
	["Security Baton", "#ffd84d"],
	["Manager's office", "#ffd84d"],
	["Breakroom Thermos", "#ffd84d"],
	["Finance Guy", "#ffd84d"],
	["the Manager", "#ffd84d"],
	["KEEP MOVING!", "#fb923c"],
	["CYAN = FREEZE", "#7dd3fc"],
	["ORANGE = MOVE", "#fb923c"],
	["SIGNAL FIXED!", "#4ade80"],
	["GREEN = SAFE", "#4ade80"],
	["Green = SAFE", "#4ade80"],
	["RED = HURTS!", "#ff6b6b"],
	["Red = HURTS!", "#ff6b6b"],
	["TOUCH WiFi", "#4ade80"],
	["FULL SCREEN", "#38bdf8"],
	["WALK UP & SLAP!", "#ffd84d"],
	["30th floor", "#ffd84d"],
	["shiny rock", "#ffd84d"],
	["oat latte", "#ffd84d"],
	["oat milk", "#ffd84d"],
	["Tape Gun", "#ffd84d"],
	["tape gun", "#ffd84d"],
	["F.U.N.D.", "#ffd84d"],
	["M.G.M.T.", "#ffd84d"],
	["OVERTIME", "#ff6b6b"],
	["[SPACE]", "#ffd84d"],
	["TALKING", "#ffd84d"],
	["UNLOCKED", "#4ade80"],
	["KEYCARD", "#ffd84d"],
	["PRINTER", "#ffd84d"],
	["SERVERS", "#ffd84d"],
	["ON MUTE", "#ff6b6b"],
	["Lanyard", "#ffd84d"],
	["COFFEE", "#ffd84d"],
	["FREEZE", "#38bdf8"],
	["ORANGE", "#fb923c"],
	["BLAME!", "#ff6b6b"],
	["URGENT", "#ff6b6b"],
	["LOCKED", "#ff6b6b"],
	["MOVE!", "#fb923c"],
	["Lobby", "#ffd84d"],
	["CYAN", "#38bdf8"],
	["GOAL", "#4ade80"],
	["TALK", "#ffd84d"],
	["SLAP", "#ffd84d"],
	["WASD", "#ffd84d"],
]

static var _regex_cache: Dictionary = {}

static func _is_word_char(code: int) -> bool:
	return (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code == 95

static func _escape_regex(phrase: String) -> String:
	var escaped := ""
	for i in range(phrase.length()):
		var ch := phrase.substr(i, 1)
		if ch in "\\.+*?^$()[]{}|":
			escaped += "\\" + ch
		else:
			escaped += ch
	return escaped

static func _get_phrase_regex(phrase: String) -> RegEx:
	if _regex_cache.has(phrase):
		return _regex_cache[phrase]
	var pattern := _escape_regex(phrase)
	if phrase.length() > 0 and _is_word_char(phrase.unicode_at(0)):
		pattern = "\\b" + pattern
	if phrase.length() > 0 and _is_word_char(phrase.unicode_at(phrase.length() - 1)):
		pattern = pattern + "\\b"
	var rx := RegEx.new()
	rx.compile(pattern)
	_regex_cache[phrase] = rx
	return rx

static func stylize(raw: String, is_narration: bool = false) -> String:
	var text: String = raw
	var tokens: Array[String] = []
	for rule in RULES:
		var phrase: String = str(rule[0])
		if phrase in text:
			var rx: RegEx = _get_phrase_regex(phrase)
			if rx.search(text) != null:
				var idx: int = tokens.size()
				var marker: String = "__T%d__" % idx
				var safe_phrase: String = phrase.replace("[", "[lb]")
				var tag: String = "[color=%s]%s[/color]" % [str(rule[1]), safe_phrase]
				if rule.size() > 2 and rule[2] == true: # third value true = bold too
					tag = "[b]%s[/b]" % tag
				tokens.append(tag)
				text = rx.sub(text, marker, true)
	text = text.replace("[", "[lb]")
	for i: int in range(tokens.size()):
		text = text.replace("__T%d__" % i, tokens[i])
	if is_narration:
		return "[color=#cbd5e1]%s[/color]" % text
	return text

static func get_line_base_speed(speaker: String, plain_text: String, line_seed: int) -> float:
	var base: float = 0.021
	match speaker:
		"Janitor":
			base = 0.042
		"Security Guard":
			base = 0.027
		"C.E.O.":
			base = 0.023
		"You":
			base = 0.022
		"Finance Guy", "The Accountant":
			base = 0.018
		"Manager":
			base = 0.017
		"Intern Sara", "Intern Sam":
			base = 0.015
		_:
			base = 0.020

	var upper_count := 0
	for i in range(plain_text.length()):
		var ch := plain_text.unicode_at(i)
		if ch >= 65 and ch <= 90:
			upper_count += 1
	if plain_text.length() > 6 and (float(upper_count) / float(plain_text.length()) > 0.55 or plain_text.ends_with("?!") or plain_text.ends_with("!!")):
		base *= 0.75
	elif "..." in plain_text or plain_text.begins_with("Ugh") or plain_text.begins_with("Wait") or plain_text.begins_with("Sorry"):
		base *= 1.28

	# Slight per-line variation so consecutive lines feel organic
	var line_var := 1.0 + float((line_seed % 5) - 2) * 0.05
	return base * line_var

static func get_char_delay(speaker: String, plain_text: String, char_idx: int, line_seed: int) -> float:
	var delay: float = get_line_base_speed(speaker, plain_text, line_seed)
	if char_idx < 0 or char_idx >= plain_text.length():
		return delay

	var ch: String = plain_text.substr(char_idx, 1)
	if speaker == "Intern Sara" or speaker == "Intern Sam":
		delay *= randf_range(0.75, 1.32)
	elif speaker == "C.E.O." and ch == " " and ((char_idx + line_seed) % 3 == 0):
		delay += 0.075

	if ch == "." or ch == "!" or ch == "?":
		delay += 0.10
	elif ch == "," or ch == ";" or ch == ":" or (ch == "-" and char_idx > 0 and char_idx + 1 < plain_text.length() and plain_text.substr(char_idx - 1, 3) == " - "):
		delay += 0.05
	return delay

static func estimate_banter_duration(speaker: String, plain_text: String, line_seed: int) -> float:
	var total := 0.0
	for i in range(plain_text.length()):
		total += get_char_delay(speaker, plain_text, i, line_seed)
	return clampf(total, 0.24, 1.00)
