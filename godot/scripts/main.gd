extends Node3D

# Variables
var HostRegex = RegEx.new()
var _derniere_valeur_etat := -1
@onready var _btn_connect: Button = $MenuGauche/SectionReseau/VBoxReseau/btn_Connect
@onready var _le_ip: LineEdit = $MenuGauche/SectionReseau/VBoxReseau/le_IpAdress
@onready var _lb_statut: Label = $MenuGauche/SectionReseau/VBoxReseau/lb_ConnectionStatusPackets
@onready var _cb_localhost: CheckBox = $MenuGauche/SectionReseau/VBoxReseau/HBoxHotes/cb_Localhost
@onready var _cb_raspberry: CheckBox = $MenuGauche/SectionReseau/VBoxReseau/HBoxHotes/cb_RaspberryPiLocal
@onready var _label_etat: Label = $MenuGauche/SectionEtat/VBoxEtat/lbl_EtatVoiture

# Engine functions
# Called when the node enters the scene tree for the first time.
func _ready():
	HostRegex.compile(r'^(([a-zA-Z0-9]|[a-zA-Z0-9][a-zA-Z0-9-]*[a-zA-Z0-9])\.)*([a-zA-Z0-9]|[a-zA-Z0-9][a-zA-Z0-9-]*[a-zA-Z0-9])$')
	#get_node("NetworkFSM").current_state = $NetworkFSM/NetworkInitState
	_label_etat.text = $PiCar.nom_etat()
	_on_consigne_vitesse_changed($MenuGauche/SectionControleManuel/VBoxControleManuel/HBoxConsigne/le_ConsigneVitesse.text)
	_on_cacher_graphiques_toggled($Graphes/SectionGraphiques/VBoxGraphiques/cb_CacherGraphiques.button_pressed)
	if "--localhost" in OS.get_cmdline_args():
		_cb_localhost.set_pressed_no_signal(true)
		_on_localhost_toggled(true)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta):
	var etat: int = $PiCar.wall_state
	if etat != _derniere_valeur_etat:
		_derniere_valeur_etat = etat
		_label_etat.text = $PiCar.nom_etat()

# Signals functions
func _on_quit_pressed():
	$NetworkFSM.current_state = $NetworkFSM/NetworkClosingConnectionState
	get_tree().quit()

func _on_connect_pressed():
	# IP address REGEX before starting connection
	if _btn_connect.text == "Disconnect":
		$NetworkFSM.current_state = $NetworkFSM/NetworkClosingConnectionState
	else:
		var adresse = _le_ip.text.strip_edges()
		if HostRegex.search(adresse) != null:
			_le_ip.text = adresse
			# Disable button before having a connection
			_btn_connect.disabled = true
			_lb_statut.text = "Connecting"
			get_node("NetworkFSM").current_state = $NetworkFSM/NetworkInitState
		else:
			_lb_statut.text = "Wrong IP address or hostname!"


func _on_manual_control_toggled(toggled_on):
	$PiCar.manual_control_enabled = toggled_on

func _on_bypass_contraintes_toggled(toggled_on):
	$PiCar.bypass_contraintes = toggled_on

func _on_reset_pressed():
	$MenuGauche/SectionControleManuel/VBoxControleManuel/cb_ManualControl.button_pressed = false
	$PiCar.reinitialiser()

func _on_consigne_vitesse_changed(new_text):
	var texte :String = new_text.strip_edges().replace(",", ".")
	if texte.is_valid_float():
		$PiCar.consigne_manuelle = clampf(texte.to_float(), 0.0, 1.0)

func _on_cacher_graphiques_toggled(toggled_on):
	$Graphes/SectionGraphiques/VBoxGraphiques/VBoxGraphes.visible = not toggled_on
	$Graphes/SectionGraphiques.reset_size.call_deferred()

func _on_camera_toggle_toggled(toggled_on):
	$PiCar/Camera3D.current = not toggled_on
	$"Caméra libre".current = toggled_on
	if not toggled_on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_localhost_toggled(toggled_on):
	if toggled_on:
		_cb_raspberry.button_pressed = false
		_le_ip.text = "127.0.0.1"
		get_node("NetworkFSM").current_state = $NetworkFSM/NetworkInitState

func _on_raspberry_pi_toggled(toggled_on):
	if toggled_on:
		_cb_localhost.button_pressed = false
		_le_ip.text = "raspberrypi.local"
		get_node("NetworkFSM").current_state = $NetworkFSM/NetworkInitState
