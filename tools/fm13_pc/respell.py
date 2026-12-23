r"""Searches equivalent spellings of a reconstructed section for an exact match with the original.

Often a reconstruction compiles to the right instructions except for small differences in order or in which
registers hold the literal constants; those depend on how expressions are spelled (grouping, operand order, lerp()
vs. written-out blends, ...). This tool compiles every combination of the given alternatives with the original
compiler and reports the ones that match token for token.

Usage: python -I respell.py file.sh technique VS|PS variants.py [--top K] [--all]

variants.py is executed and must define
    VARIANTS = [(old_text, [alternative, ...]), ...]
Each old_text must occur in the section's code (after #Source resolution); the options of a group are old_text
itself plus its alternatives. Groups must not overlap. The variants file may use NAME (the section's code) to build
alternatives, and ramp_forms(NAME, sky, horizon, ground) for the usual spellings of the hemisphere ramp, e.g.
    VARIANTS = [ramp_forms(NAME, 'float3(0.933, 0.98, 1.0)', 'float3(0.821, 0.821, 0.847)', 'float3(0.582, 0.671, 0.582)')]

Prints the matching combinations (with the debug-name check); without a match, the K closest combinations
("same except literal registers" first, then by the number of differing instruction lines).
"""
import argparse
import difflib
import itertools
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fm13shaders as fm  # noqa: E402
import verify  # noqa: E402


def ramp_forms(code, sky, horizon, ground, params=None):
    """Variant group for the hemisphere-ramp function normalRamp found in `code`: every combination of
    lerp() / a + (b - a) * t / (b - a) * t + a, lightColor initialized before or after h, and three spellings of h.
    params: True = colors as parameters (env_lgt_Hemi_*), False = literals inside, None = keep what the code has.
    Returns (old_text, [alternatives]); the call site is not changed, so keep params=None unless you also vary it."""
    start = code.index('float3 normalRamp(')
    end = code.index('    return lightColor;\n}', start) + len('    return lightColor;\n}')
    old = code[start:end]
    if params is None:
        params = 'env_lgt_Hemi_HorizonColor' in old[:old.index('{')]
    if params:
        sig = ('float3 normalRamp(float3 normal, float3 env_lgt_Hemi_SkyColor, float3 env_lgt_Hemi_HorizonColor, '
               'float3 env_lgt_Hemi_GroundColor)')
        s, h, g = 'env_lgt_Hemi_SkyColor', 'env_lgt_Hemi_HorizonColor', 'env_lgt_Hemi_GroundColor'
    else:
        sig = 'float3 normalRamp(float3 normal)'
        s, h, g = sky, horizon, ground
    blends = {
        'lerp': lambda a, b, t: 'lerp(%s, %s, %s)' % (a, b, t),
        'a+(b-a)*t': lambda a, b, t: '%s + (%s - %s) * %s' % (a, b, a, t),
        '(b-a)*t+a': lambda a, b, t: '(%s - %s) * %s + %s' % (b, a, t, a),
    }
    alts = []
    for blend, init_first, hform in itertools.product(blends.values(), (True, False),
                                                      ('(normal.y + 1) * 0.5', '0.5 * (normal.y + 1)',
                                                       '(1 + normal.y) * 0.5')):
        init = '    float3 lightColor = %s;\n' % h
        hl = '    float h = %s;\n' % hform
        text = (sig + '\n{\n' + (init + hl if init_first else hl + init) +
                '    if (h > 0.65)\n    {\n        lightColor = %s;\n    }\n'
                '    if (h < 0.65)\n    {\n        lightColor = %s;\n    }\n    return lightColor;\n}'
                % (blend(h, s, '(h - 0.65) / 0.35'), blend(h, g, '(0.65 - h) / 0.35')))
        if text != old:
            alts.append(text)
    return old, alts


def find_section(path, technique, stage):
    with open(path, encoding='latin-1') as f:
        sections, errors = fm.parse_sh(f.read())
    for e in errors:
        print('warning: ' + e)
    for s in sections:
        if s.technique.lower() == technique.lower() and s.stage == stage:
            return s
    sys.exit('no %s section for technique %s in %s' % (stage, technique, path))


def describe(combo, groups):
    parts = []
    for index, ((old, alts), choice) in enumerate(zip(groups, combo)):
        if choice != old:
            text = ' '.join(choice.split())
            if len(text) > 110:
                text = text[:107] + '...'
            parts.append('[%d.%d] %s' % (index + 1, alts.index(choice) + 1, text))
    return ' ; '.join(parts) or '(as written)'


def main():
    ap = argparse.ArgumentParser(description='Search equivalent spellings for an exact match.')
    ap.add_argument('file')
    ap.add_argument('technique')
    ap.add_argument('stage', choices=['VS', 'PS', 'vs', 'ps'])
    ap.add_argument('variants')
    ap.add_argument('--top', type=int, default=5, help='closest combinations to show when nothing matches')
    ap.add_argument('--all', action='store_true', help='list every match (default: at most 20)')
    args = ap.parse_args()
    stage = args.stage.upper()

    section = find_section(args.file, args.technique, stage)
    manifest = verify.load_manifest()
    name = os.path.splitext(os.path.basename(args.file))[0]
    tech = {t['name'].lower(): t for t in manifest[name.lower()]['techniques']}[args.technique.lower()]
    meta = tech[fm.stage_key(stage)]
    if meta['kind'] != 'hlsl' or section.asm:
        sys.exit('respell needs an HLSL section whose original is HLSL')
    orig = verify.read_bin(meta)
    otok = fm.instruction_tokens(orig)
    orig_lines = fm.plain_disassembly(orig)

    namespace = {'NAME': section.code, 'ramp_forms': ramp_forms}
    with open(args.variants, encoding='latin-1') as f:
        exec(compile(f.read(), args.variants, 'exec'), namespace)
    groups = namespace['VARIANTS']
    for old, _ in groups:
        if old not in section.code:
            sys.exit('not found in the section code:\n' + old)

    d3dx = fm.D3DX(meta['compiler'])
    total = 1
    for _, alts in groups:
        total *= len(alts) + 1
    print('%d combinations, compiler D3DX9_%d' % (total, meta['compiler']))
    matches, near = [], []
    for combo in itertools.product(*[[old] + list(alts) for old, alts in groups]):
        code = section.code
        for (old, _), choice in zip(groups, combo):
            code = code.replace(old, choice)
        compiled, msg = d3dx.compile(code, section.resolved_entry, section.resolved_profile, section.macros,
                                     fm.D3DXSHADER_DEBUG)
        if compiled is None:
            continue
        if fm.instruction_tokens(compiled) == otok:
            names = verify.compare_debug_vars(orig, compiled)
            matches.append((bool(names), describe(combo, groups)))
            continue
        new_lines = fm.plain_disassembly(compiled)
        if verify.literal_normalized(new_lines) == verify.literal_normalized(orig_lines):
            score = 0
        else:
            diff = difflib.unified_diff(orig_lines, new_lines, n=0, lineterm='')
            score = 1 + sum(1 for l in diff if l[:1] in '+-' and not l.startswith(('+++', '---')))
        near.append((score, describe(combo, groups)))
    if matches:
        matches.sort()
        shown = matches if args.all else matches[:20]
        for names_differ, text in shown:
            print('MATCH, names %s | %s' % ('differ' if names_differ else 'identical', text))
        print('%d match(es)%s' % (len(matches), '' if args.all or len(matches) <= 20 else ' (use --all to list all)'))
        return 0
    near.sort()
    print('no exact match; closest:')
    for score, text in near[:args.top]:
        print('  %s | %s' % ('same except literal registers' if score == 0 else '%d lines differ' % (score - 1), text))
    return 1


if __name__ == '__main__':
    sys.exit(main())
