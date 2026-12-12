extends Node
const Main = preload("res://main.gd")
const Gfx = preload("res://gfx.gd")
const Cfg = preload("res://cfg.gd")
const Tracks = preload("res://tracks.gd")
class PreviewMain:
 extends Main
 func _build_environment():
  rng.seed = 5024
  super._build_environment()
func capture(label):
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://build/wet-traffic-" + label + ".png")
 print("CAPTURED ", label)
func _ready():
 Cfg._ensure()
 Cfg.values["game"] = Cfg.defaults("game")
 var quality := OS.get_environment("ATM_QUALITY") if OS.has_environment("ATM_QUALITY") else "Hoch"
 Cfg.values["quality"] = Cfg.preset_values("quality", quality)
 Tracks.current = -1
 Tracks.menu_pending = true
 Gfx.biome = int(OS.get_environment("ATM_BIOME")) if OS.has_environment("ATM_BIOME") else 4
 Gfx.cockpit = false
 Gfx.rain = OS.get_environment("ATM_WET") == "1"
 Gfx.sky3d = OS.get_environment("ATM_FALLBACK") != "1"
 Gfx.set_tod(int(OS.get_environment("ATM_TOD")))
 var main = PreviewMain.new()
 add_child(main)
 main.set_process(false)
 main.distance = float(OS.get_environment("COCKPIT_DISTANCE"))
 main.course.update(main.distance)
 main.world.scroll(0)
 main.in_menu = false
 var tunnel_preview: bool = main.world.feature_at(main.distance) == 1
 main.cur_speed = 35 if tunnel_preview else 80
 main.speed = main.cur_speed
 if OS.get_environment("COCKPIT_TURBO") == "1":
  main.power.turbo = 1.0
  main.speed = main.MAX_SPEED
  main.cur_speed = main.MAX_SPEED
 main.camrig.apply_view()
 for i in 60: main.camrig.update(0.016)
 if OS.get_environment("COCKPIT_PORTRAIT") == "1": get_window().size = Vector2i(360,640)
 main.hud.track_menu.hide()
 main.hud.intro_ui.hide()
 var hud = main.hud.arcade_hud
 hud.show()
 hud.score = 12840
 hud._shown_score = 12840
 hud.kmh = 126
 hud.track = true
 hud.track_name = "ALPENPASS"
 hud.time_left = 37.4
 hud.sect = 2
 hud.sect_n = 5
 hud.progress = 0.4
 hud.event_text = ""
 hud.queue_redraw()
 
 main.player.position.x = 0
 main.steer.x = 0
 for index in 18:
  var kind = index % 5
  var e = preload("res://traffic.gd").Enemy.new()
  e.x = float(index % 3 - 1) * 5.0
  e.lane_x = e.x
  e.z = main.player.position.z - 20.0 - float(index / 3) * 9.0
  e.want = 35 if tunnel_preview else 70
  e.speed = e.want
  e.node = Gfx.build_car(kind,[Color("b5bac2"),Color("267bb8"),Color("dfded2"),Color("bd673d"),Color("8cb69c")][kind])
  e.node.position = Vector3(e.x,0,e.z)
  main.add_child(e.node)
  main.traffic.list.append(e)

 main.set_process(true)
 main.weather.update_dust(false, main.player.position, 0)
 main.weather.update_rain(0, 65)
 await get_tree().create_timer(0.35).timeout
 if main.sky3d_link != null: main.sky3d_link.update(0)
 await get_tree().create_timer(0.15).timeout
 main.camrig.update(0.016)
 if OS.get_environment("PREVIEW_PROFILE") == "1":
  var frames: Array[float] = []
  var previous := Time.get_ticks_usec()
  for i in 120:
   await get_tree().process_frame
   var current := Time.get_ticks_usec()
   if i >= 30: frames.append(float(current - previous) / 1000.0)
   previous = current
  frames.sort()
  print("PREVIEW_PERF quality=",quality," median_ms=",frames[frames.size()/2]," p95_ms=",frames[int(frames.size()*0.95)])
 main.set_process(false)
 print("PREVIEW_SCENE quality=",quality," distance=",main.distance," feature=",main.world.feature_at(main.distance))
 if tunnel_preview: assert(main.world.feature_at(main.distance) == 1, "Tunnel capture must remain inside the tunnel")
 print("PREVIEW capture_start ms=",Time.get_ticks_msec())
 await capture(OS.get_environment("ATM_LABEL"))
 if OS.get_environment("PREVIEW_STOP_GAME_TIME") == "1":
  Engine.time_scale = 0.0
  get_tree().paused = true
 await preload("res://tools/preview_shutdown.gd").finish(get_tree(), main)
