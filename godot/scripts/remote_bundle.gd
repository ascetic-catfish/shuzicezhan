extends RefCounted
## HTTP media access for exhibition bundles in the Web build.
##
## A bundle normally lives on disk (`data/exports/<id>/`), and every loader reads
## it with FileAccess/Image.load(). In the browser the same bundle is served by
## the FastAPI backend under /bundles/<id>/, so the JSON manifests and the media
## files have to be fetched first and then decoded from memory.
##
## Main calls fetch_json() for the two manifests and prefetch() for the media
## list; the existing loaders keep their synchronous signatures and consult the
## caches here when the path is an http(s) URL.

static var json_cache: Dictionary = {}
static var bytes: Dictionary = {}
## 建馆阶段置 true：即使模型字节已经在缓存里，load_glb 也先返回 deferred，
## 由 _stream_models 在首帧之后并发解析。否则 25 件会在建馆时同步解析，
## 把"进入场馆"这一下拖成十几秒黑屏。
static var defer_parse := false
## Set while a request fails so the caller can report a stable reason.
static var last_error := ""


static func is_remote(path: String) -> bool:
	return path.begins_with("http://") or path.begins_with("https://")


## True when a remote path is already in the byte cache. This is the Web
## replacement for FileAccess.file_exists(): on the Web build the bundle media
## lives behind HTTP and never touches the virtual filesystem, so every local
## existence check reports "missing" even for fully fetched files.
static func has_bytes(path: String) -> bool:
	if not is_remote(path):
		return false
	var cached: Variant = bytes.get(path)
	return cached is PackedByteArray and not (cached as PackedByteArray).is_empty()


## Drop one cached download once the caller owns the decoded result (a parsed
## GLB scene or a decoded image). A 25-exhibit bundle is ~265 MB of GLBs; keeping
## every source buffer alive after parsing is what turns the Web hall into a
## swap-storm. Decoded resources are unaffected.
static func drop(path: String) -> void:
	bytes.erase(path)


static func clear() -> void:
	json_cache.clear()
	bytes.clear()
	last_error = ""


static func fetch_json(url: String) -> Dictionary:
	if json_cache.has(url):
		return json_cache[url]
	var body := await _http_get(url, 60.0)
	if body.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary:
		json_cache[url] = parsed
		return parsed
	last_error = "JSON parse failed: %s" % url
	return {}


static func fetch_bytes(url: String) -> PackedByteArray:
	if has_bytes(url):
		return bytes[url]
	var body := await _http_get(url, 180.0)
	if not body.is_empty():
		bytes[url] = body
	return body


## On-demand variant used by the incremental model streamer: returns true when
## the bytes are in the cache afterwards, never throws away a partial read.
static func ensure_bytes(url: String) -> bool:
	if has_bytes(url):
		return true
	var body := await _http_get(url, 180.0)
	if body.is_empty():
		return false
	bytes[url] = body
	return true


## Download every URL that is not cached yet, several at a time: a 25-exhibit
## bundle carries ~280 MB of GLBs, and one request in flight pushed the museum
## pack past four minutes in the browser.
static func prefetch(urls: Array, progress: Callable, concurrency: int = 6) -> int:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return 0
	# The scene tree is still adding children when _ready() runs.
	await tree.process_frame
	var queue: Array[String] = []
	for raw in urls:
		var url := String(raw)
		if url.is_empty() or not is_remote(url) or queue.has(url):
			continue
		if bytes.has(url):
			continue
		queue.append(url)
	var total := queue.size()
	if total == 0:
		return 0

	var state := {"ok": 0, "done": 0}
	var active: Array = []
	# The pump refers to itself from the completion callback. A plain local
	# Callable is copied by value into the lambda while it is still null, so the
	# reference is held in a dictionary instead.
	var pump := {"fn": Callable()}

	pump["fn"] = func() -> void:
		while active.size() < concurrency and not queue.is_empty():
			var url: String = queue.pop_front()
			var fetcher := _Fetcher.new()
			tree.root.add_child(fetcher)
			active.append(fetcher)
			fetcher.finished.connect(func(done_url: String, ok: bool, body: PackedByteArray) -> void:
				if ok and not body.is_empty():
					bytes[done_url] = body
					state["ok"] += 1
				else:
					last_error = "fetch failed: %s" % done_url
				state["done"] += 1
				active.erase(fetcher)
				if progress.is_valid():
					progress.call(state["done"], total, done_url)
				(pump["fn"] as Callable).call()
			)
			fetcher.start(url, 300.0)

	(pump["fn"] as Callable).call()
	while state["done"] < total:
		await tree.process_frame
	return int(state["ok"])


static func cached_bytes(url: String) -> PackedByteArray:
	return bytes.get(url, PackedByteArray())


static func _http_get(url: String, timeout_s: float) -> PackedByteArray:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return PackedByteArray()
	await tree.process_frame
	var http := HTTPRequest.new()
	http.use_threads = false
	http.timeout = timeout_s
	tree.root.add_child(http)
	var err := http.request(url)
	if err != OK:
		http.queue_free()
		last_error = "request failed (%d): %s" % [err, url]
		return PackedByteArray()
	var result: Array = await http.request_completed
	http.queue_free()
	var code := int(result[1])
	var body: PackedByteArray = result[3]
	if code != 200 or body.is_empty():
		last_error = "HTTP %d: %s" % [code, url]
		return PackedByteArray()
	return body


## One download coroutine. Separate node so several can run concurrently: each
## owns its HTTPRequest and reports through the finished signal.
class _Fetcher extends Node:
	signal finished(url: String, ok: bool, body: PackedByteArray)

	var _url := ""

	func start(url: String, timeout_s: float) -> void:
		_url = url
		var http := HTTPRequest.new()
		http.use_threads = false
		http.timeout = timeout_s
		add_child(http)
		var err := http.request(url)
		if err != OK:
			finished.emit(_url, false, PackedByteArray())
			queue_free()
			return
		var result: Array = await http.request_completed
		var code := int(result[1])
		var body: PackedByteArray = result[3]
		finished.emit(_url, code == 200 and not body.is_empty(), body)
		queue_free()