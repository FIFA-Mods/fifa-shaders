r"""Verifies reconstructed .sh files against the original bytecode (run tools\extract.py first).

For every #VertexShader/#PixelShader section of a .sh file (resolved like UCP's loader: #Source blocks, source=,
macros):
  * HLSL section, original was HLSL  -> compiled with the ORIGINAL compiler (D3DX9_37 or D3DX9_30, D3DXSHADER_DEBUG
                                        by default) and compared token by token with the original:  MATCH / DIFF
  * HLSL section, original was asm   -> translation: compiled with D3DX9_43 and compared: same code, or equivalent
                                        (same instructions up to macros/order/operand order, or the same outputs
                                        by symbolic execution, see symexec.py; output components that the
                                        original leaves unwritten are reported), else DIFFERS
  * asm section                      -> assembled and compared:  MATCH / DIFF
  * every section is also compiled the way the game does it (D3DX9_43, legacy flag for ps_1_x): "game: FAIL" if not
  * constant tables (names, registers, sizes) are compared for HLSL sections
Also checks that functions pasted into several files (GpuSkinPosition, normalRamp, ...) are identical everywhere.

Usage: python -I verify.py [file.sh | dir ...] [-v] [--ref-flags N]
       default: all .sh files in source\
Exit code 1 when anything fails to compile or an HLSL/asm reconstruction does not match.
"""
import argparse
import difflib
import glob
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fm13shaders as fm  # noqa: E402
import symexec  # noqa: E402

SOURCE_DIR = os.path.join(fm.ROOT_DIR, 'source')


def load_manifest():
    if not os.path.exists(fm.MANIFEST_PATH):
        sys.exit('bin\\manifest.json not found: run tools\\extract.py first')
    with open(fm.MANIFEST_PATH, encoding='utf-8') as f:
        m = json.load(f)
    return {s['name'].lower(): s for s in m['shaders']}


def read_bin(meta):
    with open(os.path.join(fm.BIN_DIR, meta['file'].replace('/', os.sep)), 'rb') as f:
        return f.read()


def with_line(section, file_name, relative=False):
    """relative: line 1 = first line of the section's code (the original's numbering), else .sh file lines."""
    return '#line %d "%s"\n%s' % (1 if relative else section.code_line, file_name, section.code)


def compile_section(section, file_name, d3dx_version, flags, relative_lines=False):
    d3dx = fm.D3DX(d3dx_version)
    if section.asm:
        return d3dx.assemble(section.code, section.macros, 0)
    profile = section.resolved_profile
    if d3dx_version >= 31 and profile.startswith('ps_1_'):
        flags |= fm.D3DXSHADER_USE_LEGACY_D3DX9_31_DLL
    return d3dx.compile(with_line(section, file_name, relative_lines), section.resolved_entry, profile,
                        section.macros, flags)


def instruction_lines(code):
    """Source line of every instruction (from the debug info), or None."""
    info = fm.blob_info(code)
    if not info.get('dbug'):
        return None
    return [e['line'] for e in info['dbug']['instructions']]


def compare_lines(orig, new):
    """None when not comparable, else (number of instructions on a different line, first few examples)."""
    a, b = instruction_lines(orig), instruction_lines(new)
    if a is None or b is None or len(a) != len(b):
        return None
    diffs = [(i, x, y) for i, (x, y) in enumerate(zip(a, b)) if x != y]
    return len(diffs), diffs[:5]


def game_compile(section, file_name):
    """Exactly what ShaderLoadCustom does."""
    return compile_section(section, file_name, 43, 0)


def ctab_constants(code):
    info = fm.blob_info(code)
    if not info.get('ctab'):
        return []
    return [(c['name'], c['register'], c['count']) for c in info['ctab']['constants']]


def debug_vars(code):
    """Debug variables as 'scope::name : type' (only present when compiled with D3DXSHADER_DEBUG)."""
    info = fm.blob_info(code)
    if not info.get('dbug'):
        return None
    return {'%s::%s : %s' % (v['scope'], v['name'], v['type']) for v in info['dbug']['variables']}


def compare_debug_vars(orig, new):
    """None when there is nothing to compare (no debug info), else a list of differences."""
    o, n = debug_vars(orig), debug_vars(new)
    if o is None or n is None:
        return None
    if o == n:
        return []
    msgs = ['name only in the original: ' + v for v in sorted(o - n)]
    msgs += ['name not in the original: ' + v for v in sorted(n - o)]
    return msgs


def compare_ctab(orig, new):
    o = {c[0]: c for c in orig}
    n = {c[0]: c for c in new}
    msgs = []
    for name in sorted(set(o) | set(n)):
        if name not in n:
            msgs.append('constant %s (%s, %d) missing' % (name, o[name][1], o[name][2]))
        elif name not in o:
            msgs.append('constant %s (%s, %d) not in the original' % (name, n[name][1], n[name][2]))
        elif o[name] != n[name]:
            msgs.append('constant %s: original %s x%d, now %s x%d' % (name, o[name][1], o[name][2], n[name][1],
                                                                     n[name][2]))
    return msgs


MATRIX_MACRO_RE = re.compile(r'^m([34])x([234])\s+(\w+)(?:\.\w+)?,\s*(\S+),\s*([a-z]+)(\d+)$')


def expand_macros(lines):
    """m4x4/m4x3/m3x4/m3x3/m3x2 dst, src, cN  ->  dpK dst.x, src, cN / dst.y, src, cN+1 / ..."""
    out = []
    for line in lines:
        m = MATRIX_MACRO_RE.match(line)
        if not m:
            out.append(line)
            continue
        k, rows, dst, src, regset, base = int(m.group(1)), int(m.group(2)), m.group(3), m.group(4), m.group(5), int(m.group(6))
        for r in range(rows):
            out.append('dp%d %s.%s, %s, %s%d' % (k, dst, 'xyzw'[r], src, regset, base + r))
    return out


DEF_RE = re.compile(r'^def (c\d+), (.*)$')


def literal_normalized(lines):
    """Disassembly with every literal register (def cN) replaced by its values, def lines dropped, so two programs
    that differ only in which registers hold the literal constants compare equal."""
    values = {}
    for line in lines:
        m = DEF_RE.match(line)
        if m:
            values[m.group(1)] = [v.strip() for v in m.group(2).split(',')]

    def literal(m):
        reg, swizzle = m.group(1), m.group(2)
        if reg not in values:
            return m.group(0)
        comps = (swizzle[1:] if swizzle else 'xyzw')
        comps = comps + comps[-1] * (4 - len(comps))      # d3d replicates the last swizzle component
        return '{' + ','.join(values[reg]['xyzw'.index(c)] for c in comps) + '}'

    out = []
    for line in lines:
        if DEF_RE.match(line):
            continue
        out.append(re.sub(r'\b(c\d+)(\.[xyzw]{1,4})?(?![\w\[])', literal, line))
    return out


def same_except_literal_registers(orig, new):
    return literal_normalized(fm.plain_disassembly(orig)) == literal_normalized(fm.plain_disassembly(new))


COMMUTATIVE = {'add', 'mul', 'min', 'max', 'dp3', 'dp4'}


def normalize_operands(line):
    """Co-issue marker dropped, commutative source operands sorted, and for a single-component destination the
    matching source swizzle dropped (mul r0.w, v0.w, t0.w == mul r0.w, v0, t0)."""
    line = line.lstrip('+ ').strip()
    m = re.match(r'^(\w+)\s+(.*)$', line)
    if not m:
        return line
    op, args = m.group(1), [a.strip() for a in m.group(2).split(',')]
    base_op = op.split('_')[0]
    dest = args[0]
    dm = re.match(r'^[\w\[\]]+\.([xyzw])$', dest)
    if dm:
        comp = dm.group(1)
        args = [args[0]] + [re.sub(r'^(-?[\w\[\]]+)\.' + comp + '$', r'\1', a) for a in args[1:]]
    if base_op in COMMUTATIVE and len(args) == 3:
        args = [args[0]] + sorted(args[1:])
    elif base_op == 'mad' and len(args) == 4:
        args = [args[0]] + sorted(args[1:3]) + [args[3]]
    return op + ' ' + ', '.join(args)


DCL_INPUT_RE = re.compile(r'^dcl_(\w+)\s+(v\d+)')


def by_usage(lines):
    """Vertex-shader input registers renamed after their declared usage (v1 -> v[color]) and the dcl lines moved to
    the front in sorted order, so programs that declare the same inputs in a different order compare equal."""
    names = {}
    for line in lines:
        m = DCL_INPUT_RE.match(line)
        if m:
            names[m.group(2)] = 'v[%s]' % m.group(1)
    if not names:
        return lines
    out = [re.sub(r'\b(v\d+)\b', lambda m: names.get(m.group(1), m.group(1)), l) for l in lines]
    dcls = sorted(l for l in out if l.startswith('dcl_'))
    return [out[0]] + dcls + [l for l in out[1:] if not l.startswith('dcl_')]


def translation_verdict(orig, new, details=None, inputs=()):
    """inputs: dcl lines for the original (Direct3D 8 code has none)"""
    a = fm.plain_disassembly(orig)
    a = by_usage(expand_macros(a[:1] + list(inputs) + a[1:]))
    b = by_usage(expand_macros(fm.plain_disassembly(new)))
    if a == b:
        return 'equivalent (matrix macros expanded)'
    if sorted(a) == sorted(b):
        return 'same instructions, reordered'
    na, nb = [normalize_operands(l) for l in a], [normalize_operands(l) for l in b]
    if na == nb:
        return 'equivalent (operand order / co-issue)'
    if sorted(na) == sorted(nb):
        return 'equivalent (operand order / co-issue), reordered'
    equal, diffs = symexec.compare(a, b)
    if equal:
        return 'equivalent (same outputs, checked symbolically%s)' % ''.join('; ' + n for n in diffs)
    if details is not None:
        details.extend(diffs)
    return None


def disasm_diff(orig, new, limit):
    a, b = fm.plain_disassembly(orig), fm.plain_disassembly(new)
    diff = list(difflib.unified_diff(a, b, 'original', 'reconstructed', n=1, lineterm=''))
    changed = sum(1 for l in diff if l[:1] in '+-' and not l.startswith(('+++', '---')))
    if limit and len(diff) > limit:
        diff = diff[:limit] + ['... (%d more diff lines, use -v)' % (len(diff) - limit)]
    return changed, diff


FUNC_RE = re.compile(r'^[ \t]*(?:static[ \t]+|inline[ \t]+)*[A-Za-z_]\w*[ \t]+([A-Za-z_]\w*)[ \t]*\(')


def hlsl_functions(code):
    """Top-level function definitions: {name: normalized text}."""
    funcs, lines, i = {}, code.split('\n'), 0
    while i < len(lines):
        m = FUNC_RE.match(lines[i])
        if not m:
            i += 1
            continue
        depth, started, j, body = 0, False, i, []
        while j < len(lines):
            body.append(lines[j].rstrip())
            depth += lines[j].count('{') - lines[j].count('}')
            started = started or '{' in lines[j]
            if started and depth <= 0:
                break
            if not started and lines[j].rstrip().endswith(';'):   # declaration, not a definition
                body = None
                break
            j += 1
        if body:
            funcs[m.group(1)] = '\n'.join(body)
        i = j + 1
    return funcs


def verify_file(path, manifest, args, shared):
    file_name = os.path.basename(path)
    shader_name = os.path.splitext(file_name)[0]
    print(file_name)
    entry = manifest.get(shader_name.lower())
    if entry is None:
        print('  ERROR: no effect named %s in eaglrm.o' % shader_name)
        return 1
    with open(path, encoding='latin-1') as f:
        text = f.read()
    sections, errors = fm.parse_sh(text)
    failures = 0
    for e in errors:
        print('  ERROR: ' + e)
        failures += 1
    techs = {t['name'].lower(): t for t in entry['techniques']}
    covered = set()
    for s in sections:
        code_for_shared = s.code if not s.asm else ''
        for fname, body in hlsl_functions(code_for_shared).items():
            if fname.lower() != shader_name.lower():
                shared.setdefault(fname, {}).setdefault(body, set()).add(file_name)
        tech = techs.get(s.technique.lower())
        label = '  %-12s %s ' % (s.technique, s.stage)
        if tech is None:
            print(label + 'ERROR: unknown technique (the game ignores this section)')
            failures += 1
            continue
        meta = tech[fm.stage_key(s.stage)]
        covered.add((s.technique.lower(), s.stage))
        if meta is None:
            print(label + 'ERROR: the original has no shader here')
            failures += 1
            continue
        orig = read_bin(meta)
        inputs = fm.declared_inputs(orig, entry['vertex_declaration']) if s.stage == 'VS' else []
        if s.asm and inputs:                  # the Direct3D 9 assembler needs them
            head, version, rest = re.split(r'(vs[._]1[._]1[ \t]*\n)', s.code, maxsplit=1)
            s.code = head + version + '\n'.join(inputs) + '\n' + rest.replace('oFog.x', 'oFog')
        notes = []
        if not meta['engine_reachable']:
            notes.append('revives a technique that is dead in vanilla')
        # game compile
        game_code, game_msg = game_compile(s, file_name)
        if game_code is None:
            errors_only = [l for l in game_msg.strip().splitlines() if 'error' in l] or game_msg.strip().splitlines()
            notes.append('game compile (D3DX9_43) FAILS: ' + ' / '.join(l.split(': ', 1)[-1] for l in errors_only))
            failures += 1
            if s.asm or meta['kind'] != 'hlsl':
                print(label + 'game: FAIL\n' + '\n'.join('      ' + l for l in game_msg.strip().splitlines()))
                continue
        # reference compile
        if s.asm:
            mode, ref_code, ref_msg = 'asm', game_code, game_msg
        elif meta['kind'] == 'hlsl':
            mode = 'hlsl'
            ref_code, ref_msg = compile_section(s, file_name, meta['compiler'], args.ref_flags, relative_lines=True)
            if ref_code is None:
                print(label + 'FAIL with the original compiler D3DX9_%d (game compile was OK)\n' % meta['compiler']
                      + '\n'.join('      ' + l for l in ref_msg.strip().splitlines()))
                failures += 1
                continue
        else:
            mode, ref_code, ref_msg = 'translation', game_code, game_msg
        same = fm.without_dcl(ref_code) == fm.without_dcl(orig)
        new_profile = fm.profile_name(fm.u32_at(ref_code, 0))
        if new_profile != meta['profile']:
            notes.append('profile %s, original %s' % (new_profile, meta['profile']))
        verdict, sym = None, []
        if mode == 'translation':
            verdict = None if same else translation_verdict(orig, ref_code, sym, inputs)
            status = 'TRANSLATION, ' + ('same code' if same else verdict or 'differs')
        else:
            status = 'MATCH' if same else 'DIFF'
            if not same:
                failures += 1
                if same_except_literal_registers(orig, ref_code):
                    status = 'MATCH except literal registers'
                    verdict = status   # suppress the diff unless -v
        ctab_msgs = compare_ctab(ctab_constants(orig), ctab_constants(ref_code)) if mode == 'hlsl' else []
        name_msgs = compare_debug_vars(orig, ref_code) if mode == 'hlsl' else []
        if mode == 'hlsl' and same:
            if name_msgs is None:
                status += ', names not checked (no debug info)'
            else:
                status += ', names identical' if not name_msgs and not ctab_msgs else ', names differ'
            line_cmp = compare_lines(orig, ref_code)
            if line_cmp is not None:
                n_diff, examples = line_cmp
                status += ', lines identical' if not n_diff else ', %d instruction(s) on other lines' % n_diff
                if n_diff and args.verbose:
                    notes.append('first line differences (instr: original -> now): '
                                 + ', '.join('#%d: %d -> %d' % e for e in examples))
        name_msgs = name_msgs or []
        print(label + status + (' (%s)' % '; '.join(notes) if notes else ''))
        for m in ctab_msgs + name_msgs:
            print('      ' + m)
        if args.verbose and ref_msg.strip():
            print('\n'.join('      ' + l for l in ref_msg.strip().splitlines()))
        if not same and (verdict is None or args.verbose):
            changed, diff = disasm_diff(orig, ref_code, 0 if args.verbose else 40)
            print('      %d instruction lines differ:' % changed)
            print('\n'.join('      ' + l for l in diff))
            shown = sym if args.verbose else [d if len(d) <= 300 else d[:300] + ' ...' for d in sym[:4]]
            for d in shown if verdict is None else []:
                print('      symbolic: ' + d)
            if verdict is None and len(sym) > len(shown):
                print('      symbolic: ... (%d more output components differ, use -v)' % (len(sym) - len(shown)))
    missing =['%s %s' % (t['name'], st.upper()) for t in entry['techniques'] for st in ('vs', 'ps')
               if t[st] is not None and (t['name'].lower(), st.upper()) not in covered]
    if missing:
        print('  not in this file (the game uses the original): ' + ', '.join(missing))
    return failures


def main():
    ap = argparse.ArgumentParser(description='Verify reconstructed .sh files against the original bytecode.')
    ap.add_argument('paths', nargs='*', help='.sh files or folders (default: source\\)')
    ap.add_argument('-v', '--verbose', action='store_true', help='full diffs and compiler warnings')
    ap.add_argument('--ref-flags', type=lambda x: int(x, 0), default=fm.D3DXSHADER_DEBUG,
                    help='flags for the original compiler (default 1 = D3DXSHADER_DEBUG, as the originals)')
    args = ap.parse_args()
    paths = args.paths or [SOURCE_DIR]
    files = []
    for p in paths:
        files += sorted(glob.glob(os.path.join(p, '*.sh'))) if os.path.isdir(p) else [p]
    if not files:
        print('no .sh files found')
        return 0
    manifest = load_manifest()
    failures, shared = 0, {}
    for path in files:
        failures += verify_file(path, manifest, args, shared)
    drift = {name: variants for name, variants in shared.items() if len(variants) > 1}
    if drift:
        print('\nShared functions with more than one version (informational; the originals have real variants, but a new'
              '\nversion here can also mean a pasted copy was edited by mistake):')
        for name, variants in sorted(drift.items()):
            groups = ['[%s]' % ', '.join(sorted(files_)) for files_ in variants.values()]
            print('  %s: %d versions: %s' % (name, len(variants), ' vs '.join(groups)))
    print('\n%d file(s), %s' % (len(files), 'all OK' if not failures else '%d problem(s)' % failures))
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
