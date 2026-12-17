extends "res://tools/rooftop_evidence.gd"

const REFINEMENT_OUTPUT := "res://reports-local/m05_1"


func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	var output: String = ProjectSettings.globalize_path(REFINEMENT_OUTPUT)
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	lab = APARTMENT.instantiate()
	root.add_child(lab)
	state = lab.ocean_state
	view_camera = lab.observer.camera
	view_camera.top_level = true
	lab.set_quality(2)
	seek(0.0)
	for shot: Array in [["01-front", FRONT], ["02-highway", RIGHT], ["03-ocean", OCEAN]]:
		pose(shot[1])
		await save_frame(output.path_join(shot[0] + ".png"))
	view_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view_camera.size = 255.0
	view_camera.global_position = Vector3(-19, 310, 33)
	view_camera.rotation_degrees = Vector3(-90, 0, 0)
	lab.world_environment.environment.fog_enabled = false
	await save_frame(output.path_join("04-overhead.png"))
	lab.world_environment.environment.fog_enabled = true
	view_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	select_pose(1, DECK)
	await save_frame(output.path_join("05-dark-roof.png"))
	world_pose(Vector3(125.2, 35.47, 108.20), Vector3(129.2, 33.35, 110.20), 60.0)
	await save_frame(output.path_join("06-red-access-ladder.png"))
	select_pose(1, WASH)
	seek(83.73)
	await save_frame(output.path_join("07-roof-crest.png"))
	lab.apartment_audio.stop_all()
	await create_timer(0.18).timeout
	lab.queue_free()
	await lab.tree_exited
	await process_frame
	quit(1 if evidence_failed else 0)
