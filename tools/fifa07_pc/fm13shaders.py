"""Shared helpers for the FIFA shader extraction and reconstruction tools (copy of the FIFA Manager 13 ones that
also reads FIFA 08, FIFA 09 and FIFA 10).

Reads the shader table and bytecode from the game binary, splits the per-technique blobs correctly, parses the
CTAB (constant table) and DBUG (debug info) comment blocks, parses UCP's .sh format, and wraps the D3DX9
compilers/assemblers/disassembler that are installed in System32 (D3DX9_30, D3DX9_37, D3DX9_43).
"""
import collections
import ctypes
import hashlib
import os
import re
import struct

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(TOOLS_DIR)                          # the folder with bin\ and shaders_full\
BIN_DIR = os.path.join(ROOT_DIR, 'bin')
MANIFEST_PATH = os.path.join(BIN_DIR, 'manifest.json')

DEADBEEF = 0xDEADBEEF          # separator after every pixel shader in the PS data
END_TOKEN = 0x0000FFFF
COMMENT_OPCODE = 0xFFFE
DEF_OPCODE = 0x51

# ---------------------------------------------------------------------------------------------------------------------
# PE image (FIFA08.exe is packed with UPX, with renamed sections; it is unpacked in memory)
# ---------------------------------------------------------------------------------------------------------------------


def decompress_nrv2e(src, o):
    """UPX's NRV2E (32-bit little-endian bit buffer). Returns (data, end offset in src)."""
    out = bytearray()
    bits, left, distance = 0, 0, -1

    def bit():
        nonlocal bits, left, o
        if left == 0:
            bits, left, o = u32_at(src, o), 32, o + 4
        left -= 1
        return (bits >> left) & 1

    while True:
        while bit():
            out.append(src[o])
            o += 1
        m = 1
        while True:
            m = m * 2 + bit()
            if bit():
                break
            m = (m - 1) * 2 + bit()
        if m < 3:                                  # same distance as before
            short = bit()
        else:
            m = (((m - 3) << 8) | src[o]) ^ 0xFFFFFFFF
            o += 1
            if m == 0:
                return bytes(out), o
            short = m & 1
            distance = (m >> 1) - 0x80000000       # negative
        if short:
            length = bit()
        elif bit():
            length = 2 + bit()
        else:
            length = 1
            while True:
                length = length * 2 + bit()
                if bit():
                    break
            length += 2
        length += 2 + (distance < -0x500)
        start = len(out) + distance
        for i in range(start, start + length):
            out.append(out[i])


def unpack_upx(data, base, entry_va, off):
    """Undoes UPX when the entry point is its NRV2E stub: returns (address, unpacked bytes), else None. The import
    table is not rebuilt (not needed for the shaders)."""
    o = off(entry_va)
    stub = data[o:o + 0x200]
    start = re.match(rb'\x60\xBE(.{4})\x8D\xBE(.{4})\x57', stub, re.S)     # pushad; mov esi, packed; lea edi, [esi + x]
    if not start:
        return None
    packed_va = struct.unpack('<I', start[1])[0]
    target_va = (packed_va + struct.unpack('<I', start[2])[0]) & 0xFFFFFFFF
    out, end = decompress_nrv2e(data, off(packed_va))
    if not 0 <= o - end < 16:
        raise ValueError('unknown UPX compression method')
    # the filter for relative calls: E8 <marker> and the absolute target as 24 bits, big-endian
    call_filter = re.search(rb'\xB9(.{4})\xB0\xE8\xF2\xAE\x75.\x80\x3F(.)\x75', stub, re.S)
    if call_filter:
        out, left, marker, p = bytearray(out), struct.unpack('<I', call_filter[1])[0], call_filter[2][0], 0
        while left > 0:
            q = out.find(b'\xE8', p, p + left)
            if q < 0:
                break
            left -= q + 1 - p
            p = q + 1
            if out[p] == marker:
                struct.pack_into('<I', out, p, (int.from_bytes(out[p + 1:p + 4], 'big') - p) & 0xFFFFFFFF)
                p += 4
    return target_va, bytes(out)


class PEImage:
    def __init__(self, path):
        self.path = path
        with open(path, 'rb') as f:
            self.data = f.read()
        self.file_sha1 = hashlib.sha1(self.data).hexdigest()
        d = self.data
        pe = struct.unpack_from('<I', d, 0x3C)[0]
        nsec = struct.unpack_from('<H', d, pe + 6)[0]
        optsz = struct.unpack_from('<H', d, pe + 20)[0]
        self.base = struct.unpack_from('<I', d, pe + 24 + 28)[0]
        self.sections = []
        for i in range(nsec):
            name, vsz, va, rsz, raw = struct.unpack_from('<8sIIII', d, pe + 24 + optsz + i * 40)
            self.sections.append((name.rstrip(b'\0').decode('latin-1'), vsz, va, rsz, raw))
        unpacked = unpack_upx(d, self.base, self.base + struct.unpack_from('<I', d, pe + 24 + 16)[0], self.off)
        if unpacked:
            va, self.data = unpacked
            self.sections = [('.text', len(self.data), va - self.base, len(self.data), 0)]

    def sha1(self):
        return self.file_sha1

    def off(self, va):
        rva = va - self.base
        for _, vsz, sva, rsz, raw in self.sections:
            if sva <= rva < sva + max(vsz, rsz):
                if rva - sva >= rsz:
                    raise ValueError('address %08X is in uninitialized data' % va)
                return raw + rva - sva
        raise ValueError('address %08X is not in the image' % va)

    def u32(self, va):
        return struct.unpack_from('<I', self.data, self.off(va))[0]

    def cstr(self, va):
        o = self.off(va)
        return self.data[o:self.data.index(b'\0', o)].decode('latin-1')


# ---------------------------------------------------------------------------------------------------------------------
# Shader table: decoded from the call sites of
#   Shader::Shader(name, vertexElements, techniqueNames, numTechniques, vsData, psData)
# which all look like this:
#   push psData; push vsData; push numTechniques; push techniqueNames; push vertexElements; push name;
#   mov ecx, shaderObject; call Shader::Shader
# ---------------------------------------------------------------------------------------------------------------------

CTOR_CALL = re.compile(rb'\x68(.{4})\x68(.{4})\x6A(.)\x68(.{4})\x68(.{4})\x68(.{4})\xB9.{4}\xE8(.{4})', re.S)


def read_shader_table(img):
    """Returns (address of Shader::Shader, table). The constructor is the most frequent target of such calls."""
    d = img.data
    calls = collections.defaultdict(list)
    for name, vsz, va, rsz, raw in img.sections:
        if not name.startswith('.text'):
            continue
        for m in CTOR_CALL.finditer(d, raw, raw + rsz):
            target = (img.base + va + m.end() - raw + struct.unpack('<i', m[7])[0]) & 0xFFFFFFFF
            calls[target].append(m)
    if not calls:
        raise ValueError('no Shader::Shader calls found')
    ctor = max(calls, key=lambda t: len(calls[t]))
    # every call of the constructor must have been decoded, whatever the code before it looks like
    total = 0
    for name, vsz, va, rsz, raw in img.sections:
        if name.startswith('.text'):
            o = d.find(b'\xE8', raw, raw + rsz - 4)
            while o >= 0:
                if (img.base + va + o - raw + 5 + struct.unpack_from('<i', d, o + 1)[0]) & 0xFFFFFFFF == ctor:
                    total += 1
                o = d.find(b'\xE8', o + 1, raw + rsz - 4)
    if total != len(calls[ctor]):
        raise ValueError('Shader::Shader (%08X) has %d calls, only %d decoded' % (ctor, total, len(calls[ctor])))
    table = []
    for m in calls[ctor]:
        ps_va, vs_va, techs_va, decl_va, name_va = (struct.unpack('<I', m[i])[0] for i in (1, 2, 4, 5, 6))
        table.append({
            'name': img.cstr(name_va),
            'decl_va': decl_va,
            'techniques': [img.cstr(img.u32(techs_va + 4 * i)) for i in range(m[3][0])],
            'vs_va': vs_va,
            'ps_va': ps_va,
        })
    table.sort(key=lambda s: s['name'].lower())
    return ctor, table


def split_markers(img, ctor):
    """The DWORDs Shader::Shader scans for to find the next technique's (VS, PS): `cmp dword ptr [ecx], imm32`.
    FIFA 09 and FIFA 10 use 0x0000FFFF and 0xDEADBEEF, FIFA 08 and FIFA Manager 13 use 0x0000FFFF for both."""
    o = img.off(ctor)
    markers = [struct.unpack('<I', m[1])[0] for m in re.finditer(rb'\x81\x39(.{4})', img.data[o:o + 0x100], re.S)]
    if len(markers) != 2 or any(m not in (END_TOKEN, DEADBEEF) for m in markers):
        raise ValueError('unexpected code in Shader::Shader: %s' % ['%08X' % m for m in markers])
    return markers


# ---------------------------------------------------------------------------------------------------------------------
# Vertex declarations
# ---------------------------------------------------------------------------------------------------------------------

DECL_TYPES = ['FLOAT1', 'FLOAT2', 'FLOAT3', 'FLOAT4', 'D3DCOLOR', 'UBYTE4', 'SHORT2', 'SHORT4', 'UBYTE4N', 'SHORT2N',
              'SHORT4N', 'USHORT2N', 'USHORT4N', 'UDEC3', 'DEC3N', 'FLOAT16_2', 'FLOAT16_4', 'UNUSED']
DECL_USAGES = ['POSITION', 'BLENDWEIGHT', 'BLENDINDICES', 'NORMAL', 'PSIZE', 'TEXCOORD', 'TANGENT', 'BINORMAL',
               'TESSFACTOR', 'POSITIONT', 'COLOR', 'FOG', 'DEPTH', 'SAMPLE']


def read_vertex_declaration(img, va):
    elements = []
    while True:
        stream, offset, typ, method, usage, usage_index = struct.unpack_from('<HHBBBB', img.data, img.off(va))
        if stream == 0xFF:
            return elements
        elements.append({
            'stream': stream, 'offset': offset,
            'type': DECL_TYPES[typ] if typ < len(DECL_TYPES) else str(typ),
            'method': method,
            'usage': DECL_USAGES[usage] if usage < len(DECL_USAGES) else str(usage),
            'usage_index': usage_index,
        })
        va += 8


# ---------------------------------------------------------------------------------------------------------------------
# Shader bytecode
# ---------------------------------------------------------------------------------------------------------------------


def u32_at(data, o):
    return struct.unpack_from('<I', data, o)[0]


def version_info(token):
    """('vs'|'ps', major, minor) or None when the token is not a shader version token."""
    hi = token >> 16
    if hi not in (0xFFFE, 0xFFFF):
        return None
    major, minor = (token >> 8) & 0xFF, token & 0xFF
    if major not in (1, 2, 3):
        return None
    return ('vs' if hi == 0xFFFE else 'ps', major, minor)


def profile_name(token):
    v = version_info(token)
    return '%s_%d_%d' % v if v else None


def walk_tokens(data, o):
    """Walks one shader starting at its version token (offset o in data). Returns (end_offset, comments,
    instructions): comments are (fourcc, payload bytes), instructions are (offset, token_count)."""
    ver = u32_at(data, o)
    v = version_info(ver)
    if v is None:
        raise ValueError('not a shader version token: %08X' % ver)
    major = v[1]
    o += 4
    comments, instructions = [], []
    while True:
        t = u32_at(data, o)
        if t == END_TOKEN:
            return o + 4, comments, instructions
        opcode = t & 0xFFFF
        if opcode == COMMENT_OPCODE:
            n = (t >> 16) & 0x7FFF
            payload = data[o + 4:o + 4 + 4 * n]
            comments.append((payload[:4], payload[4:]))
            o += 4 * (n + 1)
            continue
        if major >= 2:
            length = 1 + ((t >> 24) & 0xF)
        elif opcode == DEF_OPCODE:
            length = 6
        else:
            # SM1 has no length field: parameter tokens always have bit 31 set
            length = 1
            while u32_at(data, o + 4 * length) & 0x80000000:
                length += 1
        instructions.append((o, length))
        o += 4 * length


def instruction_tokens(code):
    """The shader without comment blocks: version token + instruction tokens + end token."""
    _, _, instructions = walk_tokens(code, 0)
    out = bytearray(code[0:4])
    for o, length in instructions:
        out += code[o:o + 4 * length]
    out += struct.pack('<I', END_TOKEN)
    return bytes(out)


def declared_inputs(code, declaration):
    """Direct3D 8 vertex shaders have no dcl instructions. Returns the dcl lines for the v registers the code reads,
    with the usages of the effect's vertex declaration."""
    _, _, instructions = walk_tokens(code, 0)
    used = set()
    for o, length in instructions:
        for k in range(1, length):
            t = u32_at(code, o + 4 * k)
            if u32_at(code, o) & 0xFFFF != DEF_OPCODE and t & 0x80000000 and (t >> 28) & 7 == 1:
                used.add(t & 0x7FF)
    return ['dcl_%s v%d' % (e['usage'], e['register']) for e in declaration if e['register'] in used]


def without_dcl(code):
    """instruction_tokens without the dcl instructions, and with the two write masks that the Direct3D 8 and 9
    assemblers encode differently made equal: oFog/oPts (x or none) and m3x3 (none or xyz)."""
    _, _, instructions = walk_tokens(code, 0)
    out = [code[:4]]
    for o, n in instructions:
        opcode = u32_at(code, o) & 0xFFFF
        if opcode == 0x1F:
            continue
        words = list(struct.unpack_from('<%dI' % n, code, o))
        if n > 1 and (words[1] >> 28) & 7 == 4 and words[1] & 0x7FF:
            words[1] |= 0xF0000
        if opcode == 0x17:
            words[1] = words[1] & ~0xF0000 | 0x70000
        out.append(struct.pack('<%dI' % n, *words))
    return b''.join(out)


def split_blobs(img, va, count, skip_deadbeef):
    """Correct split of a VS or PS data area into `count` blobs. Returns list of (va, bytes)."""
    d = img.data
    o = img.off(va)
    blobs = []
    for _ in range(count):
        if skip_deadbeef and u32_at(d, o) == DEADBEEF:
            o += 4
        start = o
        if u32_at(d, o) == END_TOKEN:          # empty blob (no shader)
            o += 4
            blobs.append((va + start - img.off(va), b''))
            continue
        end, _, _ = walk_tokens(d, o)
        blobs.append((va + start - img.off(va), d[start:end]))
        o = end
    return blobs


def engine_split(img, va, count, marker):
    """What Shader::Shader computes: scans for the first `marker` DWORD after each blob start."""
    d = img.data
    o = img.off(va)
    starts = [va]
    for _ in range(1, count):
        while u32_at(d, o) != marker:
            o += 4
        o += 4
        starts.append(va + o - img.off(va))
    return starts


# ---------------------------------------------------------------------------------------------------------------------
# CTAB
# ---------------------------------------------------------------------------------------------------------------------

REGISTER_SETS = ['b', 'i', 'c', 's']


def _cstr_at(buf, o):
    if o == 0 or o >= len(buf):
        return ''
    e = buf.find(b'\0', o)
    return buf[o:e if e >= 0 else len(buf)].decode('latin-1')


def parse_ctab(payload):
    """payload: CTAB comment data after the fourcc. Returns {'creator', 'target', 'constants': [...]}"""
    size, creator, version, nconst, cinfo, flags, target = struct.unpack_from('<7I', payload, 0)
    constants = []
    for i in range(nconst):
        name, regset, regindex, regcount, _, typeinfo, default = struct.unpack_from('<IHHHHII', payload, cinfo + 20 * i)
        constants.append({
            'name': _cstr_at(payload, name),
            'register': '%s%d' % (REGISTER_SETS[regset] if regset < 4 else '?', regindex),
            'count': regcount,
            'type': describe_type(payload, typeinfo, with_struct=False) if typeinfo else '',
        })
    return {'creator': _cstr_at(payload, creator), 'target': _cstr_at(payload, target), 'flags': flags,
            'constants': constants}


# ---------------------------------------------------------------------------------------------------------------------
# DBUG (D3DXSHADER_DEBUGINFO, reverse engineered; offsets are relative to the data after the 'DBUG' fourcc)
#   header:  Size, Creator, SourceCode, Files, FileInfo, Instructions, InstructionInfo, Variables, VariableInfo,
#            EntrypointName
#   file:    Name
#   instr:   WORD Line, WORD File (0xFFFF = embedded SourceCode), UINT Offset (byte offset in the bytecode)
#   var:     Scope, Name, TypeInfo, Words, WordInfo
#   word:    UINT Instruction, WORD Component[4] (0xFFFF = not written)
#   type:    WORD Class, WORD Type, WORD Rows, WORD Columns, WORD Elements, WORD StructMembers, UINT StructMemberInfo
#   member:  Name, TypeInfo
# The same TYPEINFO layout is used by CTAB.
# ---------------------------------------------------------------------------------------------------------------------

PARAM_CLASSES = ['scalar', 'vector', 'matrix_rows', 'matrix_columns', 'object', 'struct']
PARAM_TYPES = ['void', 'bool', 'int', 'float', 'string', 'texture', 'texture1D', 'texture2D', 'texture3D',
               'textureCUBE', 'sampler', 'sampler1D', 'sampler2D', 'sampler3D', 'samplerCUBE', 'pixelshader',
               'vertexshader']


def describe_type(buf, o, with_struct=True, depth=0):
    cls, typ, rows, cols, elements, members, member_info = struct.unpack_from('<HHHHHHI', buf, o)
    tname = PARAM_TYPES[typ] if typ < len(PARAM_TYPES) else 'type%d' % typ
    if cls == 0:
        s = tname
    elif cls == 1:
        s = '%s%d' % (tname, cols)
    elif cls in (2, 3):
        s = '%s%s%dx%d' % ('row_major ' if cls == 2 else '', tname, rows, cols)
    elif cls == 4:
        s = tname
    elif cls == 5:
        if with_struct and depth < 4:
            parts = []
            for i in range(members):
                mname, mtype = struct.unpack_from('<II', buf, member_info + 8 * i)
                parts.append('%s %s;' % (describe_type(buf, mtype, True, depth + 1), _cstr_at(buf, mname)))
            s = 'struct { %s }' % ' '.join(parts)
        else:
            s = 'struct'
    else:
        s = 'class%d %s' % (cls, tname)
    if elements > 1:
        s += '[%d]' % elements
    return s


def parse_dbug(payload):
    (size, creator, source, nfiles, fileinfo, ninstr, instrinfo, nvars, varinfo,
     entry) = struct.unpack_from('<10I', payload, 0)
    files = [_cstr_at(payload, u32_at(payload, fileinfo + 4 * i)) for i in range(nfiles)]
    instructions = []
    for i in range(ninstr):
        line, file_index, offset = struct.unpack_from('<HHI', payload, instrinfo + 8 * i)
        instructions.append({'line': line, 'file': file_index, 'offset': offset})
    variables = []
    for i in range(nvars):
        scope, name, typeinfo, nwords, wordinfo = struct.unpack_from('<5I', payload, varinfo + 20 * i)
        writes = []
        for k in range(nwords):
            instr = u32_at(payload, wordinfo + 12 * k)
            comps = struct.unpack_from('<4H', payload, wordinfo + 12 * k + 4)
            writes.append((instr, [c if c != 0xFFFF else None for c in comps]))
        variables.append({
            'scope': _cstr_at(payload, scope),
            'name': _cstr_at(payload, name),
            'type': describe_type(payload, typeinfo),
            'writes': writes,
        })
    return {
        'creator': _cstr_at(payload, creator),
        'source': _cstr_at(payload, source) if source else None,
        'files': files,
        'entry': _cstr_at(payload, entry),
        'instructions': instructions,
        'variables': variables,
    }


def blob_info(code):
    """Summary of a shader blob: profile, kind, creator, CTAB, DBUG, instruction count."""
    if not code:
        return {'profile': None, 'kind': 'empty'}
    _, comments, instructions = walk_tokens(code, 0)
    info = {'profile': profile_name(u32_at(code, 0)), 'instructions': len(instructions), 'ctab': None, 'dbug': None}
    for fourcc, payload in comments:
        if fourcc == b'CTAB':
            info['ctab'] = parse_ctab(payload)
        elif fourcc == b'DBUG':
            info['dbug'] = parse_dbug(payload)
    creator = (info['dbug'] or {}).get('creator') or (info['ctab'] or {}).get('creator') or ''
    info['creator'] = creator
    if 'HLSL Shader Compiler 9.22.949.2248' in creator:
        info['kind'], info['compiler'] = 'hlsl', 37
    elif 'D3DX9 Shader Compiler 9.12.589' in creator:
        info['kind'], info['compiler'] = 'hlsl', 30
    elif 'Assembler' in creator:
        info['kind'], info['compiler'] = ('asm-source' if info['dbug'] and info['dbug']['source'] else 'asm'), None
    else:
        info['kind'], info['compiler'] = 'unknown', None
    return info


# ---------------------------------------------------------------------------------------------------------------------
# D3DX9 (64-bit System32 DLLs; the bytecode they produce does not depend on the host bitness)
# ---------------------------------------------------------------------------------------------------------------------

D3DXSHADER_DEBUG = 1 << 0
D3DXSHADER_USE_LEGACY_D3DX9_31_DLL = 1 << 16


class D3DXMACRO(ctypes.Structure):
    _fields_ = [('Name', ctypes.c_char_p), ('Definition', ctypes.c_char_p)]


def _take_buffer(p):
    """Reads and releases an ID3DXBuffer."""
    if not p:
        return None
    vt = ctypes.cast(ctypes.cast(p, ctypes.POINTER(ctypes.c_void_p))[0], ctypes.POINTER(ctypes.c_void_p))
    get_pointer = ctypes.WINFUNCTYPE(ctypes.c_void_p, ctypes.c_void_p)(vt[3])
    get_size = ctypes.WINFUNCTYPE(ctypes.c_ulong, ctypes.c_void_p)(vt[4])
    release = ctypes.WINFUNCTYPE(ctypes.c_ulong, ctypes.c_void_p)(vt[2])
    data = ctypes.string_at(get_pointer(p), get_size(p))
    release(p)
    return data


class D3DX:
    _instances = {}

    def __new__(cls, version):
        if version not in cls._instances:
            self = super().__new__(cls)
            path = os.path.join(os.environ.get('SystemRoot', r'C:\Windows'), 'System32', 'D3DX9_%d.dll' % version)
            self.version = version
            self.dll = ctypes.WinDLL(path)
            cls._instances[version] = self
        return cls._instances[version]

    @staticmethod
    def _macros(macros):
        arr = (D3DXMACRO * (len(macros) + 1))()
        for i, (k, v) in enumerate(macros):
            arr[i].Name = k.encode('latin-1')
            arr[i].Definition = v.encode('latin-1')
        return arr

    def disassemble(self, code, color=False):
        buf = ctypes.c_void_p()
        src = ctypes.create_string_buffer(code, len(code))
        hr = self.dll.D3DXDisassembleShader(src, int(color), None, ctypes.byref(buf))
        if hr != 0:
            raise RuntimeError('D3DXDisassembleShader failed: %08X' % (hr & 0xFFFFFFFF))
        return _take_buffer(buf).rstrip(b'\0').decode('latin-1')

    def compile(self, source, entry, profile, macros=(), flags=0):
        """Returns (bytecode or None, messages)."""
        shader, errors = ctypes.c_void_p(), ctypes.c_void_p()
        src = source.encode('latin-1')
        hr = self.dll.D3DXCompileShader(src, len(src), self._macros(macros), None, entry.encode('latin-1'),
                                        profile.encode('latin-1'), flags, ctypes.byref(shader), ctypes.byref(errors),
                                        None)
        code = _take_buffer(shader.value)
        msg = _take_buffer(errors.value)
        msg = msg.rstrip(b'\0').decode('latin-1') if msg else ''
        return (code if hr == 0 else None), msg

    def assemble(self, source, macros=(), flags=0):
        shader, errors = ctypes.c_void_p(), ctypes.c_void_p()
        src = source.encode('latin-1')
        hr = self.dll.D3DXAssembleShader(src, len(src), self._macros(macros), None, flags, ctypes.byref(shader),
                                         ctypes.byref(errors))
        code = _take_buffer(shader.value)
        msg = _take_buffer(errors.value)
        msg = msg.rstrip(b'\0').decode('latin-1') if msg else ''
        return (code if hr == 0 else None), msg


def plain_disassembly(code):
    """Disassembly without comments or line markers, for diffs."""
    text = D3DX(43).disassemble(instruction_tokens(code))
    out = []
    for line in text.splitlines():
        s = line.strip()
        if not s or s.startswith('//') or s.startswith('#line'):
            continue
        out.append(s)
    return out


# ---------------------------------------------------------------------------------------------------------------------
# .sh format (mirrors ShaderLoadCustom in UCP's CustomShaders.cpp)
# ---------------------------------------------------------------------------------------------------------------------

SH_PROFILES = {'vs_1_1', 'vs_2_0', 'vs_2_a', 'vs_2_x', 'vs_2_sw', 'vs_3_0', 'vs_3_sw', 'ps_1_1', 'ps_1_2', 'ps_1_3',
               'ps_1_4', 'ps_2_0', 'ps_2_a', 'ps_2_b', 'ps_2_x', 'ps_2_sw', 'ps_3_0', 'ps_3_sw'}


def _is_directive(line_low, directive):
    return line_low.startswith(directive) and (len(line_low) == len(directive) or line_low[len(directive)].isspace())


def _directive_args(line, length):
    args = line[length:]
    p = args.find('//')
    return args[:p] if p >= 0 else args


def _split_args(text):
    """Split on spaces, quotes group and are removed (like plugin::Split(..., ' ', true, true, true))."""
    parts, cur, in_quotes = [], '', False
    for c in text:
        if c == '"':
            in_quotes = not in_quotes
        elif c == ' ' and not in_quotes:
            if cur.strip():
                parts.append(cur.strip())
            cur = ''
        else:
            cur += c
    if cur.strip():
        parts.append(cur.strip())
    return parts


class ShSection:
    def __init__(self, technique, stage, line_no):
        self.technique = technique
        self.stage = stage              # 'VS' or 'PS'
        self.line_no = line_no          # 1-based line of the #VertexShader/#PixelShader directive
        self.asm = False
        self.entry = ''
        self.profile = ''
        self.source = ''
        self.macros = []
        self.body = ''
        self.code = ''                  # resolved code (own body or #Source)
        self.code_line = 0              # 1-based .sh line of the first code line

    @property
    def resolved_entry(self):
        return self.entry or 'main'

    @property
    def resolved_profile(self):
        return self.profile or ('vs_2_0' if self.stage == 'VS' else 'ps_2_0')


def parse_sh(text):
    """Returns (sections, errors)."""
    lines = text.splitlines()
    errors = []
    sources = {}
    current = None
    for i, line in enumerate(lines):
        low = line.lower()
        if current is not None:
            if _is_directive(low, '#end'):
                current = None
            else:
                current['code'] += line + '\n'
        elif _is_directive(low, '#source'):
            parts = _split_args(_directive_args(line, 7))
            if not parts:
                errors.append('line %d: #Source without a name' % (i + 1))
                continue
            current = sources[parts[0].lower()] = {'code': '', 'line': i + 2}
    sections = []
    technique = ''
    mode = None
    section = None
    for i, line in enumerate(lines):
        low = line.lower()
        if mode == 'source':
            if _is_directive(low, '#end'):
                mode = None
        elif _is_directive(low, '#source'):
            mode, section = 'source', None
        elif _is_directive(low, '#technique'):
            parts = _split_args(_directive_args(line, 10))
            technique = parts[0] if parts else ''
            mode, section = 'technique', None
        elif _is_directive(low, '#vertexshader') or _is_directive(low, '#pixelshader'):
            is_vs = _is_directive(low, '#vertexshader')
            section = ShSection(technique, 'VS' if is_vs else 'PS', i + 1)
            section.code_line = i + 2
            mode = 'section'
            for part in _split_args(_directive_args(line, 13 if is_vs else 12)):
                plow = part.lower()
                if plow == 'asm':
                    section.asm = True
                elif plow in SH_PROFILES:
                    section.profile = plow
                elif '=' in part:
                    k, v = part.split('=', 1)
                    if k.lower() == 'source':
                        section.source = v.lower()
                    else:
                        section.macros.append((k, v))
                elif not section.entry:
                    section.entry = part
                else:
                    section.macros.append((part, '1'))
        elif _is_directive(low, '#end'):
            if mode == 'section' and section is not None:
                if section.source:
                    src = sources.get(section.source)
                    if src is None:
                        errors.append('line %d: unknown source "%s"' % (section.line_no, section.source))
                        section = None
                    elif section.body.strip():
                        errors.append('line %d: section uses source=%s and has its own code' % (section.line_no,
                                                                                               section.source))
                        section = None
                    else:
                        section.code, section.code_line = src['code'], src['line']
                else:
                    section.code = section.body
                if section is not None:
                    sections.append(section)
            mode, section = None, None
        elif mode == 'section' and section is not None:
            section.body += line + '\n'
    return sections, errors


def stage_key(stage):
    return 'vs' if stage == 'VS' else 'ps'
