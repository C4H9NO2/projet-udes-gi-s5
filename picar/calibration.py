import picar
from picar import front_wheels

picar.setup()
avant = front_wheels.Front_Wheels(db="SunFounder_PiCar/picar/config")

# Calibrage des roues avant
avant.calibration()
while True:
    choix = input("l = ajuster à gauche, r = à droite, s = enregistrer : ").strip().lower()
    if choix == "l":
        avant.cali_left()
    elif choix == "r":
        avant.cali_right()
    elif choix == "s":
        avant.cali_ok()
        break