r"""Symbolic execution of straight-line D3D9 shader assembly (vs_1_1 .. vs_3_0, ps_1_1 .. ps_3_0 without flow control).

Every output component (oPos.x, oD0.w, oT0.y, r0.x for ps_1_x, oC0.z, ...) becomes a polynomial over the inputs
(v registers, texture coordinates, constant registers, texture lookups), with products expanded, literal constants
folded and terms sorted. Two programs that compute the same outputs give the same polynomials even when they use
other instructions, temporaries, operand orders or literal registers (lrp vs mad, mad vs mul + add, a 0 made with
slt x, x, ...). Non-polynomial operations (rcp, min, saturate, texture lookups, ...) become opaque atoms whose
arguments are canonicalized too.

Used by verify.py for the translations of assembly originals. Input: disassembly lines as fm13shaders.plain_disassembly
gives them, matrix macros expanded (verify.expand_macros) or not."""
import math
import re

MAX_TERMS = 200000


class Unsupported(Exception):
    pass


# ---------------------------------------------------------------------------------------------------------------------
# Polynomials: {monomial: coefficient}, a monomial being a sorted tuple of atom strings (repeats are powers)
# ---------------------------------------------------------------------------------------------------------------------

def const(value):
    return {(): float(value)} if value else {}


def atom(name):
    return {(name,): 1.0}


def p_add(*polys):
    out = {}
    for p in polys:
        for k, v in p.items():
            out[k] = out.get(k, 0.0) + v
    return {k: v for k, v in out.items() if abs(v) > 1e-12}


def p_scale(p, k):
    return {m: v * k for m, v in p.items()} if k else {}


def p_mul(*polys):
    out = {(): 1.0}
    for p in polys:
        nxt = {}
        for m1, v1 in out.items():
            for m2, v2 in p.items():
                m = tuple(sorted(m1 + m2))
                nxt[m] = nxt.get(m, 0.0) + v1 * v2
        out = {k: v for k, v in nxt.items() if abs(v) > 1e-12}
        if len(out) > MAX_TERMS:
            raise Unsupported('expression too large')
    return out


def p_sub(a, b):
    return p_add(a, p_scale(b, -1.0))


def number(p):
    """The value of a constant polynomial, else None."""
    if not p:
        return 0.0
    if len(p) == 1 and () in p:
        return p[()]
    return None


def coef(v):
    s = '%.6g' % v
    return '0' if s == '-0' else s


def canon(p):
    if not p:
        return '0'
    terms = []
    for m in sorted(p):
        v = p[m]
        if not m:
            terms.append(coef(v))
        elif v == 1.0:
            terms.append('*'.join(m))
        else:
            terms.append(coef(v) + '*' + '*'.join(m))
    return ' + '.join(terms)


def func(name, *args, fold=None, commutative=False):
    """An opaque atom name(args), folded to a number when every argument is a number and fold is given."""
    values = [number(a) for a in args]
    if fold is not None and all(v is not None for v in values):
        try:
            return const(fold(*values))
        except (ValueError, ZeroDivisionError, OverflowError):
            pass
    texts = [canon(a) for a in args]
    if commutative:
        texts.sort()
    return atom('%s(%s)' % (name, ', '.join(texts)))


def sat(p):
    v = number(p)
    if v is not None:
        return const(min(max(v, 0.0), 1.0))
    return func('sat', p)


def slt(a, b):
    if canon(a) == canon(b):
        return {}
    return func('slt', a, b, fold=lambda x, y: 1.0 if x < y else 0.0)


def ge(a, b):
    """1 if a >= b else 0, kept as 1 - slt(a, b) so sge and slt forms compare equal."""
    return p_sub(const(1), slt(a, b))


# ---------------------------------------------------------------------------------------------------------------------
# Machine
# ---------------------------------------------------------------------------------------------------------------------

COMPS = 'xyzw'
OPERAND_RE = re.compile(r'^(?P<neg>-)?(?P<inv>1-)?(?P<reg>c\d*\[[^\]]+\]|v\[\w+\]|[a-zA-Z]+\d*)(?P<mod>_[a-z0-9]+)?'
                        r'(?:\.(?P<swz>[xyzwrgba]{1,4}))?(?P<mod2>_[a-z0-9]+)?$')
SWZ_MAP = {'r': 'x', 'g': 'y', 'b': 'z', 'a': 'w'}
FLOW = {'if', 'ifc', 'else', 'endif', 'loop', 'endloop', 'rep', 'endrep', 'call', 'callnz', 'ret', 'label', 'break',
        'breakc', 'breakp', 'setp', 'phase', 'texdepth', 'texm3x2pad', 'texm3x2tex', 'texm3x3pad', 'texm3x3tex',
        'texm3x3spec', 'texm3x3vspec', 'texm3x3', 'texreg2ar', 'texreg2gb', 'texreg2rgb', 'texbem', 'texbeml', 'bem',
        'texdp3', 'texdp3tex', 'texm3x2depth', 'dsx', 'dsy', 'texldd', 'texldl'}


class Machine:
    def __init__(self, lines):
        self.lines = [l.strip() for l in lines if l.strip()]
        self.profile = self.lines[0]
        self.is_ps = self.profile.startswith('ps')
        self.ps1 = self.profile.startswith('ps_1')
        self.defs = {}
        self.samplers = {}
        self.regs = {}
        self.kills = []

    # registers -------------------------------------------------------------------------------------------------------

    def read_reg(self, reg, comp):
        key = '%s.%s' % (reg, comp)
        if key in self.regs:
            return self.regs[key]
        m = re.match(r'^c(\d+)$', reg)
        if m and reg in self.defs:
            return const(self.defs[reg][COMPS.index(comp)])
        m = re.match(r'^c(\d*)\[(.*)\]$', reg)
        if m:   # relative addressing: c[a0.x + 16] or c16[a0.x]
            inner = m.group(2).replace(' ', '')
            if m.group(1):
                inner += '+' + m.group(1)
            rm = re.match(r'^(a0|aL)(?:\.([xyzw]))?(?:\+(\d+))?$', inner)
            if not rm:
                raise Unsupported('address ' + inner)
            index = self.read_reg(rm.group(1), rm.group(2) or 'x')
            return atom('c[%s + %s].%s' % (canon(index), rm.group(3) or '0', comp))
        if reg[0] == 'r' and not reg.startswith('r['):
            return atom('undef(%s.%s)' % (reg, comp))
        return atom(key)

    def source(self, text):
        """[poly x, poly y, poly z, poly w] of a source operand, with swizzle and modifiers applied."""
        m = OPERAND_RE.match(text.strip())
        if not m:
            raise Unsupported('operand ' + text)
        reg = m.group('reg')
        swz = ''.join(SWZ_MAP.get(c, c) for c in (m.group('swz') or 'xyzw'))
        swz = swz + swz[-1] * (4 - len(swz))
        vals = [self.read_reg(reg, c) for c in swz]
        for mod in (m.group('mod'), m.group('mod2')):
            if not mod:
                continue
            if mod == '_bx2':
                vals = [p_sub(p_scale(v, 2.0), const(1)) for v in vals]
            elif mod == '_bias':
                vals = [p_sub(v, const(0.5)) for v in vals]
            elif mod == '_x2':
                vals = [p_scale(v, 2.0) for v in vals]
            elif mod == '_abs':
                vals = [func('abs', v, fold=abs) for v in vals]
            else:
                raise Unsupported('source modifier ' + mod)
        if m.group('inv'):
            vals = [p_sub(const(1), v) for v in vals]
        if m.group('neg'):
            vals = [p_scale(v, -1.0) for v in vals]
        return vals

    @staticmethod
    def dest(text):
        text = text.strip()
        reg, _, mask = text.partition('.')
        return reg, (mask or 'xyzw')

    # execution -------------------------------------------------------------------------------------------------------

    def run(self):
        group = []
        for line in self.lines[1:]:
            coissue = line.startswith('+')
            line = line.lstrip('+ ').strip()
            if not coissue and group:
                self.commit(group)
                group = []
            writes = self.step(line)
            if writes:
                group.append(writes)
        if group:
            self.commit(group)
        return self.outputs()

    def commit(self, group):
        for writes in group:
            self.regs.update(writes)

    def step(self, line):
        m = re.match(r'^(\S+)\s*(.*)$', line)
        op_full, rest = m.group(1), m.group(2)
        args = [a.strip() for a in rest.split(',')] if rest else []
        parts = op_full.split('_')
        op = parts[0]
        if op in ('vs', 'ps') or op_full.startswith('dcl'):
            if op_full.startswith('dcl_') and args and args[0].startswith('s'):
                self.samplers[args[0]] = op_full[4:]
            return None
        if op == 'def':
            self.defs[args[0]] = [float(a) for a in args[1:5]]
            return None
        if op in ('defi', 'defb'):
            return None
        if op in FLOW:
            raise Unsupported(op)
        if op == 'nop':
            return None
        # instruction modifiers
        shift, saturate = 1.0, False
        for mod in parts[1:]:
            if mod == 'sat':
                saturate = True
            elif mod in ('x2', 'x4', 'x8'):
                shift = float(mod[1:])
            elif mod in ('d2', 'd4', 'd8'):
                shift = 1.0 / float(mod[1:])
            elif mod in ('pp', 'centroid'):
                pass
            elif op == 'dcl':
                pass
            else:
                raise Unsupported('instruction modifier ' + mod)
        if op == 'texkill':
            src = self.source(args[0])
            self.kills.append(' | '.join(canon(x) for x in src[:3 if self.ps1 else 4]))
            return None
        if op in ('tex', 'texcoord') and self.ps1 and len(args) == 1:
            reg = args[0]
            if op == 'tex':   # ps_1_1..1_3: tN = sample of sampler N at texture coordinate N
                # the same atoms as texld in ps_2_0
                vals = [func('texld_2d(s%s)%s' % (reg[1:], c), atom(reg + '.x'), atom(reg + '.y')) for c in COMPS]
            else:
                # Documented as (saturated u, v, w, 1). EA's fog reads w from the alpha channel, so it is modeled as w.
                vals = [sat(atom('%s.%s' % (reg, c))) for c in COMPS]
            return {'%s.%s' % (reg, c): v for c, v in zip(COMPS, vals)}
        dreg, mask = self.dest(args[0])
        if dreg in ('oFog', 'oPts'):   # one component
            mask = 'x'
        srcs = [self.source(a) for a in args[1:]] if op not in ('texld', 'texldp', 'texldb') else None
        result = self.compute(op, args, srcs)
        writes = {}
        for c in mask:
            i = COMPS.index(SWZ_MAP.get(c, c))
            v = result[i]
            if shift != 1.0:
                v = p_scale(v, shift)
            if saturate:
                v = sat(v)
            writes['%s.%s' % (dreg, COMPS[i])] = v
        return writes

    def compute(self, op, args, s):
        per = lambda f: [f(*[x[i] for x in s]) for i in range(4)]
        scalar = lambda f: [f(*[x[3] for x in s])] * 4   # scalar ops read the (replicated) last swizzle component
        if op == 'mov' or op == 'mova':
            return s[0]
        if op == 'add':
            return per(p_add)
        if op == 'sub':
            return per(p_sub)
        if op == 'mul':
            return per(p_mul)
        if op == 'mad':
            return per(lambda a, b, c: p_add(p_mul(a, b), c))
        if op in ('dp3', 'dp4'):
            n = int(op[2])
            v = p_add(*[p_mul(s[0][i], s[1][i]) for i in range(n)])
            return [v] * 4
        if op == 'dp2add':
            v = p_add(p_mul(s[0][0], s[1][0]), p_mul(s[0][1], s[1][1]), s[2][3])
            return [v] * 4
        if op == 'lrp':
            return per(lambda t, a, b: p_add(p_mul(t, a), p_mul(p_sub(const(1), t), b)))
        if op == 'min':
            return per(lambda a, b: func('min', a, b, fold=min, commutative=True))
        if op == 'max':
            return per(lambda a, b: func('max', a, b, fold=max, commutative=True))
        if op == 'slt':
            return per(slt)
        if op == 'sge':
            return per(ge)
        if op == 'cmp':   # a >= 0 ? b : c
            return per(lambda a, b, c: p_add(p_mul(ge(a, {}), b), p_mul(slt(a, {}), c)))
        if op == 'cnd':   # ps_1_x: a > 0.5 ? b : c
            return per(lambda a, b, c: func('cnd', a, b, c, fold=lambda x, y, z: y if x > 0.5 else z))
        if op == 'rcp':
            return scalar(lambda a: func('rcp', a, fold=lambda x: 1.0 / x))
        if op == 'rsq':
            return scalar(lambda a: func('rsq', a, fold=lambda x: 1.0 / math.sqrt(abs(x))))
        if op in ('exp', 'expp', 'log', 'logp'):
            return scalar(lambda a: func(op, a))
        if op == 'pow':
            return scalar(lambda a, b: func('pow', a, b))
        if op == 'frc':
            return per(lambda a: func('frc', a, fold=lambda x: x - math.floor(x)))
        if op == 'abs':
            return per(lambda a: func('abs', a, fold=abs))
        if op == 'nrm':
            return [func('nrm%s' % COMPS[i], *s[0][:3]) for i in range(3)] + [func('nrmw', *s[0][:3])]
        if op == 'crs':
            a, b = s
            return [p_sub(p_mul(a[1], b[2]), p_mul(a[2], b[1])), p_sub(p_mul(a[2], b[0]), p_mul(a[0], b[2])),
                    p_sub(p_mul(a[0], b[1]), p_mul(a[1], b[0])), atom('undef(crs.w)')]
        if op == 'lit':   # the z component of the source is not used
            return [const(1), func('max', s[0][0], {}, fold=max, commutative=True),
                    func('litz', s[0][0], s[0][1], s[0][3]), const(1)]
        if op in ('dst', 'sincos'):
            return [func('%s%s' % (op, COMPS[i]), *[x for src in s for x in src]) for i in range(4)]
        if op in ('texld', 'texldp', 'texldb'):
            coords = self.source(args[1])
            sampler = args[2].strip()
            kind = self.samplers.get(sampler, '2d')
            n = 2 if kind == '2d' else 3
            if op != 'texld':
                n = 4
            return [func('%s_%s(%s)%s' % (op, kind, sampler, COMPS[i]), *coords[:n]) for i in range(4)]
        raise Unsupported(op)

    def outputs(self):
        out = {}
        for key, v in self.regs.items():
            reg = key.split('.')[0]
            if reg.startswith('o') or (self.ps1 and reg == 'r0'):
                out['oC0' + key[2:] if self.ps1 and reg == 'r0' else key] = canon(v)   # comparable with ps_2_0
        for i, k in enumerate(self.kills):
            out['texkill#%d' % i] = k
        return out


def outputs(lines):
    """{output component: canonical polynomial} or raises Unsupported."""
    return Machine(lines).run()


def compare(lines_a, lines_b):
    """(True, notes) when both programs compute the same outputs; (False, differences); (None, [reason]) when the
    programs use something this checker does not model (flow control, ...). Components of an output register that A
    (the original) leaves unwritten while it writes others of the same register are allowed, with a note: HLSL has to
    write a whole output."""
    try:
        a, b = outputs(lines_a), outputs(lines_b)
    except Unsupported as e:
        return None, ['not checked symbolically: %s' % e]
    diffs, unwritten = [], {}
    partly = {k.split('.')[0] for k in a}
    for key in sorted(set(a) | set(b), key=lambda k: (k.split('.')[0], k)):
        if key not in a and key.split('.')[0] in partly:
            unwritten.setdefault(key.split('.')[0], []).append(key.split('.')[1])
        elif a.get(key) != b.get(key):
            diffs.append('%s: original %s, reconstructed %s' % (key, a.get(key, '(not written)'),
                                                                b.get(key, '(not written)')))
    if diffs:
        return False, diffs
    return True, ['%s.%s not written by the original' % (r, ''.join(c)) for r, c in sorted(unwritten.items())]
