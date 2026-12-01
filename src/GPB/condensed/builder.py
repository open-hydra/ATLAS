import cantera as ct
from . import properties as CP_properties
from . import io as CP_IO
from ini import *
from ini.condensed import (phase_header_word, CP_read_per_material, CP_refuse_model_words, CP_read_constants,
                           VAPOUR_COLUMNS)
from .constants import database_constants, pair_constants
import os, sys
from config import setup_cantera_dirs, require_burcat, CEA_TRANS_FILE
import custom_support

setup_cantera_dirs()
CEAtransdir = CEA_TRANS_FILE

THERMO_FILES = {'NASA7': 'nasa_condensed.yaml', 'NASA9': 'nasa9.yaml', 'Burcat': 'burcat.yaml'}

class Material:
    def __init__(self, name, type):
        self.name = name
        self.type = type
        self.solution = None  # Store the Cantera solution object
        self.density = None
        self.specific_heat = None
        self.thermal_conductivity = None
        self.h0 = None   # [J/kg] enthalpy at 298.15 K, fixed-cp materials only (optional [GPB-Phase*] h0)
        self.psat_pair = None   # (liquid, vapour) cantera Species giving p_sat(T) (optional psat-vapour)
        self.custom = None      # the CondensedMaterial instance of custom.py (thermo = custom)
    
    def load_from_cantera(self, cantera_solution):
        """
        Load the Cantera solution and set the initial temperature.
        """
        self.solution = cantera_solution

def build(type,inifile,section,modeling=None):

    # ---------------------------------------------------
    # Initialization of variables
    # ---------------------------------------------------
    material_group = []

    # ---------------------------------------------------
    # Reading input parameters from INI file
    # ---------------------------------------------------
    # Model definitions, materials, and options
    CP_refuse_model_words(inifile, section)
    inputModels = CP_read_models(inifile,section)
    inputMat = CP_read_material(inifile,section)

    name, T1, T2, thermo_model = inputModels
    material_names, groups, fix_cp, fix_k, fix_rho = inputMat
    thermo_given = thermo_model is not None   # before the NASA9 default below

    if name.endswith('-'):
        string = name[:-1]  # Remove the last character
    else:
        string = 'no name'
    header = phase_header_word(type)
    if header.endswith('-dispersed'):
        print(' - Condensed-dispersed phase:', string)
    else:
        print(' - Solid phase:', string)
    print()

    # ---------------------------------------------------
    # Load the Thermo Model
    # ---------------------------------------------------
    if thermo_model is None: thermo_model = 'NASA9'
    if thermo_model in THERMO_FILES:
        thermo_file = require_burcat() if thermo_model == 'Burcat' else THERMO_FILES[thermo_model]
        all_mat = ct.Species.list_from_file(thermo_file)

    # ---------------------------------------------------
    # Build the specific heat
    # ---------------------------------------------------

    # ---------------------------------------------------
    # T-varying material: a database phase (no cp, or thermo given with cp). Every INI
    # material in INI order, so groups[i], rho[i], k[i], h0[i] and the line of constants are
    # the material's own; one the database lacks takes its constant cp, rho, k, h0 from the INI.
    database = thermo_model in THERMO_FILES and (fix_cp is None or thermo_given)
    if database:
        print(' -- Found T-varying properties materials')
        names = [material_names] if isinstance(material_names, str) else list(material_names)
        nmat = len(names)
        rho = CP_read_per_material(inifile, section, 'rho', nmat)
        k = CP_read_per_material(inifile, section, 'k', nmat)
        cp = CP_read_per_material(inifile, section, 'cp', nmat)
        h0 = CP_read_enthalpy_datum(inifile, section, nmat)
        if rho is None:
            raise SystemExit(f"[ERROR] [{section}] rho: give the density of each material (one value per material)")
        species = {s.name: s for s in all_mat}
        missing = [n for n in names if n not in species]
        if missing and cp is None:
            raise SystemExit(f"[ERROR] [{section}] {' '.join(missing)}: not in {THERMO_FILES[thermo_model]}, and no cp "
                             "is given: correct the name, or give cp (one value per material, used only by the "
                             "materials the database lacks)")
        if missing and h0 is None and len(missing) < nmat:
            raise SystemExit(f"[ERROR] [{section}] {' '.join(missing)}: constant properties in a phase whose other "
                             f"materials come from {THERMO_FILES[thermo_model]} (absolute enthalpy): give h0 "
                             "(enthalpy at 298.15 K on the database's formation scale)")
        for i, n in enumerate(names):
            if n in species:
                ct_solution = ct.Solution(thermo='fixed-stoichiometry', species=[species[n]])
                material = Material(name=ct_solution.species_names[0], type='cantera')
                material.load_from_cantera(ct_solution)
                if cp is not None:
                    print(f' -- {n} from {THERMO_FILES[thermo_model]}: its cp in the INI is not used')
            else:
                material = Material(name=n, type='fixed')
                material.specific_heat = cp[i]
                if h0 is not None:
                    material.h0 = h0[i]
                print(f' -- {n} is not in {THERMO_FILES[thermo_model]}: constant properties from the INI '
                      f'(cp = {cp[i]:g}, rho = {rho[i]:g}' + (f', h0 = {h0[i]:g})' if h0 is not None else ')'))
            material.density = rho[i]
            # the solid layout writes a conductivity column: optional k per material, else 0 (as the fixed branch)
            material.thermal_conductivity = k[i] if k is not None else 0.0
            material_group.append(material)
    # ---------------------------------------------------

    # ---------------------------------------------------
    # T-constant material
    if fix_cp is not None and not database and thermo_model != 'custom':
        print(' -- Found fixed properties materials')
        # one material per name: a single value of cp, rho, k or h0 stands for all of them
        names = [material_names] if isinstance(material_names, str) else list(material_names)
        fix_cp, fix_rho, fix_k = (CP_read_per_material(inifile, section, key, len(names)) for key in ('cp', 'rho', 'k'))
        fix_h0 = CP_read_enthalpy_datum(inifile, section, len(names))
        if fix_rho is None:
            raise SystemExit(f"[ERROR] [{section}] rho: give the density of each material (one value per material)")
        for i, n in enumerate(names):
            material = Material(name=n,type='fixed')
            material.density = fix_rho[i]
            material.specific_heat = fix_cp[i]
            if fix_h0 is not None:
                material.h0 = fix_h0[i]
            material.thermal_conductivity = fix_k[i] if fix_k is not None else 0.0
            material_group.append(material)
    # ---------------------------------------------------

    # ---------------------------------------------------
    # Materials coded in custom.py: each one gives cp, rho, k (and optionally the enthalpy and p_sat) as functions of T
    if thermo_model == 'custom':
        print(' -- Found T-varying properties materials from custom.py')
        names = [material_names] if isinstance(material_names, str) else list(material_names)
        h0_given = CP_read_enthalpy_datum(inifile, section, len(names)) is not None
        ignored = [k for k, v in (('cp', fix_cp), ('rho', fix_rho), ('k', fix_k)) if v is not None]
        ignored += ['h0'] if h0_given else []
        if ignored:
            print(f"[WARNING] [{section}] thermo = custom: {', '.join(ignored)} ignored (the material gives its own)")
        for n in names:
            material = Material(name=n, type='custom')
            material.custom = custom_support.substance(section, 'material', 'condensed', n)
            material_group.append(material)
    # ---------------------------------------------------

    # ---------------------------------------------------
    # Optional vapour data: per material, a liquid/vapour species pair
    # of the loaded database (psat-vapour, psat-liquid); compute_properties
    # tabulates it as the Psat, Lv, Mv and Cpv columns
    # ---------------------------------------------------
    psat_pairs = CP_read_psat_pairs(inifile, section, [m.name for m in material_group])
    if psat_pairs is not None:
        if not header.endswith('-dispersed'):
            raise SystemExit(f"[ERROR] [{section}] psat-vapour: a solid phase has no Psat column (dispersed phases only)")
        if thermo_model not in ('NASA9', 'Burcat'):
            loaded = (f"{THERMO_FILES[thermo_model]}, which holds no vapour species" if thermo_model in THERMO_FILES
                      else "no species database")
            raise SystemExit(f"[ERROR] [{section}] psat-vapour needs thermo = NASA9 or Burcat: "
                             f"thermo = {thermo_model} loads {loaded}")
        species = {s.name: s for s in all_mat}
        for material, pair in zip(material_group, psat_pairs):
            if pair is not None:
                material.psat_pair = CP_properties.resolve_psat_pair(section, material.name, pair, species,
                                                                     THERMO_FILES[thermo_model])

    # ---------------------------------------------------
    # The constants of the materials, after '<name> <groups>' on their
    # lines of <name>phase.txt. The section gives them, else the database
    # or custom.py does; those the vapour columns give are 0 there.
    # ---------------------------------------------------
    dispersed = header.endswith('-dispersed')
    known, columns = [], []
    for material in material_group:
        constants = {}
        if dispersed and material.type == 'cantera':
            constants.update(database_constants(material.name, species))
        elif dispersed and material.type == 'custom':
            constants.update(material.custom.constants)
        if material.psat_pair is not None:
            constants.update(pair_constants(*material.psat_pair, material.name, T1, T2))
        known.append(constants)
        columns.append(VAPOUR_COLUMNS if material.psat_pair is not None else {})
    material_tokens = CP_read_constants(inifile, section, [m.name for m in material_group], groups, dispersed,
                                        modeling, known, columns)

    # ---------------------------------------------------
    # Write materials name and groups number
    # ---------------------------------------------------
    CP_IO.write_basics(type, name, material_group, groups, modeling, material_tokens=material_tokens)

    # ---------------------------------------------------
    # Build physical and thermal properties
    # ---------------------------------------------------
    CP_properties.compute_properties(type, name, T1, T2, material_group)
