"""
FIFA 16 PC effect format: an "RSF" container with Direct3D 11 shaders. Used by fxtool.py, which has the commands.

fxc cannot write this format, so the .fxo is built here:
  1. Source reads the declarations and techniques of the .fx (same notation as FIFA 14, see fifa16_pc/CLAUDE.md)
  2. d3dcompiler_46.dll compiles every "compile xs_5_0 function(...)" with default flags
  3. Effect.build() writes the container, nothing is taken from the original file

Effect(data) reads an original .fxo into the same model. Reading and building again gives the same bytes for all 236 files.
"""
import collections, ctypes, difflib, os, re, struct
import fxtool
from fxtool import Blob, flt

STAGES = ('vs', 'ps', 'gs', 'ds', 'hs', 'cs')                     # order in a pass record
STAGE_STATE = {'VertexShader': 'vs', 'PixelShader': 'ps', 'GeometryShader': 'gs', 'DomainShader': 'ds', 'HullShader': 'hs',
               'ComputeShader': 'cs'}
STATE_OF = {v: k for k, v in STAGE_STATE.items()}
# kinds of variables
STRUCT, INT, UINT, FLOAT, STRING, BLEND, CBUFFER, DEPTH, RASTER, SAMPLER, TEXTURE, BUFFER, RWTEXTURE = 0, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12, 13, 15
NUMERIC = {'int': INT, 'uint': UINT, 'float': FLOAT, 'half': FLOAT}
NUMERIC_NAME = {INT: 'int', UINT: 'uint', FLOAT: 'float'}
TEXTURES = {'Texture1D': (1, 0), 'Texture1DArray': (1, 8), 'Texture2D': (2, 0), 'Texture2DArray': (2, 8), 'TextureCube': (2, 1),
            'Texture3D': (3, 0)}
TEXTURE_NAME = {v: k for k, v in TEXTURES.items()}
BUFFERS = ('Buffer', 'StructuredBuffer', 'ByteAddressBuffer', 'RWBuffer', 'RWStructuredBuffer', 'RWByteAddressBuffer',
           'AppendStructuredBuffer', 'ConsumeStructuredBuffer')
SAMPLERS = ('SamplerState', 'SamplerComparisonState', 'sampler')
ANONYMOUS = {BLEND: '<AnonymousBlendState>', DEPTH: '<AnonymousDepthStencilState>', RASTER: '<AnonymousRasterizerState>'}
# these constant buffers always have the same register, all others are numbered by the compiler
FIXED = {'GenericCB_SHARED': 'b0', 'GenericPerDrawCallCB_SHARED': 'b1', 'GenericLightingCB_SHARED': 'b3',
         'TransformConstants': 'b0', 'ParticleConstants': 'b1'}
NONE = 0xffffffff

def fnv1(s):
    h = 0x811c9dc5
    for c in s.encode('latin1'): h = (h * 0x01000193 & NONE) ^ c
    return h

def align(n, a): return (n + a - 1) // a * a

# ---------------------------------------------------------------- D3DCompiler
# Version 46 compiles: it comes with the game, 47 gives other code for texture reads with an offset of zero.
# Version 47 only prints assembly, 46 cannot print literals with full precision.
HELP = {46: 'copy it from your FIFA 16 folder to tools/ (64 bit). Other versions produce different code and cannot be used.',
        47: 'it is part of Windows 8.1 and newer'}
_dll = {}
def d3dc(version=46):
    if version not in _dll:
        name = 'd3dcompiler_%d.dll' % version
        local = os.path.join(fxtool.ROOT, 'tools', name)
        try: _dll[version] = ctypes.WinDLL(local if os.path.isfile(local) else name)
        except OSError as x: raise SystemExit('%s not found or not usable: %s\n(%s)' % (name, HELP[version], x))
    return _dll[version]

def call(function, *args):
    """(result blob, message) of a D3DCompiler function whose last two arguments are the output blobs"""
    out, err = ctypes.c_void_p(), ctypes.c_void_p()
    hr = function(*args, ctypes.byref(out), ctypes.byref(err))
    msg = Blob(err).data.rstrip(b'\0').decode('latin1') if err else ''
    if hr < 0: raise RuntimeError('compile failed 0x%08X\n%s' % (hr & NONE, msg))
    return Blob(out).data

def preprocess(text, title):
    src = text.encode('latin1')
    t = call(d3dc().D3DPreprocess, src, ctypes.c_size_t(len(src)), title.encode(), None, None).rstrip(b'\0').decode('latin1')
    return re.sub(r'(?m)^\s*#.*$', '', t)

def compile_hlsl(text, title, entry, profile):
    src = text.encode('latin1')
    return call(d3dc().D3DCompile, src, ctypes.c_size_t(len(src)), title.encode(), None, None, entry.encode(), profile.encode(), 0, 0)

def strip(code):
    """remove reflection and statistics, like the original files"""
    out = ctypes.c_void_p()
    hr = d3dc().D3DStripShader(code, ctypes.c_size_t(len(code)), 7, ctypes.byref(out))
    if hr < 0: raise RuntimeError('D3DStripShader failed 0x%08X' % (hr & NONE))
    return Blob(out).data

def literal(m):
    """bits of a literal as int or shortest float; different bits always give different text"""
    v = int(m.group(0), 16)
    if v < 0x10000: return str(v)
    if v > 0xffff0000: return str(v - 0x100000000)
    if v == 0x80000000: return '-0.0'
    f = struct.unpack('<f', struct.pack('<I', v))[0]
    return flt(f).rstrip('f') if 1e-12 < abs(f) < 1e12 else '0x%08x' % v

def body(code):
    """declarations and instructions, literals with full precision"""
    out = ctypes.c_void_p()
    hr = d3dc(47).D3DDisassemble(code, ctypes.c_size_t(len(code)), 0x80, None, ctypes.byref(out))
    if hr < 0: raise RuntimeError('D3DDisassemble failed 0x%08X' % (hr & NONE))
    lines = Blob(out).data.rstrip(b'\0').decode('latin1').splitlines()
    lines = [l.rstrip() for l in lines if l.strip() and not l.strip().startswith('//')]
    bits = re.compile(r'\s*(and|or|xor|not|bf|ubfe|ibfe|i[a-z]+|u[a-z]+) ')          # integer instructions: sign bit instead of -0.0
    lines = [re.sub(r'\b0x[0-9a-fA-F]{8}\b', lambda m: m[0] if m[0] == '0x80000000' and bits.match(l) else literal(m), l) for l in lines]
    return [l if l.startswith('dcl') else l.replace('(float,float,float,float)', '').replace('(mixed,mixed,mixed,mixed)', '')
            for l in lines if l != 'dcl_globalFlags refactoringAllowed']

def chunks(code):
    n, = struct.unpack_from('<I', code, 28)
    return {code[o:o + 4].decode('latin1'): code[o + 8:o + 8 + struct.unpack_from('<I', code, o + 4)[0]]
            for o in struct.unpack_from('<%dI' % n, code, 32)}

def cstr(d, o): return d[o:d.index(b'\0', o)].decode('latin1')

Element = collections.namedtuple('Element', 'name index register system type mask rw')   # type: 1 int, 2 uint, 3 float
def signature(code, chunk):
    d = chunks(code)[chunk]; out = []
    for i in range(struct.unpack_from('<I', d)[0]):
        o, index, system, ty, reg, mask = struct.unpack_from('<6I', d, 8 + 24 * i)
        name = cstr(d, o)
        system = {'SV_TARGET': 17, 'SV_DEPTH': 18}.get(name.upper(), system)
        out.append(Element(name, index, reg & 0xffff, system, {1: 2, 2: 1, 3: 3}[ty], mask & 255, mask >> 8 & 255))
    return out

# resources and constant buffers of one shader
Binding = collections.namedtuple('Binding', 'name dimension kind slot')
Block = collections.namedtuple('Block', 'name size members')             # members: (name, offset, size, type)
REGISTER = {0: 'b', 2: 't', 3: 'u', 4: 's', 5: 't', 6: 'u'}
def reflection(code):
    """(bindings, blocks) from the RDEF chunk of a freshly compiled shader"""
    d = chunks(code)['RDEF']
    nblock, oblock, nbind, obind = struct.unpack_from('<4I', d)
    bindings, blocks = [], []
    for i in range(nbind):
        name, ty, _, dim, _, slot = struct.unpack_from('<6I', d, obind + 32 * i)
        kind = {0: 0, 1: 1, 2: 2, 3: 4, 4: 3, 5: 5, 7: 5}.get(ty, 6)
        bindings.append(Binding(cstr(d, name), {0: -1, 1: 0, 11: 0, 2: 1, 3: 2, 4: 3, 5: 5, 6: 4, 7: 6, 8: 7, 9: 8, 10: 9}[dim], kind, slot))
    step = 40 if d[28:32] == b'RD11' else 24
    for i in range(nblock):
        name, n, o, size, _, ty = struct.unpack_from('<6I', d, oblock + 24 * i)
        if ty > 1: continue                                              # layout of a structured buffer: not stored
        members = []
        for k in range(n):
            vn, start, vs, _, vt = struct.unpack_from('<5I', d, o + step * k)
            members.append((cstr(d, vn), start, vs, {1: 0, 2: 1, 19: 2, 3: 3}.get(struct.unpack_from('<2H', d, vt)[1], -1)))
        blocks.append(Block(cstr(d, name), size, members))
    return bindings, blocks

class Shader:
    def __init__(self, code, bindings, blocks): self.code, self.bindings, self.blocks = code, bindings, blocks
    @property
    def profile(self):
        c = chunks(self.code); v, = struct.unpack_from('<I', c.get('SHEX') or c['SHDR'])
        return '%s_%d_%d' % (('ps', 'vs', 'gs', 'hs', 'ds', 'cs')[v >> 16], v >> 4 & 15, v & 15)
    def __eq__(self, o): return isinstance(o, Shader) and (self.code, self.bindings, self.blocks) == (o.code, o.bindings, o.blocks)

# ---------------------------------------------------------------- states
COMPARE = 'Never Less Equal LessEqual Greater NotEqual GreaterEqual Always'.split()
FACTOR = 'Zero One SrcColor InvSrcColor SrcAlpha InvSrcAlpha DestAlpha InvDestAlpha DestColor InvDestColor SrcAlphaSat BlendFactor InvBlendFactor'.split()
BLENDOP = 'Add Subtract RevSubtract Min Max'.split()
ADDRESS = 'Wrap Mirror Clamp Border MirrorOnce'.split()
CULL = ['None', 'CW', 'CCW']
MINMAG = ['Point', 'Linear', 'Anisotropic']
BOOL = ['false', 'true']
F, C = float, tuple        # number, colour
# state: (possible values, default)
SAMPLER_STATES = {'MinFilter': (MINMAG, 'Linear'), 'MagFilter': (MINMAG[:2], 'Linear'), 'MipFilter': (['Point', 'Linear', 'None'], 'Linear'),
                  'AddressU': (ADDRESS, 'Clamp'), 'AddressV': (ADDRESS, 'Clamp'), 'AddressW': (ADDRESS, 'Clamp'), 'BorderColor': (C, (0,) * 4),
                  'MipMapLodBias': (F, 0), 'MaxAnisotropy': (int, 16), 'ComparisonFunc': (COMPARE, 'Never')}
PASS_STATES = {
    BLEND: {'AlphaBlendEnable': (BOOL, 'false'), 'SrcBlend': (FACTOR, 'One'), 'DestBlend': (FACTOR, 'Zero'), 'BlendOp': (BLENDOP, 'Add'),
            'SeparateAlphaBlendEnable': (BOOL, 'false'), 'SrcBlendAlpha': (FACTOR, 'One'), 'DestBlendAlpha': (FACTOR, 'Zero'),
            'BlendOpAlpha': (BLENDOP, 'Add'), 'ColorWriteEnable': (int, 15), 'AlphaToCoverageEnable': (BOOL, 'false')},
    DEPTH: {'ZEnable': (BOOL, 'true'), 'ZWriteEnable': (BOOL, 'true'), 'ZFunc': (COMPARE, 'LessEqual')},
    RASTER: {'CullMode': (CULL, 'CW'), 'FillMode': (['Wireframe', 'Solid'], 'Solid'), 'DepthBias': (F, 0), 'SlopeScaleDepthBias': (F, 0)}}
ALWAYS_WRITE = ('MinFilter', 'MagFilter', 'MipFilter', 'AddressU', 'AddressV', 'AlphaBlendEnable', 'ZEnable', 'ZWriteEnable', 'CullMode')

def pack_state(kind, given):
    """bytes of a state object; "given" holds the states that differ from the defaults"""
    table = SAMPLER_STATES if kind == SAMPLER else PASS_STATES[kind]
    s = {k: given.get(k, d) for k, (_, d) in table.items()}
    n = lambda k: table[k][0].index(s[k])                               # position in the list of possible values
    if kind == SAMPLER:
        mip = s['MipFilter'] == 'Linear'
        filt = 8 if s['MinFilter'] == 'Anisotropic' else n('MinFilter') * 4 + n('MagFilter') * 2 + mip
        return struct.pack('<4fI3f8I', *s['BorderColor'], s['MaxAnisotropy'], s['MipMapLodBias'], 0.0,
                           0.0 if s['MipFilter'] == 'None' else 3.4028234663852886e+38, filt + 9 * (s['ComparisonFunc'] != 'Never'),
                           n('AddressU'), n('AddressV'), n('AddressW'), n('ComparisonFunc'), NONE, 0, 0)
    if kind == BLEND:
        color = n('SrcBlend'), n('DestBlend'), n('BlendOp')
        alpha = (n('SrcBlendAlpha'), n('DestBlendAlpha'), n('BlendOpAlpha')) if n('SeparateAlphaBlendEnable') else color
        target = lambda mask: struct.pack('<8I', *color, *alpha, mask, n('AlphaBlendEnable'))
        return bytes(16) + target(s['ColorWriteEnable']) + 7 * target(15) + struct.pack('<4I', 7, 0, NONE, n('AlphaToCoverageEnable'))
    if kind == DEPTH:
        face = struct.pack('<7I', 0, 0, 0, 7, 0, NONE, NONE)            # stencil: not used in FIFA 16
        return face + face + struct.pack('<I4B', n('ZFunc'), n('ZEnable'), n('ZWriteEnable'), 0, 0)
    return struct.pack('<2I3f8B', n('FillMode'), 2 if n('CullMode') else 0, s['DepthBias'], 0, s['SlopeScaleDepthBias'],
                       1, 0, 0, 0, s['CullMode'] == 'CW', 0, 0, 0)

def unpack_state(kind, d):
    """states of an original object, without most of the default ones"""
    if kind == SAMPLER:
        v = struct.unpack('<4fI3f8I', d); filt = v[8] % 9
        s = {'MinFilter': 'Anisotropic' if filt == 8 else MINMAG[filt >> 2], 'MagFilter': MINMAG[1 if filt == 8 else filt >> 1 & 1],
             'MipFilter': 'Linear' if filt == 8 or filt & 1 else 'None' if v[7] == 0 else 'Point', 'AddressU': ADDRESS[v[9]],
             'AddressV': ADDRESS[v[10]], 'AddressW': ADDRESS[v[11]], 'BorderColor': v[:4], 'MipMapLodBias': v[5], 'MaxAnisotropy': v[4],
             'ComparisonFunc': COMPARE[v[12]]}
    elif kind == BLEND:
        v = struct.unpack_from('<8I', d, 16); same = v[:3] == v[3:6]
        s = {'AlphaBlendEnable': BOOL[v[7]], 'SrcBlend': FACTOR[v[0]], 'DestBlend': FACTOR[v[1]], 'BlendOp': BLENDOP[v[2]]}
        if not same: s.update(SeparateAlphaBlendEnable='true', SrcBlendAlpha=FACTOR[v[3]], DestBlendAlpha=FACTOR[v[4]], BlendOpAlpha=BLENDOP[v[5]])
        s.update(ColorWriteEnable=v[6], AlphaToCoverageEnable=BOOL[d[284]])
    elif kind == DEPTH: s = {'ZEnable': BOOL[d[60]], 'ZWriteEnable': BOOL[d[61]], 'ZFunc': COMPARE[d[56]]}
    else:
        v = struct.unpack_from('<2I3f', d)
        s = {'CullMode': 'None' if not v[1] else 'CW' if d[24] else 'CCW', 'FillMode': ['Wireframe', 'Solid'][v[0]], 'DepthBias': v[2],
             'SlopeScaleDepthBias': v[4]}
    table = SAMPLER_STATES if kind == SAMPLER else PASS_STATES[kind]
    show = ALWAYS_WRITE + (('SrcBlend', 'DestBlend') if s.get('AlphaBlendEnable') == 'true' else ())
    s = {k: x for k, x in s.items() if k in show or x != table[k][1]}
    if pack_state(kind, s) != d: raise ValueError('state object that the notation cannot describe: %s' % s)
    return s

def state_text(table, name, x):
    kind = table[name][0]
    if kind is C: x = 'float4(%s)' % ', '.join(map(flt, x))
    elif kind is F: x = flt(x)
    return '%s = %s;' % (name, x)

# ---------------------------------------------------------------- model and container
class Var:
    """
    One entry of the variable table. parent: index of the constant buffer, offset: position in it.
    init: bytes of the default value or None. states: for samplers and state objects.
    """
    def __init__(self, name, kind, category=3, x=0, y=0, size=0, count=1, sem=None, ann=(), init=None, states=None, hlsl=None):
        self.name, self.kind, self.category, self.x, self.y, self.size, self.count = name, kind, category, x, y, size, count
        self.sem, self.ann, self.init, self.states, self.hlsl = sem, list(ann), init, states, hlsl
        self.parent, self.ordinal, self.offset, self.members = -1, 0, NONE, 0

class Effect:
    """
    vars:    [Var] in file order, "$Globals" last
    techs:   [dict(name, ann, passes=[dict(name, ann, stages={'vs': shader index}, states={BLEND: variable index})])]
    shaders: [Shader]
    """
    def __init__(self, data=None):
        self.vars, self.techs, self.shaders, self.data = [], [], [], data
        if data is not None: self.read(data)

    def read(self, d):
        rd = lambda f, p: struct.unpack_from('<' + f, d, p)
        if d[:4] != b'RSF\0': raise ValueError('not a FIFA 16 effect')
        base = 16 + rd('i', 28)[0]
        size, _, count = rd('3I', base + 8)
        offs = [base + x for x in rd('%dI' % count, base + 20)] + [base + size]
        pool = base + size + rd('I', offs[0] + 4)[0]
        def name(p):
            o, = rd('I', p)
            return None if o == NONE else cstr(d, base + o)
        m = offs[2]
        nvar, ntech, _, _, npass, ntype, nann, _ = rd('IHHI4H', m)
        types = [rd('IIHBB', m + 20 + 16 * i) for i in range(ntype)]
        p = m + 20 + 16 * ntype
        for i in range(nvar):
            off, size, count, _, init, parent, ordinal, ty, _ = rd('IIHHihhhH', p + 56 * i)
            cat, kind, members, x, y = types[ty]
            v = Var(name(p + 56 * i + 24), kind, cat, x, y, size, count, name(p + 56 * i + 40))
            v.offset, v.parent, v.ordinal, v.members = off, parent, ordinal, members
            if init >= 0:
                q = pool + init
                v.init = d[q:d.index(b'\0', q) + 1] if kind == STRING else d[q:q + size * count]
                if kind in (SAMPLER, BLEND, DEPTH, RASTER): v.states = unpack_state(kind, v.init)
            self.vars.append(v)
        p += 56 * nvar
        for i in range(ntech): self.techs.append(dict(name=name(p + 24 * i + 8), ann=[], passes=[]))
        p += 24 * ntech; passes = []
        for i in range(npass):
            q = p + 240 * i
            ids = rd('9h', q + 28)
            passes.append(dict(name=name(q + 8), ann=[], stages={s: k for s, k in zip(STAGES, ids) if k >= 0},
                               states={k: j for k, j in zip((BLEND, DEPTH, RASTER), ids[6:]) if j >= 0}))
            self.techs[rd('h', q + 24)[0]]['passes'].append(passes[-1])
        p += 240 * npass
        for i in range(nann):
            owner, index, _ = rd('IHH', p + 40 * i)
            a = self.vars[index].ann if owner == 2 else (self.techs, passes)[owner][index]['ann']
            a.append((name(p + 40 * i + 8), name(p + 40 * i + 24)))
        for h in offs[3:-1]:
            n, = rd('I', h + 20); q = h + 28 + n
            nm, nblock, nbind = rd('IHH', q); q += 24
            bindings = []
            for i in range(nbind):
                dim, kind, slot = rd('iIH', q); bindings.append(Binding(name(q + 16), dim, kind, slot)); q += 32
            blocks = []
            for i in range(nblock): blocks.append(Block(name(q + 8), rd('I', q + 4)[0], [])); q += 24
            for i in range(nm):
                off, size, k, ty = rd('IIIi', q); blocks[k].members.append((name(q + 16), off, size, ty)); q += 32
            self.shaders.append(Shader(d[h + 28:h + 28 + n], bindings, blocks))

    def types(self):
        """
        (type records, type index of every variable). Types are shared by shape, constant buffers only by their number of members.
        "$Globals", structures and their fields always get a new type.
        """
        out, known, index, inside = [], {}, [], 0
        for v in self.vars:
            k = (v.category, v.kind, v.members, v.x, v.y)
            if v.category == 4: inside = v.members + 1
            own = v.name == '$Globals' or inside > 0
            inside -= 1
            if own or k not in known:
                if not own: known[k] = len(out)
                index.append(len(out)); out.append(k)
            else: index.append(known[k])
        return out, index

    def finish(self):
        """append "$Globals" with all constants outside of a cbuffer"""
        loose = [v for v in self.vars if v.parent == 'globals']
        if loose:
            g = Var('$Globals', CBUFFER); self.vars.append(g); pack_members(g, len(self.vars) - 1, loose)

    def build(self):
        V, T, P = self.vars, self.techs, struct.pack
        passes = [(i, k, p) for i, t in enumerate(T) for k, p in enumerate(t['passes'])]
        types, index = self.types()
        ann = [(0, i, k, a) for i, t in enumerate(T) for k, a in enumerate(t['ann'])]
        ann += [(1, i, k, a) for i, (_, _, p) in enumerate(passes) for k, a in enumerate(p['ann'])]
        ann += [(2, i, k, a) for i, v in enumerate(V) for k, a in enumerate(v.ann)]
        sig = [(signature(s.code, 'ISGN'), signature(s.code, 'OSGN')) for s in self.shaders]
        names = {v.name for v in V} | {v.sem for v in V} | {t['name'] for t in T} | {p['name'] for _, _, p in passes} | {x for a in ann for x in a[3]}
        for s, (i, o) in zip(self.shaders, sig):
            names |= {b.name for b in s.bindings + s.blocks} | {m[0] for b in s.blocks for m in b.members} | {x.name for x in i + o}
        names = sorted(names - {None}, key=fnv1)
        # name table
        count = 3 + len(self.shaders); aux = 20 + 4 * count; table = aux + 32
        where, text = {}, b''
        for n in names: where[n] = table + 8 + 8 * len(names) + len(text); text += n.encode('latin1') + b'\0'
        table_data = P('<2I', 8 + 8 * len(names) + len(text), len(names))
        table_data += b''.join(P('<2I', fnv1(n), where[n] - table - 8 - 8 * len(names)) for n in names) + text
        table_data += b'\xdd' * (-len(table_data) % 4)
        ref = lambda n: P('<4I', NONE, NONE, 0, 0xdddddddd) if n is None else P('<4I', where[n], 0, fnv1(n), 0xdddddddd)
        # default values
        pool, start = b'', []
        for v in V:
            if v.init is None: start.append(-1); continue
            a = 1 if v.kind == STRING else 4 if v.category == 0 or v.kind in (DEPTH, RASTER) else 16
            pool += bytes(align(len(pool), a) - len(pool)); start.append(len(pool)); pool += v.init
        # effect tables
        m = P('<IHHI4H', len(V), len(T), 0, 2, len(passes), len(types), len(ann), len(self.shaders))
        for k in types: m += P('<IIHBBhh', *k, -1, 0)
        for v, ty, init in zip(V, index, start):
            m += P('<IIHHihhhH', v.offset, v.size, v.count, len(v.ann), init, v.parent, v.ordinal, ty, 0) + ref(v.name) + ref(v.sem)
        for t in T: m += P('<HHI', len(t['ann']), len(t['passes']), 0xdddddddd) + ref(t['name'])
        samplers = {v.name: i for i, v in enumerate(V) if v.kind == SAMPLER}
        for i, k, p in passes:
            ids = [p['stages'].get(s, -1) for s in STAGES] + [p['states'].get(s, -1) for s in (BLEND, DEPTH, RASTER)]
            for s in STAGES:
                slots = [-1] * 16
                for b in self.shaders[p['stages'][s]].bindings if s in p['stages'] else ():
                    if b.kind == 4: slots[b.slot] = samplers[b.name]
                ids += slots
            m += P('<HHI', len(p['ann']), 0, 0xdddddddd) + ref(p['name']) + P('<107h', i, k, *ids) + b'\xdd\xdd'
        for owner, i, k, (key, value) in ann: m += P('<IHH', owner, i, k) + ref(key) + ref(value)
        # shaders
        offs, code, flags = [aux, table, table + len(table_data)], b'', 0x100 if any(v.name == 'MatrixOrder' and v.init == b'gl\0' for v in V) else 0
        pos = offs[2] + len(m)
        for s, (i, o) in zip(self.shaders, sig):
            members = [(k, x) for k, b in enumerate(s.blocks) for x in b.members]
            r = P('<IHHBBH4HI', len(members), len(s.blocks), len(s.bindings), len(i), len(o), 0, 0, 0, 0, flags, 0)
            for b in s.bindings: r += P('<iIHHI', b.dimension, b.kind, b.slot, 1, 0xdddddddd) + ref(b.name)
            for b in s.blocks: r += P('<II', 0, b.size) + ref(b.name)
            for k, (n, off, size, ty) in members: r += P('<IIIi', off, size, k, ty) + ref(n)
            for x in i + o:
                r += x.name.encode('latin1').ljust(32, b'\0') + P('<HHIIBBH', x.index, x.register, x.system, x.type, x.mask, x.rw, 0) + ref(x.name)
            offs.append(pos)
            code += P('<IHH5I', 0x1b43ead3, 8, 0, 28 + len(s.code) + len(r), 0, 0, len(s.code), 0) + s.code + r
            pos = offs[2] + len(m) + len(code)
        arc = P('<5I', 0xb8ef44fe, 1, pos, 4, count) + P('<%dI' % count, *offs) + P('<8I', 2, 0, 8, 1, len(pool), 8, 1, 0xdddddddd)
        arc += table_data + m + code + pool
        span = align(32 + len(arc), 16) - 16
        out = b'RSF\0' + P('<3I', 0, 1, 0) + P('<IhHii', 0x3b0b188b, 10, 0, span, 16) + arc
        return out + bytes(16 + span - len(out)) + P('<4I', NONE, 0xffff, NONE, NONE)

    def uses(self):
        """[names] of every shader, for example basic_pbr/P0/PixelShader"""
        out = [[] for _ in self.shaders]
        for t in self.techs:
            for p in t['passes']:
                for s in STAGES:
                    if s in p['stages']: out[p['stages'][s]].append('%s/%s/%s' % (t['name'], p['name'], STATE_OF[s]))
        return out

    def dump(self, asm=True):
        o = declarations(self)
        for i, n in enumerate(self.uses()):
            o.append('// shader %d, %s, %d bytes: %s' % (i, self.shaders[i].profile, len(self.shaders[i].code), ', '.join(n)))
            if asm: o += listing(self.shaders[i]) + ['']
        return '\n'.join(o)

def pack_members(block, index, members):
    """offsets of constants, HLSL packing rules"""
    pos = 0
    for k, v in enumerate(members):
        if v.count > 1 or v.category in (2, 4) or pos % 16 + v.size > 16: pos = align(pos, 16)
        v.parent, v.ordinal, v.offset = index, k, pos
        pos += v.size if v.count == 1 else align(v.size, 16) * (v.count - 1) + v.size
    block.size, block.members = pos, len(members)

def split_list(tokens):
    """[[tokens of one item]] of a comma separated list"""
    out, depth = [[]], 0
    for x in tokens:
        depth += (x in ('(', '[', '{', '<')) - (x in (')', ']', '}', '>'))
        if x == ',' and not depth: out.append([])
        else: out[-1].append(x)
    return out if out != [[]] else []

# ---------------------------------------------------------------- reading a .fx
class Source:
    """declarations, techniques and functions of a .fx; shaders are compiled by effect() or shader()"""
    TOKEN = re.compile(r'"[^"]*"|[A-Za-z_]\w*|0[xX][0-9a-fA-F]+[uU]?|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?[fFhHuUlL]?|[^\s\w]')
    MODIFIERS = ('static', 'const', 'uniform', 'extern', 'shared', 'groupshared', 'volatile', 'precise', 'row_major', 'column_major', 'inline')

    def __init__(self, path, text=None):
        self.title = os.path.basename(path)
        self.text = fxtool.read_source(path) if text is None else text
        self.t, self.i = self.TOKEN.findall(preprocess(self.text, self.title)), 0
        self.e, self.functions, self.structs, self.compiles, self.attributes = Effect(), {}, {}, [], []
        while self.i < len(self.t): self.item()
        self.e.finish()

    def fail(self, msg): raise RuntimeError('%s: %s, near: %s' % (self.title, msg, ' '.join(self.t[max(self.i - 8, 0):self.i + 6])))
    def peek(self, *what): return self.i < len(self.t) and self.t[self.i] in what
    def next(self, *want):
        if self.i >= len(self.t): self.fail('unexpected end of file')
        x = self.t[self.i]
        if want and x not in want: self.fail('expected %s but found %s' % (' or '.join(want), x))
        self.i += 1; return x
    def group(self):
        """tokens inside the bracket that opens here"""
        close = {'(': ')', '{': '}', '[': ']', '<': '>'}; a = self.next(); b = close[a]; depth, start = 1, self.i
        while depth:
            x = self.next(); depth += (x == a) - (x == b)
        return self.t[start:self.i - 1]
    def until(self, *end):
        """tokens up to one of these at the outer level, which is not consumed"""
        start = self.i
        while not self.peek(*end):
            if self.peek('(', '{', '['): self.group()
            else: self.next()
        return self.t[start:self.i]

    def item(self):
        if self.peek(';'): self.next(); return
        if self.peek('['): self.attributes.append(self.group()); return
        if self.peek('technique', 'technique11'): self.technique(); return
        if self.peek('cbuffer'): self.cbuffer(); return
        if self.peek('typedef'): self.until(';'); return
        if self.peek('struct') and self.t[self.i + 2] == '{':
            self.next(); name = self.next(); self.structs[name] = self.group(); self.next(';'); return
        mods = set()
        while self.peek(*self.MODIFIERS): mods.add(self.next())
        kind = self.next()
        arg = self.group() if self.peek('<') else None
        name = self.next()
        if self.peek('('):
            params = self.group(); after = self.until('{', ';')
            if self.peek('{'): self.group()
            self.functions[name] = (kind, params, after, self.attributes); self.attributes = []
            return
        if mods & {'static', 'groupshared'}: self.until(';'); return
        while True:
            v = self.variable(kind, name)
            if v: self.add(v)
            if self.next(',', ';') == ';': break
            name = self.next()

    def add(self, v):
        if v.kind in (INT, UINT, FLOAT): v.parent = 'globals'
        if v.kind == STRING: v.offset = 0
        self.e.vars.append(v)

    def annotations(self):
        out = []
        if self.peek('<'):
            t = self.group()
            while t:
                if len(t) < 5 or t[0] != 'string' or t[2] != '=' or t[4] != ';': self.fail('annotations must look like < string NAME = "value"; >')
                out.append((t[1], t[3].strip('"'))); t = t[5:]
        return out

    def variable(self, kind, name):
        """rest of a declaration behind the name; None for resources that the effect table does not list"""
        count, sem, init = 1, None, None
        if self.peek('['):
            n = self.numbers(self.group()); count = n[0]
            while self.peek('['): count *= self.numbers(self.group())[0]     # the container stores a[6][3] like a[18]
        while self.peek(':'):
            self.next(); x = self.next()
            if x == 'register': self.group()
            elif x == 'packoffset': self.fail('packoffset is not supported')
            else: sem = x
        ann = self.annotations()
        if self.peek('='): self.next(); init = self.until(',', ';') if not self.peek('sampler_state') else self.states(SAMPLER_STATES)
        args = dict(sem=sem, ann=ann, count=count, hlsl=kind)
        m = re.match(r'(float|half|int|uint)([1-4])?(?:x([1-4]))?$', kind)
        if m:
            k, a, b = NUMERIC[m[1]], int(m[2] or 1), int(m[3] or 0)
            v = Var(name, k, 2, a, b, 16 * b - 16 + 4 * a, **args) if b else Var(name, k, 1 if m[2] else 0, 1, a, 4 * a, **args)
            if init is not None:
                n = max(a, 1) * max(b, 1) * count; x = self.numbers(init)
                if len(x) == 1: x *= n
                if len(x) != n: self.fail('%s needs %d values, found %d' % (name, n, len(x)))
                v.init = struct.pack('<%d%s' % (n, {INT: 'i', UINT: 'I', FLOAT: 'f'}[k]), *(x if k == FLOAT else map(int, x)))
            return v
        if kind == 'string': return Var(name, STRING, 3, 1, 1, init=(init[0].strip('"') if init else '').encode('latin1') + b'\0', **args)
        if kind in SAMPLERS: return Var(name, SAMPLER, size=64, states=init or {}, init=pack_state(SAMPLER, init or {}), **args)
        if kind in TEXTURES: return Var(name, TEXTURE, 3, *TEXTURES[kind], **args)
        if kind in BUFFERS: return Var(name, BUFFER, **args)
        if kind.startswith('RWTexture'): return Var(name, RWTEXTURE, **args)
        if kind in ('Texture2DMS', 'Texture2DMSArray'): return None
        if kind.startswith('bool'): self.fail('bool does not occur in FIFA 16 constant buffers, use uint')
        self.fail('unknown type ' + kind)

    def numbers(self, tokens):
        """values of an initializer: numbers, + - * /, brackets, float4(...)"""
        out = []
        for x in tokens:
            if x in ('true', 'false'): x = str(int(x == 'true'))
            elif re.match(r'(float|half|int|uint)[1-4]?$', x): x = 'v'
            elif re.match(r'0[xX]', x): x = x.rstrip('uU')
            elif re.match(r'[\d.]', x): x = re.sub(r'^0+(?=\d)', '', x.rstrip('fFhHuUlL'))
            elif x in '{}': x = {'{': 'v(', '}': ')'}[x]
            elif x not in '()+-*/,': self.fail('a default value must be a number, found ' + x)
            out.append(x)
        flat = lambda x: [z for y in x for z in flat(y)] if isinstance(x, tuple) else [x]
        try: return flat(eval(' '.join(out), {'__builtins__': {}}, {'v': lambda *a: a}))
        except (SyntaxError, TypeError): self.fail('cannot read the value ' + ' '.join(tokens))

    def states(self, table):
        """{name: value} of a sampler_state block"""
        self.next('sampler_state'); t, out = self.group(), {}
        while t:
            if len(t) < 4 or t[1] != '=' or ';' not in t: self.fail('cannot read sampler_state')
            k = t.index(';'); n, x = self.state(table, t[0], t[2:k]); out[n] = x; t = t[k + 1:]
        return out

    def state(self, table, name, value):
        n = next((k for k in table if k.lower() == name.lower()), None)
        if not n: self.fail('unknown state %s, possible are: %s' % (name, ' '.join(table)))
        kind = table[n][0]
        if kind is C: x = self.numbers(value); x = tuple(x if len(x) == 4 else x * 4)
        elif kind in (F, int): x = kind(self.numbers(value)[0])
        else:
            x = ''.join(value)
            if kind is BOOL: x = {'1': 'true', '0': 'false'}.get(x, x)
            x = next((k for k in kind if k.lower() == x.lower()), None)
            if x is None: self.fail('%s must be one of: %s' % (n, ' '.join(kind)))
        return n, x

    def cbuffer(self):
        self.next(); name = self.next()
        if self.peek(':'): self.next(); self.next('register'); self.group()
        block = Var(name, CBUFFER, ann=self.annotations()); index = len(self.e.vars); self.e.vars.append(block)
        self.next('{'); members = []
        while not self.peek('}'):
            if self.peek('struct') or self.t[self.i] in self.structs: members.append(self.structure(index)); continue
            kind = self.next()
            while True:
                v = self.variable(kind, self.next()); members.append(v); self.e.vars.append(v)
                if self.next(',', ';') == ';': break
        self.next(); pack_members(block, index, members)
        for v in members:
            if v.category == 4: v.parent, v.ordinal = -1, 0             # as in the Grass effects

    def structure(self, block):
        """
        structure inside a constant buffer, only used by the Grass effects. The original tool writes the last field
        as if it belonged to the constant buffer, so do we.
        """
        if self.next() == 'struct':
            if not self.peek('{'): self.next()
            fields = self.group()
        else: fields = self.structs[self.t[self.i - 1]]
        v = Var(self.next(), STRUCT, 4); index = len(self.e.vars); self.e.vars.append(v)
        if self.peek('['): v.count = self.numbers(self.group())[0]
        self.next(';')
        t, i = self.t, self.i
        self.t, self.i, inner = fields, 0, []
        while self.i < len(self.t):
            kind = self.next(); inner.append(self.variable(kind, self.next())); self.next(';')
        self.t, self.i = t, i
        pack_members(v, index, inner); v.size = align(v.size, 16)
        inner[-1].parent, inner[-1].ordinal = block, 0
        self.e.vars += inner
        return v

    def technique(self):
        self.next(); tech = dict(name=self.next(), ann=self.annotations(), passes=[]); self.e.techs.append(tech)
        self.next('{')
        while not self.peek('}'):
            self.next('pass'); p = dict(name=self.next(), ann=self.annotations(), stages={}, states={}); tech['passes'].append(p)
            self.next('{'); found = {BLEND: {}, DEPTH: {}, RASTER: {}}
            while not self.peek('}'):
                name = self.next(); self.next('='); value = self.until(';'); self.next()
                if name in STAGE_STATE:
                    if value[0] == 'NULL': continue
                    if value[0] != 'compile' or value[3] != '(': self.fail('expected compile PROFILE FUNCTION(...)')
                    key = (value[1], value[2], ' '.join(value[4:-1]))
                    if key not in self.compiles: self.compiles.append(key)      # one shader per different "compile"
                    p['stages'][STAGE_STATE[name]] = self.compiles.index(key)
                    continue
                kind = next((k for k in found if any(s.lower() == name.lower() for s in PASS_STATES[k])), None)
                if kind is None: self.fail('unknown state %s, possible are: %s' % (name, ' '.join(s for k in PASS_STATES.values() for s in k)))
                n, x = self.state(PASS_STATES[kind], name, value); found[kind][n] = x
            self.next()
            for k, s in found.items():
                if s:
                    b = pack_state(k, s); p['states'][k] = len(self.e.vars)
                    self.e.vars.append(Var(ANONYMOUS[k], k, size=len(b), init=b, states=s))
        self.next()
        # shaders are numbered in the order VS, PS inside a pass, whatever the order in the source is
        order = [self.compiles[p['stages'][s]] for t in self.e.techs for p in t['passes'] for s in STAGES if s in p['stages']]
        order = list(dict.fromkeys(order)); new = {self.compiles.index(k): i for i, k in enumerate(order)}
        if tech['passes']:
            for t in self.e.techs:
                for p in t['passes']: p['stages'] = {s: new[i] for s, i in p['stages'].items()}
            self.compiles = order

    def compile(self, key):
        """Shader for ('ps_5_0', 'ps_main', 'true, 2'); arguments go to the uniform parameters of the function"""
        profile, name, args = key
        if name not in self.functions: raise RuntimeError('%s: function %s does not exist' % (self.title, name))
        text, entry = self.text, name
        if args:
            ret, params, after, attributes = self.functions[name]
            give, values, keep = [], [' '.join(x) for x in split_list(args.split())], []
            for p in split_list(params):
                if 'uniform' in p:
                    if not values: raise RuntimeError('%s: too few arguments for %s' % (self.title, name))
                    give.append(values.pop(0))
                else: keep.append(' '.join(p)); give.append(re.split(r' [:\[=]', ' '.join(p))[0].split()[-1])
            if values: raise RuntimeError('%s: too many arguments for %s, only uniform parameters get one' % (self.title, name))
            entry = name + '_entry'
            text += '\n%s %s %s(%s) %s { %s%s(%s); }\n' % (' '.join('[%s]' % ' '.join(a) for a in attributes), ret, entry, ', '.join(keep),
                    ' '.join(after), '' if ret == 'void' else 'return ', name, ', '.join(give))
        code = compile_hlsl(text, self.title, entry, profile)
        return Shader(strip(code), *reflection(code))

    def effect(self):
        self.e.shaders = [self.compile(k) for k in self.compiles]
        return self.e

    def shader(self, use):
        """only one shader, for example basic_pbr/P0/PixelShader"""
        for i, names in enumerate(self.effect_uses()):
            if use in names: return self.compile(self.compiles[i])
        raise RuntimeError('%s: no shader %s' % (self.title, use))
    def effect_uses(self):
        self.e.shaders = [None] * len(self.compiles)
        return self.e.uses()

# ---------------------------------------------------------------- listings
def masked(m): return ''.join(c for i, c in enumerate('xyzw') if m >> i & 1)

def named(line, s):
    """replace registers by the names of the resources and constants"""
    slot = {(REGISTER[b.kind], b.slot): b.name for b in s.bindings}
    blocks = {b.name: b.members for b in s.blocks}
    def constant(m):
        members = blocks.get(slot.get(('b', int(m[1]))), ())
        dyn, reg, swz = m[2] or '', int(m[3]), m[4]
        parts = []
        for c in swz:
            at = reg * 16 + 'xyzw'.index(c) * 4
            hit = next((x for x in members if x[1] <= at < x[1] + align(x[2], 16 if x[2] > 16 else 4)), None)
            if not hit: return m[0]
            parts.append((hit, (at - hit[1]) // 16, (at - hit[1]) % 16 // 4))
        if len({(p[0], p[1]) for p in parts}) > 1:
            return '(%s)' % ', '.join(p[0][0] + ('.' + 'xyzw'[p[2]] if p[0][2] > 4 else '') for p in parts)
        (name, _, size, ty), row = parts[0][0], parts[0][1]
        sw = '.' + ''.join('xyzw'[p[2]] for p in parts) if size > 4 else ''
        if dyn: return '%s[register %s%d]%s' % (name, dyn, row, sw)
        if size <= 16: return name + sw
        return '%s[register %d]%s' % (name, row, sw)
    line = re.sub(r'\bcb(\d+)\[(r\d+\.\w \+ |v\d+\.\w \+ )?(\d+)\]\.([xyzw]+)', constant, line)
    return re.sub(r'(?<![\w.])([tsu])(\d+)(?=[.,]|$)', lambda m: slot.get((m[1], int(m[2])), m[0]), line)

def listing(s):
    """signatures, declarations and instructions of a shader, with names"""
    out = []
    for word, reg, chunk in (('in ', 'v', 'ISGN'), ('out', 'o', 'OSGN')):
        for x in signature(s.code, chunk):
            used = x.rw if word == 'in ' else x.mask & ~x.rw
            r = '%s%d.%s' % (reg, x.register, masked(x.mask)) if x.register < 0xffff else reg + 'Depth'
            t = {1: 'int ', 2: 'uint ', 3: ''}[x.type] + x.name + (str(x.index) if x.index or not x.name.upper().startswith('SV_') else '')
            out.append('%s %-8s %-16s%s' % (word, r, t, '' if used == x.mask else ' only .%s used' % masked(used) if used else ' not used'))
    return out + [l if l.startswith('dcl') else named(l, s) for l in body(s.code)]

def registers(s):
    return ' '.join('%s%d=%s' % (REGISTER[b.kind], b.slot, b.name) for b in s.bindings)

def show_asm(e, only=None):
    names = e.uses()
    for i, s in enumerate(e.shaders):
        if only and not any(only.lower() in n.lower() for n in names[i]): continue
        same = next((k for k in range(i) if e.shaders[k].code == s.code), None)
        print('===== %s\n%s' % (', '.join(names[i]), registers(s)))
        print('same code as %s, but a separate function in the original\n' % names[same][0] if same is not None else '\n'.join(listing(s)) + '\n')

# ---------------------------------------------------------------- declarations as text
def numbers_text(v):
    x = struct.unpack('<%d%s' % (len(v.init) // 4, {INT: 'i', UINT: 'I', FLOAT: 'f'}[v.kind]), v.init)
    x = [flt(a) if v.kind == FLOAT else str(a) for a in x]
    return x[0] if len(x) == 1 else '{ ' + ', '.join(x) + ' }'

def annotation_text(ann): return ' < ' + ' '.join('string %s = "%s";' % a for a in ann) + ' >' if ann else ''

def resource_facts(e):
    """{name: (dcl word, component type, stride, comparison sampler)} from the bytecode, only for resources that are used"""
    out = {}
    for s in e.shaders:
        by = {REGISTER[b.kind] + str(b.slot): b.name for b in s.bindings}
        for l in body(s.code):
            m = re.match(r'dcl_(\w+?)(?:\((\d+)\))?\s(?:\((\w+),.*?\) )?([tsu]\d+)(?:, (\w+))?', l)
            if m and m[4] in by: out[by[m[4]]] = (m[1], m[3], m[5] if 'structured' in m[1] else m[2], 'comparison' in l)
    return out

def multisampled(e, order):
    """multisampled textures are not in the variable table: find their places among the textures from the registers"""
    ms = list(dict.fromkeys(b.name for s in e.shaders for b in s.bindings if b.dimension == 4))
    place = {}
    for n in ms:
        for k in range(len(order) + 1):                                  # before the k-th texture
            if all(not any((b.slot > x.slot) != (order.index(b.name) >= k) for b in s.bindings if b.name in order and b.kind in (2, 5))
                   for s in e.shaders for x in s.bindings if x.name == n): place[n] = k; break
        else: raise ValueError('no place for ' + n)
    return place

def explicit(e, order):
    """{name: register} for the resources that the compiler would number differently"""
    out = {v.name: FIXED[v.name] for v in e.vars if v.kind == CBUFFER and v.name in FIXED}
    for letter in 'btsu':
        for s in e.shaders:
            used = {b.name: b.slot for b in s.bindings if REGISTER[b.kind] == letter}
            taken = {int(r[1:]) for r in out.values() if r[0] == letter}; free = (k for k in range(999) if k not in taken)
            for n in sorted((n for n in used if n not in out), key=order.index):
                if next(free) != used[n]:
                    out.update({b.name: letter + str(b.slot) for q in e.shaders for b in q.bindings if REGISTER[b.kind] == letter}); break
    return out

def declarations(e, facts=False, compiles=None):
    """
    Source text of all declarations and techniques. facts: also what only the shaders tell (registers, multisampled textures,
    component types, sizes of structures). compiles: text of every shader for the techniques.
    """
    info = resource_facts(e) if facts else {}
    textures = [v.name for v in e.vars if v.kind in (TEXTURE, BUFFER, RWTEXTURE)]
    place = multisampled(e, textures) if facts else {}
    order = ['$Globals'] + [v.name for v in e.vars if v.kind in (CBUFFER, SAMPLER)]
    for k, n in enumerate(textures + ['']): order += [m for m in place if place[m] == k] + [n]
    regs = explicit(e, order) if facts else {}
    reg = lambda n: ' : register(%s)' % regs[n] if n in regs else ''
    def numeric(v):
        t = NUMERIC_NAME[v.kind] + ('%dx%d' % (v.x, v.y) if v.category == 2 else str(v.y) if v.category == 1 else '')
        return t + ' ' + v.name + ('[%d]' % v.count if v.count > 1 else '') + (' : ' + v.sem if v.sem else '') + annotation_text(v.ann) + (
            ' = ' + numbers_text(v) if v.init is not None else '') + ';'
    out, last = [], None
    def put(group, *lines):
        nonlocal last
        if out and (group != last or group == 'block'): out.append('')
        out.extend(lines); last = group
    owner = {p['states'][k]: (t, p) for t in e.techs for p in t['passes'] for k in p['states']}
    done, seen = set(), 0
    def technique(t):
        put('block', 'technique %s%s' % (t['name'], annotation_text(t['ann'])), '{')
        for p in t['passes']:
            out.extend(['    pass %s%s' % (p['name'], annotation_text(p['ann'])), '    {'])
            for k in (BLEND, DEPTH, RASTER):
                if k in p['states']: out.extend('        ' + state_text(PASS_STATES[k], *x) for x in e.vars[p['states'][k]].states.items())
            for s in STAGES:
                if s in p['stages']:
                    i = p['stages'][s]
                    out.append('        %s = compile %s;' % (STATE_OF[s], compiles[i] if compiles else 'shader %d' % i))
            out.append('    }')
        out.append('}'); done.add(id(t))
    def ms(k):
        for n in place:
            if place[n] == k: put('texture', 'Texture2DMS<float4%s> %s%s;' % (', ' + info[n][2] if info[n][2] not in (None, '0') else '', n, reg(n)))
    globals_ = next((i for i, v in enumerate(e.vars) if v.name == '$Globals'), None)
    for i, v in enumerate(e.vars):
        if v.kind in ANONYMOUS:
            t = owner[i][0]
            if id(t) not in done:
                for q in e.techs[:e.techs.index(t) + 1]:
                    if id(q) not in done: technique(q)
        elif v.kind == CBUFFER and i != globals_:
            put('block', 'cbuffer %s%s%s' % (v.name, reg(v.name), annotation_text(v.ann)), '{')
            for x in e.vars[i + 1:]:
                if x.category == 4 and x.parent < 0:
                    inner = [y for y in e.vars[e.vars.index(x) + 1:] if y.parent >= 0][:x.members]
                    out.extend(['    struct', '    {'] + ['        ' + numeric(y) for y in inner] + ['    } %s[%d];' % (x.name, x.count)]); break
                if x.parent != i: break
                out.append('    ' + numeric(x))
            out.append('};')
        elif v.kind in NUMERIC_NAME and v.parent == globals_: put('value', numeric(v))
        elif v.kind == STRING: put('string', 'string %s = "%s";' % (v.name, v.init[:-1].decode('latin1')))
        elif v.kind == SAMPLER:
            t = 'SamplerComparisonState' if 'ComparisonFunc' in v.states else 'SamplerState'
            put('block', '%s %s%s = sampler_state' % (t, v.name, reg(v.name)), '{',
                *['    ' + state_text(SAMPLER_STATES, *x) for x in v.states.items()] + ['};'])
        elif v.kind in (TEXTURE, BUFFER, RWTEXTURE):
            ms(seen); seen += 1
            word, comp, stride, _ = info.get(v.name, ('', None, None, None)); note = ''
            typed = '<%s4>' % {'uint': 'uint', 'sint': 'int'}.get(comp, 'float') if comp not in (None, 'float') else ''
            if v.kind == TEXTURE: t = TEXTURE_NAME[v.x, v.y] + typed
            elif 'structured' in word:
                put('block', '// the original only tells the size of an element: %s bytes' % stride, 'struct %s_element' % v.name, '{',
                    '    float data[%d];' % (int(stride) // 4), '};')
                last = 'texture'; t = '%sStructuredBuffer<%s_element>' % ('RW' if word.startswith('uav') else '', v.name)
            elif 'raw' in word: t = 'RWByteAddressBuffer' if word.startswith('uav') else 'ByteAddressBuffer'
            else:
                shape = {'buffer': 'Buffer', 'texture1d': 'Texture1D', 'texture1darray': 'Texture1DArray', 'texture2d': 'Texture2D',
                         'texture2darray': 'Texture2DArray', 'texture3d': 'Texture3D'}.get(word.split('_')[-1])
                if shape is None: shape, note = 'Buffer' if v.kind == BUFFER else 'Texture2D', '    // not used, real type unknown' if facts else ''
                t = ('RW' if v.kind == RWTEXTURE or word.startswith('uav') else '') + shape + (typed or '<float4>')
            put('texture', '%s %s%s;%s' % (t, v.name, reg(v.name), note))
    ms(seen)
    for t in e.techs:
        if id(t) not in done: technique(t)
    return out

# ---------------------------------------------------------------- skeleton
def skeleton(e, title):
    """all declarations and techniques plus one stub per shader with the right inputs and outputs"""
    uses, names, count, structs, functions = e.uses(), [], collections.Counter(), {}, []
    TYPE = {1: 'int', 2: 'uint', 3: 'float'}
    def field(x, taken):
        n = x.name.lower(); n = n[3:] if n.startswith('sv_') else n
        n = {'isfrontface': 'isFrontFace', 'vertexid': 'vertexId', 'instanceid': 'instanceId', 'primitiveid': 'primitiveId',
             'blendindices': 'blendIndices', 'blendweight': 'blendWeight'}.get(n, n)
        if x.index or x.name.upper() in ('TEXCOORD', 'SV_TARGET'): n += str(x.index)
        while n in taken: n += '_'
        taken.add(n); return n
    def structure(base, sig, modes):
        key = tuple((x.name, x.index, x.type, x.mask) for x in sig)
        for (k, m), n in structs.items():
            if k == key and (n[:8] == 'VS_INPUT') == (base == 'VS_INPUT') and (not modes or not m or m == modes):
                if modes and not m: del structs[k, m]; structs[k, modes] = n
                return n
        same = sum(n.startswith(base) for n in structs.values()); structs[key, modes] = base + (str(same + 1) if same else '')
        return structs[key, modes]
    def fields(key, modes):
        taken, out = set(), []
        for name, index, ty, mask in key:
            t = 'bool' if name.upper() == 'SV_ISFRONTFACE' else TYPE[ty] + (str(bin(mask).count('1')) if mask & mask - 1 else '')
            sem = name + (str(index) if index or not name.upper().startswith('SV_') else '')
            out.append('    %s%s %s : %s;' % (dict(modes).get((name, index), ''), t, field(Element(name, index, 0, 0, ty, mask, 0), taken), sem))
        return out
    for i, s in enumerate(e.shaders):
        stage = s.profile[:2]; count[stage] += 1
        fn = stage + ('_main' if count[stage] == 1 else '_%d' % count[stage]); names.append('%s %s()' % (s.profile, fn))
        head = '// used by ' + ', '.join(uses[i])
        same = next((k for k in range(i) if e.shaders[k].code == s.code), None)
        if same is not None: head += '\n// same code as %s, but a separate function in the original' % names[same].split()[1][:-2]
        text = body(s.code); ins, outs = signature(s.code, 'ISGN'), signature(s.code, 'OSGN')
        if stage == 'cs':
            args = {}
            for l in text:
                m = re.match(r'dcl_input (vThread\w+)', l)
                if m: args[m[1]] = {'vThreadID': 'uint3 id : SV_DispatchThreadID', 'vThreadGroupID': 'uint3 groupId : SV_GroupID',
                                    'vThreadIDInGroup': 'uint3 inGroup : SV_GroupThreadID', 'vThreadIDInGroupFlattened': 'uint index : SV_GroupIndex'}[m[1]]
            threads = next(l for l in text if l.startswith('dcl_thread_group'))[17:]
            functions.append('%s\n[numthreads(%s)]\nvoid %s(%s)\n{\n    // TODO\n}\n' % (head, threads, fn, ', '.join(args.values()))); continue
        modes = []
        for l in text:
            m = re.match(r'dcl_input_ps(?:_\w+)? (.*?) ?v(\d+)\.', l)
            for x in ins if m else ():                                   # values in one register always share the mode
                if x.register == int(m[2]) and x.type == 3 and x.name.upper() != 'SV_POSITION':
                    mode = {'constant': 'nointerpolation '}.get(m[1], m[1].replace('linear', '').strip() + ' ').lstrip()
                    if mode and ((x.name, x.index), mode) not in modes: modes.append(((x.name, x.index), mode))
        arg = '%s IN' % structure('VS_INPUT' if stage == 'vs' else 'PS_INPUT', ins, ()) if stage == 'vs' and ins else ''
        if stage == 'ps' and ins: arg = structure('PS_INPUT', ins, tuple(modes)) + ' IN'
        if len(outs) == 1:
            x = outs[0]; n = bin(x.mask).count('1')
            sem = x.name + (str(x.index) if x.index or not x.name.upper().startswith('SV_') else '')
            functions.append('%s\n%s%s %s(%s) : %s\n{\n    return 0.0f; // TODO\n}\n' % (head, TYPE[x.type], n if n > 1 else '', fn, arg, sem))
        else:
            o = structure('VS_OUTPUT' if stage == 'vs' else 'PS_OUTPUT', outs, ()) if outs else 'void'
            functions.append('%s\n%s %s(%s)\n{\n%s}\n' % (head, o, fn, arg, '    %s OUT = (%s)0;\n    return OUT; // TODO\n' % (o, o) if outs else '    // TODO\n'))
    lines = declarations(e, True, names)
    first = next(k for k, l in enumerate(lines) if l.startswith('technique '))
    code = ['struct %s\n{\n%s\n};\n' % (n, '\n'.join(fields(k, m))) for (k, m), n in structs.items()] + functions
    return '// %s.fx\n// build: tools/fxtool.py build (D3DCompiler_46)\n\n' % title + '\n'.join(lines[:first]) + '\n' + '\n'.join(code) + '\n' + '\n'.join(lines[first:]) + '\n'

# ---------------------------------------------------------------- interface for fxtool.py
def load(path): return Effect(open(path, 'rb').read())

def compile_fx(path, text=None): return Source(path, text).effect().build()

def unique_shaders(e):
    out = {}
    for s, n in zip(e.shaders, e.uses()): out.setdefault(s.code, []).extend(n)
    return list(out.items())

def one_shader(e, use): return next(s for s, n in zip(e.shaders, e.uses()) if use in n)

def difference(a, b, context=1):
    """([diff lines], number of changed lines) of two shaders"""
    la, lb = listing(a), listing(b)
    if la == lb and a.code != b.code: la, lb = [registers(a)] + body(a.code), [registers(b)] + body(b.code)
    d = list(difflib.unified_diff(la, lb, 'original', 'ours', lineterm='', n=context))
    return d, sum(x[0] in '+-' for x in d[2:])

def compare(fx, fxo, verbose=True):
    orig = load(fxo); ours = Source(fx).effect(); data = ours.build()
    if data == orig.data:
        print('IDENTICAL FILE: %s == %s (%d bytes)' % (os.path.basename(fx), os.path.basename(fxo), len(data)))
        return True
    print('files differ (%d vs original %d bytes)' % (len(data), len(orig.data)))
    ta, tb = [[l for l in declarations(x) if ' = compile ' not in l] for x in (orig, ours)]
    d = list(difflib.unified_diff(ta, tb, 'original', 'ours', lineterm='', n=0))
    print('declarations: DIFFER\n' + '\n'.join(d) if d else 'declarations: IDENTICAL')
    ua, ub = orig.uses(), ours.uses(); where = {n: s for s, ns in zip(ours.shaders, ub) for n in ns}
    for s, names in zip(orig.shaders, ua):
        title = ', '.join(names); got = [where.get(n) for n in names]
        if None in got: print(title, 'MISSING'); continue
        o = next((g for g in got if g != s), None)
        if o is None: print(title, 'BYTE-IDENTICAL'); continue
        if o.code == s.code:
            print('%s same code, other resources or constant buffers' % title)
            for word, x in (('original', s), ('ours', o)): print('  %-8s %s' % (word, registers(x)))
            for a, b in zip(s.blocks, o.blocks):
                if a != b: print('  constant buffer %s differs: %s' % (a.name, [m for m in a.members if m not in b.members][:5] or 'size or order'))
            continue
        d, n = difference(s, o)
        print('%s DIFFERS: original %d lines, ours %d lines, %d changed' % (title, len(body(s.code)), len(body(o.code)), n))
        if verbose: print('\n'.join(d))
    if ua != ub and sorted(sum(ua, [])) == sorted(sum(ub, [])):
        print('The original has %d functions, ours %d. Every different "compile" gives one shader:' % (len(ua), len(ub)))
        for n in ua:
            if n not in ub: print('  one function of its own for: ' + ', '.join(n))
    return False

def variant(path, text, use): return Source(path, text).shader(use)
