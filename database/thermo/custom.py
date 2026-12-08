"""Substances of `thermo = custom`: the ones that ship with ATLAS.

Each substance is an instance of a class of custom_classes.py, made with its own data: a CondensedMaterial is given
cp, rho and k (and optionally h, psat) as numbers or as functions of the temperature T [K], as the contract of the class
declares. GPB finds a substance by its name, the value of `material` in input.ini. To add a substance, make one here,
or in a custom.py of the case directory, which GPB executes after this one (and which keeps data out of the ATLAS tree).

The thermal conductivities k(T) are correlations from the literature. The specific heat and the density are NOT: no
source for them has been entered yet, so every material below gives the placeholders CP_PLACEHOLDER = 300 J/kg/K and
RHO_PLACEHOLDER = 1000 kg/m3. Replace both with the data of your material before using it for anything but the layout
of the files.
"""
import numpy as np

from custom_classes import CondensedMaterial

CP_PLACEHOLDER = 300.0       # [J/kg/K]  no source entered: replace with the data of the material
RHO_PLACEHOLDER = 1000.0     # [kg/m3]   no source entered: replace with the data of the material


# ---------------------------------------------------------------------------------------------------------------
# Conductivity correlations [W/m/K], T in K
# ---------------------------------------------------------------------------------------------------------------
def _k_tungsten(T):
    t = T / 1e3
    return np.where(T < 890, 169.54 - 85.57 * t + 33.51 * t**2, 133.82 - 15.57 * t)


def _k_molybdenum(T):
    return np.where(T < 50, -4.545 + 16.186 * T - 0.0605 * T**2 - 0.00298 * T**3,
                    np.where(T < 150, 522.44 - 5.4776 * T + 0.02 * T**2,
                             153.29 - 0.0513 * T + 9e-6 * T**2))


def _k_uranium_nitride(T):
    return np.where(T < 1910, 1.43 * T**0.39, 27.0)


def _k_mo30w(T):
    """Molybdenum with 30 wt % tungsten: the mass-weighted mean of the two metals."""
    return 0.7 * _k_molybdenum(T) + 0.3 * _k_tungsten(T)


def _k_mo30w_60un(T, vp=0.6):
    """The Mo30W matrix with a volume fraction 1 - vp of matrix and vp of uranium nitride (a cermet)."""
    k_matrix = _k_mo30w(T)
    k_un = _k_uranium_nitride(T)
    return k_un + (1 - vp) * (k_matrix - k_un) * (k_un / k_matrix) ** (1 / 3)


# uranium carbide: measured k(T), interpolated linearly
_T_UC2 = np.array([
    371.99678747940686, 437.89464579901147, 507.9111202635914, 602.639291598023, 689.130230642504,
    779.7397858319604, 837.4004118616144, 911.5355024711696, 993.9078253706754, 1063.9242998352552,
    1142.1780065897858, 1216.313097199341, 1306.922652388797, 1385.1763591433269, 1479.9045304777592,
    1549.921004942339, 1640.530560131795, 1727.021499176276, 1801.1565897858318, 1883.5289126853368,
    1957.6640032948922, 2040.036326194398, 2138.883113673805, 2225.374052718286, 2311.864991762767,
    2394.237314662273, 2464.253789126853, 2550.744728171334, 2624.8798187808893, 2711.37075782537,
    2801.980313014827, 3073.15])
_K_UC2 = np.array([
    12.564570095017498, 12.500550704393461, 12.3734888419193, 12.436857507371341, 12.564570095017498,
    12.628917349787105, 12.758602176758451, 12.955630656184326, 13.155701806050665, 13.42727769909136,
    13.774644790939321, 13.987363808288592, 14.349220470345522, 14.720438456356666, 15.101259946155567,
    15.651018177675914, 16.13814156551242, 16.6404262158485, 17.1583440088819, 17.692381511642754,
    18.33646898552934, 19.004004330113535, 19.898095374310625, 20.728095845618903, 21.59271776030721,
    22.378796165152266, 23.075315387091496, 23.915367450575868, 25.040525890071685, 26.3528943217433,
    28.01884123810662, 30.0])


# ---------------------------------------------------------------------------------------------------------------
# The materials
# ---------------------------------------------------------------------------------------------------------------
Mo30W = CondensedMaterial("Mo30W", cp=CP_PLACEHOLDER, rho=RHO_PLACEHOLDER, k=_k_mo30w)

Mo30W_60UN = CondensedMaterial("Mo30W-60UN", cp=CP_PLACEHOLDER, rho=RHO_PLACEHOLDER, k=_k_mo30w_60un)

UC2 = CondensedMaterial("UC2", cp=CP_PLACEHOLDER, rho=RHO_PLACEHOLDER,
                        k=lambda T: np.interp(T, _T_UC2, _K_UC2))     # constant beyond the first and the last point

ZrC = CondensedMaterial("ZrC", cp=CP_PLACEHOLDER, rho=RHO_PLACEHOLDER,
                        k=lambda T: 0.5209 + 9.812e-4 * T + 1.045e-7 * T**2)

ZrHx = CondensedMaterial("ZrHx", cp=CP_PLACEHOLDER, rho=RHO_PLACEHOLDER, k=16.0)

Zircaloy = CondensedMaterial("Zircaloy", cp=CP_PLACEHOLDER, rho=RHO_PLACEHOLDER,
                             k=lambda T: 12.767 - 5.4348e-4 * T + 8.9818e-6 * T**2)

Graphite = CondensedMaterial("Graphite", cp=CP_PLACEHOLDER, rho=RHO_PLACEHOLDER,
                             k=lambda T: 131.2 - 0.08432 * T + 1.96e-5 * T**2)
