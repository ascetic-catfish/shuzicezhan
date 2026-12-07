@tool
extends EditorPlugin
## Build-time helper only.
##
## Godot does not expose LightmapGI::bake() to GDScript, so this plugin drives the
## editor's own Bake Lightmaps action. It only runs when the editor is launched
## with the user arg --bake-museum, so normal editor sessions are untouched.
##
## Command:
##   godot.exe --editor --path godot -- --bake-museum res://venues/museum/baked/MuseumBakeSource.tscn

const BAKE_PATH := "res://venues/museum/baked/museum.lmbake"


func _enter_tree() -> void:
	if "--bake-museum" not in OS.get_cmdline_user_args():
		return
	print("[BAKE] plugin active")
	call_deferred("_run_bake")


func _run_bake() -> void:
	var editor := get_editor_interface()
	var scene_root: Node = null
	for i in range(240):
		await get_tree().process_frame
		scene_root = editor.get_edited_scene_root()
		if scene_root != null:
			break
	if scene_root == null:
		push_error("Gate3 bake: no edited scene root")
		get_tree().quit(2)
		return
	print("[BAKE] scene root=", scene_root.name, " path=", scene_root.scene_file_path)
	var lightmap := scene_root.get_node_or_null("LightmapGI") as LightmapGI
	if lightmap == null:
		push_error("Gate3 bake: no LightmapGI in scene root")
		get_tree().quit(2)
		return
	editor.get_selection().clear()
	editor.get_selection().add_node(lightmap)
	editor.edit_node(lightmap)
	for i in range(30):
		await get_tree().process_frame
	var base := editor.get_base_control()
	var dialog: EditorFileDialog = null
	for candidate in base.find_children("*", "EditorFileDialog", true, false):
		var file_dialog := candidate as EditorFileDialog
		if file_dialog == null:
			continue
		var title := file_dialog.title
		var parent := file_dialog.get_parent()
		var button_text := (parent as Button).text if parent is Button else ""
		if title.contains("光照贴图") or title.contains("LightMap") or title.contains("Lightmap") or button_text.contains("烘焙光照"):
			dialog = file_dialog
			break
	if dialog == null:
		push_error("Gate3 bake: LightmapGI bake file dialog not found")
		get_tree().quit(2)
		return
	var started := Time.get_ticks_msec()
	print("[BAKE] invoking LightmapGI::bake -> ", BAKE_PATH)
	dialog.emit_signal("file_selected", BAKE_PATH)
	var elapsed := Time.get_ticks_msec() - started
	var exists := FileAccess.file_exists(BAKE_PATH)
	var size := FileAccess.get_file_as_bytes(BAKE_PATH).size() if exists else 0
	var data := lightmap.light_data
	print("[BAKE] done ms=%d file=%s bytes=%d data=%s users=%d" % [
		elapsed, str(exists), size, str(data), data.get_user_count() if data != null else -1,
	])
	if not exists or data == null:
		push_error("Gate3 bake: bake did not produce a lightmap")
		get_tree().quit(2)
		return
	# Save the scene so the lightmap data reference is recorded alongside the source.
	editor.save_scene()
	print("[BAKE] scene saved")
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0)
