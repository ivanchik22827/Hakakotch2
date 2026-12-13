extends SceneTree
## Технический маршрут для сборки. Запускать только через warm.ps1 в чистом профиле.
var last := 0
var stage := ""
var times: Array[float] = []
var init_time := 0
var game: Node

func _initialize():
	run.call_deferred()

func tick():
	var now:=Time.get_ticks_usec()
	if last:
		var elapsed:float=(now-last)*0.001
		times.append(elapsed)
		if elapsed>=32:
			print("SPIKE ",stage," frame ",times.size()," ms ",snappedf(elapsed,0.1)," scene ", current_scene.name if current_scene else "-")
	last=now

func mark(label:String):
	var now:=Time.get_ticks_usec()
	if not times.is_empty():
		times.sort()
		print("PHASE ",stage," wall=",roundi((now-init_time)*0.001)," p95=",snappedf(times[int(times.size()*0.95)],0.1)," worst=",snappedf(times[-1],0.1)," frames=",times.size()," textures=",roundi(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576))
	times.clear()
	init_time=now
	stage=label

func wait_frames(n):
	for i in n:
		await process_frame

func until_scene(id):
	while current_scene==null or current_scene.scene_file_path!=game.CHAPTERS[id]:
		await process_frame

func run():
	game=root.get_node("Game")
	var sandbox := OS.get_environment("STORK_TEST_PROFILE").replace("\\", "/")
	if sandbox.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(sandbox + "/"):
		quit(2)
		return
	seed(42)
	change_scene_to_file(game.MENU)
	await wait_frames(60)
	process_frame.connect(tick)
	mark("menu-intro")
	game.start_new()
	while game.is_loading():
		await process_frame
	mark("intro")
	await wait_frames(300)
	mark("immersion")
	var intro=current_scene
	intro.beat=intro.LINES.size()-1
	intro.get_node("HUD/Panel/Line").visible_ratio=1.0
	intro._advance(true)
	await until_scene(&"euphrosyne")
	mark("village-in")
	await wait_frames(175)
	mark("vera-prep")
	current_scene._prepare_vera()
	while current_scene._preparing:
		await process_frame
	mark("rupture")
	current_scene._run_rupture()
	await until_scene(&"vera")
	mark("city-in")
	await wait_frames(170)
	mark("station-prep")
	var city=current_scene
	city._s_interro()
	await wait_frames(1)
	while city.handoff._busy:
		await process_frame
	mark("interrogation")
	await wait_frames(180)
	mark("station-switch")
	city.handoff.advance(city.MARINA)
	await until_scene(&"marina")
	mark("station-in")
	await wait_frames(195)
	mark("outro-prep")
	current_scene._prepare_outro()
	while current_scene.handoff._busy:
		await process_frame
	mark("outro-switch")
	current_scene._run_finale()
	await until_scene(&"outro")
	await wait_frames(45)
	mark("credits")
	game.finish()
	while game.is_loading():
		await process_frame
	await wait_frames(60)
	mark("menu")
	game.to_menu()
	while game.is_loading():
		await process_frame
	await wait_frames(40)
	mark("done")
	print("ROUTE_COMPLETE")
	quit()
