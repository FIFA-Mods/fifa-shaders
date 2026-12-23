// BC7Encode.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

// Based on Microsoft's BC7 encoder (BC7Encode.hlsl in DirectXTex, Copyright (c) Microsoft Corporation, MIT License):
// same steps, tables and names of the shared data. Only the modes with several parts have thread barriers in the original.

cbuffer cbCS
{
    uint g_tex_width;
    uint g_num_block_x;
    uint g_mode_id;
    uint g_start_block_id;
    uint g_num_total_blocks;
    float g_alpha_weight;
};

Texture2D g_Input;
StructuredBuffer<uint4> g_InBuff;       // x = error, y = mode (bit 31: index selector), z = partition, w = rotation or p bits
RWStructuredBuffer<uint4> g_OutBuff;
RWTexture2D<uint4> g_OutTex;

// partitions with two parts: bit i = part of pixel i
static const uint PARTITION2[64] =
{
    0xcccc, 0x8888, 0xeeee, 0xecc8, 0xc880, 0xfeec, 0xfec8, 0xec80,
    0xc800, 0xffec, 0xfe80, 0xe800, 0xffe8, 0xff00, 0xfff0, 0xf000,
    0xf710, 0x008e, 0x7100, 0x08ce, 0x008c, 0x7310, 0x3100, 0x8cce,
    0x088c, 0x3110, 0x6666, 0x366c, 0x17e8, 0x0ff0, 0x718e, 0x399c,
    0xaaaa, 0xf0f0, 0x5a5a, 0x33cc, 0x3c3c, 0x55aa, 0x9696, 0xa55a,
    0x73ce, 0x13c8, 0x324c, 0x3bdc, 0x6996, 0xc33c, 0x9966, 0x0660,
    0x0272, 0x04e4, 0x4e40, 0x2720, 0xc936, 0x936c, 0x39c6, 0x639c,
    0x9336, 0x9cc6, 0x817e, 0xe718, 0xccf0, 0x0fcc, 0x7744, 0xee22
};
// partitions with three parts, two bits per pixel
static const uint PARTITION3[64] =
{
    0xaa685050, 0x6a5a5040, 0x5a5a4200, 0x5450a0a8, 0xa5a50000, 0xa0a05050, 0x5555a0a0, 0x5a5a5050,
    0xaa550000, 0xaa555500, 0xaaaa5500, 0x90909090, 0x94949494, 0xa4a4a4a4, 0xa9a59450, 0x2a0a4250,
    0xa5945040, 0x0a425054, 0xa5a5a500, 0x55a0a0a0, 0xa8a85454, 0x6a6a4040, 0xa4a45000, 0x1a1a0500,
    0x0050a4a4, 0xaaa59090, 0x14696914, 0x69691400, 0xa08585a0, 0xaa821414, 0x50a4a450, 0x6a5a0200,
    0xa9a58000, 0x5090a0a8, 0xa8a09050, 0x24242424, 0x00aa5500, 0x24924924, 0x24499224, 0x50a50a50,
    0x500aa550, 0xaaaa4444, 0x66660000, 0xa5a0a5a0, 0x50a050a0, 0x69286928, 0x44aaaa44, 0x66666600,
    0xaa444444, 0x54a854a8, 0x95809580, 0x96969600, 0xa85454a8, 0x80959580, 0xaa141414, 0x96960000,
    0xaaaa1414, 0xa05050a0, 0xa0a5a5a0, 0x96000000, 0x40804080, 0xa9a8a9a8, 0xaaaaaa44, 0x2a4a5254
};
// pixels of the second and third part whose index has one bit less; 0 to 63: two parts, 64 to 127: three parts
static const uint2 FIXUP[128] =
{
    uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0),
    uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0),
    uint2(15, 0), uint2(2, 0), uint2(8, 0), uint2(2, 0), uint2(2, 0), uint2(8, 0), uint2(8, 0), uint2(15, 0),
    uint2(2, 0), uint2(8, 0), uint2(2, 0), uint2(2, 0), uint2(8, 0), uint2(8, 0), uint2(2, 0), uint2(2, 0),
    uint2(15, 0), uint2(15, 0), uint2(6, 0), uint2(8, 0), uint2(2, 0), uint2(8, 0), uint2(15, 0), uint2(15, 0),
    uint2(2, 0), uint2(8, 0), uint2(2, 0), uint2(2, 0), uint2(2, 0), uint2(15, 0), uint2(15, 0), uint2(6, 0),
    uint2(6, 0), uint2(2, 0), uint2(6, 0), uint2(8, 0), uint2(15, 0), uint2(15, 0), uint2(2, 0), uint2(2, 0),
    uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(2, 0), uint2(2, 0), uint2(15, 0),
    uint2(3, 15), uint2(3, 8), uint2(15, 8), uint2(15, 3), uint2(8, 15), uint2(3, 15), uint2(15, 3), uint2(15, 8),
    uint2(8, 15), uint2(8, 15), uint2(6, 15), uint2(6, 15), uint2(6, 15), uint2(5, 15), uint2(3, 15), uint2(3, 8),
    uint2(3, 15), uint2(3, 8), uint2(8, 15), uint2(15, 3), uint2(3, 15), uint2(3, 8), uint2(6, 15), uint2(10, 8),
    uint2(5, 3), uint2(8, 15), uint2(8, 6), uint2(6, 10), uint2(8, 15), uint2(5, 15), uint2(15, 10), uint2(15, 8),
    uint2(8, 15), uint2(15, 3), uint2(3, 15), uint2(5, 10), uint2(6, 10), uint2(10, 8), uint2(8, 9), uint2(15, 10),
    uint2(15, 6), uint2(3, 15), uint2(15, 8), uint2(5, 15), uint2(15, 3), uint2(15, 6), uint2(15, 6), uint2(15, 8),
    uint2(3, 15), uint2(15, 3), uint2(5, 15), uint2(5, 15), uint2(5, 15), uint2(8, 15), uint2(5, 15), uint2(10, 15),
    uint2(5, 15), uint2(10, 15), uint2(8, 15), uint2(13, 15), uint2(15, 3), uint2(12, 15), uint2(3, 15), uint2(3, 8)
};
// the same in ascending order
static const uint2 FIXUP_ORDERED[128] =
{
    uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0),
    uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0),
    uint2(15, 0), uint2(2, 0), uint2(8, 0), uint2(2, 0), uint2(2, 0), uint2(8, 0), uint2(8, 0), uint2(15, 0),
    uint2(2, 0), uint2(8, 0), uint2(2, 0), uint2(2, 0), uint2(8, 0), uint2(8, 0), uint2(2, 0), uint2(2, 0),
    uint2(15, 0), uint2(15, 0), uint2(6, 0), uint2(8, 0), uint2(2, 0), uint2(8, 0), uint2(15, 0), uint2(15, 0),
    uint2(2, 0), uint2(8, 0), uint2(2, 0), uint2(2, 0), uint2(2, 0), uint2(15, 0), uint2(15, 0), uint2(6, 0),
    uint2(6, 0), uint2(2, 0), uint2(6, 0), uint2(8, 0), uint2(15, 0), uint2(15, 0), uint2(2, 0), uint2(2, 0),
    uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(15, 0), uint2(2, 0), uint2(2, 0), uint2(15, 0),
    uint2(3, 15), uint2(3, 8), uint2(8, 15), uint2(3, 15), uint2(8, 15), uint2(3, 15), uint2(3, 15), uint2(8, 15),
    uint2(8, 15), uint2(8, 15), uint2(6, 15), uint2(6, 15), uint2(6, 15), uint2(5, 15), uint2(3, 15), uint2(3, 8),
    uint2(3, 15), uint2(3, 8), uint2(8, 15), uint2(3, 15), uint2(3, 15), uint2(3, 8), uint2(6, 15), uint2(8, 10),
    uint2(3, 5), uint2(8, 15), uint2(6, 8), uint2(6, 10), uint2(8, 15), uint2(5, 15), uint2(10, 15), uint2(8, 15),
    uint2(8, 15), uint2(3, 15), uint2(3, 15), uint2(5, 10), uint2(6, 10), uint2(8, 10), uint2(8, 9), uint2(10, 15),
    uint2(6, 15), uint2(3, 15), uint2(8, 15), uint2(5, 15), uint2(3, 15), uint2(6, 15), uint2(6, 15), uint2(8, 15),
    uint2(3, 15), uint2(3, 15), uint2(5, 15), uint2(5, 15), uint2(5, 15), uint2(8, 15), uint2(5, 15), uint2(10, 15),
    uint2(5, 15), uint2(10, 15), uint2(8, 15), uint2(13, 15), uint2(3, 15), uint2(12, 15), uint2(3, 15), uint2(3, 8)
};

// index for a position between 0 and 63, and weights: 0 = four, 1 = three, 2 = two bits per index
static const uint STEP[3][64] =
{
    {
        0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3, 3,
        4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 6, 6, 6, 7, 7, 7,
        7, 8, 8, 8, 8, 9, 9, 9, 9, 10, 10, 10, 10, 10, 11, 11,
        11, 11, 12, 12, 12, 12, 13, 13, 13, 13, 14, 14, 14, 14, 15, 15
    },
    {
        0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2,
        2, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3,
        3, 4, 4, 4, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 5,
        5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 7, 7, 7, 7
    },
    {
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
        1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2,
        2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3
    }
};
static const uint WEIGHT[3][16] =
{
    { 0, 4, 9, 13, 17, 21, 26, 30, 34, 38, 43, 47, 51, 55, 60, 64 },
    { 0, 9, 18, 27, 37, 46, 55, 64, 0, 0, 0, 0, 0, 0, 0, 0 },
    { 0, 21, 43, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
};

static const uint MAX_UINT = 0xffffffff;

// data of a thread: thread i of a block works on pixel i first
struct SHARED
{
    uint4 pixel;                    // 0 to 255
    uint error;
    uint mode;
    uint partition;
    uint index_selector;
    uint rotation;                  // rotation of the channels or p bits
    uint4 endPoint_low;
    uint4 endPoint_high;
    uint4 endPoint_low_quantized;
    uint4 endPoint_high_quantized;
};
groupshared SHARED shared_temp[64];

// ---- end points
uint4 quantize(uint4 color, uint prec)
{
    return (uint4)min((int4)color + (1 << (7 - prec)), 255) >> (8 - prec);
}

uint4 unquantize(uint4 color, uint prec)
{
    color = color << (8 - prec);
    return color | (color >> prec);
}

// one function per mode: rounds the end points to the bits of the mode, returns the stored values
uint2x4 compress_endpoints0(inout uint2x4 e, uint2 p)
{
    uint2x4 q;
    [unroll] for (uint j = 0; j < 2; j++)
    {
        q[j].xyz = (quantize(e[j], 5).xyz & 0xfffffffe) | p[j];
        q[j].w = 0xff;
        e[j].xyz = unquantize(q[j], 5).xyz;
        e[j].w = 0xff;
    }
    q <<= 3;
    return q;
}

uint2x4 compress_endpoints1(inout uint2x4 e, uint2 p)
{
    uint2x4 q;
    [unroll] for (uint j = 0; j < 2; j++)
    {
        q[j].xyz = (quantize(e[j], 7).xyz & 0xfffffffe) | p[j];
        q[j].w = 0xff;
        e[j].xyz = unquantize(q[j], 7).xyz;
        e[j].w = 0xff;
    }
    q <<= 1;
    return q;
}

uint2x4 compress_endpoints2(inout uint2x4 e)
{
    uint2x4 q;
    [unroll] for (uint j = 0; j < 2; j++)
    {
        q[j].xyz = quantize(e[j], 5).xyz;
        q[j].w = 0xff;
        e[j].xyz = unquantize(q[j], 5).xyz;
        e[j].w = 0xff;
    }
    q <<= 3;
    return q;
}

uint2x4 compress_endpoints3(inout uint2x4 e, uint2 p)
{
    uint2x4 q;
    [unroll] for (uint j = 0; j < 2; j++)
    {
        q[j].xyz = (e[j].xyz & 0xfffffffe) | p[j];
        q[j].w = 0xff;
        e[j].xyz = q[j].xyz;
        e[j].w = 0xff;
    }
    return q;
}

uint2x4 compress_endpoints4(inout uint2x4 e)
{
    uint2x4 q;
    [unroll] for (uint j = 0; j < 2; j++)
    {
        q[j].xyz = quantize(e[j], 5).xyz;
        q[j].w = quantize(e[j], 6).w;
        e[j].xyz = unquantize(q[j], 5).xyz;
        e[j].w = unquantize(q[j], 6).w;
        q[j].xyz <<= 3;
        q[j].w <<= 2;
    }
    return q;
}

uint2x4 compress_endpoints5(inout uint2x4 e)
{
    uint2x4 q;
    [unroll] for (uint j = 0; j < 2; j++)
    {
        q[j].xyz = quantize(e[j], 7).xyz;
        q[j].w = e[j].w;
        e[j].xyz = unquantize(q[j], 7).xyz;
        q[j].xyz <<= 1;
    }
    return q;
}

uint2x4 compress_endpoints6(inout uint2x4 e, uint2 p)
{
    uint2x4 q;
    [unroll] for (uint j = 0; j < 2; j++)
    {
        q[j] = (e[j] & 0xfffffffe) | p[j];
        e[j] = q[j];
    }
    return q;
}

uint2x4 compress_endpoints7(inout uint2x4 e, uint2 p)
{
    uint2x4 q;
    [unroll] for (uint j = 0; j < 2; j++)
    {
        q[j] = (quantize(e[j], 6) & 0xfffffffe) | p[j];
        e[j] = unquantize(q[j], 6);
    }
    q <<= 2;
    return q;
}

// ---- help functions
void swap(inout uint4 a, inout uint4 b)
{
    uint4 t = a;
    a = b;
    b = t;
}

void swap(inout uint3 a, inout uint3 b)
{
    uint3 t = a;
    a = b;
    b = t;
}

void swap(inout uint a, inout uint b)
{
    uint t = a;
    a = b;
    b = t;
}

uint compute_error(uint4 a, uint4 b)
{
    return dot(a.xyz, b.xyz) + g_alpha_weight * a.w * b.w;
}

void make_a_larger(inout uint4 a, inout uint4 b)
{
    if (a.x < b.x)
        swap(a.x, b.x);
    if (a.y < b.y)
        swap(a.y, b.y);
    if (a.z < b.z)
        swap(a.z, b.z);
    if (a.w < b.w)
        swap(a.w, b.w);
}

// one step of the search for the smallest and largest values
void reduce_endpoints(uint i, uint step)
{
    shared_temp[i].endPoint_low = min(shared_temp[i].endPoint_low, shared_temp[i + step].endPoint_low);
    shared_temp[i].endPoint_high = max(shared_temp[i].endPoint_high, shared_temp[i + step].endPoint_high);
}

// ---- writing the block, one function per mode
#define LOW(part) shared_temp[threadBase + part].endPoint_low_quantized
#define HIGH(part) shared_temp[threadBase + part].endPoint_high_quantized
#define COLOR(i) shared_temp[threadBase + i].error
#define ALPHA(i) shared_temp[threadBase + i].mode

void pack_block0(out uint4 block, uint partition, uint threadBase)
{
    block.x = 0x01 | ((partition - 64) << 1) | ((LOW(0).x & 0xf0) << 1)
            | ((HIGH(0).x & 0xf0) << 5) | ((LOW(1).x & 0xf0) << 9)
            | ((HIGH(1).x & 0xf0) << 13) | ((LOW(2).x & 0xf0) << 17)
            | ((HIGH(2).x & 0xf0) << 21) | ((LOW(0).y & 0xf0) << 25);
    block.y = ((LOW(0).y & 0xf0) >> 7) | ((HIGH(0).y & 0xf0) >> 3)
            | ((LOW(1).y & 0xf0) << 1) | ((HIGH(1).y & 0xf0) << 5)
            | ((LOW(2).y & 0xf0) << 9) | ((HIGH(2).y & 0xf0) << 13)
            | ((LOW(0).z & 0xf0) << 17) | ((HIGH(0).z & 0xf0) << 21)
            | ((LOW(1).z & 0xf0) << 25);
    block.z = ((LOW(1).z & 0xf0) >> 7) | ((HIGH(1).z & 0xf0) >> 3)
            | ((LOW(2).z & 0xf0) << 1) | ((HIGH(2).z & 0xf0) << 5)
            | ((LOW(0).x & 0x08) << 10) | ((HIGH(0).x & 0x08) << 11)
            | ((LOW(1).x & 0x08) << 12) | ((HIGH(1).x & 0x08) << 13)
            | ((LOW(2).x & 0x08) << 14) | ((HIGH(2).x & 0x08) << 15)
            | (COLOR(0) << 19);
    block.w = 0;
    uint i;
    [loop] for (i = 1; i <= min(FIXUP_ORDERED[partition][0], 4); i++)
        block.z |= COLOR(i) << (i * 3 + 18);
    if (FIXUP_ORDERED[partition][0] < 4)
    {
        block.z |= COLOR(4) << 29;
        i += 1;
    }
    else
    {
        block.w |= (COLOR(4) & 4) >> 2;
        [loop] for (; i <= FIXUP_ORDERED[partition][0]; i++)
            block.w |= COLOR(i) << (i * 3 - 14);
    }
    [loop] for (; i <= FIXUP_ORDERED[partition][1]; i++)
        block.w |= COLOR(i) << (i * 3 - 15);
    [loop] for (; i < 16; i++)
        block.w |= COLOR(i) << (i * 3 - 16);
}

void pack_block1(out uint4 block, uint partition, uint threadBase)
{
    block.x = 0x02 | (partition << 2) | ((LOW(0).x & 0xfc) << 6)
            | ((HIGH(0).x & 0xfc) << 12) | ((LOW(1).x & 0xfc) << 18)
            | ((HIGH(1).x & 0xfc) << 24);
    block.y = ((LOW(0).y & 0xfc) >> 2) | ((HIGH(0).y & 0xfc) << 4)
            | ((LOW(1).y & 0xfc) << 10) | ((HIGH(1).y & 0xfc) << 16)
            | ((LOW(0).z & 0xfc) << 22) | ((HIGH(0).z & 0xfc) << 28);
    block.z = ((HIGH(0).z & 0xfc) >> 4) | ((LOW(1).z & 0xfc) << 2)
            | ((HIGH(1).z & 0xfc) << 8) | ((LOW(0).x & 0x02) << 15)
            | ((LOW(1).x & 0x02) << 16) | (COLOR(0) << 18);
    if (FIXUP_ORDERED[partition][0] == 15)
    {
        block.w = (COLOR(15) << 30) | (COLOR(14) << 27)
                | (COLOR(13) << 24) | (COLOR(12) << 21)
                | (COLOR(11) << 18) | (COLOR(10) << 15)
                | (COLOR(9) << 12) | (COLOR(8) << 9)
                | (COLOR(7) << 6) | (COLOR(6) << 3)
                | COLOR(5);
        block.z |= (COLOR(4) << 29) | (COLOR(3) << 26)
                | (COLOR(2) << 23) | (COLOR(1) << 20)
                | (COLOR(0) << 18);
    }
    else if (FIXUP_ORDERED[partition][0] == 2)
    {
        block.w = (COLOR(15) << 29) | (COLOR(14) << 26)
                | (COLOR(13) << 23) | (COLOR(12) << 20)
                | (COLOR(11) << 17) | (COLOR(10) << 14)
                | (COLOR(9) << 11) | (COLOR(8) << 8)
                | (COLOR(7) << 5) | (COLOR(6) << 2)
                | (COLOR(5) >> 1);
        block.z |= (COLOR(5) << 31) | (COLOR(4) << 28)
                | (COLOR(3) << 25) | (COLOR(2) << 23)
                | (COLOR(1) << 20) | (COLOR(0) << 18);
    }
    else if (FIXUP_ORDERED[partition][0] == 8)
    {
        block.w = (COLOR(15) << 29) | (COLOR(14) << 26)
                | (COLOR(13) << 23) | (COLOR(12) << 20)
                | (COLOR(11) << 17) | (COLOR(10) << 14)
                | (COLOR(9) << 11) | (COLOR(8) << 9)
                | (COLOR(7) << 6) | (COLOR(6) << 3)
                | COLOR(5);
        block.z |= (COLOR(4) << 29) | (COLOR(3) << 26)
                | (COLOR(2) << 23) | (COLOR(1) << 20)
                | (COLOR(0) << 18);
    }
    else
    {
        block.w = (COLOR(15) << 29) | (COLOR(14) << 26)
                | (COLOR(13) << 23) | (COLOR(12) << 20)
                | (COLOR(11) << 17) | (COLOR(10) << 14)
                | (COLOR(9) << 11) | (COLOR(8) << 8)
                | (COLOR(7) << 6) | (COLOR(6) << 4)
                | COLOR(5);
        block.z |= (COLOR(4) << 29) | (COLOR(3) << 26)
                | (COLOR(2) << 23) | (COLOR(1) << 20)
                | (COLOR(0) << 18);
    }
}

void pack_block2(out uint4 block, uint partition, uint threadBase)
{
    block.x = 0x04 | ((partition - 64) << 3) | ((LOW(0).x & 0xf8) << 6)
            | ((HIGH(0).x & 0xf8) << 11) | ((LOW(1).x & 0xf8) << 16)
            | ((HIGH(1).x & 0xf8) << 21) | ((LOW(2).x & 0xf8) << 26);
    block.y = ((LOW(2).x & 0xf8) >> 6) | ((HIGH(2).x & 0xf8) >> 1)
            | ((LOW(0).y & 0xf8) << 4) | ((HIGH(0).y & 0xf8) << 9)
            | ((LOW(1).y & 0xf8) << 14) | ((HIGH(1).y & 0xf8) << 19)
            | ((LOW(2).y & 0xf8) << 24);
    block.z = ((HIGH(2).y & 0xf8) >> 3) | ((LOW(0).z & 0xf8) << 2)
            | ((HIGH(0).z & 0xf8) << 7) | ((LOW(1).z & 0xf8) << 12)
            | ((HIGH(1).z & 0xf8) << 17) | ((LOW(2).z & 0xf8) << 22)
            | ((HIGH(2).z & 0xf8) << 27);
    block.w = ((HIGH(2).z & 0xf8) >> 5) | (COLOR(0) << 3);
    uint i;
    [loop] for (i = 1; i <= FIXUP_ORDERED[partition][0]; i++)
        block.w |= COLOR(i) << (i * 2 + 2);
    [loop] for (; i <= FIXUP_ORDERED[partition][1]; i++)
        block.w |= COLOR(i) << (i * 2 + 1);
    [loop] for (; i < 16; i++)
        block.w |= COLOR(i) << (i * 2);
}

void pack_block3(out uint4 block, uint partition, uint threadBase)
{
    block.x = 0x08 | (partition << 4) | ((LOW(0).x & 0xfe) << 9)
            | ((HIGH(0).x & 0xfe) << 16) | ((LOW(1).x & 0xfe) << 23)
            | ((HIGH(1).x & 0xfe) << 30);
    block.y = ((HIGH(1).x & 0xfe) >> 2) | ((LOW(0).y & 0xfe) << 5)
            | ((HIGH(0).y & 0xfe) << 12) | ((LOW(1).y & 0xfe) << 19)
            | ((HIGH(1).y & 0xfe) << 26);
    block.z = ((HIGH(1).y & 0xfe) >> 6) | ((LOW(0).z & 0xfe) << 1)
            | ((HIGH(0).z & 0xfe) << 8) | ((LOW(1).z & 0xfe) << 15)
            | ((HIGH(1).z & 0xfe) << 22) | ((LOW(0).x & 0x01) << 30)
            | ((HIGH(0).x & 0x01) << 31);
    block.w = (LOW(1).x & 0x01) | ((HIGH(1).x & 0x01) << 1)
            | (COLOR(0) << 2);
    uint i;
    [loop] for (i = 1; i <= FIXUP_ORDERED[partition][0]; i++)
        block.w |= COLOR(i) << (i * 2 + 1);
    [loop] for (; i < 16; i++)
        block.w |= COLOR(i) << (i * 2);
}

void pack_block4(out uint4 block, uint rotation, uint index_selector, uint threadBase)
{
    block.x = 0x10 | ((rotation & 3) << 5) | ((index_selector & 1) << 7)
            | ((LOW(0).x & 0xf8) << 5) | ((HIGH(0).x & 0xf8) << 10)
            | ((LOW(0).y & 0xf8) << 15) | ((HIGH(0).y & 0xf8) << 20)
            | ((LOW(0).z & 0xf8) << 25);
    block.y = ((LOW(0).z & 0xf8) >> 7) | ((HIGH(0).z & 0xf8) >> 2)
            | ((LOW(0).w & 0xfc) << 4) | ((HIGH(0).w & 0xfc) << 10)
            | ((COLOR(0) & 1) << 18) | (COLOR(1) << 19)
            | (COLOR(2) << 21) | (COLOR(3) << 23)
            | (COLOR(4) << 25) | (COLOR(5) << 27)
            | (COLOR(6) << 29) | (COLOR(7) << 31);
    block.z = (COLOR(7) >> 1) | (COLOR(8) << 1)
            | (COLOR(9) << 3) | (COLOR(10) << 5)
            | (COLOR(11) << 7) | (COLOR(12) << 9)
            | (COLOR(13) << 11) | (COLOR(14) << 13)
            | (COLOR(15) << 15) | ((ALPHA(0) & 3) << 17)
            | (ALPHA(1) << 19) | (ALPHA(2) << 22)
            | (ALPHA(3) << 25) | (ALPHA(4) << 28)
            | (ALPHA(5) << 31);
    block.w = (ALPHA(5) >> 1) | (ALPHA(6) << 2)
            | (ALPHA(7) << 5) | (ALPHA(8) << 8)
            | (ALPHA(9) << 11) | (ALPHA(10) << 14)
            | (ALPHA(11) << 17) | (ALPHA(12) << 20)
            | (ALPHA(13) << 23) | (ALPHA(14) << 26)
            | (ALPHA(15) << 29);
}

void pack_block5(out uint4 block, uint rotation, uint threadBase)
{
    block.x = 0x20 | (rotation << 6) | ((LOW(0).x & 0xfe) << 7)
            | ((HIGH(0).x & 0xfe) << 14) | ((LOW(0).y & 0xfe) << 21)
            | ((HIGH(0).y & 0xfe) << 28);
    block.y = ((HIGH(0).y & 0xfe) >> 4) | ((LOW(0).z & 0xfe) << 3)
            | ((HIGH(0).z & 0xfe) << 10) | (LOW(0).w << 18)
            | (HIGH(0).w << 26);
    block.z = (HIGH(0).w >> 6) | (COLOR(0) << 2)
            | (COLOR(1) << 3) | (COLOR(2) << 5)
            | (COLOR(3) << 7) | (COLOR(4) << 9)
            | (COLOR(5) << 11) | (COLOR(6) << 13)
            | (COLOR(7) << 15) | (COLOR(8) << 17)
            | (COLOR(9) << 19) | (COLOR(10) << 21)
            | (COLOR(11) << 23) | (COLOR(12) << 25)
            | (COLOR(13) << 27) | (COLOR(14) << 29)
            | (COLOR(15) << 31);
    block.w = (COLOR(15) >> 1) | (ALPHA(0) << 1)
            | (ALPHA(1) << 2) | (ALPHA(2) << 4)
            | (ALPHA(3) << 6) | (ALPHA(4) << 8)
            | (ALPHA(5) << 10) | (ALPHA(6) << 12)
            | (ALPHA(7) << 14) | (ALPHA(8) << 16)
            | (ALPHA(9) << 18) | (ALPHA(10) << 20)
            | (ALPHA(11) << 22) | (ALPHA(12) << 24)
            | (ALPHA(13) << 26) | (ALPHA(14) << 28)
            | (ALPHA(15) << 30);
}

void pack_block6(out uint4 block, uint threadBase)
{
    block.x = 0x40 | ((LOW(0).x & 0xfe) << 6)
            | ((HIGH(0).x & 0xfe) << 13) | ((LOW(0).y & 0xfe) << 20)
            | ((HIGH(0).y & 0xfe) << 27);
    block.y = ((HIGH(0).y & 0xfe) >> 5) | ((LOW(0).z & 0xfe) << 2)
            | ((HIGH(0).z & 0xfe) << 9) | ((LOW(0).w & 0xfe) << 16)
            | ((HIGH(0).w & 0xfe) << 23) | ((LOW(0).x & 0x01) << 31);
    block.z = (HIGH(0).x & 0x01) | (COLOR(0) << 1)
            | (COLOR(1) << 4) | (COLOR(2) << 8)
            | (COLOR(3) << 12) | (COLOR(4) << 16)
            | (COLOR(5) << 20) | (COLOR(6) << 24)
            | (COLOR(7) << 28);
    block.w = COLOR(8) | (COLOR(9) << 4)
            | (COLOR(10) << 8) | (COLOR(11) << 12)
            | (COLOR(12) << 16) | (COLOR(13) << 20)
            | (COLOR(14) << 24) | (COLOR(15) << 28);
}

void pack_block7(out uint4 block, uint partition, uint threadBase)
{
    block.x = 0x80 | (partition << 8) | ((LOW(0).x & 0xf8) << 11)
            | ((HIGH(0).x & 0xf8) << 16) | ((LOW(1).x & 0xf8) << 21)
            | ((HIGH(1).x & 0xf8) << 26);
    block.y = ((HIGH(1).x & 0xf8) >> 6) | ((LOW(0).y & 0xf8) >> 1)
            | ((HIGH(0).y & 0xf8) << 4) | ((LOW(1).y & 0xf8) << 9)
            | ((HIGH(1).y & 0xf8) << 14) | ((LOW(0).z & 0xf8) << 19)
            | ((HIGH(0).z & 0xf8) << 24);
    block.z = ((LOW(1).z & 0xf8) >> 3) | ((HIGH(1).z & 0xf8) << 2)
            | ((LOW(0).w & 0xf8) << 7) | ((HIGH(0).w & 0xf8) << 12)
            | ((LOW(1).w & 0xf8) << 17) | ((HIGH(1).w & 0xf8) << 22)
            | ((LOW(0).x & 0x04) << 28) | ((HIGH(0).x & 0x04) << 29);
    block.w = ((LOW(1).x & 0x04) >> 2) | ((HIGH(1).x & 0x04) >> 1)
            | (COLOR(0) << 2);
    uint i;
    [loop] for (i = 1; i <= FIXUP_ORDERED[partition][0]; i++)
        block.w |= COLOR(i) << (i * 2 + 1);
    [loop] for (; i < 16; i++)
        block.w |= COLOR(i) << (i * 2);
}

// ---- modes 4, 5 and 6: one part
// thread 0 to 7: mode 4 with 4 rotations and 2 index selectors, 8 to 11: mode 5 with 4 rotations, 12 to 15: mode 6 with 4 p bits
[numthreads(64, 1, 1)]
void cs_try_mode_456(uint index : SV_GroupIndex, uint3 groupId : SV_GroupID)
{
    uint blockInGroup = index / 16;
    uint blockID = g_start_block_id + groupId.x * 4 + blockInGroup;
    uint threadBase = blockInGroup * 16;
    uint threadInBlock = index - threadBase;
    if (blockID >= g_num_total_blocks)
        return;
    uint block_y = blockID / g_num_block_x;
    uint block_x = blockID - block_y * g_num_block_x;
    uint base_x = block_x * 4;
    uint base_y = block_y * 4;

    if (threadInBlock < 16)
    {
        shared_temp[index].pixel = clamp((uint4)(g_Input.Load(int3(base_x + threadInBlock % 4, base_y + threadInBlock / 4, 0)) * 255.0f), 0, 255);
        shared_temp[index].endPoint_low = shared_temp[index].pixel;
        shared_temp[index].endPoint_high = shared_temp[index].pixel;
    }
    if (threadInBlock < 8)
        reduce_endpoints(index, 8);
    if (threadInBlock < 4)
        reduce_endpoints(index, 4);
    if (threadInBlock < 2)
        reduce_endpoints(index, 2);
    if (threadInBlock < 1)
        reduce_endpoints(index, 1);

    uint2x4 e;
    e[0] = shared_temp[threadBase].endPoint_low;
    e[1] = shared_temp[threadBase].endPoint_high;
    uint error = MAX_UINT;
    uint mode = 0;
    uint index_selector = 0;
    uint rotation = 0;

    uint2 indexPrec;
    if (threadInBlock < 8)
    {
        if (threadInBlock % 2 == 0)
        {
            index_selector = 0;
            indexPrec = uint2(2, 1);
        }
        else
        {
            index_selector = 1;
            indexPrec = uint2(1, 2);
        }
    }
    else
        indexPrec = uint2(2, 2);

    uint4 pixel_r;
    uint color_index;
    uint alpha_index;
    int4 span;
    int2 span_norm_sqr;
    int2 dotProduct;
    [branch] if (threadInBlock < 12)
    {
        // the rotation exchanges alpha with one of the colours
        if (threadInBlock < 2 || threadInBlock == 8)
            rotation = 0;
        else if (threadInBlock < 4 || threadInBlock == 9)
        {
            e[0].xw = e[0].wx;
            e[1].xw = e[1].wx;
            rotation = 1;
        }
        else if (threadInBlock < 6 || threadInBlock == 10)
        {
            e[0].yw = e[0].wy;
            e[1].yw = e[1].wy;
            rotation = 2;
        }
        else if (threadInBlock < 8 || threadInBlock == 11)
        {
            e[0].zw = e[0].wz;
            e[1].zw = e[1].wz;
            rotation = 3;
        }

        if (threadInBlock < 8)
        {
            mode = 4;
            compress_endpoints4(e);
        }
        else
        {
            mode = 5;
            compress_endpoints5(e);
        }

        uint4 pixel = shared_temp[threadBase].pixel;
        if (rotation == 1)
            pixel.xw = pixel.wx;
        else if (rotation == 2)
            pixel.yw = pixel.wy;
        else if (rotation == 3)
            pixel.zw = pixel.wz;

        span = e[1] - e[0];
        span_norm_sqr = int2(dot(span.xyz, span.xyz), span.w * span.w);

        // the index of the first pixel has one bit less, so the first end point must be the nearer one
        dotProduct = int2(dot(pixel.xyz - e[0].xyz, pixel.xyz - e[0].xyz), dot(pixel.xyz - e[1].xyz, pixel.xyz - e[1].xyz));
        if (dotProduct.x > dotProduct.y)
        {
            span.xyz = -span.xyz;
            swap(e[0].xyz, e[1].xyz);
        }
        dotProduct = int2(dot(pixel.w - e[0].w, pixel.w - e[0].w), dot(pixel.w - e[1].w, pixel.w - e[1].w));
        if (dotProduct.x > dotProduct.y)
        {
            span.w = -span.w;
            swap(e[0].w, e[1].w);
        }

        error = 0;
        [loop] for (uint i = 0; i < 16; i++)
        {
            pixel = shared_temp[threadBase + i].pixel;
            if (rotation == 1)
                pixel.xw = pixel.wx;
            else if (rotation == 2)
                pixel.yw = pixel.wy;
            else if (rotation == 3)
                pixel.zw = pixel.wz;

            dotProduct.x = dot(span.xyz, pixel.xyz - e[0].xyz);
            color_index = (span_norm_sqr.x <= 0 || dotProduct.x <= 0) ? 0
                          : (dotProduct.x < span_norm_sqr.x ? STEP[indexPrec.x][(uint)(dotProduct.x * 63.49999f / span_norm_sqr.x)]
                             : STEP[indexPrec.x][63]);
            dotProduct.y = dot(span.w, pixel.w - e[0].w);
            alpha_index = (span_norm_sqr.y <= 0 || dotProduct.y <= 0) ? 0
                          : (dotProduct.y < span_norm_sqr.y ? STEP[indexPrec.y][(uint)(dotProduct.y * 63.49999f / span_norm_sqr.y)]
                             : STEP[indexPrec.y][63]);

            pixel_r.xyz = ((64 - WEIGHT[indexPrec.x][color_index]) * e[0].xyz + WEIGHT[indexPrec.x][color_index] * e[1].xyz + 32) >> 6;
            pixel_r.w = ((64 - WEIGHT[indexPrec.y][alpha_index]) * e[0].w + WEIGHT[indexPrec.y][alpha_index] * e[1].w + 32) >> 6;
            make_a_larger(pixel_r, pixel);
            pixel_r -= pixel;
            if (rotation == 1)
                pixel_r.xw = pixel_r.wx;
            else if (rotation == 2)
                pixel_r.yw = pixel_r.wy;
            else if (rotation == 3)
                pixel_r.zw = pixel_r.wz;
            error += compute_error(pixel_r, pixel_r);
        }
    }
    else if (threadInBlock < 16)
    {
        uint p = threadInBlock - 12;
        compress_endpoints6(e, uint2(p, p >> 1) & 1);
        uint4 pixel = shared_temp[threadBase].pixel;
        span = e[1] - e[0];
        span_norm_sqr = dot(span, span);
        dotProduct = dot(span, pixel - e[0]);
        if (span_norm_sqr.x > 0 && dotProduct.x >= 0 && (uint)(dotProduct.x * 63.49999f) > (uint)(32 * span_norm_sqr.x))
        {
            span = -span;
            swap(e[0], e[1]);
        }

        error = 0;
        [loop] for (uint i = 0; i < 16; i++)
        {
            pixel = shared_temp[threadBase + i].pixel;
            dotProduct.x = dot(span, pixel - e[0]);
            color_index = (span_norm_sqr.x <= 0 || dotProduct.x <= 0) ? 0
                          : (dotProduct.x < span_norm_sqr.x ? STEP[0][(uint)(dotProduct.x * 63.49999f / span_norm_sqr.x)] : STEP[0][63]);
            pixel_r = ((64 - WEIGHT[0][color_index]) * e[0] + WEIGHT[0][color_index] * e[1] + 32) >> 6;
            make_a_larger(pixel_r, pixel);
            pixel_r -= pixel;
            error += compute_error(pixel_r, pixel_r);
        }
        mode = 6;
        rotation = p;
    }

    shared_temp[index].error = error;
    shared_temp[index].mode = mode;
    shared_temp[index].index_selector = index_selector;
    shared_temp[index].rotation = rotation;
    if (threadInBlock < 8)
    {
        if (shared_temp[index].error > shared_temp[index + 8].error)
        {
            shared_temp[index].error = shared_temp[index + 8].error;
            shared_temp[index].mode = shared_temp[index + 8].mode;
            shared_temp[index].index_selector = shared_temp[index + 8].index_selector;
            shared_temp[index].rotation = shared_temp[index + 8].rotation;
        }
    }
    if (threadInBlock < 4)
    {
        if (shared_temp[index].error > shared_temp[index + 4].error)
        {
            shared_temp[index].error = shared_temp[index + 4].error;
            shared_temp[index].mode = shared_temp[index + 4].mode;
            shared_temp[index].index_selector = shared_temp[index + 4].index_selector;
            shared_temp[index].rotation = shared_temp[index + 4].rotation;
        }
    }
    if (threadInBlock < 2)
    {
        if (shared_temp[index].error > shared_temp[index + 2].error)
        {
            shared_temp[index].error = shared_temp[index + 2].error;
            shared_temp[index].mode = shared_temp[index + 2].mode;
            shared_temp[index].index_selector = shared_temp[index + 2].index_selector;
            shared_temp[index].rotation = shared_temp[index + 2].rotation;
        }
    }
    if (threadInBlock < 1)
    {
        if (shared_temp[index].error > shared_temp[index + 1].error)
        {
            shared_temp[index].error = shared_temp[index + 1].error;
            shared_temp[index].mode = shared_temp[index + 1].mode;
            shared_temp[index].index_selector = shared_temp[index + 1].index_selector;
            shared_temp[index].rotation = shared_temp[index + 1].rotation;
        }
        g_OutBuff[blockID] = uint4(shared_temp[index].error,
                                   (shared_temp[index].index_selector << 31) | shared_temp[index].mode,
                                   0, shared_temp[index].rotation);
    }
}

// ---- modes 1, 3 and 7: two parts, one partition per thread
[numthreads(64, 1, 1)]
void cs_try_mode_137(uint index : SV_GroupIndex, uint3 groupId : SV_GroupID)
{
    uint blockInGroup = index / 64;
    uint blockID = g_start_block_id + groupId.x * 1 + blockInGroup;
    uint threadBase = blockInGroup * 64;
    uint threadInBlock = index - threadBase;
    uint block_y = blockID / g_num_block_x;
    uint block_x = blockID - block_y * g_num_block_x;
    uint base_x = block_x * 4;
    uint base_y = block_y * 4;

    if (threadInBlock < 16)
        shared_temp[index].pixel = clamp((uint4)(g_Input.Load(int3(base_x + threadInBlock % 4, base_y + threadInBlock / 4, 0)) * 255.0f), 0, 255);
    GroupMemoryBarrierWithGroupSync();

    uint4 pixel_r;
    uint2x4 e[2];
    uint2x4 original[2];
    uint color_index;
    if (threadInBlock < 64)
    {
        uint partition = threadInBlock;
        e[0][0] = MAX_UINT;
        e[0][1] = 0;
        e[1][0] = MAX_UINT;
        e[1][1] = 0;
        uint bits = PARTITION2[partition];
        uint i;
        [loop] for (i = 0; i < 16; i++)
        {
            uint4 pixel = shared_temp[threadBase + i].pixel;
            if (((bits >> i) & 1) == 1)
            {
                e[1][0] = min(e[1][0], pixel);
                e[1][1] = max(e[1][1], pixel);
            }
            else
            {
                e[0][0] = min(e[0][0], pixel);
                e[0][1] = max(e[0][1], pixel);
            }
        }
        original[0] = e[0];
        original[1] = e[1];

        // p bits: mode 1 has one per part, modes 3 and 7 one per end point
        uint max_p;
        if (g_mode_id == 1)
            max_p = 4;
        else
            max_p = 16;
        uint final_p = 0;
        uint error = MAX_UINT;
        [loop] for (uint p = 0; p < max_p; p++)
        {
            e[0] = original[0];
            e[1] = original[1];
            [unroll] for (i = 0; i < 2; i++)
            {
                if (g_mode_id == 1)
                    compress_endpoints1(e[i], (p >> i) & 1);
                else if (g_mode_id == 3)
                    compress_endpoints3(e[i], uint2(p >> (i * 2), p >> (i * 2 + 1)) & 1);
                else if (g_mode_id == 7)
                    compress_endpoints7(e[i], uint2(p >> (i * 2), p >> (i * 2 + 1)) & 1);
            }

            int4 span[2];
            span[0] = e[0][1] - e[0][0];
            span[1] = e[1][1] - e[1][0];
            if (g_mode_id != 7)
                span[0].w = span[1].w = 0;
            int span_norm_sqr[2];
            span_norm_sqr[0] = dot(span[0], span[0]);
            span_norm_sqr[1] = dot(span[1], span[1]);

            // the index of one pixel per part has one bit less, so it must be in the first half
            int dotProduct = dot(span[0], shared_temp[threadBase + 0].pixel - e[0][0]);
            if (span_norm_sqr[0] > 0 && dotProduct > 0 && (uint)(dotProduct * 63.49999f) > (uint)(32 * span_norm_sqr[0]))
            {
                span[0] = -span[0];
                swap(e[0][0], e[0][1]);
            }
            dotProduct = dot(span[1], shared_temp[threadBase + FIXUP[partition].x].pixel - e[1][0]);
            if (span_norm_sqr[1] > 0 && dotProduct > 0 && (uint)(dotProduct * 63.49999f) > (uint)(32 * span_norm_sqr[1]))
            {
                span[1] = -span[1];
                swap(e[1][0], e[1][1]);
            }

            uint step_selector;
            if (g_mode_id != 1)
                step_selector = 2;
            else
                step_selector = 1;
            uint p_error = 0;
            [loop] for (i = 0; i < 16; i++)
            {
                if (((bits >> i) & 1) == 1)
                {
                    dotProduct = dot(span[1], shared_temp[threadBase + i].pixel - e[1][0]);
                    color_index = (span_norm_sqr[1] <= 0 || dotProduct <= 0) ? 0
                                  : (dotProduct < span_norm_sqr[1] ? STEP[step_selector][(uint)(dotProduct * 63.49999f / span_norm_sqr[1])]
                                     : STEP[step_selector][63]);
                }
                else
                {
                    dotProduct = dot(span[0], shared_temp[threadBase + i].pixel - e[0][0]);
                    color_index = (span_norm_sqr[0] <= 0 || dotProduct <= 0) ? 0
                                  : (dotProduct < span_norm_sqr[0] ? STEP[step_selector][(uint)(dotProduct * 63.49999f / span_norm_sqr[0])]
                                     : STEP[step_selector][63]);
                }
                uint part = (bits >> i) & 1;
                pixel_r = ((64 - WEIGHT[step_selector][color_index]) * e[part][0] + WEIGHT[step_selector][color_index] * e[part][1] + 32) >> 6;
                if (g_mode_id != 7)
                    pixel_r.w = 255;
                uint4 pixel = shared_temp[threadBase + i].pixel;
                make_a_larger(pixel_r, pixel);
                pixel_r -= pixel;
                p_error += compute_error(pixel_r, pixel_r);
            }
            if (p_error < error)
            {
                error = p_error;
                final_p = p;
            }
        }
        shared_temp[index].error = error;
        shared_temp[index].partition = partition;
        shared_temp[index].rotation = final_p;
    }
    GroupMemoryBarrierWithGroupSync();

    if (threadInBlock < 32)
    {
        if (shared_temp[index].error > shared_temp[index + 32].error)
        {
            shared_temp[index].error = shared_temp[index + 32].error;
            shared_temp[index].partition = shared_temp[index + 32].partition;
            shared_temp[index].rotation = shared_temp[index + 32].rotation;
        }
    }
    if (threadInBlock < 16)
    {
        if (shared_temp[index].error > shared_temp[index + 16].error)
        {
            shared_temp[index].error = shared_temp[index + 16].error;
            shared_temp[index].partition = shared_temp[index + 16].partition;
            shared_temp[index].rotation = shared_temp[index + 16].rotation;
        }
    }
    if (threadInBlock < 8)
    {
        if (shared_temp[index].error > shared_temp[index + 8].error)
        {
            shared_temp[index].error = shared_temp[index + 8].error;
            shared_temp[index].partition = shared_temp[index + 8].partition;
            shared_temp[index].rotation = shared_temp[index + 8].rotation;
        }
    }
    if (threadInBlock < 4)
    {
        if (shared_temp[index].error > shared_temp[index + 4].error)
        {
            shared_temp[index].error = shared_temp[index + 4].error;
            shared_temp[index].partition = shared_temp[index + 4].partition;
            shared_temp[index].rotation = shared_temp[index + 4].rotation;
        }
    }
    if (threadInBlock < 2)
    {
        if (shared_temp[index].error > shared_temp[index + 2].error)
        {
            shared_temp[index].error = shared_temp[index + 2].error;
            shared_temp[index].partition = shared_temp[index + 2].partition;
            shared_temp[index].rotation = shared_temp[index + 2].rotation;
        }
    }
    if (threadInBlock < 1)
    {
        if (shared_temp[index].error > shared_temp[index + 1].error)
        {
            shared_temp[index].error = shared_temp[index + 1].error;
            shared_temp[index].partition = shared_temp[index + 1].partition;
            shared_temp[index].rotation = shared_temp[index + 1].rotation;
        }
        if (g_InBuff[blockID].x > shared_temp[index].error)
            g_OutBuff[blockID] = uint4(shared_temp[index].error, g_mode_id, shared_temp[index].partition, shared_temp[index].rotation);
        else
            g_OutBuff[blockID] = g_InBuff[blockID];
    }
}

// ---- modes 0 and 2: three parts
[numthreads(64, 1, 1)]
void cs_try_mode_02(uint index : SV_GroupIndex, uint3 groupId : SV_GroupID)
{
    uint blockInGroup = index / 64;
    uint blockID = g_start_block_id + groupId.x * 1 + blockInGroup;
    uint threadBase = blockInGroup * 64;
    uint threadInBlock = index - threadBase;
    uint block_y = blockID / g_num_block_x;
    uint block_x = blockID - block_y * g_num_block_x;
    uint base_x = block_x * 4;
    uint base_y = block_y * 4;

    if (threadInBlock < 16)
        shared_temp[index].pixel = clamp((uint4)(g_Input.Load(int3(base_x + threadInBlock % 4, base_y + threadInBlock / 4, 0)) * 255.0f), 0, 255);
    GroupMemoryBarrierWithGroupSync();

    shared_temp[index].error = MAX_UINT;
    uint num_partitions;
    if (g_mode_id == 0)
        num_partitions = 16;
    else
        num_partitions = 64;

    uint4 pixel_r;
    uint2x4 original[3];
    uint color_index[16];
    if (threadInBlock < num_partitions)
    {
        uint partition = threadInBlock + 64;
        uint2x4 e[3] =
        {
            uint2x4(MAX_UINT, MAX_UINT, MAX_UINT, MAX_UINT, 0, 0, 0, 0),
            uint2x4(MAX_UINT, MAX_UINT, MAX_UINT, MAX_UINT, 0, 0, 0, 0),
            uint2x4(MAX_UINT, MAX_UINT, MAX_UINT, MAX_UINT, 0, 0, 0, 0)
        };
        uint bits = PARTITION3[partition - 64];
        uint i;
        [loop] for (i = 0; i < 16; i++)
        {
            uint4 pixel = shared_temp[threadBase + i].pixel;
            uint part = (bits >> (i * 2)) & 3;
            if (part == 2)
            {
                e[2][0] = min(e[2][0], pixel);
                e[2][1] = max(e[2][1], pixel);
            }
            else if (part == 1)
            {
                e[1][0] = min(e[1][0], pixel);
                e[1][1] = max(e[1][1], pixel);
            }
            else
            {
                e[0][0] = min(e[0][0], pixel);
                e[0][1] = max(e[0][1], pixel);
            }
        }
        original[0] = e[0];
        original[1] = e[1];
        original[2] = e[2];

        // mode 0 has one p bit per end point
        uint max_p;
        if (g_mode_id == 0)
            max_p = 64;
        else
            max_p = 1;
        uint final_p = 0;
        uint error = MAX_UINT;
        [loop] for (uint p = 0; p < max_p; p++)
        {
            e[0] = original[0];
            e[1] = original[1];
            e[2] = original[2];
            [unroll] for (i = 0; i < 3; i++)
            {
                if (g_mode_id == 0)
                    compress_endpoints0(e[i], uint2(p >> (i * 2), p >> (i * 2 + 1)) & 1);
                else
                    compress_endpoints2(e[i]);
            }
            // mode 0: three bits per index, mode 2: two
            uint add = 0;
            if (g_mode_id == 2)
                add = 1;
            uint step_selector = 1 + add;

            int4 span[3];
            span[0] = e[0][1] - e[0][0];
            span[1] = e[1][1] - e[1][0];
            span[2] = e[2][1] - e[2][0];
            span[0].w = span[1].w = span[2].w = 0;
            int span_norm_sqr[3];
            span_norm_sqr[0] = dot(span[0], span[0]);
            span_norm_sqr[1] = dot(span[1], span[1]);
            span_norm_sqr[2] = dot(span[2], span[2]);

            // the index of one pixel per part has one bit less, so it must be in the first half
            uint ci[3] = { 0, FIXUP[partition].x, FIXUP[partition].y };
            int dotProduct;
            [loop] for (i = 0; i < 3; i++)
            {
                dotProduct = dot(span[i], shared_temp[threadBase + ci[i]].pixel - e[i][0]);
                if (span_norm_sqr[i] > 0 && dotProduct > 0 && (uint)(dotProduct * 63.49999f) > (uint)(32 * span_norm_sqr[i]))
                {
                    span[i] = -span[i];
                    swap(e[i][0], e[i][1]);
                }
            }

            uint p_error = 0;
            [loop] for (i = 0; i < 16; i++)
            {
                uint part = (bits >> (i * 2)) & 3;
                if (part == 2)
                {
                    dotProduct = dot(span[2], shared_temp[threadBase + i].pixel - e[2][0]);
                    color_index[i] = (span_norm_sqr[2] <= 0 || dotProduct <= 0) ? 0
                                  : (dotProduct < span_norm_sqr[2] ? STEP[step_selector][(uint)(dotProduct * 63.49999f / span_norm_sqr[2])]
                                     : STEP[step_selector][63]);
                }
                else if (part == 1)
                {
                    dotProduct = dot(span[1], shared_temp[threadBase + i].pixel - e[1][0]);
                    color_index[i] = (span_norm_sqr[1] <= 0 || dotProduct <= 0) ? 0
                                  : (dotProduct < span_norm_sqr[1] ? STEP[step_selector][(uint)(dotProduct * 63.49999f / span_norm_sqr[1])]
                                     : STEP[step_selector][63]);
                }
                else
                {
                    dotProduct = dot(span[0], shared_temp[threadBase + i].pixel - e[0][0]);
                    color_index[i] = (span_norm_sqr[0] <= 0 || dotProduct <= 0) ? 0
                                  : (dotProduct < span_norm_sqr[0] ? STEP[step_selector][(uint)(dotProduct * 63.49999f / span_norm_sqr[0])]
                                     : STEP[step_selector][63]);
                }
                pixel_r = ((64 - WEIGHT[step_selector][color_index[i]]) * e[part][0] + WEIGHT[step_selector][color_index[i]] * e[part][1] + 32) >> 6;
                pixel_r.w = 255;
                uint4 pixel = shared_temp[threadBase + i].pixel;
                make_a_larger(pixel_r, pixel);
                pixel_r -= pixel;
                p_error += compute_error(pixel_r, pixel_r);
            }
            if (p_error < error)
            {
                error = p_error;
                final_p = p;
            }
        }
        shared_temp[index].error = error;
        shared_temp[index].partition = partition;
        shared_temp[index].rotation = final_p;
    }
    GroupMemoryBarrierWithGroupSync();

    if (threadInBlock < 32)
    {
        if (shared_temp[index].error > shared_temp[index + 32].error)
        {
            shared_temp[index].error = shared_temp[index + 32].error;
            shared_temp[index].partition = shared_temp[index + 32].partition;
            shared_temp[index].rotation = shared_temp[index + 32].rotation;
        }
    }
    if (threadInBlock < 16)
    {
        if (shared_temp[index].error > shared_temp[index + 16].error)
        {
            shared_temp[index].error = shared_temp[index + 16].error;
            shared_temp[index].partition = shared_temp[index + 16].partition;
            shared_temp[index].rotation = shared_temp[index + 16].rotation;
        }
    }
    if (threadInBlock < 8)
    {
        if (shared_temp[index].error > shared_temp[index + 8].error)
        {
            shared_temp[index].error = shared_temp[index + 8].error;
            shared_temp[index].partition = shared_temp[index + 8].partition;
            shared_temp[index].rotation = shared_temp[index + 8].rotation;
        }
    }
    if (threadInBlock < 4)
    {
        if (shared_temp[index].error > shared_temp[index + 4].error)
        {
            shared_temp[index].error = shared_temp[index + 4].error;
            shared_temp[index].partition = shared_temp[index + 4].partition;
            shared_temp[index].rotation = shared_temp[index + 4].rotation;
        }
    }
    if (threadInBlock < 2)
    {
        if (shared_temp[index].error > shared_temp[index + 2].error)
        {
            shared_temp[index].error = shared_temp[index + 2].error;
            shared_temp[index].partition = shared_temp[index + 2].partition;
            shared_temp[index].rotation = shared_temp[index + 2].rotation;
        }
    }
    if (threadInBlock < 1)
    {
        if (shared_temp[index].error > shared_temp[index + 1].error)
        {
            shared_temp[index].error = shared_temp[index + 1].error;
            shared_temp[index].partition = shared_temp[index + 1].partition;
            shared_temp[index].rotation = shared_temp[index + 1].rotation;
        }
        if (g_InBuff[blockID].x > shared_temp[index].error)
            g_OutBuff[blockID] = uint4(shared_temp[index].error, g_mode_id, shared_temp[index].partition, shared_temp[index].rotation);
        else
            g_OutBuff[blockID] = g_InBuff[blockID];
    }
}

// ---- compresses the block with the best mode
[numthreads(64, 1, 1)]
void cs_encode(uint index : SV_GroupIndex, uint3 groupId : SV_GroupID)
{
    uint blockInGroup = index / 16;
    uint blockID = g_start_block_id + groupId.x * 4 + blockInGroup;
    uint threadBase = blockInGroup * 16;
    uint threadInBlock = index - threadBase;
    if (blockID >= g_num_total_blocks)
        return;
    uint block_y = blockID / g_num_block_x;
    uint block_x = blockID - block_y * g_num_block_x;
    uint base_x = block_x * 4;
    uint base_y = block_y * 4;

    uint mode = g_InBuff[blockID].y & 0x7fffffff;
    uint partition = g_InBuff[blockID].z;
    uint index_selector = (g_InBuff[blockID].y >> 31) & 1;
    uint rotation = g_InBuff[blockID].w;
    if (threadInBlock < 16)
    {
        uint4 pixel = clamp((uint4)(g_Input.Load(int3(base_x + threadInBlock % 4, base_y + threadInBlock / 4, 0)) * 255.0f), 0, 255);
        if (mode == 4 || mode == 5)
        {
            if (rotation == 1)
                pixel.xw = pixel.wx;
            else if (rotation == 2)
                pixel.yw = pixel.wy;
            else if (rotation == 3)
                pixel.zw = pixel.wz;
        }
        shared_temp[index].pixel = pixel;
    }

    // smallest and largest values of each part, threads 0 to 2 keep one part each
    uint bits = PARTITION2[partition];
    uint bits3 = PARTITION3[partition - 64];
    uint2x4 e = 0;
    [unroll] for (int k = 2; k >= 0; k--)
    {
        if (threadInBlock < 16)
        {
            uint2x4 q;
            q[0] = MAX_UINT;
            q[1] = 0;
            uint4 pixel = shared_temp[index].pixel;
            uint part2 = (bits >> threadInBlock) & 1;
            uint part3 = (bits3 >> (threadInBlock * 2)) & 3;
            if (k == 0)
            {
                if (mode == 0 || mode == 2)
                {
                    if (part3 == 0)
                        q[0] = q[1] = pixel;
                }
                else if (mode == 1 || mode == 3 || mode == 7)
                {
                    if (part2 == 0)
                        q[0] = q[1] = pixel;
                }
                else if (mode == 4 || mode == 5 || mode == 6)
                    q[0] = q[1] = pixel;
            }
            else if (k == 1)
            {
                if (mode == 0 || mode == 2)
                {
                    if (part3 == 1)
                        q[0] = q[1] = pixel;
                }
                else if (mode == 1 || mode == 3 || mode == 7)
                {
                    if (part2 == 1)
                        q[0] = q[1] = pixel;
                }
            }
            else
            {
                if (mode == 0 || mode == 2)
                {
                    if (part3 == 2)
                        q[0] = q[1] = pixel;
                }
            }
            shared_temp[index].endPoint_low = q[0];
            shared_temp[index].endPoint_high = q[1];
        }
        if (threadInBlock < 8)
            reduce_endpoints(index, 8);
        if (threadInBlock < 4)
            reduce_endpoints(index, 4);
        if (threadInBlock < 2)
            reduce_endpoints(index, 2);
        if (threadInBlock < 1)
            reduce_endpoints(index, 1);
        if (k == (int)threadInBlock)
        {
            e[0] = shared_temp[threadBase].endPoint_low;
            e[1] = shared_temp[threadBase].endPoint_high;
        }
    }

    if (threadInBlock < 3)
    {
        uint2 p;
        if (mode == 1)
            p = (rotation >> threadInBlock) & 1;
        else
            p = uint2(rotation >> (threadInBlock * 2), rotation >> (threadInBlock * 2 + 1)) & 1;
        uint2x4 q;
        if (mode == 0)
            q = compress_endpoints0(e, p);
        else if (mode == 1)
            q = compress_endpoints1(e, p);
        else if (mode == 2)
            q = compress_endpoints2(e);
        else if (mode == 3)
            q = compress_endpoints3(e, p);
        else if (mode == 4)
            q = compress_endpoints4(e);
        else if (mode == 5)
            q = compress_endpoints5(e);
        else if (mode == 6)
            q = compress_endpoints6(e, p);
        else
            q = compress_endpoints7(e, p);

        // the index of one pixel per part has one bit less, so it must be in the first half
        int4 span = e[1] - e[0];
        if (mode < 4)
            span.w = 0;
        if (mode == 4 || mode == 5)
        {
            if (threadInBlock == 0)
            {
                int2 span_norm_sqr = int2(dot(span.xyz, span.xyz), span.w * span.w);
                int2 dotProduct = int2(dot(span.xyz, shared_temp[threadBase + 0].pixel.xyz - e[0].xyz),
                                       span.w * (shared_temp[threadBase + 0].pixel.w - e[0].w));
                if (span_norm_sqr.x > 0 && dotProduct.x > 0 && (uint)(dotProduct.x * 63.49999f) > (uint)(32 * span_norm_sqr.x))
                {
                    swap(e[0].xyz, e[1].xyz);
                    swap(q[0].xyz, q[1].xyz);
                }
                if (span_norm_sqr.y > 0 && dotProduct.y > 0 && (uint)(dotProduct.y * 63.49999f) > (uint)(32 * span_norm_sqr.y))
                {
                    swap(e[0].w, e[1].w);
                    swap(q[0].w, q[1].w);
                }
            }
        }
        else
        {
            int fixup;
            if (threadInBlock == 0)
                fixup = 0;
            else if (threadInBlock == 1)
                fixup = FIXUP[partition].x;
            else
                fixup = FIXUP[partition].y;
            int span_norm_sqr = dot(span, span);
            int dotProduct = dot(span, shared_temp[threadBase + fixup].pixel - e[0]);
            if (span_norm_sqr > 0 && dotProduct > 0 && (uint)(dotProduct * 63.49999f) > (uint)(32 * span_norm_sqr))
            {
                swap(e[0], e[1]);
                swap(q[0], q[1]);
            }
        }
        shared_temp[index].endPoint_low = e[0];
        shared_temp[index].endPoint_high = e[1];
        shared_temp[index].endPoint_low_quantized = q[0];
        shared_temp[index].endPoint_high_quantized = q[1];
    }

    // indices of the pixels
    if (threadInBlock < 16)
    {
        uint color_index = 0;
        uint alpha_index = 0;
        uint2 indexPrec;
        if (mode == 0 || mode == 1)
            indexPrec = 1;
        else if (mode == 6)
            indexPrec = 0;
        else if (mode == 4)
        {
            if (index_selector == 0)
                indexPrec = uint2(2, 1);
            else
                indexPrec = uint2(1, 2);
        }
        else
            indexPrec = 2;

        int part;
        if (mode == 0 || mode == 2)
            part = (bits3 >> (threadInBlock * 2)) & 3;
        else if (mode == 1 || mode == 3 || mode == 7)
            part = (bits >> threadInBlock) & 1;
        else
            part = 0;
        uint2x4 q;
        q[0] = shared_temp[threadBase + part].endPoint_low;
        q[1] = shared_temp[threadBase + part].endPoint_high;
        int4 span = q[1] - q[0];
        if (mode < 4)
            span.w = 0;
        if (mode == 4 || mode == 5)
        {
            int2 span_norm_sqr;
            span_norm_sqr.x = dot(span.xyz, span.xyz);
            span_norm_sqr.y = span.w * span.w;
            int dotProduct = dot(span.xyz, shared_temp[index].pixel.xyz - q[0].xyz);
            color_index = (span_norm_sqr.x <= 0 || dotProduct <= 0) ? 0
                          : (dotProduct < span_norm_sqr.x ? STEP[indexPrec.x][(uint)(dotProduct * 63.49999f / span_norm_sqr.x)]
                             : STEP[indexPrec.x][63]);
            dotProduct = dot(span.w, shared_temp[index].pixel.w - q[0].w);
            alpha_index = (span_norm_sqr.y <= 0 || dotProduct <= 0) ? 0
                          : (dotProduct < span_norm_sqr.y ? STEP[indexPrec.y][(uint)(dotProduct * 63.49999f / span_norm_sqr.y)]
                             : STEP[indexPrec.y][63]);
            if (index_selector)
                swap(color_index, alpha_index);
        }
        else
        {
            int span_norm_sqr = dot(span, span);
            int dotProduct = dot(span, shared_temp[index].pixel - q[0]);
            color_index = (span_norm_sqr <= 0 || dotProduct <= 0) ? 0
                          : (dotProduct < span_norm_sqr ? STEP[indexPrec.x][(uint)(dotProduct * 63.49999f / span_norm_sqr)] : STEP[indexPrec.x][63]);
        }
        shared_temp[index].error = color_index;
        shared_temp[index].mode = alpha_index;
    }

    if (threadInBlock == 0)
    {
        uint4 block;
        if (mode == 0)
            pack_block0(block, partition, threadBase);
        else if (mode == 1)
            pack_block1(block, partition, threadBase);
        else if (mode == 2)
            pack_block2(block, partition, threadBase);
        else if (mode == 3)
            pack_block3(block, partition, threadBase);
        else if (mode == 4)
            pack_block4(block, rotation, index_selector, threadBase);
        else if (mode == 5)
            pack_block5(block, rotation, threadBase);
        else if (mode == 6)
            pack_block6(block, threadBase);
        else
            pack_block7(block, partition, threadBase);
        uint width = g_tex_width / 4;
        g_OutTex[uint2(blockID % width, blockID / width)] = block;
    }
}

technique TryMode456
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_try_mode_456();
    }
}

technique TryMode137
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_try_mode_137();
    }
}

technique TryMode02
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_try_mode_02();
    }
}

technique Encode
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_encode();
    }
}
