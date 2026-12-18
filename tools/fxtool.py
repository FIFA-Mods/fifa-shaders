"""
fx_2_0 (.fxo) inspection / matching tool.

  python fxtool.py dump    file.fxo                 full effect dump (params, annotations, sampler states, passes, asm)
  python fxtool.py build   file.fx out.fxo          compile with D3DCompiler_43 (9.29.952.3111, same as FIFA 14)
  python fxtool.py compare file.fx original.fxo     compile and compare against the original effect

Needs 64-bit Python on Windows with D3DCompiler_43.dll (DirectX June 2010 runtime).
"""
import ctypes, difflib, os, re, struct, sys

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
        _dll = ctypes.WinDLL('D3DCompiler_43.dll')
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

def compile_fx(path, flags=FLAGS, profile='fx_2_0', entry=None, defines=()):
    src = read_source(path).encode('latin1')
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
            self.params.append(dict(self.var(t, v), flags=flags, ann=ann))
        self.techs = []
        for _ in range(ntech):
            name, nann, npass = self.rd(3)
            tech = dict(name=self.s(name), ann=[self.var(*self.rd(2)) for _ in range(nann)], passes=[])
            for _ in range(npass):
                name, nann, nst = self.rd(3)
                ps = dict(name=self.s(name), ann=[self.var(*self.rd(2)) for _ in range(nann)])
                ps['states'] = [self.state(*self.rd(4)) for _ in range(nst)]
                tech['passes'].append(ps)
            self.techs.append(tech)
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

def compare(src, orig, verbose=True, flags=FLAGS):
    ours_raw = compile_fx(src, flags)
    orig_raw = open(orig, 'rb').read()
    if ours_raw == orig_raw:
        print('IDENTICAL FILE: %s == %s (%d bytes)' % (os.path.basename(src), os.path.basename(orig), len(orig_raw)))
        return True
    print('files differ (%d vs original %d bytes)' % (len(ours_raw), len(orig_raw)))
    a, b = Effect(orig_raw), Effect(ours_raw)
    d = list(difflib.unified_diff(a.dump(False).splitlines(), b.dump(False).splitlines(), 'original', 'ours', lineterm='', n=0))
    print('effect structure:', 'MATCH' if not d else 'DIFFERS\n' + '\n'.join(d))
    sb = dict(b.shaders())
    for name, ca in a.shaders():
        cb = sb.get(name)
        if cb is None: print(name, 'MISSING'); continue
        if ca == cb: print(name, 'BYTE-IDENTICAL'); continue
        la, lb = body(ca), body(cb)
        if la == lb: print(name, 'same instructions, different constant table/comment'); continue
        d = list(difflib.unified_diff(la, lb, 'original', 'ours', lineterm='', n=1))
        print(name, 'DIFFERS: original %d lines, ours %d lines, %d changed' % (len(la), len(lb), sum(x[0] in '+-' for x in d) - 2))
        if verbose: print('\n'.join(d))
    return False

if __name__ == '__main__':
    cmd, args = sys.argv[1], sys.argv[2:]
    if cmd == 'dump': print(Effect(open(args[0], 'rb').read()).dump('-noasm' not in args))
    elif cmd == 'build': open(args[1], 'wb').write(compile_fx(args[0]))
    elif cmd == 'compare': sys.exit(0 if compare(args[0], args[1], '-q' not in args) else 1)
