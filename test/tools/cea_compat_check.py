import os
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

import numpy as np
import cea

sys.path.insert(0, str(Path(os.environ["ATLASDIR"]) / "src" / "GPB" / "ideal_gas"))
from cea_compat import _parse_problem, _reactant_enthalpy, _solve_problem, _trace_species


class CEAInputTests(unittest.TestCase):
    def test_reac_and_element_names(self):
        spec = _parse_problem([
            "problem rocket p(bar)=70",
            "reac",
            "name= A wt%=100 H 2 O 1 h,cal=-100",
            "name = I wt%=0 O 3 Fe 2 h,cal=-200",
            "only H2O FeCL3",
            "end",
        ])
        self.assertEqual(len(spec.reactants), 2)
        self.assertEqual(spec.reactants[1].reactant.formula, {"O": 3.0, "FE": 2.0})
        self.assertEqual(spec.only, ["H2O", "FeCL3"])
        with self.assertRaisesRegex(SystemExit, "zero-amount.*FE"):
            _solve_problem(spec, gas_only=False)

    def test_react_and_reactant_on_header_line(self):
        spec = _parse_problem([
            "problem rocket p,bar=1",
            "react name = A wt=100 H 2 O 1",
            "only H2O",
            "end",
        ])
        self.assertEqual(len(spec.reactants), 1)
        self.assertEqual(spec.reactants[0].reactant.formula, {"H": 2.0, "O": 1.0})
        self.assertEqual(spec.only, ["H2O"])

    def test_missing_reactants_is_explicit(self):
        with self.assertRaisesRegex(ValueError, "no reactants"):
            _parse_problem(["problem rocket p,bar=1", "end"])

    def test_automatic_products_ignore_zero_amount_reactant(self):
        lines = [
            "problem rocket p,bar=10",
            "reac",
            "fuel=H2 wt%=11.19 t,k=298.15",
            "oxid=O2 wt%=88.81 t,k=298.15",
            "name=unused wt%=0 Fe 1 h,cal=0",
            "end",
        ]
        result = _solve_problem(_parse_problem(lines), gas_only=False)
        reference = _solve_problem(_parse_problem(lines[:-2] + ["end"]), gas_only=False)
        self.assertEqual(result["names"], reference["names"])
        np.testing.assert_allclose(result["massf"], reference["massf"], rtol=1e-12, atol=1e-15)
        self.assertAlmostEqual(result["temperature"], reference["temperature"])

    def test_no_nonzero_reactants(self):
        for amount in ("wt%=0", "moles=0"):
            for only in ([], ["only H2"]):
                with self.subTest(amount=amount, only=only):
                    spec = _parse_problem(["problem rocket p,bar=1", f"reac name=A {amount} H 2",
                                           *only, "end"])
                    with patch.object(cea, "Mixture", side_effect=AssertionError("zero mixture")), \
                            self.assertRaisesRegex(SystemExit, "no reactants with a nonzero amount"):
                        _solve_problem(spec, gas_only=False)

    def test_trace_selects_mole_fractions_across_rocket_stations(self):
        names = ["below", "boundary", "chamber", "throat", "solid(L)"]
        massf = np.array([0.01, 0.02, 0.3, 0.4, 0.27])
        molef = {
            "below": [0.09, 0.02], "boundary": [0.1, 0.1],
            "chamber": [0.2, 0.0], "throat": [0.0, 0.2], "solid(L)": [0.3, 0.0],
        }
        selected, fractions = _trace_species(names, massf, molef, 0.1, gas_only=False)
        self.assertEqual(selected, ["chamber", "throat", "solid(L)"])
        np.testing.assert_array_equal(fractions, [0.3, 0.4, 0.27])
        selected, fractions = _trace_species(names, massf, molef, 0.1, gas_only=True)
        self.assertEqual(selected, ["chamber", "throat"])
        np.testing.assert_array_equal(fractions, [0.3, 0.4])

    def test_trace_output_is_parsed_and_checked(self):
        lines = ["problem rocket p,bar=1", "reac name=A wt%=100 H 2", "outp massf", "trace=1.d-4", "end"]
        self.assertEqual(_parse_problem(lines).trace, 1e-4)
        for invalid in ("trace=nan", "trace=-0.1", "trace=1e"):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                _parse_problem(lines[:-2] + [invalid, "end"])

    def test_trace_filters_real_cea_result(self):
        lines = [
            "problem rocket p,bar=10",
            "reac",
            "fuel=H2 wt%=11.19 t,k=298.15",
            "oxid=O2 wt%=88.81 t,k=298.15",
            "output trace=0.01",
            "end",
        ]
        result = _solve_problem(_parse_problem(lines), gas_only=False)
        self.assertIn("H2O", result["names"])
        self.assertNotIn("HO2", result["names"])
        self.assertEqual(len(result["names"]), len(result["massf"]))

    def test_explicit_reactant_enthalpy_overrides_database(self):
        spec = _parse_problem([
            "problem rocket p,bar=10",
            "reac",
            "name=H wt%=25 H 1 h,cal=-100",
            "name=O2 wt%=75 t,k=298.15",
            "end",
        ])
        mixture = cea.Mixture([entry.reactant for entry in spec.reactants])
        weights = np.array([25.0, 75.0])
        native = mixture.calc_property(cea.ENTHALPY, np.array([0.0, 75.0]), np.array([298.15, 298.15]))
        expected = (mixture.weights_to_moles(weights)[0] * -100 * 4184 + native * 75) / 100
        self.assertAlmostEqual(_reactant_enthalpy(spec.reactants, mixture, weights), expected, places=7)

    def test_explicit_reactant_enthalpy_units(self):
        for base, factor in (("j", 1e3), ("kj", 1e6), ("cal", 4184), ("kcal", 4.184e6)):
            for unit in (base, f"{base}/mol", f"{base}/mole"):
                with self.subTest(unit=unit):
                    spec = _parse_problem([
                        "problem rocket p,bar=10",
                        f"reac name=H wt%=100 H 1 h,{unit}=-100",
                        "end",
                    ])
                    mixture = cea.Mixture([entry.reactant for entry in spec.reactants])
                    weights = np.array([100.0])
                    expected = mixture.weights_to_moles(weights)[0] * -100 * factor / 100
                    self.assertAlmostEqual(_reactant_enthalpy(spec.reactants, mixture, weights),
                                           expected, places=7)

    def test_explicit_kj_per_mole_rocket(self):
        spec = _parse_problem([
            "problem rocket p,bar=10",
            "reac",
            "fuel=H2 wt%=11.19 H 2 h,kj/mole=0",
            "oxid=O2 wt%=88.81 t,k=298.15",
            "end",
        ])
        result = _solve_problem(spec, gas_only=False)
        self.assertIn("H2O", result["names"])
        self.assertTrue(2000 < result["temperature"] < 6000)


if __name__ == "__main__":
    unittest.main()
