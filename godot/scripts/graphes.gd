extends Control

# Graphiques temps réel de la soucoupe et de la voiture.
# Le même script sert aux panneaux ; le type se règle dans l'inspecteur.
# L'accélération est estimée empiriquement en dérivant deux fois la position
# de la soucoupe (node "position_bille" de la voiture), à une fréquence réglable.

enum TypeGraphe {
	ACCELERATION,
	VITESSE_SOUCOUPE,
	VITESSE_VOITURE,
	SUIVI_LIGNE,
	DISTANCE_OBSTACLE,
}

@export var type_graphe := TypeGraphe.ACCELERATION
@export var chemin_soucoupe: NodePath = ^"../../PiCar/position_bille"
@export var chemin_voiture: NodePath = ^"../../PiCar"
@export var fenetre_s := 8.0
@export var echelle_scene := 10.0	# le node Main de main.tscn est mis à l'échelle 10
@export var accel_max := 0.0		# 0 = lire Config.accel_max au démarrage
@export var frequence_echantillonnage := 60.0	# Hz (0 = chaque tick physique)
@export var vitesse_haut := 0.0		# m/s, 0 = échelle automatique
@export var distance_haut := 0.0	# m, 0 = échelle automatique

const TITRE_ACCELERATION := "Accélération de la soucoupe (m/s²)"
const TITRE_VITESSE_SOUCOUPE := "Vitesse de la soucoupe (m/s)"
const TITRE_VITESSE_VOITURE := "Vitesse de la voiture (m/s)"
const TITRE_SUIVI_LIGNE := "Suivi de ligne"
const TITRE_DISTANCE_OBSTACLE := "Distance de l'obstacle (m)"

const COULEUR_FOND := Color(0.04, 0.04, 0.06, 0.78)
const COULEUR_GRILLE := Color(1.0, 1.0, 1.0, 0.10)
const COULEUR_TEXTE := Color(1.0, 1.0, 1.0, 0.60)
const COULEUR_TITRE := Color(1.0, 1.0, 1.0, 0.95)
const COULEUR_MAX := Color(1.0, 0.33, 0.33, 0.90)
const COULEUR_TOTAL := Color(1.0, 1.0, 1.0, 0.95)
const COULEUR_LON := Color(0.35, 0.80, 1.0, 0.90)
const COULEUR_LAT := Color(1.0, 0.72, 0.25, 0.90)
const COULEUR_VITESSE_SOUCOUPE := Color(0.40, 0.90, 0.60, 0.95)
const COULEUR_VITESSE_VOITURE := Color(0.55, 0.65, 1.0, 0.95)
const COULEUR_DISTANCE_OBSTACLE := Color(1.0, 0.72, 0.25, 0.95)
const COULEUR_SEUIL_RALENTISSEMENT := Color(1.0, 0.33, 0.33, 0.95)
const COULEUR_DISTANCE_ARRET := Color(0.35, 0.80, 1.0, 0.95)
const COULEUR_V_MIN := Color(0.35, 0.80, 1.0, 0.85)
const COULEUR_V_MAX := Color(1.0, 0.33, 0.33, 0.90)
const COULEUR_POS_BRUTE := Color(0.72, 0.72, 0.78, 0.70)
const COULEUR_POS_FILTREE := Color(0.40, 0.90, 0.60, 0.95)
const COULEUR_DIR_CONSIGNE := Color(1.0, 0.72, 0.25, 0.95)
const COULEUR_DIR_CONTRAINTE := Color(0.35, 0.80, 1.0, 0.95)

const MARGE_GAUCHE := 40.0
const MARGE_HAUT := 40.0
const MARGE_HAUT_SUIVI := 48.0
const MARGE_DROITE := 8.0
const MARGE_DROITE_SUIVI := 34.0
const MARGE_BAS := 12.0
const TAILLE_POLICE := 11
const TAILLE_POLICE_TITRE := 13

var _soucoupe: Node3D = null
var _voiture: Node = null
var _temps := 0.0
var _accumulateur := 0.0
var _derniere_pos := Vector3.ZERO
var _derniere_vitesse := Vector3.ZERO
var _nb_mesures := 0

var _t := PackedFloat32Array()
var _a_tot := PackedFloat32Array()
var _a_lon := PackedFloat32Array()
var _a_lat := PackedFloat32Array()
var _v := PackedFloat32Array()
var _v_voiture := PackedFloat32Array()
var _distance_obstacle := PackedFloat32Array()
var _pos_brute := PackedFloat32Array()
var _pos_filtree := PackedFloat32Array()
var _dir_consigne := PackedFloat32Array()
var _dir_contrainte := PackedFloat32Array()

var _v_min := 0.0
var _v_max := 0.0
var _trim_deg := 0.0


func _ready() -> void:
	_soucoupe = get_node_or_null(chemin_soucoupe) as Node3D
	if _soucoupe == null:
		push_warning("Graphes : soucoupe introuvable (%s)" % chemin_soucoupe)

	_voiture = get_node_or_null(chemin_voiture)
	if _voiture != null:
		# v_min/v_max peuvent être absents si le script de la voiture ne les expose pas encore
		var v_min_prop = _voiture.get("v_min")
		var v_max_prop = _voiture.get("v_max")
		if v_min_prop != null:
			_v_min = float(v_min_prop)
		if v_max_prop != null:
			_v_max = float(v_max_prop)

	var config := get_node_or_null("/root/Config")
	if config != null:
		_trim_deg = float(config.trim_direction_deg)
		if accel_max <= 0.0:
			accel_max = float(config.accel_max)


func _physics_process(delta: float) -> void:
	if _soucoupe == null or delta <= 0.0001:
		return

	# Échantillonnage à la fréquence choisie (la physique tourne à 240 Hz)
	var periode := delta
	if frequence_echantillonnage > 0.0:
		periode = 1.0 / frequence_echantillonnage
	_accumulateur += delta
	if _accumulateur < periode:
		return

	var dt := _accumulateur
	_accumulateur = 0.0
	_temps += dt

	var pos := _soucoupe.global_position / echelle_scene

	# Les deux premières mesures servent à amorcer la dérivée première
	if _nb_mesures < 2:
		if _nb_mesures == 1:
			_derniere_vitesse = (pos - _derniere_pos) / dt
		_derniere_pos = pos
		_nb_mesures += 1
		return

	var vitesse := (pos - _derniere_pos) / dt
	var accel := (vitesse - _derniere_vitesse) / dt
	_derniere_pos = pos
	_derniere_vitesse = vitesse

	# Projection sur les axes de la voiture (normalisés, car le parent est mis à l'échelle 10)
	var avant := -_soucoupe.global_transform.basis.z.normalized()
	var lateral := _soucoupe.global_transform.basis.x.normalized()
	var vitesse_voiture := 0.0
	var position_brute := NAN
	var position_filtree := 0.0
	var direction_consigne := 0.0
	var direction_contrainte := 0.0
	var distance_obstacle := NAN
	if _voiture != null:
		vitesse_voiture = _lire_float(_voiture, "vitesse", 0.0)
		position_brute = _lire_float(_voiture, "position_brute", NAN)
		position_filtree = _lire_float(_voiture, "position_filtree", 0.0)
		direction_consigne = _lire_float(_voiture, "direction_consigne", 0.0)
		direction_contrainte = _lire_float(_voiture, "direction", 0.0)
		distance_obstacle = _lire_float(_voiture, "distance_obstacle", NAN)
	_ajouter_echantillon(accel.length(), accel.dot(avant), accel.dot(lateral), vitesse.length(), vitesse_voiture,
		distance_obstacle, position_brute, position_filtree, direction_consigne, direction_contrainte)


func _lire_float(objet: Object, propriete: String, defaut: float) -> float:
	var valeur = objet.get(propriete)
	if valeur == null:
		return defaut
	return float(valeur)


func _ajouter_echantillon(a_tot: float, a_lon: float, a_lat: float, v: float, v_voiture: float,
		distance_obstacle: float, pos_brute: float, pos_filtree: float,
		dir_consigne: float, dir_contrainte: float) -> void:
	_t.append(_temps)
	_a_tot.append(a_tot)
	_a_lon.append(a_lon)
	_a_lat.append(a_lat)
	_v.append(v)
	_v_voiture.append(v_voiture)
	_distance_obstacle.append(distance_obstacle)
	_pos_brute.append(pos_brute)
	_pos_filtree.append(pos_filtree)
	_dir_consigne.append(dir_consigne)
	_dir_contrainte.append(dir_contrainte)

	# Purge des échantillons sortis de la fenêtre glissante
	var debut := 0
	var limite := _temps - fenetre_s
	while debut < _t.size() and _t[debut] < limite:
		debut += 1
	if debut > 0:
		_t = _t.slice(debut)
		_a_tot = _a_tot.slice(debut)
		_a_lon = _a_lon.slice(debut)
		_a_lat = _a_lat.slice(debut)
		_v = _v.slice(debut)
		_v_voiture = _v_voiture.slice(debut)
		_distance_obstacle = _distance_obstacle.slice(debut)
		_pos_brute = _pos_brute.slice(debut)
		_pos_filtree = _pos_filtree.slice(debut)
		_dir_consigne = _dir_consigne.slice(debut)
		_dir_contrainte = _dir_contrainte.slice(debut)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COULEUR_FOND)

	var police := ThemeDB.fallback_font
	match type_graphe:
		TypeGraphe.ACCELERATION:
			_dessiner_acceleration(police)
		TypeGraphe.VITESSE_SOUCOUPE:
			_dessiner_vitesse_soucoupe(police)
		TypeGraphe.VITESSE_VOITURE:
			_dessiner_vitesse_voiture(police)
		TypeGraphe.SUIVI_LIGNE:
			_dessiner_suivi_ligne(police)
		TypeGraphe.DISTANCE_OBSTACLE:
			_dessiner_distance_obstacle(police)


func _dessiner_acceleration(police: Font) -> void:
	_dessiner_titre(TITRE_ACCELERATION, police)

	var a_max := maxf(accel_max, 0.001)
	var a_haut := maxf(a_max * 1.6, 0.001)
	var zone := _zone()

	for valeur in [0.0, a_max * 0.5, a_max, a_max * 1.5]:
		_dessiner_ligne_grille(valeur, a_haut, zone, police)

	# Ligne de consigne a_max
	var y_max := _y_pour(a_max, a_haut, zone)
	draw_line(Vector2(zone.position.x, y_max), Vector2(zone.end.x, y_max), COULEUR_MAX, 1.5)

	_dessiner_courbe(_a_lat, COULEUR_LAT, 1.2, a_haut, zone)
	_dessiner_courbe(_a_lon, COULEUR_LON, 1.2, a_haut, zone)
	_dessiner_courbe(_a_tot, COULEUR_TOTAL, 1.8, a_haut, zone)

	if not _a_tot.is_empty():
		var i := _a_tot.size() - 1
		_dessiner_entete("a=%.4f   lon=%.4f   lat=%.4f   max=%.4f" % [
			_a_tot[i], _a_lon[i], _a_lat[i], a_max
		], zone, police)


func _dessiner_vitesse_soucoupe(police: Font) -> void:
	_dessiner_titre(TITRE_VITESSE_SOUCOUPE, police)

	var v_haut := vitesse_haut
	if v_haut <= 0.0:
		v_haut = 0.10
	var zone := _zone()

	for i in 5:
		_dessiner_ligne_grille(v_haut * float(i) / 4.0, v_haut, zone, police)

	_dessiner_courbe(_v, COULEUR_VITESSE_SOUCOUPE, 1.8, v_haut, zone)

	if not _v.is_empty():
		var i := _v.size() - 1
		_dessiner_entete("v=%.4f m/s" % _v[i], zone, police)


func _dessiner_vitesse_voiture(police: Font) -> void:
	_dessiner_titre(TITRE_VITESSE_VOITURE, police)

	var v_haut := vitesse_haut
	if v_haut <= 0.0:
		v_haut = maxf(_v_max * 1.3, 0.01)
	var zone := _zone()

	for i in 5:
		_dessiner_ligne_grille(v_haut * float(i) / 4.0, v_haut, zone, police)

	if _v_max > 0.0:
		_dessiner_reference(_v_min, "v_min", COULEUR_V_MIN, v_haut, zone, police)
		_dessiner_reference(_v_max, "v_max", COULEUR_V_MAX, v_haut, zone, police)
	_dessiner_courbe(_v_voiture, COULEUR_VITESSE_VOITURE, 1.8, v_haut, zone)

	if not _v_voiture.is_empty():
		var i := _v_voiture.size() - 1
		var texte := "v=%.4f" % _v_voiture[i]
		if _v_max > 0.0:
			texte += "   v_min=%.4f   v_max=%.4f" % [_v_min, _v_max]
		_dessiner_entete(texte, zone, police)


func _dessiner_distance_obstacle(police: Font) -> void:
	_dessiner_titre(TITRE_DISTANCE_OBSTACLE, police)

	var seuil_slow_down := NAN
	if _voiture != null:
		seuil_slow_down = _lire_float(_voiture, "seuil_slow_down", NAN)
	var config := get_node_or_null("/root/Config")
	var distance_arret := NAN
	if config != null:
		distance_arret = _lire_float(config, "distance_arret", NAN)

	var d_haut := distance_haut
	if d_haut <= 0.0:
		var distance_max := 0.0
		for distance in _distance_obstacle:
			if is_finite(distance):
				distance_max = maxf(distance_max, distance)
		if is_finite(seuil_slow_down):
			distance_max = maxf(distance_max, seuil_slow_down)
		if is_finite(distance_arret):
			distance_max = maxf(distance_max, distance_arret)
		d_haut = maxf(distance_max * 1.2, 1.0)
	var zone := _zone()

	for i in 5:
		_dessiner_ligne_grille(d_haut * float(i) / 4.0, d_haut, zone, police)

	if is_finite(seuil_slow_down):
		_dessiner_reference(seuil_slow_down, "seuil_slow_down", COULEUR_SEUIL_RALENTISSEMENT,
			d_haut, zone, police)
	if is_finite(distance_arret):
		_dessiner_reference(distance_arret, "Config.distance_arret", COULEUR_DISTANCE_ARRET,
			d_haut, zone, police)

	_dessiner_courbe(_distance_obstacle, COULEUR_DISTANCE_OBSTACLE, 1.8, d_haut, zone)

	if not _distance_obstacle.is_empty():
		var distance := _distance_obstacle[-1]
		var texte := "d=%.3f m" % distance if is_finite(distance) else "Aucun obstacle détecté"
		_dessiner_entete(texte, zone, police)


func _dessiner_suivi_ligne(police: Font) -> void:
	_dessiner_titre(TITRE_SUIVI_LIGNE, police)

	var zone := Rect2(
		MARGE_GAUCHE,
		MARGE_HAUT_SUIVI,
		maxf(size.x - MARGE_GAUCHE - MARGE_DROITE_SUIVI, 1.0),
		maxf(size.y - MARGE_HAUT_SUIVI - MARGE_BAS, 1.0)
	)

	if absf(_trim_deg) > 0.01:
		draw_string(police, Vector2(size.x - MARGE_DROITE_SUIVI, 16.0),
			"trim %.1f°" % _trim_deg, HORIZONTAL_ALIGNMENT_RIGHT,
			MARGE_DROITE_SUIVI, TAILLE_POLICE, COULEUR_TEXTE)

	_dessiner_grille_suivi(zone, police)
	_dessiner_courbe(_pos_brute, COULEUR_POS_BRUTE, 1.0, 4.0, zone, true)
	_dessiner_courbe(_pos_filtree, COULEUR_POS_FILTREE, 1.8, 4.0, zone, true)
	_dessiner_courbe(_dir_consigne, COULEUR_DIR_CONSIGNE, 1.5, 1.0, zone, true)
	_dessiner_courbe(_dir_contrainte, COULEUR_DIR_CONTRAINTE, 1.8, 1.0, zone, true)

	var x := 4.0
	x = _dessiner_legende_item("pos brute", COULEUR_POS_BRUTE, x, 31.0, police)
	x = _dessiner_legende_item("pos filtrée", COULEUR_POS_FILTREE, x, 31.0, police)
	x = _dessiner_legende_item("dir consigne", COULEUR_DIR_CONSIGNE, x, 31.0, police)
	x = _dessiner_legende_item("dir contrainte", COULEUR_DIR_CONTRAINTE, x, 31.0, police)


func _dessiner_grille_suivi(zone: Rect2, police: Font) -> void:
	for i in 5:
		var fraction := -1.0 + 0.5 * float(i)
		var y := _y_pour_signe(fraction, 1.0, zone)
		var couleur := COULEUR_GRILLE
		var epaisseur := 1.0
		if i == 2:
			couleur = Color(1.0, 1.0, 1.0, 0.22)
			epaisseur = 1.2
		draw_line(Vector2(zone.position.x, y), Vector2(zone.end.x, y), couleur, epaisseur)
		draw_string(police, Vector2(4.0, y + 4.0), "%.1f" % (fraction * 4.0),
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAILLE_POLICE, COULEUR_TEXTE)
		draw_string(police, Vector2(zone.end.x + 4.0, y + 4.0), "%.1f" % fraction,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAILLE_POLICE, COULEUR_TEXTE)


func _dessiner_legende_item(texte: String, couleur: Color, x: float, y: float, police: Font) -> float:
	draw_line(Vector2(x, y), Vector2(x + 12.0, y), couleur, 2.0)
	draw_string(police, Vector2(x + 16.0, y + 4.0), texte,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAILLE_POLICE, couleur)
	var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAILLE_POLICE).x
	return x + 16.0 + largeur + 14.0


func _zone() -> Rect2:
	return Rect2(
		MARGE_GAUCHE,
		MARGE_HAUT,
		maxf(size.x - MARGE_GAUCHE - MARGE_DROITE, 1.0),
		maxf(size.y - MARGE_HAUT - MARGE_BAS, 1.0)
	)


func _dessiner_titre(texte: String, police: Font) -> void:
	draw_string(police, Vector2(0.0, 16.0), texte,
		HORIZONTAL_ALIGNMENT_CENTER, size.x, TAILLE_POLICE_TITRE, COULEUR_TITRE)


func _dessiner_entete(texte: String, zone: Rect2, police: Font) -> void:
	draw_string(police, Vector2(zone.position.x + 4.0, 33.0), texte,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAILLE_POLICE, COULEUR_TEXTE)


func _dessiner_ligne_grille(valeur: float, echelle: float, zone: Rect2, police: Font) -> void:
	var y := _y_pour(valeur, echelle, zone)
	draw_line(Vector2(zone.position.x, y), Vector2(zone.end.x, y), COULEUR_GRILLE, 1.0)
	draw_string(police, Vector2(4.0, y + 4.0), "%.3f" % valeur,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAILLE_POLICE, COULEUR_TEXTE)


func _dessiner_reference(valeur: float, nom: String, couleur: Color, echelle: float,
		zone: Rect2, police: Font) -> void:
	var y := _y_pour(valeur, echelle, zone)
	draw_line(Vector2(zone.position.x, y), Vector2(zone.end.x, y), couleur, 1.2)
	draw_string(police, Vector2(zone.position.x, y - 3.0), "%s=%.3f" % [nom, valeur],
		HORIZONTAL_ALIGNMENT_RIGHT, zone.size.x, TAILLE_POLICE, couleur)


func _dessiner_courbe(valeurs: PackedFloat32Array, couleur: Color, epaisseur: float,
		echelle: float, zone: Rect2, signe := false) -> void:
	if valeurs.size() < 2:
		return

	var points := PackedVector2Array()
	var t_debut := _temps - fenetre_s
	for i in valeurs.size():
		if not is_finite(valeurs[i]):
			if points.size() >= 2:
				draw_polyline(points, couleur, epaisseur, true)
			points.clear()
			continue
		var x := zone.position.x + ((_t[i] - t_debut) / fenetre_s) * zone.size.x
		var y := _y_pour_signe(valeurs[i], echelle, zone) if signe else _y_pour(valeurs[i], echelle, zone)
		points.append(Vector2(x, y))
	if points.size() >= 2:
		draw_polyline(points, couleur, epaisseur, true)


func _y_pour(valeur: float, echelle: float, zone: Rect2) -> float:
	return zone.end.y - clampf(valeur / echelle, 0.0, 1.0) * zone.size.y


func _y_pour_signe(valeur: float, echelle: float, zone: Rect2) -> float:
	var fraction := clampf(valeur / echelle, -1.0, 1.0)
	return zone.position.y + (1.0 - fraction) * 0.5 * zone.size.y
