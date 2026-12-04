import picar
from picar import back_wheels, front_wheels

picar.setup()
DB = "SunFounder_PiCar/picar/config"
avant = front_wheels.Front_Wheels(db=DB)
arriere = back_wheels.Back_Wheels(db=DB)

def calibrer_avec_commandes(message, gauche, droite, enregistrer, annuler):
    while True:
        choix = input(message).strip().lower()
        if choix == "l":
            gauche()
        elif choix == "r":
            droite()
        elif choix == "s":
            enregistrer()
            return
        elif choix == "q":
            annuler()
            print("Calibration annulée; les valeurs précédentes sont conservées.")
            return
        else:
            print("Commande inconnue. Utilisez l, r, s ou q.")


print("Calibration des roues avant : ajustez le centrage, puis enregistrez.")
avant.calibration()
calibrer_avec_commandes(
    "l/r = ajuster, s = enregistrer, q = annuler : ",
    avant.cali_left,
    avant.cali_right,
    avant.cali_ok,
    avant.ready,
)

print(
    "Calibration des roues arrière : soulevez la voiture. "
    "Les roues tourneront à vitesse 50."
)
try:
    arriere.calibration()
    calibrer_avec_commandes(
        "l/r = inverser le moteur gauche/droit, s = enregistrer, q = annuler : ",
        arriere.cali_left,
        arriere.cali_right,
        arriere.cali_ok,
        arriere.ready,
    )
finally:
    arriere.stop()
