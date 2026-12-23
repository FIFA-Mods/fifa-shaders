"""
Inspection / matching tool for the FIFA shader reconstruction.

  python tools/fxtool.py status [GAME]             verify every .fx in the repo, show progress and what is left
  python tools/fxtool.py similar  NAME             closest other effects (start from a solved one)
  python tools/fxtool.py skeleton NAME             write a new .fx: all declarations and techniques, stub functions
  python tools/fxtool.py asm      NAME [filter]    register map + instructions of every unique shader
  python tools/fxtool.py dump     NAME [-noasm]    everything: params, annotations, sampler states, passes, asm
  python tools/fxtool.py compare  NAME [-q]        compile the .fx and compare it with the original .fxo
  python tools/fxtool.py build    FILE.fx OUT.fxo  only compile

NAME is an effect with its game (fifa16_pc/ball, fifa14_pc/shaderboot/texture) or a path to a .fx / .fxo file.
The game can be left out if only one game has the effect.
try_variants() at the end of this file tests many source variants at once, see CLAUDE.md.

This file contains the commands and the FIFA 14 format (fx_2_0). The FIFA 16 format is in rsf.py.
Needs Python 3.8+ on Windows. FIFA 14: D3DCompiler_43.dll (DirectX End-User Runtimes, June 2010). FIFA 16: d3dcompiler_46.dll
(from the FIFA 16 folder, copy it to tools/).
"""
import ctypes, difflib, glob, os, re, struct, sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# ---------------------------------------------------------------- D3DCompiler
class Blob:
    def __init__(self, p):
        vt = ctypes.cast(ctypes.cast(p, ctypes.POINTER(ctypes.c_void_p))[0], ctypes.POINTER(ctypes.c_void_p))
        ptr = ctypes.WINFUNCTYPE(ctypes.c_void_p, ctypes.c_void_p)(vt[3])(p)
        size = ctypes.WINFUNCTYPE(ctypes.c_size_t, ctypes.c_void_p)(vt[4])(p)
        self.data = ctypes.string_at(ptr, size)
        ctypes.WINFUNCTYPE(ctypes.c_ulong, ctypes.c_void_p)(vt[2])(p)

_dll = None
def d3dc():
    global _dll
    if _dll is None:
        try:
            _dll = ctypes.WinDLL('D3DCompiler_43.dll')
        except OSError:
            raise SystemExit('D3DCompiler_43.dll not found: install "DirectX End-User Runtimes (June 2010)" from Microsoft.\n'
                             'Other D3DCompiler versions produce different code and cannot be used.')
    return _dll

def disasm(code):
    out = ctypes.c_void_p()
    hr = d3dc().D3DDisassemble(code, ctypes.c_size_t(len(code)), 0, None, ctypes.byref(out))
    if hr < 0:
        raise RuntimeError('D3DDisassemble failed 0x%08X' % (hr & 0xffffffff))
    return Blob(out).data.rstrip(b'\0').decode('latin1')

# flags stored in the constant tables of all FIFA 14 shaders: fxc /T fx_2_0 /Op /Gec
NO_PRESHADER = 0x100
BACKWARDS_COMPAT = 0x1000
FLAGS = NO_PRESHADER | BACKWARDS_COMPAT

def read_source(path):
    """source text with #include "file" expanded (relative to the including file)"""
    out = []
    for line in open(path, encoding='latin1'):
        m = re.match(r'\s*#include\s+"(.+)"', line)
        out.append(read_source(os.path.join(os.path.dirname(path), m.group(1))) + '\n' if m else line)
    return ''.join(out)

def compile_fx(path, flags=FLAGS, profile='fx_2_0', entry=None, defines=(), text=None):
    src = read_source(path).encode('latin1') if text is None else text.encode('latin1')
    class Macro(ctypes.Structure):
        _fields_ = [('n', ctypes.c_char_p), ('d', ctypes.c_char_p)]
    macros = (Macro * (len(defines) + 1))(*[Macro(n.encode(), d.encode()) for n, d in defines])
    code, err = ctypes.c_void_p(), ctypes.c_void_p()
    hr = d3dc().D3DCompile(src, ctypes.c_size_t(len(src)), os.path.basename(path).encode(), macros, None,
                           entry.encode() if entry else None, profile.encode(), flags, 0,
                           ctypes.byref(code), ctypes.byref(err))
    msg = Blob(err).data.rstrip(b'\0').decode('latin1') if err else ''
    if hr < 0:
        raise RuntimeError('compile failed 0x%08X\n%s' % (hr & 0xffffffff, msg))
    if msg and os.environ.get('FXWARN'):
        sys.stderr.write(msg)
    return Blob(code).data

# ---------------------------------------------------------------- fx_2_0 binary
CLASS = ['scalar', 'vector', 'matrix_rows', 'matrix_columns', 'object', 'struct']
TYPE = ['void', 'bool', 'int', 'float', 'string', 'texture', 'texture1D', 'texture2D', 'texture3D', 'textureCUBE',
        'sampler', 'sampler1D', 'sampler2D', 'sampler3D', 'samplerCUBE', 'pixelshader', 'vertexshader']
# state table, in D3DX operation order (same table as wine d3dx9 / MojoShader)
STATES = ('ZEnable FillMode ShadeMode ZWriteEnable AlphaTestEnable LastPixel SrcBlend DestBlend CullMode ZFunc AlphaRef '
  'AlphaFunc DitherEnable AlphaBlendEnable FogEnable SpecularEnable FogColor FogTableMode FogStart FogEnd FogDensity '
  'RangeFogEnable StencilEnable StencilFail StencilZFail StencilPass StencilFunc StencilRef StencilMask StencilWriteMask '
  'TextureFactor Wrap0 Wrap1 Wrap2 Wrap3 Wrap4 Wrap5 Wrap6 Wrap7 Wrap8 Wrap9 Wrap10 Wrap11 Wrap12 Wrap13 Wrap14 Wrap15 '
  'Clipping Lighting Ambient FogVertexMode ColorVertex LocalViewer NormalizeNormals DiffuseMaterialSource '
  'SpecularMaterialSource AmbientMaterialSource EmissiveMaterialSource VertexBlend ClipPlaneEnable PointSize '
  'PointSize_Min PointSize_Max PointSpriteEnable PointScaleEnable PointScale_A PointScale_B PointScale_C '
  'MultiSampleAntialias MultiSampleMask PatchEdgeStyle DebugMonitorToken IndexedVertexBlendEnable ColorWriteEnable '
  'TweenFactor BlendOp PositionDegree NormalDegree ScissorTestEnable SlopeScaleDepthBias AntiAliasedLineEnable '
  'MinTessellationLevel MaxTessellationLevel AdaptiveTess_X AdaptiveTess_Y AdaptiveTess_Z AdaptiveTess_W '
  'EnableAdaptiveTessellation TwoSidedStencilMode CCW_StencilFail CCW_StencilZFail CCW_StencilPass CCW_StencilFunc '
  'ColorWriteEnable1 ColorWriteEnable2 ColorWriteEnable3 BlendFactor SRGBWriteEnable DepthBias SeparateAlphaBlendEnable '
  'SrcBlendAlpha DestBlendAlpha BlendOpAlpha ColorOp ColorArg0 ColorArg1 ColorArg2 AlphaOp AlphaArg0 AlphaArg1 AlphaArg2 '
  'ResultArg BumpEnvMat00 BumpEnvMat01 BumpEnvMat10 BumpEnvMat11 TexCoordIndex BumpEnvLScale BumpEnvLOffset '
  'TextureTransformFlags Constant PatchSegments FVF ProjectionTransform ViewTransform WorldTransform TextureTransform '
  'MaterialDiffuse MaterialAmbient MaterialSpecular MaterialEmissive MaterialPower LightType LightDiffuse LightSpecular '
  'LightAmbient LightPosition LightDirection LightRange LightFalloff LightAttenuation0 LightAttenuation1 '
  'LightAttenuation2 LightTheta LightPhi LightEnable VertexShader PixelShader VertexShaderConstantF '
  'VertexShaderConstantB VertexShaderConstantI VertexShaderConstant VertexShaderConstant1 VertexShaderConstant2 '
  'VertexShaderConstant3 VertexShaderConstant4 PixelShaderConstantF PixelShaderConstantB PixelShaderConstantI '
  'PixelShaderConstant PixelShaderConstant1 PixelShaderConstant2 PixelShaderConstant3 PixelShaderConstant4 Texture '
  'AddressU AddressV AddressW BorderColor MagFilter MinFilter MipFilter MipMapLodBias MaxMipLevel MaxAnisotropy '
  'SRGBTexture ElementIndex DMapOffset Sampler').split()
FILTER = {0: 'None', 1: 'Point', 2: 'Linear', 3: 'Anisotropic', 6: 'PyramidalQuad', 7: 'GaussianQuad'}
ADDR = {1: 'Wrap', 2: 'Mirror', 3: 'Clamp', 4: 'Border', 5: 'MirrorOnce'}
CMP = {1: 'Never', 2: 'Less', 3: 'Equal', 4: 'LessEqual', 5: 'Greater', 6: 'NotEqual', 7: 'GreaterEqual', 8: 'Always'}
BLEND = {1: 'Zero', 2: 'One', 3: 'SrcColor', 4: 'InvSrcColor', 5: 'SrcAlpha', 6: 'InvSrcAlpha', 7: 'DestAlpha',
         8: 'InvDestAlpha', 9: 'DestColor', 10: 'InvDestColor', 11: 'SrcAlphaSat', 14: 'BlendFactor', 15: 'InvBlendFactor'}
ENUMS = {'MagFilter': FILTER, 'MinFilter': FILTER, 'MipFilter': FILTER, 'AddressU': ADDR, 'AddressV': ADDR, 'AddressW': ADDR,
         'ZFunc': CMP, 'AlphaFunc': CMP, 'StencilFunc': CMP, 'SrcBlend': BLEND, 'DestBlend': BLEND, 'SrcBlendAlpha': BLEND,
         'DestBlendAlpha': BLEND, 'CullMode': {1: 'None', 2: 'CW', 3: 'CCW'},
         'BlendOp': {1: 'Add', 2: 'Subtract', 3: 'RevSubtract', 4: 'Min', 5: 'Max'}}
ENUMS['BlendOpAlpha'] = ENUMS['BlendOp']

class Effect:
    def __init__(self, data):
        self.d = data
        tag, start = struct.unpack_from('<II', data, 0)
        assert tag == 0xFEFF0901, hex(tag)
        self.p = 8 + start
        self.objects = {}
        nparam, ntech, self.unk, nobj = self.rd(4)
        self.params = []
        for _ in range(nparam):
            t, v, flags, nann = self.rd(4)
            ann = [self.var(*self.rd(2)) for _ in range(nann)]
            self.params.append(dict(self.var(t, v), flags=flags, ann=ann, off=self.u(t, 3)[2]))
        self.techs = []
        for _ in range(ntech):
            name, nann, npass = self.rd(3)
            tech = dict(name=self.s(name), off=name, ann=[self.var(*self.rd(2)) for _ in range(nann)], passes=[])
            for _ in range(npass):
                name, nann, nst = self.rd(3)
                ps = dict(name=self.s(name), ann=[self.var(*self.rd(2)) for _ in range(nann)])
                ps['states'] = [self.state(*self.rd(4)) for _ in range(nst)]
                tech['passes'].append(ps)
            self.techs.append(tech)
        self.declarations = data[:self.p]   # everything except texture names and shader code
        nstr, nres = self.rd(2)
        for _ in range(nstr):
            i, size = self.rd(2)
            self.objects[i] = self.blob(size)
        self.res = []
        for _ in range(nres):
            tech, idx, elem, st, usage, size = self.rd(6)
            self.res.append(dict(tech=tech, idx=idx, elem=elem, state=st, usage=usage, data=self.blob(size)))
        self.trailing = data[self.p:]

    def rd(self, n):
        r = struct.unpack_from('<%dI' % n, self.d, self.p); self.p += 4 * n; return r
    def blob(self, size):
        r = self.d[self.p:self.p + size]; self.p += (size + 3) & ~3; return r
    def u(self, off, n=1):
        return struct.unpack_from('<%dI' % n, self.d, 8 + off)
    def s(self, off):
        n, = self.u(off)
        return self.d[12 + off:12 + off + n].rstrip(b'\0').decode('latin1') if n else None

    def typ(self, off):
        ty, cl, name, sem, elems = self.u(off, 5)
        r = dict(type=TYPE[ty], cls=CLASS[cl], name=self.s(name), sem=self.s(sem), elems=elems, cols=0, rows=0)
        off += 20
        if CLASS[cl] == 'vector': r['cols'], r['rows'] = self.u(off, 2); off += 8
        elif CLASS[cl] in ('scalar', 'matrix_rows', 'matrix_columns'): r['rows'], r['cols'] = self.u(off, 2); off += 8
        elif CLASS[cl] == 'struct':
            n, = self.u(off); off += 4
            r['members'] = []
            for _ in range(n):
                m, off = self.typ(off); r['members'].append(m)
        return r, off

    def var(self, toff, voff):
        t, _ = self.typ(toff)
        if t['cls'] in ('object', 'struct'):
            if t['type'].startswith('sampler'):
                n, = self.u(voff)
                t['states'] = [self.state(*self.u(voff + 4 + 16 * i, 4)) for i in range(n)]
            elif t['cls'] == 'object':
                t['obj'] = self.u(voff, max(1, t['elems']))
        else:
            n = max(1, t['elems']) * t['cols'] * t['rows']
            f = 'f' if t['type'] == 'float' else 'i'
            t['value'] = struct.unpack_from('<%d%s' % (n, f), self.d, 8 + voff)
        return t

    def state(self, op, idx, toff, voff):
        return dict(op=STATES[op] if op < len(STATES) else 'op%d' % op, idx=idx, var=self.var(toff, voff))

    # ---- text
    def tyname(self, t):
        n = t['type']
        if t['cls'] == 'vector': n += str(t['cols'])
        elif t['cls'].startswith('matrix'): n += '%dx%d' % (t['rows'], t['cols'])
        return n
    def vstr(self, t):
        if 'value' in t:
            fmt = (lambda x: '%.9g' % x) if t['type'] == 'float' else str
            v = [fmt(x) for x in t['value']]
            return v[0] if len(v) == 1 else '{ ' + ', '.join(v) + ' }'
        if 'obj' in t:
            o = [self.objects.get(i) for i in t['obj']]
            if t['type'] == 'string': return ', '.join('"%s"' % x.rstrip(b'\0').decode('latin1') if x else '""' for x in o)
            return '<object>'
        return ''
    def ststr(self, st, where=None):
        v = st['var']
        res = [r for r in self.res if where and (r['tech'], r['idx'], r['state']) == where]
        if res and res[0]['data'][3:4] not in (b'\xff',) and len(res[0]['data']) < 256 and res[0]['usage'] == 1:
            return '%s = <%s>' % (st['op'], res[0]['data'].rstrip(b'\0').decode('latin1'))
        if res: return '%s = <resource usage=%d, %d bytes>' % (st['op'], res[0]['usage'], len(res[0]['data']))
        val = self.vstr(v)
        if st['op'] in ENUMS and 'value' in v: val = ENUMS[st['op']].get(v['value'][0], val)
        i = '[%d]' % st['idx'] if st['idx'] else ''
        return '%s%s = %s' % (st['op'], i, val)
    def annstr(self, ann):
        return ' < ' + ' '.join('%s %s = %s;' % (self.tyname(a), a['name'], self.vstr(a)) for a in ann) + ' >' if ann else ''
    def dump(self, asm=True):
        o = ['// unk=%d, trailing=%d bytes' % (self.unk, len(self.trailing))]
        for pi, t in enumerate(self.params):
            l = '%s %s' % (self.tyname(t), t['name'])
            if t['elems']: l += '[%d]' % t['elems']
            if t['sem']: l += ' : ' + t['sem']
            if t['flags']: l += ' /*flags=%d*/' % t['flags']
            l += self.annstr(t['ann'])
            if 'states' in t:
                l += ' = sampler_state { ' + ' '.join(self.ststr(s, (0xffffffff, pi, si)) + ';' for si, s in enumerate(t['states'])) + ' }'
            elif 'value' in t: l += ' = ' + self.vstr(t)
            o.append(l + ';')
        for ti, t in enumerate(self.techs):
            o.append('technique %s%s' % (t['name'], self.annstr(t['ann'])))
            for pi, p in enumerate(t['passes']):
                o.append('  pass %s%s' % (p['name'], self.annstr(p['ann'])))
                for si, s in enumerate(p['states']):
                    o.append('    ' + self.ststr(s, (ti, pi, si)) + ';')
                    if asm and s['op'] in ('VertexShader', 'PixelShader'):
                        c = self.shader(ti, pi, si)
                        if c: o += ['      ' + x for x in disasm(c).splitlines()]
        return '\n'.join(o)
    def shader(self, ti, pi, si):
        for r in self.res:
            if (r['tech'], r['idx'], r['state']) == (ti, pi, si): return r['data']
        return None
    def shaders(self):
        for ti, t in enumerate(self.techs):
            for pi, p in enumerate(t['passes']):
                for si, s in enumerate(p['states']):
                    if s['op'] in ('VertexShader', 'PixelShader'):
                        yield '%s/%s/%s' % (t['name'], p['name'], s['op']), self.shader(ti, pi, si)

def body(code):
    """instruction lines only"""
    return [l.strip() for l in disasm(code).splitlines() if l.strip() and not l.strip().startswith('//')]

def registers(code):
    """c0=World*4 s0=diffuseTextureSampler ..."""
    t = disasm(code)
    if 'Registers:' not in t: return ''
    t = t[t.index('Registers:'):].split('Default values:')[0]
    return ' '.join('%s=%s%s' % (r, n, '*' + k if k != '1' else '') for n, r, k in re.findall(r'//\s+(\w+)\s+([bcis]\d+)\s+(\d+)', t))

# ---------------------------------------------------------------- repository
def repo_effects():
    """{name: (source .fx, original .fxo)}, name = path below original_files/ without extension, for example fifa16_pc/ball"""
    out = {}
    for fxo in sorted(glob.glob(os.path.join(ROOT, 'original_files', '**', '*.fxo'), recursive=True)):
        rel = os.path.relpath(fxo, os.path.join(ROOT, 'original_files'))[:-1]
        out[rel.replace(os.sep, '/')[:-3]] = (os.path.join(ROOT, rel), fxo)
    return out

def locate(name):
    """effect name or path -> (name, .fx path, .fxo path)"""
    all_ = repo_effects()
    n = name.replace('\\', '/')
    if n in all_: return (n,) + all_[n]
    full = os.path.normcase(os.path.abspath(name))
    for k, (fx, fxo) in all_.items():
        if full in (os.path.normcase(fx), os.path.normcase(fxo)): return k, fx, fxo
    if os.path.isfile(name): return os.path.basename(name), name, name
    games = [k for k in all_ if k.split('/', 1)[1] == n]
    if len(games) == 1: return (games[0],) + all_[games[0]]
    if games: raise SystemExit('"%s" exists in several games, write one of: %s' % (name, ', '.join(games)))
    near = difflib.get_close_matches(n, all_, 5, 0.5) or [k for k in all_ if n.split('/')[-1] in k][:5]
    raise SystemExit('unknown effect "%s"%s' % (name, ', did you mean: ' + ', '.join(near) if near else ''))

def fmt(path):
    """module for the format of this effect: rsf.py for FIFA 16, this file for FIFA 14 (same functions in both)"""
    if path.lower().endswith('.fx'): path = locate(path)[2]
    with open(path, 'rb') as f: magic = f.read(4)
    if magic == b'RSF\0':
        import rsf
        return rsf
    return sys.modules[__name__]

def load(path):
    return Effect(open(path, 'rb').read())

def unique_shaders(e):
    """[(bytecode, [names])] in file order"""
    out = {}
    for n, c in e.shaders(): out.setdefault(c, []).append(n)
    return list(out.items())

def show_asm(e, only=None):
    for c, names in unique_shaders(e):
        if only and not any(only.lower() in n.lower() for n in names): continue
        print('===== %s\n%s\n%s\n' % (', '.join(names), registers(c), '\n'.join(body(c))))

def one_shader(e, use): return dict(e.shaders())[use]

def variant(path, text, use): return dict(Effect(compile_fx(path, text=text)).shaders())[use]

def difference(a, b, context=1):
    """([diff lines], number of changed lines) of two shaders"""
    d = list(difflib.unified_diff(body(a), body(b), 'original', 'ours', lineterm='', n=context))
    return d, sum(x[0] in '+-' for x in d[2:])

# ---------------------------------------------------------------- compare
def compare(fx, fxo, verbose=True):
    ours_raw, orig_raw = compile_fx(fx), open(fxo, 'rb').read()
    if ours_raw == orig_raw:
        print('IDENTICAL FILE: %s == %s (%d bytes)' % (os.path.basename(fx), os.path.basename(fxo), len(orig_raw)))
        return True
    print('files differ (%d vs original %d bytes)' % (len(ours_raw), len(orig_raw)))
    a, b = Effect(orig_raw), Effect(ours_raw)
    if a.declarations == b.declarations: print('declarations: BYTE-IDENTICAL')
    else:
        ta, tb = [re.sub(r'\d+ bytes', 'code', x.dump(False)).splitlines() for x in (a, b)]
        d = list(difflib.unified_diff(ta, tb, 'original', 'ours', lineterm='', n=0))
        print('declarations: DIFFER' + ('\n' + '\n'.join(d) if d else
              ' only in textual order: a parameter is declared before/after a different technique than in the original'))
    sb = dict(b.shaders())
    for ca, names in unique_shaders(a):
        title = ', '.join(names)
        got = [sb.get(n) for n in names]
        if None in got: print(title, 'MISSING'); continue
        if all(c == ca for c in got): print(title, 'BYTE-IDENTICAL'); continue
        cb = next(c for c in got if c != ca)
        la, lb = body(ca), body(cb)
        if la == lb: print(title, 'same instructions, different constant table (compare the "asm" register maps)'); continue
        d = list(difflib.unified_diff(la, lb, 'original', 'ours', lineterm='', n=1))
        print(title, 'DIFFERS: original %d lines, ours %d lines, %d changed' % (len(la), len(lb), sum(x[0] in '+-' for x in d) - 2))
        if verbose: print('\n'.join(d))
    return False

# ---------------------------------------------------------------- status / similar
def status(game=None):
    all_ = repo_effects()
    games = sorted({n.split('/')[0] for n in all_})
    if game and game not in games: raise SystemExit('unknown game "%s", possible are: %s' % (game, ', '.join(games)))
    return all([status_of(g, {n: x for n, x in all_.items() if n.startswith(g + '/')}) for g in ([game] if game else games)])

def status_of(game, all_):
    m = fmt(next(iter(all_.values()))[1])
    short = lambda n: n.split('/', 1)[1]
    have = [n for n in all_ if os.path.isfile(all_[n][0])]
    def check(n):
        try: return m.compile_fx(all_[n][0]) == open(all_[n][1], 'rb').read()
        except RuntimeError: return False
    with ThreadPoolExecutor() as ex: ok = dict(zip(have, ex.map(check, have)))
    todo = []
    for n in all_:
        if n not in ok:
            u = m.unique_shaders(m.load(all_[n][1]))
            todo.append((sum(len(m.body(c)) for c, _ in u), len(u), short(n)))
    print('%s: byte-identical: %d of %d' % (game, sum(ok.values()), len(all_)))
    print('  ' + ' '.join(short(n) for n in have if ok[n]))
    bad = [short(n) for n in have if not ok[n]]
    if bad: print('in progress (do not match yet): %d\n  %s' % (len(bad), ' '.join(bad)))
    if todo: print('not started: %d   (unique instructions / unique shaders / name)' % len(todo))
    for size, k, n in sorted(todo): print('  %5d %2d  %s' % (size, k, n))
    return not bad

def similar(name, top=10):
    """closest effects of the same game"""
    game, short = name.split('/', 1)
    everything = repo_effects()
    all_ = {n: x for n, x in everything.items() if n.startswith(game + '/')}
    m = fmt(all_[name][1])
    ops = lambda c: [l.split()[0] for l in m.body(c) if not l.startswith(('def', 'dcl'))]
    info = lambda fxo: [(c, n[0].split('/')[-1], ops(c)) for c, n in m.unique_shaders(m.load(fxo))]
    with ThreadPoolExecutor() as ex: data = dict(zip(all_, ex.map(lambda n: info(all_[n][1]), all_)))
    me, rows, known = data[name], [], {}
    for n, other in data.items():
        if n == name: continue
        codes, total, score = {c for c, _, _ in other}, 0, 0.0
        for c, kind, o in me:
            w = len(o); total += w
            if c in codes: score += w; continue
            best = 0
            for c2, v, q in other:
                if v != kind: continue
                if (c, c2) not in known:
                    s = difflib.SequenceMatcher(None, o, q, False)
                    known[c, c2] = s.ratio() if s.real_quick_ratio() > max(best, 0.3) and s.quick_ratio() > max(best, 0.3) else 0
                best = max(best, known[c, c2])
            score += w * best
        rows.append((score / max(total, 1), sum(c in codes for c, _, _ in me), n))
    print('%s: %d unique shaders\nsimilarity  identical shaders  effect' % (name, len(me)))
    for r, k, n in sorted(rows, reverse=True)[:top]:
        print('   %5.1f%%  %2d of %-2d            %s%s' % (r * 100, k, len(me), n, '  [source available]' if os.path.isfile(all_[n][0]) else ''))
    for n, (fx, _) in everything.items():
        if n not in all_ and n.split('/', 1)[1] == short: print('same name in another game: %s%s' % (n, '  [source available]' if os.path.isfile(fx) else ''))

# ---------------------------------------------------------------- skeleton
def flt(x):
    """shortest literal that gives the same 32 bit float"""
    for p in range(1, 10):
        t = '%.*g' % (p, x)
        if struct.pack('<f', float(t)) == struct.pack('<f', x): break
    if 'e' in t and 1e-4 <= abs(x) < 1e7: t = repr(float(t))                  # 10.0 instead of 1e+01
    return t + ('f' if '.' in t or 'e' in t else '.0f')

def lit_value(t):
    v = t['value']
    f = flt if t['type'] == 'float' else (lambda x: 'true' if x else 'false') if t['type'] == 'bool' else str
    return f(v[0]) if len(v) == 1 else '{ ' + ', '.join(map(f, v)) + ' }'

BOOL_STATES = ('ZEnable', 'ZWriteEnable', 'AlphaTestEnable', 'AlphaBlendEnable', 'SeparateAlphaBlendEnable', 'StencilEnable',
               'ScissorTestEnable', 'SRGBWriteEnable', 'FogEnable')
SAMPLER_DEFAULTS = [('BorderColor', 0), ('MipMapLodBias', 0), ('MaxMipLevel', 0), ('MaxAnisotropy', 1)]

def skeleton(e, title):
    def state(s, where):
        v, op = s['var'], s['op']
        if 'value' not in v: return e.ststr(s, where) + ';'
        x = v['value'][0]
        if len(v['value']) > 1: t = 'float4(%s)' % ', '.join(map(flt, v['value']))
        elif op in ENUMS and x in ENUMS[op]: t = ENUMS[op][x]
        elif op in BOOL_STATES and x in (0, 1): t = 'true' if x else 'false'
        else: t = lit_value(v)
        return '%s = %s;' % (op, t)
    def param(i, t):
        o = ('shared ' if t['flags'] & 1 else '') + e.tyname(t) + ' ' + t['name']
        if t['elems']: o += '[%d]' % t['elems']
        if t['sem']: o += ' : ' + t['sem']
        o += e.annstr(t['ann'])
        if 'states' in t:
            st = [(s, state(s, (0xffffffff, i, k))) for k, s in enumerate(t['states'])]
            k = next((k for k, (s, _) in enumerate(st) if s['op'] == 'Texture'), 0)
            rest = [s['op'] for s, _ in st[k:]]
            expect = ['%s = %d;' % d for d in SAMPLER_DEFAULTS if d[0] not in rest]
            lines = [x for _, x in st]
            if [x.replace('0.0f', '0') for x in lines[:k]] == expect: lines = ['DEFAULT_SAMPLER_STATES'] + lines[k:]
            return o + ' = sampler_state\n{\n' + ''.join('    %s\n' % x for x in lines) + '};\n'
        if t['type'] == 'string': o += ' = ' + e.vstr(t)
        elif 'value' in t and any(t['value']): o += ' = ' + lit_value(t)
        return o + ';'
    names, stubs = {}, []
    count = {'VertexShader': 0, 'PixelShader': 0}
    for c, use in unique_shaders(e):
        kind = use[0].split('/')[-1]; pre = kind[0].lower() + 's'
        count[kind] += 1
        names[c] = pre + ('_main' if count[kind] == 1 else '_%d' % count[kind])
        stubs.append('// used by ' + ', '.join(use) + '\n' + (
            'float4 %s(float4 position : POSITION) : POSITION\n{\n    return position; // TODO\n}\n' if pre == 'vs' else
            'float4 %s() : COLOR\n{\n    return 0.0f; // TODO\n}\n') % names[c])
    items = [(t['off'], 0, i) for i, t in enumerate(e.params)] + [(t['off'], 1, i) for i, t in enumerate(e.techs)]
    out, last, stubbed = [], None, False
    for _, is_tech, i in sorted(items):
        if not is_tech:
            t = e.params[i]; x = param(i, t)
            if last and ('texture' in t['type'] or last == 'states' or last == 'tech'): out.append('')
            out.append(x.rstrip('\n')); last = 'states' if 'states' in t else 'value'
            continue
        if not stubbed: out += ['', '\n'.join(stubs)]; stubbed = True
        t = e.techs[i]
        out.append('technique %s%s\n{' % (t['name'], e.annstr(t['ann'])))
        for pi, q in enumerate(t['passes']):
            out.append('    pass %s%s\n    {' % (q['name'], e.annstr(q['ann'])))
            for si, s in enumerate(q['states']):
                c = e.shader(i, pi, si)
                if s['op'] in count and c:
                    v = struct.unpack_from('<I', c)[0]
                    out.append('        %s = compile %s_%d_%d %s();' % (s['op'], s['op'][0].lower() + 's', v >> 8 & 255, v & 255, names[c]))
                else: out.append('        ' + state(s, (i, pi, si)))
            out.append('    }')
        out.append('}'); last = 'tech'
    text = '\n'.join(out) + '\n'
    head = '// %s.fx\n// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111)\n\n' % title
    if 'DEFAULT_SAMPLER_STATES' in text:
        head += '#define DEFAULT_SAMPLER_STATES ' + ' '.join('%s = %d;' % d for d in SAMPLER_DEFAULTS) + '\n\n'
    return head + text

# ---------------------------------------------------------------- experiments
def try_variants(name, variants, shader, show=40):
    """
    Compile many versions of a .fx at once and rank them by distance to the original shader (0 = byte-identical).
      variants: {'label': [(old text, new text), ...]}   every old text must occur exactly once
      shader:   e.g. 'basic/P0/PixelShader'
    """
    _, fx, fxo = locate(name)
    m = fmt(fxo)
    src, want = read_source(fx), m.one_shader(m.load(fxo), shader)
    def run(item):
        label, edits = item
        t = src
        for a, b in edits:
            if t.count(a) != 1: return 10**6, label, ['old text found %d times: %s' % (t.count(a), a.strip()[:80])]
            t = t.replace(a, b)
        try: got = m.variant(fx, t, shader)
        except RuntimeError as x: return 10**6, label, [str(x)]
        d, n = m.difference(want, got)
        return 0 if got == want else 1 + n, label, d
    with ThreadPoolExecutor() as ex: res = sorted(ex.map(run, [('(unchanged)', [])] + list(variants.items())), key=lambda r: r[0])
    for n, label, d in res: print('%7s  %s%s' % ('error' if n == 10**6 else n, label, '  ' + d[0][:200] if n == 10**6 else ''))
    if res[0][0] and show: print('\n'.join(res[0][2][:show]))
    return res

def main(argv):
    if not argv or argv[0] not in ('status', 'similar', 'skeleton', 'asm', 'dump', 'compare', 'build'): raise SystemExit(__doc__)
    cmd, args = argv[0], [a for a in argv[1:] if a not in ('-q', '-noasm')]
    if cmd == 'status': return 0 if status(*args[:1]) else 1
    if not args: raise SystemExit(__doc__)
    if cmd == 'build':
        open(args[1], 'wb').write(fmt(args[0]).compile_fx(args[0])); return 0
    name, fx, fxo = locate(args[0])
    m = fmt(fxo)
    if cmd == 'similar': similar(name)
    elif cmd == 'dump': print(m.load(fxo).dump('-noasm' not in argv))
    elif cmd == 'asm': m.show_asm(m.load(fxo), args[1] if len(args) > 1 else None)
    elif cmd == 'skeleton':
        if os.path.exists(fx): raise SystemExit('%s already exists' % fx)
        os.makedirs(os.path.dirname(fx), exist_ok=True)
        open(fx, 'w').write(m.skeleton(m.load(fxo), name.split('/')[-1])); print('written', os.path.relpath(fx))
    elif cmd == 'compare':
        if not os.path.isfile(fx): raise SystemExit('no source yet: ' + fx)
        return 0 if m.compare(fx, args[1] if len(args) > 1 else fxo, '-q' not in argv) else 1
    return 0

if __name__ == '__main__':
    import fxtool                                                        # rsf.py uses the same module
    sys.exit(fxtool.main(sys.argv[1:]))
