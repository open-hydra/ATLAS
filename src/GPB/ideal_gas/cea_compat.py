from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path
import re

import numpy as np
import cea


@dataclass
class _SpeciesResult:
    name: list[str] = field(default_factory=list)
    massf: list[float] = field(default_factory=list)


@dataclass
class _StateResult:
    species: _SpeciesResult = field(default_factory=_SpeciesResult)
    temperature: float = 0.0
    pressure: float = 0.0
    h0: float = 0.0


@dataclass
class _ReactantEntry:
    kind: str
    reactant: object
    amount_kind: str
    amount: float


@dataclass
class _ProblemSpec:
    kind: str
    pressure_bar: float
    reactants: list[_ReactantEntry]
    only: list[str]
    omit: list[str]
    tc: float | None = None
    hc: float | None = None
    tc_est: float | None = None
    n_frz: int | None = None
    temperature: float | None = None
    trace: float | None = None


class CEA:
    def __init__(self):
        self.indx = 1
        self.OG = False
        self.SE = _StateResult()

    def solve(self, filename: str):
        input_path = _resolve_input_path(filename)
        problems = _split_problem_blocks(input_path.read_text())
        if self.indx < 1 or self.indx > len(problems):
            raise IndexError(f"CEA section {self.indx} is out of range for {input_path}")

        spec = _parse_problem(problems[self.indx - 1])
        result = _solve_problem(spec, gas_only=self.OG)
        self.SE = _StateResult(
            species=_SpeciesResult(
                name=result["names"],
                massf=result["massf"],
            ),
            temperature=result["temperature"],
            pressure=result["pressure"],
            h0=result["h0"],
        )


def _resolve_input_path(filename: str) -> Path:
    path = Path(filename)
    if path.suffix.lower() != ".inp":
        path = path.with_suffix(".inp")
    return path


def _split_problem_blocks(text: str) -> list[list[str]]:
    blocks: list[list[str]] = []
    current: list[str] = []

    for raw_line in text.splitlines():
        line = raw_line.split("#", 1)[0].rstrip()
        if not line.strip():
            continue
        lower = line.lstrip().lower()
        if lower.startswith("problem") and current:
            blocks.append(current)
            current = []
        current.append(line)
        if lower.startswith("end"):
            blocks.append(current)
            current = []

    if current:
        blocks.append(current)

    return blocks


def _parse_problem(lines: list[str]) -> _ProblemSpec:
    datasets: dict[str, list[str]] = {"problem": [], "react": [], "only": [], "omit": [], "output": []}
    current = "problem"

    for line in lines:
        stripped = line.strip()
        lowered = stripped.lower()
        if lowered.startswith("problem"):
            current = "problem"
        elif re.match(r"reac(?:t(?:ants?)?)?\b", lowered):
            current = "react"
        elif lowered.startswith("only"):
            current = "only"
        elif lowered.startswith("omit"):
            current = "omit"
        elif re.match(r"outp(?:ut)?\b", lowered):
            current = "output"
        elif lowered.startswith("end"):
            current = "end"
        if current in datasets:
            datasets[current].append(stripped)

    problem_text = " ".join(datasets["problem"])
    lower_problem = problem_text.lower()
    if "rocket" in lower_problem:
        kind = "rocket"
    else:
        match = re.search(r"\b(tp|hp|sp|tv|uv|sv)\b", lower_problem)
        if match is None:
            raise ValueError("Unsupported CEA problem type")
        kind = match.group(1)

    pressure_bar = _extract_float(problem_text, [r"p\(bar\)\s*=\s*([-+0-9.eE]+)", r"p,bar\s*=\s*([-+0-9.eE]+)"])
    tc = _extract_optional_float(problem_text, [r"t\(k\)\s*=\s*([-+0-9.eE]+)", r"t,k\s*=\s*([-+0-9.eE]+)"])
    tc_est = _extract_optional_float(problem_text, [r"tcest\(k\)\s*=\s*([-+0-9.eE]+)", r"tcest,k\s*=\s*([-+0-9.eE]+)"])
    n_frz = _extract_optional_int(problem_text, [r"nfz\s*=\s*(\d+)"])
    hc_match = re.search(r"h,([^=\s]+)\s*=\s*([-+0-9.eE]+)", problem_text, re.IGNORECASE)
    hc = float(hc_match.group(2)) if hc_match else None

    reactants = _parse_reactants(datasets["react"])
    if not reactants:
        raise ValueError("CEA input has no reactants in its reac dataset")
    only = _parse_species_dataset(datasets["only"])
    omit = _parse_species_dataset(datasets["omit"])
    output_text = " ".join(datasets["output"])
    trace_match = re.search(
        r"\btrace\s*(?:=\s*)?([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eEdD][+-]?\d+)?)(?=$|[\s,])",
        output_text, re.IGNORECASE,
    )
    trace = float(trace_match.group(1).replace("d", "e").replace("D", "E")) if trace_match else None
    if re.search(r"\btrace\b", output_text, re.IGNORECASE) and trace is None:
        raise ValueError("CEA output trace needs a number")
    if trace is not None and (not np.isfinite(trace) or trace < 0):
        raise ValueError("CEA output trace must be finite and nonnegative")

    return _ProblemSpec(
        kind=kind,
        pressure_bar=pressure_bar,
        reactants=reactants,
        only=only,
        omit=omit,
        tc=tc,
        hc=hc,
        tc_est=tc_est,
        n_frz=n_frz,
        temperature=tc,
        trace=trace,
    )


def _parse_reactants(lines: list[str]) -> list[_ReactantEntry]:
    entries: list[str] = []
    current = ""

    for index, line in enumerate(lines):
        if index == 0:
            line = re.sub(r"^reac(?:t(?:ants?)?)?\b", "", line, flags=re.IGNORECASE)
        stripped = line.strip()
        lower = stripped.lower()
        if re.match(r"(?:fuel|oxid|name)\s*=", lower):
            if current:
                entries.append(current)
            current = stripped
        elif current:
            current = f"{current} {stripped}"
    if current:
        entries.append(current)

    parsed: list[_ReactantEntry] = []
    for entry in entries:
        kind_match = re.search(r"\b(fuel|oxid|name)\s*=\s*([^\s]+)", entry, re.IGNORECASE)
        if kind_match is None:
            raise ValueError(f"Unable to parse CEA reactant entry: {entry}")
        kind_key = kind_match.group(1).lower()
        name = kind_match.group(2)
        kind = {"fuel": "fu", "oxid": "ox", "name": "na"}[kind_key]

        amount_kind = "weight"
        amount = _extract_optional_float(entry, [r"wt%?\s*=\s*([-+0-9.eE]+)"])
        if amount is None:
            amount = _extract_optional_float(entry, [r"moles?\s*=\s*([-+0-9.eE]+)"])
            amount_kind = "mole"
        if amount is None:
            amount = 1.0

        temperature = _extract_optional_float(entry, [r"t\(k\)\s*=\s*([-+0-9.eE]+)", r"t,k\s*=\s*([-+0-9.eE]+)"])
        enthalpy_match = re.search(r"h,([^=\s]+)\s*=\s*([-+0-9.eE]+)", entry, re.IGNORECASE)
        enthalpy = None
        enthalpy_units = None
        if enthalpy_match:
            enthalpy_units = _normalize_enthalpy_units(enthalpy_match.group(1))
            enthalpy = float(enthalpy_match.group(2))

        formula = _parse_formula(entry)
        reactant = cea.Reactant(
            name,
            formula=formula or None,
            enthalpy=enthalpy,
            enthalpy_units=enthalpy_units,
            temperature=temperature,
        )
        parsed.append(_ReactantEntry(kind=kind, reactant=reactant, amount_kind=amount_kind, amount=float(amount)))

    return parsed


def _parse_formula(entry: str) -> dict[str, float]:
    cleaned = entry
    patterns = [
        r"\b(fuel|oxid|name)\s*=\s*[^\s]+",
        r"wt%?\s*=\s*[-+0-9.eE]+",
        r"moles?\s*=\s*[-+0-9.eE]+",
        r"t\([^)]*\)\s*=\s*[-+0-9.eE]+",
        r"t,[^=\s]+\s*=\s*[-+0-9.eE]+",
        r"h,[^=\s]+\s*=\s*[-+0-9.eE]+",
    ]
    for pattern in patterns:
        cleaned = re.sub(pattern, " ", cleaned, flags=re.IGNORECASE)

    tokens = cleaned.split()
    formula: dict[str, float] = {}
    i = 0
    while i + 1 < len(tokens):
        element = tokens[i]
        coeff = tokens[i + 1]
        if re.fullmatch(r"[A-Za-z][A-Za-z]?", element) and _is_number(coeff):
            formula[element.upper()] = float(coeff)
            i += 2
        else:
            i += 1
    return formula


def _parse_species_dataset(lines: list[str]) -> list[str]:
    species: list[str] = []
    for index, line in enumerate(lines):
        if index == 0:
            line = re.sub(r"^(?:only|omit)\b", "", line, flags=re.IGNORECASE)
        species.extend(line.split())
    return species


def _trace_species(names, massf, molef_map, trace, gas_only):
    keep = [np.any(np.asarray(molef_map[name]) > trace) and (not gas_only or "(" not in name)
            for name in names]
    return [name for name, include in zip(names, keep) if include], massf[keep]


def _reactant_enthalpy(reactants, mixture, weights):
    temperatures = np.array([
        entry.reactant.temperature if entry.reactant.temperature is not None else 298.15
        for entry in reactants
    ], dtype=np.float64)
    if not any(entry.reactant.enthalpy is not None for entry in reactants):
        return mixture.calc_property(cea.ENTHALPY, weights, temperatures)

    total_weight = np.sum(weights)
    if total_weight <= 0:
        raise ValueError("CEA reactant weights must have a positive sum")
    moles = mixture.weights_to_moles(weights)
    native_weights = weights.copy()
    enthalpy = 0.0
    # cea.Reactant converts the input's /mol unit aliases to /mole.
    unit_to_j_per_kmol = {
        "j/mole": 1e3, "kj/mole": 1e6, "cal/mole": 4184.0, "kcal/mole": 4.184e6,
    }
    for i, entry in enumerate(reactants):
        if entry.reactant.enthalpy is not None:
            enthalpy += moles[i] * entry.reactant.enthalpy * unit_to_j_per_kmol[entry.reactant.enthalpy_units]
            native_weights[i] = 0
    if np.any(native_weights):
        enthalpy += (mixture.calc_property(cea.ENTHALPY, native_weights, temperatures) *
                     np.sum(native_weights))
    return enthalpy / total_weight


def _solve_problem(spec: _ProblemSpec, gas_only: bool) -> dict[str, object]:
    active = [entry for entry in spec.reactants if entry.amount > 0]
    if spec.only and active and all(entry.reactant.formula for entry in active):
        active_elements = {element for entry in active for element, coeff in entry.reactant.formula.items() if coeff}
        zero_elements = {
            element for entry in spec.reactants if entry.amount == 0 and entry.reactant.formula
            for element, coeff in entry.reactant.formula.items() if coeff
        } - active_elements
        if zero_elements:
            raise SystemExit(
                "[ERROR] GPB: zero-amount CEA reactants introduce elements absent from the positive reactants: "
                f"{', '.join(sorted(zero_elements))}. Remove those reactants and their products from the CEA deck."
            )
    reactants = spec.reactants if spec.only else [entry for entry in spec.reactants if entry.amount != 0]
    if not any(entry.amount != 0 for entry in reactants):
        raise SystemExit("[ERROR] GPB: CEA input has no reactants with a nonzero amount.")
    reactant_objects = [entry.reactant for entry in reactants]
    reactants_mix = cea.Mixture(reactant_objects)
    if spec.only:
        products_mix = cea.Mixture(spec.only)
    else:
        products_mix = cea.Mixture(reactant_objects, products_from_reactants=True, omit=spec.omit)

    weights = np.array([entry.amount for entry in reactants], dtype=np.float64)
    if any(entry.amount_kind == "mole" for entry in reactants):
        if not all(entry.amount_kind == "mole" for entry in reactants):
            raise ValueError("Mixed weight and mole CEA reactant amounts are not supported")
        weights = reactants_mix.moles_to_weights(weights)

    if spec.kind == "rocket":
        solver_options = {"reactants": reactants_mix}
        if spec.trace is not None:
            solver_options["trace"] = spec.trace
        solver = cea.RocketSolver(products_mix, **solver_options)
        solution = cea.RocketSolution(solver)
        solve_kwargs = {"pc": spec.pressure_bar}
        if spec.n_frz is not None:
            solve_kwargs["n_frz"] = spec.n_frz
        if spec.tc_est is not None:
            solve_kwargs["tc_est"] = spec.tc_est
        if spec.tc is not None:
            solve_kwargs["tc"] = spec.tc
        else:
            solve_kwargs["hc"] = _reactant_enthalpy(reactants, reactants_mix, weights) / cea.R
        solver.solve(solution, weights, **solve_kwargs)
        names = list(products_mix.species_names)
        massf_map = solution.mass_fractions
        molef_map = solution.mole_fractions
        massf = np.array([float(massf_map[name][0]) for name in names], dtype=np.float64)
        temperature = float(solution.T[0])
        pressure = float(solution.P[0])
        h0 = float(solution.enthalpy[0]) * 1.0e3
    else:
        eq_map = {"tp": cea.TP, "hp": cea.HP, "sp": cea.SP, "tv": cea.TV, "uv": cea.UV, "sv": cea.SV}
        solve_kwargs = {"P": spec.pressure_bar, "reactants": reactant_objects}
        if spec.kind == "tp":
            solve_kwargs["T"] = spec.temperature
        elif spec.kind == "hp":
            solve_kwargs["H"] = spec.hc
        if spec.trace is not None:
            solve_kwargs["trace"] = spec.trace
        solution = cea.eq_solve(eq_map[spec.kind], only=spec.only or None, omit=spec.omit or None, **solve_kwargs)
        names = list(products_mix.species_names)
        massf_map = solution.mass_fractions
        molef_map = solution.mole_fractions
        massf = np.array([float(massf_map[name]) for name in names], dtype=np.float64)
        temperature = float(solution.T)
        pressure = float(solution.P)
        h0 = float(solution.enthalpy) * 1.0e3

    trace = spec.trace if spec.trace is not None else 5e-6
    names, massf = _trace_species(names, massf, molef_map, trace, gas_only)
    if not names:
        raise SystemExit(f"[ERROR] GPB: no CEA products exceed trace = {trace:g}.")
    if gas_only:
        total = float(np.sum(massf))
        if total > 0.0:
            massf = massf / total

    return {
        "names": names,
        "massf": massf.tolist(),
        "temperature": temperature,
        "pressure": pressure,
        "h0": h0,
    }


def _extract_float(text: str, patterns: list[str]) -> float:
    value = _extract_optional_float(text, patterns)
    if value is None:
        raise ValueError(f"Unable to parse required value from CEA input: {text}")
    return value


def _extract_optional_float(text: str, patterns: list[str]) -> float | None:
    for pattern in patterns:
        match = re.search(pattern, text, re.IGNORECASE)
        if match:
            return float(match.group(1))
    return None


def _extract_optional_int(text: str, patterns: list[str]) -> int | None:
    for pattern in patterns:
        match = re.search(pattern, text, re.IGNORECASE)
        if match:
            return int(match.group(1))
    return None


def _normalize_enthalpy_units(unit: str) -> str:
    normalized = unit.strip().lower().replace("mole", "mol")
    mapping = {
        "j": "j/mol",
        "j/mol": "j/mol",
        "kj": "kj/mol",
        "kj/mol": "kj/mol",
        "cal": "cal/mol",
        "cal/mol": "cal/mol",
        "kcal": "kcal/mol",
        "kcal/mol": "kcal/mol",
    }
    if normalized not in mapping:
        raise ValueError(f"Unsupported reactant enthalpy units: {unit}")
    return mapping[normalized]


def _is_number(value: str) -> bool:
    try:
        float(value)
    except ValueError:
        return False
    return True
