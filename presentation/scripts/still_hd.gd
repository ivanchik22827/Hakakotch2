extends SceneTree
func _initialize():
 run.call_deferred()
func run():
 var args=OS.get_cmdline_user_args()
 root.mode=Window.MODE_WINDOWED
 root.borderless=true
 root.position=Vector2i(-10000,-10000)
 root.size=Vector2i(3456,1944) if args[0]=="menu" else Vector2i(2560,1440)
 await process_frame
 var err=change_scene_to_file("res://"+args[1])
 if err!=OK:
  quit(2)
  return
 if args[0]=="reverse":
  await scene_changed
  for k in [0,2,4,6,8]:
   current_scene.call("_press",k)
 for i in range(int(args[2])):
  await process_frame
 await RenderingServer.frame_post_draw
 var pic=root.get_texture().get_image()
 print("CAPTURE ",pic.get_size()," ",args[0])
 pic.save_png("res://presentation/assets/hd/"+args[0]+".png")
 quit()

