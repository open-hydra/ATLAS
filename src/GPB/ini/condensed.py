import numpy as np
from PiNeR import get, check_section
from ini.common import get_integer_kelvin, check_kelvin_range

# -----------------------------------------------------------------------
# Condensed phase routines
# -----------------------------------------------------------------------

def CP_read_models(ini_file,section):

  name = get(ini_file, section, 'name', str)
  if name is None:
    name = ''
  else:
    name = name + '-'
  
  thermo = get(ini_file, section, 'thermo', str)
  if thermo is not None:
    thermo = thermo.split(';')[0].strip()   # an inline comment stays in the value, as for type
  if thermo == 'SP-database':   # the former name of the materials of sp_custom.py, now those of custom.py
    print(f"[WARNING] [{section}] thermo = SP-database is deprecated: write thermo = custom")
    thermo = 'custom'
  if thermo is not None and thermo not in ('NASA7', 'NASA9', 'Burcat', 'custom'):
    raise SystemExit(f"[ERROR] [{section}] thermo = {thermo}: expected NASA7, NASA9, Burcat or custom")

  T1 = get_integer_kelvin(ini_file, section, 'Tmin', 1)
  T2 = get_integer_kelvin(ini_file, section, 'Tmax', 5000)
  check_kelvin_range(section, T1, T2)

  return name, T1, T2, thermo


def CP_read_material(ini_file,section):

  mat = get(ini_file, section, 'material', list)

  k = get(ini_file, section, 'k', np.ndarray)
  cp = get(ini_file, section, 'cp', np.ndarray)
  rho = get(ini_file, section, 'rho', np.ndarray)

  if mat is None:
    mat = 'A'

  groups = get(ini_file, section, 'groups', np.ndarray)
  if groups is None:
    groups = np.ones(len(mat))

  return mat, groups, cp, k, rho


def phase_header_word(type):
  """First word of <name>phase.txt: the vocabulary of src/common/read_phase.f90
  ('condensed-dispersed' | 'liquid-dispersed' | 'solid-dispersed' -> DP, 'solid-bulk' -> SP).
  'solid' is accepted as a synonym of 'solid-bulk'."""
  t = type.lower().strip()
  if t in ('solid', 'solid-bulk'):
    return 'solid-bulk'
  if t in ('condensed-dispersed', 'liquid-dispersed', 'solid-dispersed'):
    return t
  raise SystemExit(f"[ERROR] unknown condensed/solid phase type '{type}'")


# -----------------------------------------------------------------------
# The constants of the materials. Each material line of a dispersed phase,
#   <name> <groups> key=value ...
# holds every constant of MATERIAL_CONSTANTS, 0 where it is not given, then
# the constants only IGLOO reads, where they are given. The solvers own their
# meaning, and their own input overrides them; the models that use them are
# chosen in the solver's input, never here.
# -----------------------------------------------------------------------

# group (the section of the solver's input) -> constants, in the order of the line
MATERIAL_CONSTANTS = {
  'Phase': ('emissivity', 'latent-heat', 'k-liq', 'mu-liq'),
  'Evaporation': ('vapour-molar-mass', 'vapour-specific-heat', 'boiling-temperature', 'boiling-pressure',
                  'lewis-number', 'alpha-e'),
  'Combustion': ('q-comb', 'T-burn', 'K-burn', 'n-burn', 'beta-part', 'T-ign', 'd-stop', 'd-burnout',
                 'd-gen'),
  'Solidification': ('T-melt', 'h-fus', 'cp-solid', 'T-nuc'),
}
CONSTANT_KEYS = tuple(k for keys in MATERIAL_CONSTANTS.values() for k in keys)
# IGLOO only: what a burning drop carries (for a material that names one with `carried`), and breakup
CARRY_KEYS = ('share', 'carried', 'carried-0', 'residue', 'd-residue')
BREAKUP_KEYS = ('Cd', 'B', 'WeBag', 'Cb', 'Cstrip', 'Cs', 'B0', 'B1', 'Ctau', 'CRT', 'mShedLim', 'WeLimit', 'Comega',
                'Cmu', 'WeCrit', 'method', 'n', 'k1', 'k2', 'WeTrans')
# The constants that are words, with the value that stands for "not given" (the reals: 0)
WORD_CONSTANTS = {'carried': 'none', 'residue': 'off'}
# The constants whose 0 a user may mean as a value: on the line it is "not given"
ZERO_MEANS_SOMETHING = ('vapour-specific-heat', 'q-comb', 'beta-part')
# Constants that were removed, and why: the gas around the drops gives them, cell by cell
REMOVED_CONSTANTS = {
  'vapour-mass-fraction': 'the vapour in the gas around the drops is the gas\'s own: hydra gives each solver the '
                          'local value, a solver alone takes a dry gas',
  'X-eff': 'Beckstead takes the oxidiser of the gas around the drops (the oxidiser weights of the reaction, in the '
           'coupling file); a solver alone takes X = 1. K-burn is the rate in pure oxidiser: multiply a K-burn tuned '
           'with X-eff by it',
}
# The columns psat-vapour adds to the table, as the constants they replace
VAPOUR_COLUMNS = {'latent-heat': 'Lv', 'vapour-molar-mass': 'Mv', 'vapour-specific-heat': 'Cpv'}
# The former keys that chose a model -> the key of [ICE-Physics], None for a model of IGLOO alone
MODEL_WORDS = {'evaporation': 'evaporation', 'liquid-conduction': 'liquid-conduction',
               'interface': 'evaporation-interface', 'boiling': 'boiling', 'combustion': 'combustion',
               'solidification': 'solidification', 'breakup': None, 'carry': None}


def _per_material(ini_file, section, key, nmat):
  """A per-material key as strings: (None, False) when absent, else (one value per material, explicit), explicit
  being False when a single value was broadcast to several materials."""
  vals = get(ini_file, section, key, list)
  if vals is None:
    return None, False
  vals = [str(v) for v in vals]
  explicit = len(vals) == nmat
  if len(vals) == 1:
    vals = vals * nmat
  if len(vals) != nmat:
    raise SystemExit(f"[ERROR] [{section}] {key}: {len(vals)} value(s) for {nmat} material(s)")
  return vals, explicit


def CP_refuse_model_words(ini_file, section):
  """Stops on a key that chose a model in this section, or a constant that was removed: ignored, either would change
  the run without a word."""
  for key, why in REMOVED_CONSTANTS.items():
    if get(ini_file, section, key, str) is not None:
      raise SystemExit(f"[ERROR] [{section}] {key} was removed: {why}. Remove the key")
  for key, ice in MODEL_WORDS.items():
    if get(ini_file, section, key, str) is None:
      continue
    where = (f"for ICE, {ice} of [ICE-Physics] (one word for all materials, or one per material)" if ice else
             "it is a model of IGLOO alone")
    raise SystemExit(f"[ERROR] [{section}] {key}: GPB writes constants only; the models are chosen in the input of "
                     f"the solver: {where}. Remove the key")


def _read_constant(ini_file, section, key, nmat):
  """A constant as (values, explicit), None when absent: one value per material, explicit being False when one value
  stands for several materials. Exits on a value that is not a finite real >= 0 (or not a word, where it is one)."""
  vals, explicit = _per_material(ini_file, section, key, nmat)
  if vals is None:
    return None
  if key in WORD_CONSTANTS:
    if key == 'residue' and any(v not in ('on', 'off') for v in vals):
      raise SystemExit(f"[ERROR] [{section}] residue = '{' '.join(vals)}': expected on or off")
    return vals, explicit
  try:
    vals = [float(v) for v in vals]
  except ValueError:
    raise SystemExit(f"[ERROR] [{section}] {key} = '{' '.join(vals)}': expected real number(s)")
  if not all(np.isfinite(v) and v >= 0.0 for v in vals):
    raise SystemExit(f"[ERROR] [{section}] {key} = {' '.join(f'{v:g}' for v in vals)}: expected finite numbers >= 0")
  return vals, explicit


def CP_read_constants(ini_file, section, names, groups, dispersed, database, columns):
  """The text of each material line after its groups, as lists of key=value. database[i]: the constants the database
  or custom.py gives for material i; the section wins, with a warning where the two differ. columns[i]: the constants
  that columns of the table give for material i, written as 0.
  In a list, the entry of a material that takes no value must be the "not given" one (0, none, off), else GPB stops;
  a single value given for all the materials is not written where it has no use, and stops GPB when it has none
  anywhere. A carried material (the one `carried` names: 0 groups, never injected) takes no constant of the burning,
  the carrying or the breakup."""
  nmat = len(names)
  given = {}
  for key in CONSTANT_KEYS + CARRY_KEYS + BREAKUP_KEYS:
    v = _read_constant(ini_file, section, key, nmat)
    if v is None:
      continue
    if not dispersed:
      raise SystemExit(f"[ERROR] [{section}] {key}: a constant of a dispersed material; a solid phase has none")
    given[key] = v
  if not dispersed:
    return [[] for _ in names]

  def null(key, v):
    return v == WORD_CONSTANTS[key] if key in WORD_CONSTANTS else v == 0.0

  carried = sorted(set(v for v in given.get('carried', ([], False))[0] if v != 'none'))
  for p in carried:
    if p not in names:
      raise SystemExit(f"[ERROR] [{section}] carried = {p}: not a material of this phase ({' '.join(names)})")
    n = int(groups[names.index(p)])
    if n != 0:
      raise SystemExit(f"[ERROR] [{section}] carried = {p}: a carried material is never injected: give it 0 groups "
                       f"(groups holds {n} for it)")

  def no_use(key, i):
    """Why material i takes no value of key, None when it takes one."""
    if names[i] in carried and (key in MATERIAL_CONSTANTS['Combustion'] + CARRY_KEYS + BREAKUP_KEYS):
      return 'it is a carried material, which neither burns, carries nor breaks up'
    if key in columns[i]:
      return f"psat-vapour gives it the {VAPOUR_COLUMNS[key]} column of the table"
    if key in CARRY_KEYS and key != 'carried' and ('carried' not in given or given['carried'][0][i] == 'none'):
      return 'it carries nothing (carried names no material)'
    return None

  value = {}                                             # (key, i) -> the value of the section, where it has a use
  for key, (vals, explicit) in given.items():
    reasons = [no_use(key, i) for i in range(nmat)]
    for i, v in enumerate(vals):
      if null(key, v):
        continue
      if reasons[i] is None:
        value[key, i] = v
      elif explicit or all(reasons):
        text = v if key in WORD_CONSTANTS else f'{v:.10g}'
        raise SystemExit(f"[ERROR] [{section}] {key} = {text} for material {names[i]}: {reasons[i]}; "
                         + (f"in a list, give {WORD_CONSTANTS.get(key, '0')} for this material" if nmat > 1 else
                            "remove the key"))
    if key in ZERO_MEANS_SOMETHING and all(null(key, v) for v in vals):
      print(f" [WARNING] [{section}] {key} = 0: on the line of the phase file 0 is 'not given'; to give the value 0, "
            "give it in the input of the solver")

  tokens = []
  for i, m in enumerate(names):
    line = []
    data = dict(database[i])
    if ('boiling-pressure', i) in value:                 # the boiling point of the database is at its own pressure
      data.pop('boiling-temperature', None)
    if ('boiling-pressure', i) in value or ('boiling-temperature', i) in value:
      data.pop('boiling-pressure', None)
    for key in CONSTANT_KEYS:
      known = data.get(key, 0.0) if no_use(key, i) is None else 0.0
      v = value.get((key, i), known)
      if known != 0.0 and abs(v - known) > 1.0e-3 * abs(known):
        print(f" [WARNING] [{section}] material {m}: {key} = {v:.10g} of the section replaces {known:.10g} "
              "of its database")
      line.append(f"{key}={v:.10g}")
    for key in CARRY_KEYS + BREAKUP_KEYS:
      if (key, i) in value:
        v = value[key, i]
        line.append(f"{key}={v if key in WORD_CONSTANTS else format(v, '.10g')}")
    tokens.append(line)
  return tokens


def CP_is_list(ini_file, section, key):
  """True when a per-material key holds several values."""
  vals = get(ini_file, section, key, list)
  return vals is not None and len(vals) > 1


def CP_solver_phase(ini_file, section):
  """The name of the phase a solver takes, the key phase of its section ([ICE-Parameters], [IGLOO-Parameters]) of this
  file; None when it is not given."""
  text = get(ini_file, section, 'phase', str) if check_section(ini_file, section) else None
  return (text.split(';')[0].strip() or None) if text is not None else None


def CP_ice_solidification(ini_file, name, imat, nmat):
  """Whether ICE runs the solidification of material imat (from 0) of nmat of the phase `name`, as [ICE-Physics] of
  this file says: 'on', 'off', or None when the file does not configure ICE for this phase."""
  if not check_section(ini_file, 'ICE-Physics'):
    return None
  if CP_solver_phase(ini_file, 'ICE-Parameters') not in (None, name):
    return None
  text = get(ini_file, 'ICE-Physics', 'solidification', str)
  words = text.split(';')[0].split() if text is not None else ['off']
  if len(words) == 1:
    return words[0]
  return words[imat] if len(words) >= nmat else None     # too few words: ICE stops


def CP_read_psat_pairs(ini_file, section, material_names):
  """Optional saturation-pressure pairs: `psat-vapour` names the vapour species of the loaded thermo database
  (`none` skips a material), `psat-liquid` the liquid species (default: the material name); one value per
  material, a single value is broadcast. None when psat-vapour is absent, else [(liquid, vapour) or None]
  aligned with material_names."""
  vapour = get(ini_file, section, 'psat-vapour', list)
  liquid = get(ini_file, section, 'psat-liquid', list)
  if vapour is None:
    if liquid is not None:
      raise SystemExit(f"[ERROR] [{section}] psat-liquid is set without psat-vapour")
    return None
  nmat = len(material_names)
  if liquid is None:
    liquid = list(material_names)
  if len(liquid) == 1:
    liquid = liquid * nmat
  if len(vapour) == 1:
    vapour = vapour * nmat
  for key, vals in (('psat-vapour', vapour), ('psat-liquid', liquid)):
    if len(vals) != nmat:
      raise SystemExit(f"[ERROR] [{section}] {key}: {len(vals)} value(s) for {nmat} material(s)")
  return [None if v.lower() == 'none' else (l, v) for l, v in zip(liquid, vapour)]


def CP_read_particle_mechanism(ini_file, section):
  """Optional stem of the reaction file of a dispersed phase: <stem>.yaml of the case directory, else of
  database/particle-combustion/."""
  stem = get(ini_file, section, 'particle-mechanism', str)
  if stem is None:
    return None
  stem = stem.split(';')[0].strip()      # an inline comment stays in the value, as for thermo
  return stem or None


def CP_read_enthalpy_datum(ini_file, section, nmat):
  """Optional `h0` [J/kg]: enthalpy of each fixed-cp material at 298.15 K (one value per material; a single
  value is broadcast). None when absent -> the Enthalpy column stays the relative cp*T."""

  # read as strings: PiNeR's np.ndarray path returns None on a non-numeric value, which
  # would turn a mistyped h0 into "no h0" and silently write the relative cp*T column
  vals = get(ini_file, section, 'h0', list)
  if vals is None:
    return None
  try:
    h0 = np.asarray([float(v) for v in vals])
  except ValueError:
    raise SystemExit(f"[ERROR] [{section}] h0 = '{' '.join(vals)}': expected real number(s)")
  if h0.size == 1:
    h0 = np.repeat(h0, nmat)
  if h0.size != nmat:
    raise SystemExit(f"[ERROR] [{section}] h0: {h0.size} value(s) for {nmat} material(s)")
  return h0


def CP_read_per_material(ini_file, section, key, nmat):
  """Optional real key with one value per `material` entry (a single value is broadcast). None when absent;
  exits on a non-numeric value or on a count that is neither 1 nor nmat."""
  vals = get(ini_file, section, key, list)
  if vals is None:
    return None
  try:
    vals = [float(v) for v in vals]
  except ValueError:
    raise SystemExit(f"[ERROR] [{section}] {key} = '{' '.join(vals)}': expected real number(s)")
  if len(vals) == 1:
    vals = vals * nmat
  if len(vals) != nmat:
    raise SystemExit(f"[ERROR] [{section}] {key}: {len(vals)} value(s) for {nmat} material(s)")
  return vals
