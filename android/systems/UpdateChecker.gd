class_name UpdateChecker
extends Node

## Silent GitHub Releases SemVer update checker targeting CilaNim/cena-vybora.

signal update_available(version: String, changelog: String, download_url: String)
signal check_finished(has_update: bool)

const REPO_API_URL: String = "https://api.github.com/repos/CilaNim/cena-vybora/releases/latest"
const REQUEST_TIMEOUT_SEC: float = 8.0

var _http: HTTPRequest = null
var _is_checking: bool = false


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT_SEC
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


func check_for_updates(current_version: String = "1.5.0") -> void:
	if _is_checking or _http == null:
		return
	_is_checking = true
	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: TheCost-Godot/%s" % current_version,
	])
	var err: Error = _http.request(REPO_API_URL, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_is_checking = false
		check_finished.emit(false)


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_is_checking = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		check_finished.emit(false)
		return

	var text: String = body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		check_finished.emit(false)
		return

	var data: Dictionary = parsed
	var raw_tag: String = str(data.get("tag_name", "")).strip_edges()
	var remote_ver: String = _normalize_version(raw_tag)
	var local_ver: String = _normalize_version(GameState.APP_VERSION)
	if remote_ver.is_empty() or not is_newer_version(remote_ver, local_ver):
		check_finished.emit(false)
		return

	var changelog: String = str(data.get("body", "")).strip_edges()
	if changelog.is_empty():
		changelog = "Доступна новая версия игры."

	var download_url: String = ""
	var fallback_zip_url: String = ""
	var is_windows: bool = OS.get_name() == "Windows"
	var assets: Variant = data.get("assets", [])
	if assets is Array:
		for asset in assets:
			if asset is Dictionary:
				var aname: String = str(asset.get("name", "")).to_lower()
				var url: String = str(asset.get("browser_download_url", ""))
				if is_windows:
					if aname.ends_with(".exe"):
						download_url = url
						break
					elif aname.ends_with(".zip") and fallback_zip_url.is_empty():
						fallback_zip_url = url
				elif aname.ends_with(".apk"):
					download_url = url
					break

	if download_url.is_empty() and not fallback_zip_url.is_empty():
		download_url = fallback_zip_url

	# Support releases linking an artifact directly inside the release notes when assets list is empty.
	if download_url.is_empty():
		var patterns: Array[String] = (
			["https://[^\\s\\)\\]\"']+\\.exe", "https://[^\\s\\)\\]\"']+\\.zip"]
			if is_windows
			else ["https://[^\\s\\)\\]\"']+\\.apk"]
		)
		for pat in patterns:
			var regex := RegEx.new()
			if regex.compile(pat) == OK:
				var m: RegExMatch = regex.search(changelog)
				if m != null:
					download_url = m.get_string()
					break

	if download_url.is_empty():
		download_url = str(data.get("html_url", "https://github.com/CilaNim/cena-vybora/releases/latest"))

	update_available.emit(remote_ver, changelog, download_url)
	check_finished.emit(true)


static func _normalize_version(raw: String) -> String:
	var s: String = raw.strip_edges()
	if s.begins_with("android-"):
		s = s.substr(8)
	elif s.begins_with("ios-"):
		s = s.substr(4)
	if s.begins_with("v") or s.begins_with("V"):
		s = s.substr(1)
	var dash_pos: int = s.find("-")
	if dash_pos != -1:
		s = s.substr(0, dash_pos)
	return s


static func parse_semver(raw: String) -> Array[int]:
	var clean: String = _normalize_version(raw)
	var parts: PackedStringArray = clean.split(".")
	var major: int = int(parts[0]) if parts.size() > 0 else 0
	var minor: int = int(parts[1]) if parts.size() > 1 else 0
	var patch: int = int(parts[2]) if parts.size() > 2 else 0
	return [major, minor, patch]


static func is_newer_version(remote_ver: String, local_ver: String) -> bool:
	var r: Array[int] = parse_semver(remote_ver)
	var l: Array[int] = parse_semver(local_ver)
	for i in range(3):
		if r[i] != l[i]:
			return r[i] > l[i]
	return false
