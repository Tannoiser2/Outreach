extends SceneTree
## Prova dei gesti con le dita sulla vista 3D:
## la rotazione segue le dita, due dita inclinano la vista, la mappa non salta quando si staccano le dita,
## un dito sposta, il pizzico ingrandisce.
## godot --headless --path . -s tests/prova_tocco.gd

var errori := 0
var verifiche := 0
var n

func controlla(ok: bool, cosa: String) -> void:
	verifiche += 1
	print(("OK    " if ok else "ERRORE ") + cosa)
	if not ok:
		errori += 1

func invia(e: InputEvent) -> void:
	n._gui_input(e)

func tocca(i: int, p: Vector2, giu: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = giu
	invia(e)

func trascina(i: int, da: Vector2, a: Vector2) -> void:
	# a piccoli passi, come le dita vere
	var passi := 10
	for k in passi:
		var e := InputEventScreenDrag.new()
		e.index = i
		var p0 := da.lerp(a, float(k) / passi)
		var p1 := da.lerp(a, float(k + 1) / passi)
		e.position = p1
		e.relative = p1 - p0
		invia(e)

## due dita che girano insieme attorno al loro centro (il punto medio resta fermo: niente spostamento)
func gira_due(c: Vector2, a: Vector2, b: Vector2, gradi: float) -> void:
	var passi := 10
	for k in passi:
		for coppia in [[0, a], [1, b]]:
			var e := InputEventScreenDrag.new()
			e.index = coppia[0]
			var p0 := ruota_intorno(c, coppia[1], gradi * k / passi)
			var p1 := ruota_intorno(c, coppia[1], gradi * (k + 1) / passi)
			e.position = p1
			e.relative = p1 - p0
			invia(e)

func ruota_intorno(c: Vector2, p: Vector2, gradi: float) -> Vector2:
	return c + (p - c).rotated(deg_to_rad(gradi))

func cam() -> Camera3D:
	return n.cam

## posizione sullo schermo (coordinate degli eventi) di un punto del mondo
func schermo(w: Vector3) -> Vector2:
	n._camera()
	return n.cam.unproject_position(w) * (n.size / Vector2(n.vp.size))

func stato() -> Transform3D:
	n._camera()
	return cam().global_transform


## Mappa 2D (senza rotazione): un dito sposta, il pizzico ingrandisce, staccando un dito non salta.
var m2

func invia2(e: InputEvent) -> void:
	m2._gui_input(e)

func mondo2(p: Vector2) -> Vector2:
	return (p - m2.pan) / m2.zoom

func stato2() -> Array:
	return [m2.pan, m2.zoom]

func tocca2(i: int, p: Vector2, giu: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = giu
	invia2(e)

func trascina2(i: int, da: Vector2, a: Vector2) -> void:
	var passi := 10
	for k in passi:
		var e := InputEventScreenDrag.new()
		e.index = i
		var p0 := da.lerp(a, float(k) / passi)
		var p1 := da.lerp(a, float(k + 1) / passi)
		e.position = p1
		e.relative = p1 - p0
		invia2(e)

func prova_2d() -> void:
	m2 = (load("res://scripts/ui/board2d.gd") as GDScript).new()
	m2.size = Vector2(1200, 800)
	root.add_child(m2)
	await process_frame
	m2.size = Vector2(1200, 800)
	m2.zoom = 0.5
	m2.pan = Vector2(-100, -50)
	var c: Vector2 = m2.size / 2.0
	# un dito: il punto della mappa sotto il dito resta sotto il dito
	var p0 := c + Vector2(40, 30)
	var w0 := mondo2(p0)
	tocca2(0, p0, true)
	trascina2(0, p0, p0 + Vector2(120, -80))
	tocca2(0, p0 + Vector2(120, -80), false)
	controlla(mondo2(p0 + Vector2(120, -80)).distance_to(w0) < 2.0 / m2.zoom, "2D: un dito trascina la mappa (il punto resta sotto il dito)")
	# pizzico
	var z0: float = m2.zoom
	tocca2(0, c + Vector2(-100, 0), true)
	tocca2(1, c + Vector2(100, 0), true)
	trascina2(0, c + Vector2(-100, 0), c + Vector2(-160, 0))
	controlla(m2.zoom > z0 * 1.15, "2D: il pizzico ingrandisce (%.2f -> %.2f)" % [z0, m2.zoom])
	# stacco un dito e trascino l'altro: niente salto
	tocca2(0, c + Vector2(-160, 0), false)
	var prima := stato2()
	trascina2(1, c + Vector2(100, 0), c + Vector2(200, 60))
	controlla(str(stato2()) == str(prima), "2D: staccando un dito la mappa non salta")
	tocca2(1, c + Vector2(200, 60), false)

func _initialize() -> void:
	await prova_2d()
	n = (load("res://scripts/ui/board3d.gd") as GDScript).new()
	n.size = Vector2(1200, 800)
	root.add_child(n)
	await process_frame
	n.size = Vector2(1200, 800)
	n.yaw = 0.3
	n.pitch = 0.9
	n.dist = 30.0
	n._camera()
	await process_frame
	await process_frame
	var c: Vector2 = schermo(n.target)
	# ---------------------------------------------------------------- rotazione
	var terra: Vector3 = n.target + Vector3(3, 0, 1)
	var s0 := schermo(terra)
	var a := c + Vector2(-150, 0)
	var b := c + Vector2(150, 0)
	tocca(0, a, true)
	tocca(1, b, true)
	gira_due(c, a, b, 20)
	var s1 := schermo(terra)
	var giro := (s0 - c).angle_to(s1 - c)
	controlla(giro > 0.05, "3D: la mappa gira nello stesso verso delle dita (%.1f gradi, dita +20)" % rad_to_deg(giro))
	# ---------------------------------------------------------------- niente salto
	tocca(0, ruota_intorno(c, a, 20), false)
	var prima := stato()
	var b2 := ruota_intorno(c, b, 20)
	trascina(1, b2, b2 + Vector2(-90, 120))
	await process_frame
	controlla(stato().origin.distance_to(prima.origin) < 0.001 and stato().basis.is_equal_approx(prima.basis), "3D: staccando un dito la mappa non salta")
	tocca(1, b2 + Vector2(-90, 120), false)
	# ---------------------------------------------------------------- un dito sposta
	var p0 := c + Vector2(30, 20)
	var prima_sp := stato()
	var w0 := schermo(terra)
	tocca(0, p0, true)
	trascina(0, p0, p0 + Vector2(120, -80))
	tocca(0, p0 + Vector2(120, -80), false)
	await process_frame
	var w1 := schermo(terra)
	controlla(stato().origin.distance_to(prima_sp.origin) > 0.05 and (w1 - w0).dot(Vector2(120, -80)) > 0.0, "3D: un dito sposta la mappa e la mappa segue il dito")
	# ---------------------------------------------------------------- pizzico
	var d0 := stato().origin.distance_to(n.target)
	tocca(0, c + Vector2(-100, 0), true)
	tocca(1, c + Vector2(100, 0), true)
	trascina(0, c + Vector2(-100, 0), c + Vector2(-160, 0))
	tocca(0, c + Vector2(-160, 0), false)
	tocca(1, c + Vector2(100, 0), false)
	await process_frame
	var d1 := stato().origin.distance_to(n.target)
	controlla(d1 < d0 * 0.9, "3D: il pizzico ingrandisce (distanza %.2f -> %.2f)" % [d0, d1])
	# ---------------------------------------------------------------- inclinazione
	var p_prima: float = n.pitch
	tocca(0, c + Vector2(-120, 100), true)
	tocca(1, c + Vector2(120, 100), true)
	trascina(0, c + Vector2(-120, 100), c + Vector2(-120, 0))
	trascina(1, c + Vector2(120, 100), c + Vector2(120, 0))
	tocca(0, c + Vector2(-120, 0), false)
	tocca(1, c + Vector2(120, 0), false)
	var p_dopo: float = n.pitch
	controlla(absf(p_dopo - p_prima) > 0.1, "3D: due dita che salgono insieme inclinano la vista (pitch %.2f -> %.2f)" % [p_prima, p_dopo])
	controlla(p_dopo < p_prima, "3D: dita che salgono = vista più radente")

	print("PROVA TOCCO: %d verifiche, " % verifiche, "tutto a posto" if errori == 0 else "%d errori" % errori)
	quit(1 if errori > 0 else 0)
