"""Case-directory custom.py of the test CP-constants-custom: a liquid with constants."""
from custom_classes import CondensedMaterial

Oil = CondensedMaterial("Oil", cp=2000.0, rho=800.0,
                        constants={"latent-heat": 3.0e5, "boiling-temperature": 480.0, "vapour-molar-mass": 142.3})
