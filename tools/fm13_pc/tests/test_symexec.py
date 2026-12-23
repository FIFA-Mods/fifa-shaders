r"""Self-test of tools\symexec.py: python -I tools\tests\test_symexec.py"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import symexec  # noqa: E402

SAME = [
    # mad vs mul + add, temporaries, operand order
    (['vs_1_1', 'mad oD0, v0, c4, c5'], ['vs_1_1', 'mul r0, c4, v0', 'add oD0, r0, c5']),
    # lrp vs spelled-out lerp
    (['ps_2_0', 'dcl v0', 'lrp r0, v0.w, c0, c1', 'mov oC0, r0'],
     ['ps_2_0', 'dcl v0', 'add r0, c0, -c1', 'mad r0, v0.w, r0, c1', 'mov oC0, r0']),
    # 0 made with slt x, x vs a literal
    (['vs_1_1', 'mov oD1, c5', 'slt oD1.w, r0.w, r0.w'],
     ['vs_1_1', 'def c9, 1, 0, 0, 0', 'mov r0.xyz, c5', 'mul oD1, r0.xyzx, c9.xxxy']),
    # ps_1_1 modifiers and co-issue
    (['ps_1_1', 'tex t0', 'mul_x2 r0.xyz, v0, t0', '+ mov r0.w, v0.w'],
     ['ps_1_1', 'tex t0', 'add r1.xyz, t0, t0', 'mul r0.xyz, r1, v0', '+ mov r0.w, v0']),
    # sge vs 1 - slt
    (['vs_1_1', 'sge oD0, v0, c0'], ['vs_1_1', 'def c1, 1, 1, 1, 1', 'slt r0, v0, c0', 'add oD0, c1, -r0']),
]
DIFFERENT = [
    (['vs_1_1', 'add oD0, v0, c4'], ['vs_1_1', 'add oD0, v0, c5']),
    (['vs_1_1', 'mad oD0, v0, c4, c5'], ['vs_1_1', 'mad oD0, v0, c5, c4']),
    (['ps_1_1', 'tex t0', 'mul_x2 r0, v0, t0'], ['ps_1_1', 'tex t0', 'mul r0, v0, t0']),
    (['ps_1_1', 'tex t0', 'mul_sat r0, v0, t0'], ['ps_1_1', 'tex t0', 'mul r0, v0, t0']),
    (['vs_1_1', 'mov oD0, v0'], ['vs_1_1', 'mov oD0.xyz, v0']),
    (['vs_1_1', 'mov oT0, v0.yxzw'], ['vs_1_1', 'mov oT0, v0']),
    # a short source swizzle repeats its last component: .yz is .yzzz, so r4.y = v0.z * v0.x (EA's IrradLit bug)
    (['vs_1_1', 'mul r4.yz, v0.yz, v0.x', 'mov oT0, r4'], ['vs_1_1', 'mul r4.yz, v0, v0.x', 'mov oT0, r4']),
]

failures = 0
for a, b in SAME:
    equal, diffs = symexec.compare(a, b)
    if not equal:
        failures += 1
        print('FAIL (should be equal): %s | %s\n  %s' % (a, b, '\n  '.join(diffs)))
for a, b in DIFFERENT:
    equal, diffs = symexec.compare(a, b)
    if equal is not False:
        failures += 1
        print('FAIL (should differ): %s | %s' % (a, b))
print('symexec self-test: %s' % ('OK' if not failures else '%d failure(s)' % failures))
sys.exit(1 if failures else 0)
