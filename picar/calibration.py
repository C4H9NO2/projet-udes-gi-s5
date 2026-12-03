import picar
from picar import front_wheels

picar.setup()
avant = front_wheels.Front_Wheels(db="config")

# Calibrage des roues avant => 
avant._straight_angle = 90
avant.turning_max = 45
avant.calibration()

# Décommenter si la voiture vire à gauche
# avant.cali_right()

# Décommenter si la voiture vire à droite
# avant.cali_left()

avant.cali_ok()