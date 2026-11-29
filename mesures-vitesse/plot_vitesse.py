"""Trace la vitesse réelle de la voiture en fonction de la consigne.

Remplir les deux listes ci-dessous avec les valeurs mesurées, puis lancer :

    python3 mesures-vitesse/plot_vitesse.py
"""

import matplotlib.pyplot as plt
import numpy as np

CONSIGNES_POURCENT = [0, 0.05, 0.075, 0.2, 0.25, 0.30, 0.35, 0.40, 0.45, 0.50, 0.60, 0.70, 0.80, 0.90, 1.00]
VITESSES_M_S = [0, 0, 0, 0.068745, 0.1007, 0.130, 0.17215, 0.2084, 0.2559, 0.2933, 0.3631, 0.4530, 0.5140, 0.5942, 0.6536] # mesurée


def main() -> None:
    consignes = np.asarray(CONSIGNES_POURCENT, dtype=float) * 100
    vitesses = np.asarray(VITESSES_M_S, dtype=float)

    if consignes.shape != vitesses.shape:
        raise ValueError(
            f"Les listes n'ont pas la même longueur : "
            f"{consignes.size} consignes pour {vitesses.size} vitesses."
        )

    fig, ax = plt.subplots(figsize=(8, 5))
    ax.plot(consignes, vitesses, "o-", color="tab:blue")

    ax.set_xlim(0.0, 100.0)
    ax.set_ylim(0.0, max(float(vitesses.max(initial=0.0)), 0.1) * 1.15)
    ax.set_xticks(np.arange(0.0, 101.0, 10.0))
    ax.set_xlabel("Consigne de vitesse (%)")
    ax.set_ylabel("Vitesse réelle (m/s)")
    ax.set_title("Vitesse réelle en fonction de la consigne")
    ax.grid(True, alpha=0.3)
    fig.tight_layout()
    plt.show()


if __name__ == "__main__":
    main()
