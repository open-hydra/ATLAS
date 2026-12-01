"""GPB entry point for `python -m GPB` invocation."""
import argparse

from input_registry import write_gpb_registry_markdown

print()
print(' ATLAS - General Phase Builder ')
print()

parser = argparse.ArgumentParser(add_help=True)
parser.add_argument('--input-file', dest='input_file', default='input.ini',
                    help='Input INI file path (default: input.ini).')
parser.add_argument('--write-config-doc', action='store_true',
                    help='Generate GPB input documentation and exit.')

args = parser.parse_args()

if args.write_config_doc:
    write_gpb_registry_markdown('gpb-input.md')
    print(' GPB input documentation written to gpb-input.md')
    raise SystemExit(0)

# The products of a run are written into a temporary directory and moved into
# fromATLAStoSolver/ only when every phase of the deck succeeded: a refusal or a
# crash leaves no product of this run. stage_output() must run before the
# builder modules are imported (they bind the output path at import).
import config
config.stage_output()
try:
    import ideal_gas
    import condensed
    import real_fluid
    import pyrolysis
    from ini import load_phase_definitions, load_pyrolysis_definitions

    inifile = args.input_file
    phase_definitions = load_phase_definitions(inifile)
    # [GPB-Pyrolysis<n>]: every key is checked here, before any phase is built
    pyrolysis_definitions = load_pyrolysis_definitions(inifile)

    gas_phases = []   # (name, species groups) of every ideal-gas phase built: the species lists of the pyrolysis tables
    for phase in phase_definitions:
        phase_type = phase.phase_type.lower()
        if ('ideal' in phase_type or 'heavy' in phase_type):
            gas_phases.append(ideal_gas.build(inifile, phase.section))
        elif ('dispersed' in phase_type or phase_type in ('solid', 'solid-bulk')):
            condensed.build(phase_type, inifile, phase.section, phase.phase_modeling)
        elif ('real' in phase_type):
            real_fluid.build(inifile, phase.section)
        else:
            raise SystemExit(f"[ERROR] [{phase.section}] type = '{phase.phase_type}' is not a GPB phase type")
    if pyrolysis_definitions:
        pyrolysis.build(pyrolysis_definitions, gas_phases)
    # the gas species each dispersed material becomes, from the phase files of this run (still staged)
    from condensed.products import write_products_maps
    write_products_maps(inifile, phase_definitions)
    config.commit_output()   # every phase succeeded: each product replaces its namesake in fromATLAStoSolver/; the models file of an earlier GPB is removed (no other file is touched)
finally:
    config.discard_output()  # removes the temporary directory (empty after a successful run)
