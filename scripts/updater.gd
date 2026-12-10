extends Node
## Selbst-Update ueber GitHub-Releases.
##
## Beim Start fragt das Spiel einmal bei GitHub nach der neuesten Version (nur diese eine Anfrage,
## keine Daten ueber den Spieler). Ist sie neuer als VERSION, laedt es die passende Datei
## (Windows: Luna3D.exe, Linux: Luna3D-linux.x86_64) neben das Spiel und tauscht sie aus.
## Die neue Version laeuft ab dem naechsten Start; mit U im Titelbild startet das Spiel sofort neu.
##
## Laeuft nur im fertigen Spiel (Export), nicht im Editor und nicht in den Tests.
## Kann das Spiel seinen Ordner nicht beschreiben, oeffnet U stattdessen die Download-Seite.

const VERSION := "1.4.1"
const REPO := "M0nkeynaut/luna-abenteuer-3d"
const API_URL := "https://api.github.com/repos/" + REPO + "/releases/latest"
const PAGE_URL := "https://github.com/" + REPO + "/releases/latest"
const ASSET_WINDOWS := "Luna3D.exe"
const ASSET_LINUX := "Luna3D-linux.x86_64"

enum Status { IDLE, CHECKING, CURRENT, DOWNLOADING, READY, MANUAL, FAILED }

var status: Status = Status.IDLE
var latest := ""           # z. B. "1.4"
var asset_url := ""
var asset_size := 0
var progress := 0.0        # 0 bis 1 beim Herunterladen
var http: HTTPRequest
var exe_path := ""
var new_path := ""


func _ready() -> void:
	if not OS.has_feature("template") or DisplayServer.get_name() == "headless":
		return
	exe_path = OS.get_executable_path()
	new_path = exe_path + ".neu"
	_cleanup_old()
	http = HTTPRequest.new()
	http.timeout = 20.0
	# Eigener Thread und grosse Stuecke: sonst haengt das Tempo an der Bildrate (64 KB pro Bild).
	http.use_threads = true
	http.download_chunk_size = 1048576
	add_child(http)
	http.request_completed.connect(_on_api_reply)
	status = Status.CHECKING
	if http.request(API_URL, ["User-Agent: Luna3D-Updater", "Accept: application/vnd.github+json"]) != OK:
		status = Status.FAILED


func _process(_delta: float) -> void:
	if status == Status.DOWNLOADING and asset_size > 0:
		progress = clampf(float(http.get_downloaded_bytes()) / asset_size, 0.0, 1.0)


## Zeile fuer das Titelbild, leer wenn es nichts zu sagen gibt.
func message() -> String:
	match status:
		Status.DOWNLOADING:
			return "Neue Version %s wird geladen ... %d %%" % [latest, int(progress * 100.0)]
		Status.READY:
			return "Neue Version %s ist installiert. U: jetzt neu starten (sonst beim nächsten Start)" % latest
		Status.MANUAL:
			return "Neue Version %s verfügbar. U: Download-Seite öffnen" % latest
	return ""


## Taste U im Titelbild.
func act() -> void:
	match status:
		Status.READY:
			OS.create_process(exe_path, [])
			get_tree().quit()
		Status.MANUAL:
			OS.shell_open(PAGE_URL)


## Reste eines frueheren Updates wegraeumen (Windows: die alte, umbenannte Datei).
func _cleanup_old() -> void:
	for leftover in [exe_path + ".alt", new_path]:
		if FileAccess.file_exists(leftover):
			DirAccess.remove_absolute(leftover)


func _on_api_reply(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	http.request_completed.disconnect(_on_api_reply)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		status = Status.FAILED
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		status = Status.FAILED
		return
	latest = String(data.get("tag_name", "")).trim_prefix("v")
	if not is_newer(latest, VERSION):
		status = Status.CURRENT
		return
	var wanted := ASSET_WINDOWS if OS.get_name() == "Windows" else ASSET_LINUX
	for asset in data.get("assets", []):
		if asset.get("name", "") == wanted:
			asset_url = asset.get("browser_download_url", "")
			asset_size = int(asset.get("size", 0))
	if asset_url == "" or not _folder_writable():
		status = Status.MANUAL
		return
	http.download_file = new_path
	http.timeout = 0.0
	http.request_completed.connect(_on_download_done)
	status = Status.DOWNLOADING
	if http.request(asset_url, ["User-Agent: Luna3D-Updater"]) != OK:
		status = Status.MANUAL


func _on_download_done(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var f := FileAccess.open(new_path, FileAccess.READ)
	var size := f.get_length() if f != null else -1
	f = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or size != asset_size:
		DirAccess.remove_absolute(new_path)
		status = Status.MANUAL
		return
	# Laufende Datei austauschen. Windows erlaubt das Umbenennen einer laufenden .exe,
	# aber nicht das Ueberschreiben; Linux erlaubt beides.
	var old_path := exe_path + ".alt"
	if DirAccess.rename_absolute(exe_path, old_path) != OK:
		status = Status.MANUAL
		return
	if DirAccess.rename_absolute(new_path, exe_path) != OK:
		DirAccess.rename_absolute(old_path, exe_path)
		status = Status.MANUAL
		return
	if OS.get_name() != "Windows":
		OS.execute("chmod", ["+x", exe_path])
		DirAccess.remove_absolute(old_path)
	status = Status.READY


## Darf das Spiel neben sich eine Datei anlegen?
func _folder_writable() -> bool:
	var probe := exe_path.get_base_dir().path_join(".luna_schreibtest")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f = null
	DirAccess.remove_absolute(probe)
	return true


## Vergleicht Versionen wie "1.10" und "1.9" Zahl fuer Zahl.
static func is_newer(candidate: String, current: String) -> bool:
	var a := candidate.split(".")
	var b := current.split(".")
	for i in maxi(a.size(), b.size()):
		var x := a[i].to_int() if i < a.size() else 0
		var y := b[i].to_int() if i < b.size() else 0
		if x != y:
			return x > y
	return false
