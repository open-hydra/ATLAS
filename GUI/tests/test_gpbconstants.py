"""Tests of the constants of the materials in the GUI's GPB model (no Qt, no numpy needed).

usage: python3 -B GUI/tests/test_gpbconstants.py [-v]

The GUI, GPB (src/GPB/ini/condensed.py), its key registry and the CondensedMaterial of custom.py list the same
constants. A list where a material has no value keeps its place with the "not given" entry, so that no material takes
the value of another. A key that chose a model, which GPB refuses, is an error of the deck.
"""

import ast
import os
import sys
import unittest

_HERE = os.path.dirname(os.path.abspath(__file__))
_ATLAS = os.path.dirname(os.path.dirname(_HERE))
sys.path.insert(0, os.path.dirname(_HERE))

from atlasgui import gpbmodel  # noqa: E402
from atlasgui.gpbmodel import GPBDocument, GPBPhase  # noqa: E402


def literal(path, name):
    """The value assigned to *name* (a literal) anywhere in the Python file *path* of ATLAS."""
    with open(os.path.join(_ATLAS, path), encoding="utf-8") as handle:
        tree = ast.parse(handle.read())
    for node in ast.walk(tree):
        if isinstance(node, ast.Assign) and any(getattr(t, "id", None) == name for t in node.targets):
            return ast.literal_eval(node.value)
    raise AssertionError(f"no {name} in {path}")


CONDENSED = "src/GPB/ini/condensed.py"
GROUPS = literal(CONDENSED, "MATERIAL_CONSTANTS")
CONSTANTS = [key for keys in GROUPS.values() for key in keys]


class SameLists(unittest.TestCase):
    def test_the_gui_lists_the_constants_of_gpb_in_the_order_of_the_line(self):
        self.assertEqual([k for k, _ in gpbmodel.CONSTANT_COLUMNS], CONSTANTS)
        self.assertEqual(tuple(k for k, _ in gpbmodel.CARRY_COLUMNS), literal(CONDENSED, "CARRY_KEYS"))
        self.assertEqual(tuple(gpbmodel.BREAKUP_KEYS), literal(CONDENSED, "BREAKUP_KEYS"))
        self.assertEqual(gpbmodel.NOT_GIVEN, literal(CONDENSED, "WORD_CONSTANTS"))

    def test_the_registry_documents_every_constant_and_no_model(self):
        for key in CONSTANTS + list(literal(CONDENSED, "CARRY_KEYS")) + list(literal(CONDENSED, "BREAKUP_KEYS")):
            self.assertTrue(gpbmodel.describe(key, "condensed"), key)
        self.assertEqual(sorted(gpbmodel.MODEL_KEYS), sorted(literal(CONDENSED, "MODEL_WORDS")))
        for key in gpbmodel.MODEL_KEYS:
            self.assertNotIn(("GPB-Condensed", key), gpbmodel._ENTRY)

    def test_custom_materials_take_the_constants_of_a_material_not_those_of_a_case(self):
        custom = literal("database/thermo/custom_classes.py", "CONSTANTS")
        self.assertEqual([k for k in CONSTANTS if k not in custom],
                         ["d-stop", "d-burnout", "d-gen"])
        self.assertEqual([k for k in custom if k not in CONSTANTS], [])


class EmptyCells(unittest.TestCase):
    def phase(self):
        return GPBPhase([("type", "condensed-dispersed"), ("name", "part"), ("material", "AL(L) AL2O3(L)"),
                         ("thermo", "NASA9"), ("rho", "1540 2606")])

    def test_an_empty_cell_keeps_its_place(self):
        # joined without it, "2327" would be the T-melt of both materials
        phase = self.phase()
        phase.set_column("T-melt", ["", "2327"])
        self.assertEqual(phase.get("T-melt"), "0 2327")
        phase.set_column("carried", ["AL2O3(L)", ""])
        self.assertEqual(phase.get("carried"), "AL2O3(L) none")
        phase.set_column("residue", ["on", ""])
        self.assertEqual(phase.get("residue"), "on off")
        self.assertEqual(phase.column("T-melt", 2), ["0", "2327"])

    def test_equal_values_and_no_value(self):
        phase = self.phase()
        phase.set_column("K-burn", ["1e-6", "1e-6"])
        self.assertEqual(phase.get("K-burn"), "1e-6")
        phase.set_column("K-burn", ["", ""])
        self.assertFalse(phase.has("K-burn"))


class ModelKeys(unittest.TestCase):
    def issues(self, *params, level="error"):
        model = GPBDocument()
        model.phases = [GPBPhase([("type", "condensed-dispersed"), ("name", "part"), ("material", "AL(L)"),
                                  ("thermo", "NASA9"), ("rho", "1540")] + list(params))]
        return [text for lv, _i, text in model.validate() if lv == level]

    def test_a_model_key_is_an_error(self):
        self.assertEqual(self.issues(("K-burn", "1e-6")), [])
        for key in gpbmodel.MODEL_KEYS:
            found = self.issues((key, "x"))
            self.assertEqual(len(found), 1, found)
            self.assertIn(f"{key} chooses a model", found[0])

    def test_modeling_is_a_warning(self):
        self.assertEqual(self.issues(("modeling", "eulerian")), [])
        found = self.issues(("modeling", "eulerian"), level="warning")
        self.assertEqual(len([t for t in found if "modeling is not used" in t]), 1, found)

    def test_a_wrong_number_of_values_is_an_error(self):
        self.assertIn("latent-heat has 2 values for 1 material(s)", self.issues(("latent-heat", "1 2"))[0])


if __name__ == "__main__":
    unittest.main()
