r"""Extracts every shader of FIFA 07 (Direct3D 8) from eaglrm.o.

Writes, next to tools\:
  bin\<Shader>\<label>.<vs|ps>.bin   raw bytecode of every program
  bin\manifest.json                  effects, vertex declarations, states and per-program metadata
  shaders_full\<Shader>.sh           complete contents of the effect: every technique, implementation and pass with
                                     its states and the disassembly of its programs

Usage: python -I extract.py path\to\eaglrm.o

File format (ELF relocatable; symbol <Shader>__EAGLMicroCode; checked against ETTObject, ETTTechnique, ETTPass and
ETTStateAssignment in GfxCore.dll and fifa07.exe; all fields are UINT32):
  number of technique indices the engine can select, 0 (= effect), number of declaration tokens, tokens (D3DVSD_*)
  number of technique entries, then for each entry:
    1 (= technique), technique index, number of samplers, number of primitive states, that many state assignments
    number of passes, then for each pass:
      2 (= pass), number of samplers, number of primitive states, 548, (samplers + primitive states + 3) assignments
  State assignment: type, data
    3 sampler: texture stage, sampler           4 TextureStageState: 548 bytes (see TSS_ARRAYS)
    5 GeoPrimState: byte offset, value          6 vertex shader: size in DWORDs, code
    7 pixel shader: size in DWORDs, code (size 0 = none: texture stages only)
    8 fixed-function vertex processing: 1, FVF code (Direct3D 8's SetVertexShader takes a shader handle or an FVF)
Several entries can have the same technique index: they are implementations of one technique, best first. When the
effect is loaded, every entry is checked against the device caps and with ValidateDevice, and for each index the
first valid entry is kept (when none is, the next valid entry of a higher index). The model's "ComputationIndex"
variable selects the index at run time.
"""
import hashlib
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fm13shaders as fm  # noqa: E402

FULL_DIR = os.path.join(fm.ROOT_DIR, 'shaders_full')
SUFFIX = '__EAGLMicroCode'

# Our names for the technique indices. fifa07.exe selects 1 while SGR::Fog is on, else 0; 2 for a special object
# type; 3 for the game face highlight (SGR::GameFace::HighlightAlpha).
TECHNIQUE_NAMES = ['default', 'fog', 'simple', 'highlight']

GEO_PRIM_STATE = ['PrimitiveType', 'Shading', 'CullEnable', 'CullDirection', 'DepthTestMethod', 'AlphaBlendMode',
                  'AlphaTestEnable', 'AlphaCompareValue', 'AlphaTestMethod', 'TextureEnable', 'TransparencyMethod',
                  'FillMode', 'BlendOperation', 'SrcBlend', 'DstBlend', 'NumPatchSegments', 'ZWritesEnable']
D3DBLEND = ['', 'ZERO', 'ONE', 'SRCCOLOR', 'INVSRCCOLOR', 'SRCALPHA', 'INVSRCALPHA', 'DESTALPHA', 'INVDESTALPHA',
            'DESTCOLOR', 'INVDESTCOLOR', 'SRCALPHASAT']
TSS_ARRAYS = ['COLOROP', 'COLORARG0', 'COLORARG1', 'COLORARG2', 'ALPHAOP', 'ALPHAARG0', 'ALPHAARG1', 'ALPHAARG2',
              'RESULTARG', 'BUMPENVMAT00', 'BUMPENVMAT01', 'BUMPENVMAT10', 'BUMPENVMAT11', 'TEXCOORDINDEX',
              'BUMPENVLSCALE', 'BUMPENVLOFFSET', 'TEXTURETRANSFORMFLAGS']   # 8 stages each; then the last stage used
D3DTOP = ['', 'DISABLE', 'SELECTARG1', 'SELECTARG2', 'MODULATE', 'MODULATE2X', 'MODULATE4X', 'ADD', 'ADDSIGNED',
          'ADDSIGNED2X', 'SUBTRACT', 'ADDSMOOTH', 'BLENDDIFFUSEALPHA', 'BLENDTEXTUREALPHA', 'BLENDFACTORALPHA',
          'BLENDTEXTUREALPHAPM', 'BLENDCURRENTALPHA', 'PREMODULATE', 'MODULATEALPHA_ADDCOLOR',
          'MODULATECOLOR_ADDALPHA', 'MODULATEINVALPHA_ADDCOLOR', 'MODULATEINVCOLOR_ADDALPHA', 'BUMPENVMAP',
          'BUMPENVMAPLUMINANCE', 'DOTPRODUCT3', 'MULTIPLYADD', 'LERP']
D3DTA = ['DIFFUSE', 'CURRENT', 'TEXTURE', 'TFACTOR', 'SPECULAR', 'TEMP']
VSD_TYPES = ['FLOAT1', 'FLOAT2', 'FLOAT3', 'FLOAT4', 'D3DCOLOR', 'UBYTE4', 'SHORT2', 'SHORT4']
FVF_POSITION = {0x002: 'XYZ', 0x004: 'XYZRHW', 0x006: 'XYZB1', 0x008: 'XYZB2', 0x00A: 'XYZB3', 0x00C: 'XYZB4'}


def read_effects(path):
    """[(name, DWORDs of the .data section from the effect on)]"""
    with open(path, 'rb') as f:
        d = f.read()
    if d[:4] != b'\x7fELF':
        raise ValueError('not an ELF file')
    shoff, shnum, shstrndx = struct.unpack_from('<I', d, 32)[0], *struct.unpack_from('<HH', d, 48)
    headers = [struct.unpack_from('<10I', d, shoff + 40 * i) for i in range(shnum)]
    text = lambda o: d[o:d.index(b'\0', o)].decode('latin-1')
    sections = {text(headers[shstrndx][4] + h[0]): h for h in headers}
    data, symtab, strtab = sections['.data'], sections['.symtab'], sections['.strtab']
    effects = []
    for o in range(symtab[4], symtab[4] + symtab[5], 16):
        name, value = struct.unpack_from('<II', d, o)
        name = text(strtab[4] + name)
        if name.endswith(SUFFIX):
            block = d[data[4] + value:data[4] + data[5]]
            effects.append((name[:-len(SUFFIX)], struct.unpack('<%dI' % (len(block) // 4), block[:len(block) // 4 * 4])))
    return sorted(effects, key=lambda e: e[0].lower()), hashlib.sha1(d).hexdigest()


class Reader:
    def __init__(self, words):
        self.words, self.p = words, 0

    def next(self):
        self.p += 1
        return self.words[self.p - 1]

    def take(self, n):
        self.p += n
        return self.words[self.p - n:self.p]

    def expect(self, value, what):
        v = self.next()
        if v != value:
            raise ValueError('%s: %d instead of %d at DWORD %d' % (what, v, value, self.p - 1))


def read_assignment(r):
    kind = r.next()
    if kind in (3, 5):
        return kind, r.take(2)
    if kind == 4:
        return kind, r.take(137)
    if kind in (6, 7, 8):
        return kind, r.take(r.next())
    raise ValueError('unknown state assignment %d at DWORD %d' % (kind, r.p - 1))


def read_effect(words):
    r = Reader(words)
    effect = {'selectable': r.next()}
    r.expect(0, 'effect')
    effect['declaration'] = r.take(r.next())
    effect['techniques'] = []
    counts = {}
    for _ in range(r.next()):
        r.expect(1, 'technique')
        index = r.next()
        counts[index] = counts.get(index, 0) + 1
        states = [read_assignment(r) for _ in range(r.next() + r.next())]
        passes = []
        for _ in range(r.next()):
            r.expect(2, 'pass')
            n = r.next() + r.next() + 3
            r.expect(548, 'size of the texture stage states')
            passes.append([read_assignment(r) for _ in range(n)])
        effect['techniques'].append({'index': index, 'implementation': counts[index], 'states': states,
                                     'passes': passes})
    return effect


def read_declaration(tokens):
    """[{stream, register, type, usage}]. The usages follow EA's fixed vertex layouts: position; bone index as a
    float; normal; color; texture coordinates. The full-screen effects keep position, color, texcoord in 3 streams."""
    elements, stream = [], 0
    streams = sum(1 for t in tokens if t >> 29 == 1)
    texcoords = 0
    for t in tokens:
        if t == 0xFFFFFFFF:
            break
        if t >> 29 == 1:
            stream = t & 0xF
            continue
        if t >> 29 != 2:
            raise ValueError('unknown declaration token %08X' % t)
        register, typ = t & 0x1F, VSD_TYPES[(t >> 16) & 0xF]
        if register == 0:
            usage = 'position'
        elif typ == 'FLOAT1':
            usage = 'blendindices'
        elif typ == 'D3DCOLOR':
            usage = 'color'
        elif typ == 'FLOAT3' and streams == 1:
            usage = 'normal'
        else:
            usage = 'texcoord%s' % (texcoords or '')
            texcoords += 1
        elements.append({'stream': stream, 'register': register, 'type': typ, 'usage': usage})
    return elements


def fvf_text(fvf):
    parts = [FVF_POSITION[fvf & 0xE]] + [n for b, n in ((0x10, 'NORMAL'), (0x20, 'PSIZE'), (0x40, 'DIFFUSE'),
                                                       (0x80, 'SPECULAR')) if fvf & b]
    if fvf >> 8 & 0xF:
        parts.append('TEX%d' % (fvf >> 8 & 0xF))
    return 'FVF %03X (%s)' % (fvf, ' | '.join(parts))


def arg_text(a):
    return ('1 - ' if a & 0x10 else '') + (D3DTA[a & 0xF] if (a & 0xF) < len(D3DTA) else str(a & 0xF)) + \
        ('.a' if a & 0x20 else '')


def op_text(op, arg0, arg1, arg2):
    name = D3DTOP[op] if op < len(D3DTOP) else str(op)
    if name == 'DISABLE':
        return name
    args = {'SELECTARG1': [arg1], 'SELECTARG2': [arg2], 'MULTIPLYADD': [arg0, arg1, arg2],
            'LERP': [arg0, arg1, arg2]}.get(name, [arg1, arg2])
    return '%s(%s)' % (name, ', '.join(arg_text(a) for a in args))


def stage_lines(words):
    arrays = {n: words[8 * i:8 * i + 8] for i, n in enumerate(TSS_ARRAYS)}
    out = []
    for s in range(min(words[136], 7) + 1):
        color = op_text(*(arrays[n][s] for n in ('COLOROP', 'COLORARG0', 'COLORARG1', 'COLORARG2')))
        if color == 'DISABLE':
            break
        alpha = op_text(*(arrays[n][s] for n in ('ALPHAOP', 'ALPHAARG0', 'ALPHAARG1', 'ALPHAARG2')))
        extra = ''
        if arrays['RESULTARG'][s] != 1:
            extra += ', result to %s' % arg_text(arrays['RESULTARG'][s])
        if arrays['TEXCOORDINDEX'][s] != s:
            extra += ', texcoord %X' % arrays['TEXCOORDINDEX'][s]
        if arrays['TEXTURETRANSFORMFLAGS'][s]:
            extra += ', transform %X' % arrays['TEXTURETRANSFORMFLAGS'][s]
        out.append('stage %d: color %s, alpha %s%s' % (s, color, alpha, extra))
    return out or ['no texture stages']


def state_text(kind, data):
    if kind == 3:
        return 'sampler: stage %d = texture %d' % tuple(data)
    if kind == 5:
        name = GEO_PRIM_STATE[data[0] // 4]
        value = D3DBLEND[data[1]] if name in ('SrcBlend', 'DstBlend') else str(data[1])
        return 'state: %s = %s' % (name, value)
    return None


def label(technique, number, count):
    name = TECHNIQUE_NAMES[technique['index']]
    if technique['implementation'] > 1:
        name += '_%d' % technique['implementation']
    return name + ('_pass%d' % (number + 1) if count > 1 else '')


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    path = sys.argv[1]
    effects, sha1 = read_effects(path)
    os.makedirs(FULL_DIR, exist_ok=True)
    manifest = {'binary': {'path': path, 'sha1': sha1}, 'shaders': []}
    total = 0
    d3dx = fm.D3DX(43)
    for name, words in effects:
        effect = read_effect(words)
        declaration = read_declaration(effect['declaration'])
        os.makedirs(os.path.join(fm.BIN_DIR, name), exist_ok=True)
        entry = {'name': name, 'selectable': effect['selectable'], 'vertex_declaration': declaration, 'techniques': []}
        lines = ['// %s: complete contents of the effect in %s (sha1 %s)' % (name, os.path.basename(path), sha1[:12]),
                 '// Generated by tools\\extract.py. The technique names are ours; a number after the name is the implementation',
                 '// (the engine takes the first one that the graphics card supports).', '//', '// Vertex declaration:']
        lines += ['//   v%d  stream %d  %-8s %s' % (e['register'], e['stream'], e['type'], e['usage'].upper())
                  for e in declaration] + ['']
        for technique in effect['techniques']:
            count = len(technique['passes'])
            for number, assignments in enumerate(technique['passes']):
                tag = label(technique, number, count)
                tentry = {'name': tag, 'index': technique['index'], 'implementation': technique['implementation'],
                          'pass': number + 1, 'passes': count, 'fvf': None, 'states': [], 'stages': [],
                          'vs': None, 'ps': None}
                programs = {}
                for kind, data in technique['states'] + assignments:
                    if kind == 4:
                        tentry['stages'] = stage_lines(data)
                    elif kind == 8:
                        tentry['fvf'] = data[0]
                    elif kind in (6, 7):
                        if data:
                            programs['vs' if kind == 6 else 'ps'] = struct.pack('<%dI' % len(data), *data)
                    else:
                        tentry['states'].append(state_text(kind, data))
                lines.append('#Technique "%s"' % tag)
                lines.append('// technique %d, implementation %d%s' % (
                    technique['index'], technique['implementation'],
                    ', pass %d of %d' % (number + 1, count) if count > 1 else ''))
                lines += ['// ' + s for s in tentry['states']]
                if tentry['fvf'] is not None:
                    lines.append('// vertices: fixed function, ' + fvf_text(tentry['fvf']))
                if 'ps' not in programs:
                    lines.append('// pixels: fixed function')
                    lines += ['//   ' + s for s in tentry['stages']]
                for stage in ('vs', 'ps'):
                    code = programs.get(stage)
                    if not code:
                        continue
                    end, comments, instructions = fm.walk_tokens(code, 0)
                    if end != len(code):
                        raise ValueError('%s %s %s: %d bytes after the end' % (name, tag, stage, len(code) - end))
                    total += 1
                    rel = '%s/%s.%s.bin' % (name, tag, stage)
                    with open(os.path.join(fm.BIN_DIR, rel.replace('/', os.sep)), 'wb') as f:
                        f.write(code)
                    creator = b''.join(a + b for a, b in comments).split(b'\0')[0].decode('latin-1')
                    tentry[stage] = {'file': rel, 'size': len(code), 'sha1': hashlib.sha1(code).hexdigest(),
                                     'profile': fm.profile_name(fm.u32_at(code, 0)), 'kind': 'asm', 'compiler': None,
                                     'creator': creator, 'entry': '', 'instructions': len(instructions),
                                     'engine_reachable': True, 'constants': []}
                    lines.append('#%s asm' % ('VertexShader' if stage == 'vs' else 'PixelShader'))
                    lines.append('// [blob] %s, asm (%s), %d instructions' % (tentry[stage]['profile'], creator,
                                                                             len(instructions)))
                    lines += [l.rstrip() for l in d3dx.disassemble(fm.instruction_tokens(code)).splitlines()
                              if l.strip() and not l.strip().startswith('//')]
                    lines.append('#End')
                lines += ['#End', '']
                entry['techniques'].append(tentry)
        with open(os.path.join(FULL_DIR, name + '.sh'), 'w', encoding='latin-1', newline='\r\n') as f:
            f.write('\n'.join(lines).rstrip('\n') + '\n')
        manifest['shaders'].append(entry)
    with open(fm.MANIFEST_PATH, 'w', encoding='utf-8') as f:
        json.dump(manifest, f, indent=1)
    print('%d shaders, %d programs extracted' % (len(effects), total))
    print('bin:          %s' % fm.BIN_DIR)
    print('shaders_full: %s' % FULL_DIR)


if __name__ == '__main__':
    main()
