// BC6Encode.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

// Based on Microsoft's BC6H encoder (BC6HEncode.hlsl in DirectXTex, Copyright (c) Microsoft Corporation, MIT License):
// same steps, tables and names of the shared data. The original has no thread barriers between the steps.

cbuffer cbCS
{
    uint g_tex_width;
    uint g_num_block_x;
    uint g_format;
    uint g_mode_id;
    uint g_start_block_id;
    uint g_num_total_blocks;
};

Texture2D g_Input;
StructuredBuffer<uint4> g_InBuff;       // x = error, y = mode, z = partition
RWStructuredBuffer<uint4> g_OutBuff;
RWTexture2D<uint4> g_OutTex;

// values of g_format
#define UNSIGNED_F16 0
#define SIGNED_F16 1

static const uint4 MODE_BITS[14] =
{
    uint4(10, 5, 5, 5), uint4(7, 6, 6, 6), uint4(11, 5, 4, 4), uint4(11, 4, 5, 4),
    uint4(11, 4, 4, 5), uint4(9, 5, 5, 5), uint4(8, 6, 5, 5), uint4(8, 5, 6, 5),
    uint4(8, 5, 5, 6), uint4(6, 6, 6, 6), uint4(10, 10, 10, 10), uint4(11, 9, 9, 9),
    uint4(12, 8, 8, 8), uint4(16, 4, 4, 4)
};
static const bool MODE_TRANSFORMED[14] = { true, true, true, true, true, true, true, true, true, false, false, true, true, true };

// partitions of the modes with two pairs of end points: bit i = pair of pixel i
static const uint PARTITION[32] =
{
    0xcccc, 0x8888, 0xeeee, 0xecc8, 0xc880, 0xfeec, 0xfec8, 0xec80,
    0xc800, 0xffec, 0xfe80, 0xe800, 0xffe8, 0xff00, 0xfff0, 0xf000,
    0xf710, 0x008e, 0x7100, 0x08ce, 0x008c, 0x7310, 0x3100, 0x8cce,
    0x088c, 0x3110, 0x6666, 0x366c, 0x17e8, 0x0ff0, 0x718e, 0x399c
};
// pixel of the second pair whose index has one bit less
static const uint FIXUP[32] =
{
    15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15,
    15, 2, 8, 2, 2, 8, 8, 15, 2, 8, 2, 2, 8, 8, 2, 2
};

// index for a position between 0 and 63
static const uint STEP8[64] =
{
    0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2,
    2, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3,
    3, 4, 4, 4, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 5,
    5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 7, 7, 7, 7
};
static const uint STEP16[64] =
{
    0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3, 3,
    4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 6, 6, 6, 7, 7, 7,
    7, 8, 8, 8, 8, 9, 9, 9, 9, 10, 10, 10, 10, 10, 11, 11,
    11, 11, 12, 12, 12, 12, 13, 13, 13, 13, 14, 14, 14, 14, 15, 15
};
static const int WEIGHT8[8] = { 0, 9, 18, 27, 37, 46, 55, 64 };
static const int WEIGHT16[16] = { 0, 4, 9, 13, 17, 21, 26, 30, 34, 38, 43, 47, 51, 55, 60, 64 };

// data of a thread: thread i of a block works on pixel i first
struct SHARED
{
    float3 pixel;               // not used
    int3 pixel_ph;              // half float, scaled to the full range of 16 bits
    float3 pixel_hr;            // pixel rounded to half float
    float pixel_lum;
    float error;
    uint best_mode;             // 1 to 14
    uint best_partition;
    int3 endPoint_low;
    int3 endPoint_high;
    float endPoint_lum_low;
    float endPoint_lum_high;
};
groupshared SHARED shared_temp[64];

static const float3 RGB2LUM = float3(0.2126f, 0.7152f, 0.0722f);
static const int MAX_INT = asint(0x7fffffff);
static const int MIN_INT = asint(0x80000000);
static const float MAX_FLOAT = asfloat(0x7f7fffff);
static const float MIN_FLOAT = asfloat(0xff7fffff);

// ---- half float
uint3 float2half(float3 f)
{
    uint3 i = asuint(f);
    uint3 sign = (i & 0x80000000) >> 16;
    i &= 0x7fffffff;
    bool3 tooLarge = i > 0x47ffefff;
    bool3 denormal = i < 0x38800000;
    uint3 shift = 113 - (i >> 23);
    uint3 v = denormal ? (0x800000 | (i & 0x7fffff)) >> shift : i + 0xc8000000;
    v = ((v + 0xfff + ((v >> 13) & 1)) >> 13) & 0x7fff;
    return (tooLarge ? 0x7fff : v) | sign;
}

uint half2float1(uint h)
{
    uint mantissa = h & 0x3ff;
    uint exponent;
    if ((h & 0x7c00) != 0)
        exponent = (h >> 10) & 0x1f;
    else if (mantissa != 0)
    {
        exponent = 1;
        do
        {
            exponent--;
            mantissa <<= 1;
        } while ((mantissa & 0x400) == 0);
        mantissa &= 0x3ff;
    }
    else
        exponent = (uint)-112;
    return ((h & 0x8000) << 16) | ((exponent + 112) << 23) | (mantissa << 13);
}

float3 half2float(uint3 h)
{
    return asfloat(uint3(half2float1(h.x), half2float1(h.y), half2float1(h.z)));
}

// ---- end points
int3 start_quantize(uint3 h)
{
    if (g_format == UNSIGNED_F16)
        return asint((h << 6) / 31);
    else
        return h < 0x8000 ? (h == 0x7bff ? 0x7fff : asint((h << 5) / 31))
                          : (h == 0x7bff ? 0xffff8001 : -asint(((h & 0x7fff) << 5) / 31));
}

void quantize(inout int2x3 e, uint prec)
{
    int p = asint(prec);
    if (g_format == UNSIGNED_F16)
    {
        e = ((p >= 15) || all(e == 0)) ? e
          : (all(e == 0xffff) ? ((1 << p) - 1) : ((e << p) >> 16));
    }
    else
    {
        e = ((p >= 16) || all(e == 0)) ? e
          : (all(e >= 0) ? (all(e == 0x7fff) ? ((1 << (p - 1)) - 1) : ((e << (p - 1)) >> 15))
                         : (all(-e == 0x7fff) ? -((1 << (p - 1)) - 1) : -((-e << (p - 1)) >> 15)));
    }
}

// limits a difference to the number of bits
int3 limit_delta(int3 d, uint3 prec)
{
    return d >= 0 ? (d >= (1 << (prec - 1)) ? ((1 << (prec - 1)) - 1) : d)
                  : (-d > (1 << (prec - 1)) ? (1 << (prec - 1)) : (d & ((1 << prec) - 1)));
}

bool3 too_large(int3 d, uint3 prec)
{
    return d >= 0 ? d >= (1 << (prec - 1)) : -d > (1 << (prec - 1));
}

void finish_quantize(out int bad, inout int2x3 e, uint4 prec, bool transformed)
{
    if (transformed)
    {
        bad = any(too_large(e[1], prec.yzw));
        e[0] = e[0] & ((1 << prec.x) - 1);
        e[1] = limit_delta(e[1], prec.yzw);
    }
    else
    {
        e &= (1 << prec.x) - 1;
        bad = 0;
    }
}

void finish_quantize2(out int bad, inout int2x3 e[2], uint4 prec, bool transformed)
{
    if (transformed)
    {
        bad = any(too_large(e[0][1], prec.yzw));
        e[0][0] = e[0][0] & ((1 << prec.x) - 1);
        e[0][1] = limit_delta(e[0][1], prec.yzw);
        bad |= any(too_large(e[1][0], prec.yzw) || too_large(e[1][1], prec.yzw));
        e[1][0] = limit_delta(e[1][0], prec.yzw);
        e[1][1] = limit_delta(e[1][1], prec.yzw);
    }
    else
    {
        e[0][0] = e[0][0] & ((1 << prec.x) - 1);
        e[0][1] = e[0][1] & ((1 << prec.x) - 1);
        e[1][0] = e[1][0] & ((1 << prec.x) - 1);
        e[1][1] = e[1][1] & ((1 << prec.x) - 1);
        bad = 0;
    }
}

void sign_extend(inout int3 v, uint3 prec)
{
    v = (v & (1 << (prec - 1))) ? (v & ((1 << (prec - 1)) - 1)) - (1 << (prec - 1)) : v;
}

void start_unquantize(inout int2x3 e, uint4 prec, bool transformed)
{
    if (g_format == SIGNED_F16)
        sign_extend(e[0], prec.x);
    if (g_format == SIGNED_F16 || transformed)
        sign_extend(e[1], prec.yzw);
    if (transformed)
        e[1] += e[0];
}

void start_unquantize2(inout int2x3 e[2], uint4 prec, bool transformed)
{
    if (g_format == SIGNED_F16)
        sign_extend(e[0][0], prec.x);
    [flatten] if (g_format == SIGNED_F16 || transformed)
    {
        sign_extend(e[0][1], prec.yzw);
        sign_extend(e[1][0], prec.yzw);
        sign_extend(e[1][1], prec.yzw);
    }
    if (transformed)
    {
        e[0][1] += e[0][0];
        e[1][0] += e[0][0];
        e[1][1] += e[0][0];
    }
}

void unquantize(inout int2x3 e, uint prec)
{
    int p = asint(prec);
    if (g_format == UNSIGNED_F16)
    {
        if (prec < 15)
            e = any(e != 0) ? (all(e == ((1 << p) - 1)) ? 0xffff : asint((asuint(e << 16) + 0x8000) >> prec)) : e;
    }
    else
    {
        if (prec < 16)
        {
            bool positive = all(e >= 0);
            e = abs(e);
            e = any(e != 0) ? (all(e >= ((1 << (p - 1)) - 1)) ? 0x7fff : asint((asuint(e << 15) + 0x4000) >> (prec - 1))) : e;
            e = positive ? e : -e;
        }
    }
}

uint3 finish_unquantize(int3 c)
{
    int3 u = (c * 31) >> 6;
    int3 s = c < 0 ? -((-c * 31) >> 5) : (c * 31) >> 5;
    s = s < 0 ? (-s | 0x8000) : s;
    return asuint(g_format == UNSIGNED_F16 ? u : s);
}

uint3 palette8(int3 low, int3 high, uint i)
{
    return finish_unquantize((low * (64 - WEIGHT8[i]) + high * WEIGHT8[i] + 32) >> 6);
}

uint3 palette16(int3 low, int3 high, uint i)
{
    return finish_unquantize((low * (64 - WEIGHT16[i]) + high * WEIGHT16[i] + 32) >> 6);
}

void swap(inout int3 a, inout int3 b)
{
    int3 t = a;
    a = b;
    b = t;
}

// one step of the search for the darkest and the brightest pixel
void reduce_endpoints(uint i, uint step)
{
    if (shared_temp[i].endPoint_lum_low > shared_temp[i + step].endPoint_lum_low)
    {
        shared_temp[i].endPoint_low = shared_temp[i + step].endPoint_low;
        shared_temp[i].endPoint_lum_low = shared_temp[i + step].endPoint_lum_low;
    }
    if (shared_temp[i].endPoint_lum_high < shared_temp[i + step].endPoint_lum_high)
    {
        shared_temp[i].endPoint_high = shared_temp[i + step].endPoint_high;
        shared_temp[i].endPoint_lum_high = shared_temp[i + step].endPoint_lum_high;
    }
}

// the same for one part of two
void finish_first(inout int2x3 e, uint4 prec, bool transformed)
{
    [branch] if (transformed)
    {
        e[0] = e[0] & ((1 << prec.x) - 1);
        e[1] = limit_delta(e[1], prec.yzw);
    }
    else
        e &= (1 << prec.x) - 1;
}

void finish_second(inout int2x3 e, uint4 prec, bool transformed)
{
    if (transformed)
    {
        e[0] = limit_delta(e[0], prec.yzw);
        e[1] = limit_delta(e[1], prec.yzw);
    }
    else
        e &= (1 << prec.x) - 1;
}

// ---- writing the block: copies single bits
void put(inout uint word, int value, uint first, uint count, uint position)
{
    [unroll] for (uint i = 0; i < count; i++)
        word |= ((value >> (first + i)) & 1) << (position + i);
}

void put(inout uint word, uint value, uint first, uint count, uint position)
{
    [unroll] for (uint i = 0; i < count; i++)
        word |= ((value >> (first + i)) & 1) << (position + i);
}

void put_reversed(inout uint word, int value, uint last, uint count, uint position)
{
    [unroll] for (uint i = 0; i < count; i++)
        word |= ((value >> (last - i)) & 1) << (position + i);
}

// modes 11 to 14: one pair of end points
void pack_block(inout uint4 block, int2x3 e, uint mode)
{
    block.xy = 0;
    block.z &= 0xfffffffe;
    if (mode == 11)
    {
        block.x = 3;
        put(block.x, e[0].x, 0, 10, 5);
        put(block.x, e[0].y, 0, 10, 15);
        put(block.x, e[0].z, 0, 7, 25);
        put(block.y, e[0].z, 7, 3, 0);
        put(block.y, e[1].x, 0, 10, 3);
        put(block.y, e[1].y, 0, 10, 13);
        put(block.y, e[1].z, 0, 9, 23);
        put(block.z, e[1].z, 9, 1, 0);
    }
    else if (mode == 12)
    {
        block.x = 7;
        put(block.x, e[0].x, 0, 10, 5);
        put(block.x, e[0].y, 0, 10, 15);
        put(block.x, e[0].z, 0, 7, 25);
        put(block.y, e[0].z, 7, 3, 0);
        put(block.y, e[1].x, 0, 9, 3);
        put(block.y, e[0].x, 10, 1, 12);
        put(block.y, e[1].y, 0, 9, 13);
        put(block.y, e[0].y, 10, 1, 22);
        put(block.y, e[1].z, 0, 9, 23);
        put(block.z, e[0].z, 10, 1, 0);
    }
    else if (mode == 13)
    {
        block.x = 11;
        put(block.x, e[0].x, 0, 10, 5);
        put(block.x, e[0].y, 0, 10, 15);
        put(block.x, e[0].z, 0, 7, 25);
        put(block.y, e[0].z, 7, 3, 0);
        put(block.y, e[1].x, 0, 8, 3);
        put_reversed(block.y, e[0].x, 11, 2, 11);
        put(block.y, e[1].y, 0, 8, 13);
        put_reversed(block.y, e[0].y, 11, 2, 21);
        put(block.y, e[1].z, 0, 8, 23);
        put(block.y, e[0].z, 11, 1, 31);
        put(block.z, e[0].z, 10, 1, 0);
    }
    else if (mode == 14)
    {
        block.x = 15;
        put(block.x, e[0].x, 0, 10, 5);
        put(block.x, e[0].y, 0, 10, 15);
        put(block.x, e[0].z, 0, 7, 25);
        put(block.y, e[0].z, 7, 3, 0);
        put(block.y, e[1].x, 0, 4, 3);
        put_reversed(block.y, e[0].x, 15, 6, 7);
        put(block.y, e[1].y, 0, 4, 13);
        put_reversed(block.y, e[0].y, 15, 6, 17);
        put(block.y, e[1].z, 0, 4, 23);
        put_reversed(block.y, e[0].z, 15, 5, 27);
        put(block.z, e[0].z, 10, 1, 0);
    }
}

// modes 1 to 10: two pairs
void pack_block2(inout uint4 block, int2x3 e[2], uint mode, uint partition)
{
    block.xy = 0;
    block.z &= 0xfffc0000;
    if (mode == 1)
    {
        block.x = 0;
        put(block.x, e[1][0].y, 4, 1, 2);
        put(block.x, e[1][0].z, 4, 1, 3);
        put(block.x, e[1][1].z, 4, 1, 4);
        put(block.x, e[0][0].x, 0, 10, 5);
        put(block.x, e[0][0].y, 0, 10, 15);
        put(block.x, e[0][0].z, 0, 7, 25);
        put(block.y, e[0][0].z, 7, 3, 0);
        put(block.y, e[0][1].x, 0, 5, 3);
        put(block.y, e[1][1].y, 4, 1, 8);
        put(block.y, e[1][0].y, 0, 4, 9);
        put(block.y, e[0][1].y, 0, 5, 13);
        put(block.y, e[1][1].z, 0, 1, 18);
        put(block.y, e[1][1].y, 0, 4, 19);
        put(block.y, e[0][1].z, 0, 5, 23);
        put(block.y, e[1][1].z, 1, 1, 28);
        put(block.y, e[1][0].z, 0, 3, 29);
        put(block.z, e[1][0].z, 3, 1, 0);
        put(block.z, e[1][0].x, 0, 5, 1);
        put(block.z, e[1][1].z, 2, 1, 6);
        put(block.z, e[1][1].x, 0, 5, 7);
        put(block.z, e[1][1].z, 3, 1, 12);
        put(block.z, partition, 0, 5, 13);
    }
    else if (mode == 2)
    {
        block.x = 1;
        put(block.x, e[1][0].y, 5, 1, 2);
        put(block.x, e[1][1].y, 4, 2, 3);
        put(block.x, e[0][0].x, 0, 7, 5);
        put(block.x, e[1][1].z, 0, 2, 12);
        put(block.x, e[1][0].z, 4, 1, 14);
        put(block.x, e[0][0].y, 0, 7, 15);
        put(block.x, e[1][0].z, 5, 1, 22);
        put(block.x, e[1][1].z, 2, 1, 23);
        put(block.x, e[1][0].y, 4, 1, 24);
        put(block.x, e[0][0].z, 0, 7, 25);
        put(block.y, e[1][1].z, 3, 1, 0);
        put_reversed(block.y, e[1][1].z, 5, 2, 1);
        put(block.y, e[0][1].x, 0, 6, 3);
        put(block.y, e[1][0].y, 0, 4, 9);
        put(block.y, e[0][1].y, 0, 6, 13);
        put(block.y, e[1][1].y, 0, 4, 19);
        put(block.y, e[0][1].z, 0, 6, 23);
        put(block.y, e[1][0].z, 0, 3, 29);
        put(block.z, e[1][0].z, 3, 1, 0);
        put(block.z, e[1][0].x, 0, 6, 1);
        put(block.z, e[1][1].x, 0, 6, 7);
        put(block.z, partition, 0, 5, 13);
    }
    else if (mode == 3)
    {
        block.x = 2;
        put(block.x, e[0][0].x, 0, 10, 5);
        put(block.x, e[0][0].y, 0, 10, 15);
        put(block.x, e[0][0].z, 0, 7, 25);
        put(block.y, e[0][0].z, 7, 3, 0);
        put(block.y, e[0][1].x, 0, 5, 3);
        put(block.y, e[0][0].x, 10, 1, 8);
        put(block.y, e[1][0].y, 0, 4, 9);
        put(block.y, e[0][1].y, 0, 4, 13);
        put(block.y, e[0][0].y, 10, 1, 17);
        put(block.y, e[1][1].z, 0, 1, 18);
        put(block.y, e[1][1].y, 0, 4, 19);
        put(block.y, e[0][1].z, 0, 4, 23);
        put(block.y, e[0][0].z, 10, 1, 27);
        put(block.y, e[1][1].z, 1, 1, 28);
        put(block.y, e[1][0].z, 0, 3, 29);
        put(block.z, e[1][0].z, 3, 1, 0);
        put(block.z, e[1][0].x, 0, 5, 1);
        put(block.z, e[1][1].z, 2, 1, 6);
        put(block.z, e[1][1].x, 0, 5, 7);
        put(block.z, e[1][1].z, 3, 1, 12);
        put(block.z, partition, 0, 5, 13);
    }
    else if (mode == 4)
    {
        block.x = 6;
        put(block.x, e[0][0].x, 0, 10, 5);
        put(block.x, e[0][0].y, 0, 10, 15);
        put(block.x, e[0][0].z, 0, 7, 25);
        put(block.y, e[0][0].z, 7, 3, 0);
        put(block.y, e[0][1].x, 0, 4, 3);
        put(block.y, e[0][0].x, 10, 1, 7);
        put(block.y, e[1][1].y, 4, 1, 8);
        put(block.y, e[1][0].y, 0, 4, 9);
        put(block.y, e[0][1].y, 0, 5, 13);
        put(block.y, e[0][0].y, 10, 1, 18);
        put(block.y, e[1][1].y, 0, 4, 19);
        put(block.y, e[0][1].z, 0, 4, 23);
        put(block.y, e[0][0].z, 10, 1, 27);
        put(block.y, e[1][1].z, 1, 1, 28);
        put(block.y, e[1][0].z, 0, 3, 29);
        put(block.z, e[1][0].z, 3, 1, 0);
        put(block.z, e[1][0].x, 0, 4, 1);
        put(block.z, e[1][1].z, 0, 1, 5);
        put(block.z, e[1][1].z, 2, 1, 6);
        put(block.z, e[1][1].x, 0, 4, 7);
        put(block.z, e[1][0].y, 4, 1, 11);
        put(block.z, e[1][1].z, 3, 1, 12);
        put(block.z, partition, 0, 5, 13);
    }
    else if (mode == 5)
    {
        block.x = 10;
        put(block.x, e[0][0].x, 0, 10, 5);
        put(block.x, e[0][0].y, 0, 10, 15);
        put(block.x, e[0][0].z, 0, 7, 25);
        put(block.y, e[0][0].z, 7, 3, 0);
        put(block.y, e[0][1].x, 0, 4, 3);
        put(block.y, e[0][0].x, 10, 1, 7);
        put(block.y, e[1][0].z, 4, 1, 8);
        put(block.y, e[1][0].y, 0, 4, 9);
        put(block.y, e[0][1].y, 0, 4, 13);
        put(block.y, e[0][0].y, 10, 1, 17);
        put(block.y, e[1][1].z, 0, 1, 18);
        put(block.y, e[1][1].y, 0, 4, 19);
        put(block.y, e[0][1].z, 0, 5, 23);
        put(block.y, e[0][0].z, 10, 1, 28);
        put(block.y, e[1][0].z, 0, 3, 29);
        put(block.z, e[1][0].z, 3, 1, 0);
        put(block.z, e[1][0].x, 0, 4, 1);
        put(block.z, e[1][1].z, 1, 2, 5);
        put(block.z, e[1][1].x, 0, 4, 7);
        put_reversed(block.z, e[1][1].z, 4, 2, 11);
        put(block.z, partition, 0, 5, 13);
    }
    else if (mode == 6)
    {
        block.x = 14;
        put(block.x, e[0][0].x, 0, 9, 5);
        put(block.x, e[1][0].z, 4, 1, 14);
        put(block.x, e[0][0].y, 0, 9, 15);
        put(block.x, e[1][0].y, 4, 1, 24);
        put(block.x, e[0][0].z, 0, 7, 25);
        put(block.y, e[0][0].z, 7, 2, 0);
        put(block.y, e[1][1].z, 4, 1, 2);
        put(block.y, e[0][1].x, 0, 5, 3);
        put(block.y, e[1][1].y, 4, 1, 8);
        put(block.y, e[1][0].y, 0, 4, 9);
        put(block.y, e[0][1].y, 0, 5, 13);
        put(block.y, e[1][1].z, 0, 1, 18);
        put(block.y, e[1][1].y, 0, 4, 19);
        put(block.y, e[0][1].z, 0, 5, 23);
        put(block.y, e[1][1].z, 1, 1, 28);
        put(block.y, e[1][0].z, 0, 3, 29);
        put(block.z, e[1][0].z, 3, 1, 0);
        put(block.z, e[1][0].x, 0, 5, 1);
        put(block.z, e[1][1].z, 2, 1, 6);
        put(block.z, e[1][1].x, 0, 5, 7);
        put(block.z, e[1][1].z, 3, 1, 12);
        put(block.z, partition, 0, 5, 13);
    }
    else if (mode == 7)
    {
        block.x = 18;
        put(block.x, e[0][0].x, 0, 8, 5);
        put(block.x, e[1][1].y, 4, 1, 13);
        put(block.x, e[1][0].z, 4, 1, 14);
        put(block.x, e[0][0].y, 0, 8, 15);
        put(block.x, e[1][1].z, 2, 1, 23);
        put(block.x, e[1][0].y, 4, 1, 24);
        put(block.x, e[0][0].z, 0, 7, 25);
        put(block.y, e[0][0].z, 7, 1, 0);
        put(block.y, e[1][1].z, 3, 2, 1);
        put(block.y, e[0][1].x, 0, 6, 3);
        put(block.y, e[1][0].y, 0, 4, 9);
        put(block.y, e[0][1].y, 0, 5, 13);
        put(block.y, e[1][1].z, 0, 1, 18);
        put(block.y, e[1][1].y, 0, 4, 19);
        put(block.y, e[0][1].z, 0, 5, 23);
        put(block.y, e[1][1].z, 1, 1, 28);
        put(block.y, e[1][0].z, 0, 3, 29);
        put(block.z, e[1][0].z, 3, 1, 0);
        put(block.z, e[1][0].x, 0, 6, 1);
        put(block.z, e[1][1].x, 0, 6, 7);
        put(block.z, partition, 0, 5, 13);
    }
    else if (mode == 8)
    {
        block.x = 22;
        put(block.x, e[0][0].x, 0, 8, 5);
        put(block.x, e[1][1].z, 0, 1, 13);
        put(block.x, e[1][0].z, 4, 1, 14);
        put(block.x, e[0][0].y, 0, 8, 15);
        put_reversed(block.x, e[1][0].y, 5, 2, 23);
        put(block.x, e[0][0].z, 0, 7, 25);
        put(block.y, e[0][0].z, 7, 1, 0);
        put(block.y, e[1][1].y, 5, 1, 1);
        put(block.y, e[1][1].z, 4, 1, 2);
        put(block.y, e[0][1].x, 0, 5, 3);
        put(block.y, e[1][1].y, 4, 1, 8);
        put(block.y, e[1][0].y, 0, 4, 9);
        put(block.y, e[0][1].y, 0, 6, 13);
        put(block.y, e[1][1].y, 0, 4, 19);
        put(block.y, e[0][1].z, 0, 5, 23);
        put(block.y, e[1][1].z, 1, 1, 28);
        put(block.y, e[1][0].z, 0, 3, 29);
        put(block.z, e[1][0].z, 3, 1, 0);
        put(block.z, e[1][0].x, 0, 5, 1);
        put(block.z, e[1][1].z, 2, 1, 6);
        put(block.z, e[1][1].x, 0, 5, 7);
        put(block.z, e[1][1].z, 3, 1, 12);
        put(block.z, partition, 0, 5, 13);
    }
    else if (mode == 9)
    {
        block.x = 26;
        put(block.x, e[0][0].x, 0, 8, 5);
        put(block.x, e[1][1].z, 1, 1, 13);
        put(block.x, e[1][0].z, 4, 1, 14);
        put(block.x, e[0][0].y, 0, 8, 15);
        put(block.x, e[1][0].z, 5, 1, 23);
        put(block.x, e[1][0].y, 4, 1, 24);
        put(block.x, e[0][0].z, 0, 7, 25);
        put(block.y, e[0][0].z, 7, 1, 0);
        put_reversed(block.y, e[1][1].z, 5, 2, 1);
        put(block.y, e[0][1].x, 0, 5, 3);
        put(block.y, e[1][1].y, 4, 1, 8);
        put(block.y, e[1][0].y, 0, 4, 9);
        put(block.y, e[0][1].y, 0, 5, 13);
        put(block.y, e[1][1].z, 0, 1, 18);
        put(block.y, e[1][1].y, 0, 4, 19);
        put(block.y, e[0][1].z, 0, 6, 23);
        put(block.y, e[1][0].z, 0, 3, 29);
        put(block.z, e[1][0].z, 3, 1, 0);
        put(block.z, e[1][0].x, 0, 5, 1);
        put(block.z, e[1][1].z, 2, 1, 6);
        put(block.z, e[1][1].x, 0, 5, 7);
        put(block.z, e[1][1].z, 3, 1, 12);
        put(block.z, partition, 0, 5, 13);
    }
    else if (mode == 10)
    {
        block.x = 30;
        put(block.x, e[0][0].x, 0, 6, 5);
        put(block.x, e[1][1].y, 4, 1, 11);
        put(block.x, e[1][1].z, 0, 2, 12);
        put(block.x, e[1][0].z, 4, 1, 14);
        put(block.x, e[0][0].y, 0, 6, 15);
        put(block.x, e[1][0].y, 5, 1, 21);
        put(block.x, e[1][0].z, 5, 1, 22);
        put(block.x, e[1][1].z, 2, 1, 23);
        put(block.x, e[1][0].y, 4, 1, 24);
        put(block.x, e[0][0].z, 0, 6, 25);
        put(block.x, e[1][1].y, 5, 1, 31);
        put(block.y, e[1][1].z, 3, 1, 0);
        put_reversed(block.y, e[1][1].z, 5, 2, 1);
        put(block.y, e[0][1].x, 0, 6, 3);
        put(block.y, e[1][0].y, 0, 4, 9);
        put(block.y, e[0][1].y, 0, 6, 13);
        put(block.y, e[1][1].y, 0, 4, 19);
        put(block.y, e[0][1].z, 0, 6, 23);
        put(block.y, e[1][0].z, 0, 3, 29);
        put(block.z, e[1][0].z, 3, 1, 0);
        put(block.z, e[1][0].x, 0, 6, 1);
        put(block.z, e[1][1].x, 0, 6, 7);
        put(block.z, partition, 0, 5, 13);
    }
}

// ---- modes 11 to 14
[numthreads(64, 1, 1)]
void cs_try_mode_11_14(uint index : SV_GroupIndex, uint3 groupId : SV_GroupID)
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
        uint3 pixel_h = float2half(g_Input.Load(int3(base_x + threadInBlock % 4, base_y + threadInBlock / 4, 0)).xyz);
        shared_temp[index].pixel_hr = half2float(pixel_h);
        shared_temp[index].pixel_lum = dot(shared_temp[index].pixel_hr, RGB2LUM);
        shared_temp[index].pixel_ph = start_quantize(pixel_h);
        shared_temp[index].endPoint_low = shared_temp[index].pixel_ph;
        shared_temp[index].endPoint_high = shared_temp[index].pixel_ph;
        shared_temp[index].endPoint_lum_low = shared_temp[index].pixel_lum;
        shared_temp[index].endPoint_lum_high = shared_temp[index].pixel_lum;
    }
    if (threadInBlock < 8)
        reduce_endpoints(index, 8);
    if (threadInBlock < 4)
        reduce_endpoints(index, 4);
    if (threadInBlock < 2)
        reduce_endpoints(index, 2);
    if (threadInBlock < 1)
        reduce_endpoints(index, 1);

    // the index of the first pixel has one bit less, so it must be in the first half
    if (threadInBlock == 0)
    {
        int2x3 e;
        e[0] = shared_temp[threadBase + 0].endPoint_low;
        e[1] = shared_temp[threadBase + 0].endPoint_high;
        float3 span = e[1] - e[0];
        float span2 = dot(span, span);
        float d = dot(span, shared_temp[threadBase + 0].pixel_ph - e[0]);
        if (span2 > 0.0f && d >= 0.0f && (uint)(d * 63.49999f / span2) > 32)
        {
            shared_temp[index].endPoint_low = e[1];
            shared_temp[index].endPoint_high = e[0];
        }
    }

    // four threads: one mode each
    if (threadInBlock < 4)
    {
        int2x3 e;
        e[0] = shared_temp[threadBase + 0].endPoint_low;
        e[1] = shared_temp[threadBase + 0].endPoint_high;
        float3 span = e[1] - e[0];
        float span2 = dot(span, span);
        uint4 prec = MODE_BITS[threadInBlock + 10];
        int2x3 q = e;
        quantize(q, prec.x);
        bool transformed = MODE_TRANSFORMED[threadInBlock + 10];
        if (transformed)
            q[1] -= q[0];
        int bad;
        finish_quantize(bad, q, prec, transformed);
        start_unquantize(q, prec, transformed);
        unquantize(q, prec.x);

        float error = 0.0f;
        [loop] for (uint j = 0; j < 16; j++)
        {
            float d = dot(span, shared_temp[threadBase + j].pixel_ph - e[0]);
            uint i = (span2 <= 0.0f || d <= 0.0f) ? 0
                   : (d < span2 ? STEP16[(uint)(d * 63.49999f / span2)] : STEP16[63]);
            float3 difference = half2float(palette16(q[0], q[1], i));
            difference -= shared_temp[threadBase + j].pixel_hr;
            error += dot(difference, difference);
        }
        if (bad)
            error = 1e20f;
        shared_temp[index].error = error;
        shared_temp[index].best_mode = threadInBlock + 11;
    }
    if (threadInBlock < 2)
    {
        if (shared_temp[index].error > shared_temp[index + 2].error)
        {
            shared_temp[index].error = shared_temp[index + 2].error;
            shared_temp[index].best_mode = shared_temp[index + 2].best_mode;
        }
    }
    if (threadInBlock < 1)
    {
        if (shared_temp[index].error > shared_temp[index + 1].error)
        {
            shared_temp[index].error = shared_temp[index + 1].error;
            shared_temp[index].best_mode = shared_temp[index + 1].best_mode;
        }
        g_OutBuff[blockID] = uint4(asuint(shared_temp[index].error), shared_temp[index].best_mode, 0, 0);
    }
}

// ---- mode g_mode_id + 1 (1 to 10): one partition per thread
[numthreads(64, 1, 1)]
void cs_try_mode_1_10(uint index : SV_GroupIndex, uint3 groupId : SV_GroupID)
{
    uint blockInGroup = index / 32;
    uint blockID = g_start_block_id + groupId.x * 2 + blockInGroup;
    uint threadBase = blockInGroup * 32;
    uint threadInBlock = index - threadBase;
    if (blockID >= g_num_total_blocks)
        return;
    if (asfloat(g_InBuff[blockID].x) < 0.000001f)
    {
        g_OutBuff[blockID] = g_InBuff[blockID];
        return;
    }
    uint block_y = blockID / g_num_block_x;
    uint block_x = blockID - block_y * g_num_block_x;
    uint base_x = block_x * 4;
    uint base_y = block_y * 4;

    if (threadInBlock < 16)
    {
        uint3 pixel_h = float2half(g_Input.Load(int3(base_x + threadInBlock % 4, base_y + threadInBlock / 4, 0)).xyz);
        shared_temp[index].pixel_hr = half2float(pixel_h);
        shared_temp[index].pixel_lum = dot(shared_temp[index].pixel_hr, RGB2LUM);
        shared_temp[index].pixel_ph = start_quantize(pixel_h);
    }

    if (threadInBlock < 32)
    {
        // darkest and brightest pixel of both parts
        int2x3 e[2];
        e[0][0] = MAX_INT;
        e[0][1] = MIN_INT;
        e[1][0] = MAX_INT;
        e[1][1] = MIN_INT;
        float2 lum[2];
        lum[0].x = MAX_FLOAT;
        lum[0].y = MIN_FLOAT;
        lum[1].x = MAX_FLOAT;
        lum[1].y = MIN_FLOAT;
        uint bits = PARTITION[threadInBlock];
        [loop] for (uint i = 0; i < 16; i++)
        {
            int3 pixel_ph = shared_temp[threadBase + i].pixel_ph;
            float pixel_lum = shared_temp[threadBase + i].pixel_lum;
            if ((bits >> i) & 1)
            {
                if (lum[1].x > pixel_lum)
                {
                    e[1][0] = pixel_ph;
                    lum[1].x = pixel_lum;
                }
                if (lum[1].y < pixel_lum)
                {
                    e[1][1] = pixel_ph;
                    lum[1].y = pixel_lum;
                }
            }
            else
            {
                if (lum[0].x > pixel_lum)
                {
                    e[0][0] = pixel_ph;
                    lum[0].x = pixel_lum;
                }
                if (lum[0].y < pixel_lum)
                {
                    e[0][1] = pixel_ph;
                    lum[0].y = pixel_lum;
                }
            }
        }

        // the index of one pixel per part has one bit less, so it must be in the first half
        float3 span[2];
        float span2[2];
        [unroll] for (uint p = 0; p < 2; p++)
        {
            span[p] = e[p][1] - e[p][0];
            span2[p] = dot(span[p], span[p]);
            float d = dot(span[p], shared_temp[threadBase + (p == 0 ? 0 : FIXUP[threadInBlock])].pixel_ph - e[p][0]);
            if (span2[p] > 0.0f && d >= 0.0f && (uint)(d * 63.49999f / span2[p]) > 32)
            {
                span[p] = -span[p];
                swap(e[p][0], e[p][1]);
            }
        }

        uint4 prec = MODE_BITS[g_mode_id];
        int2x3 q[2] = e;
        quantize(q[0], prec.x);
        quantize(q[1], prec.x);
        bool transformed = MODE_TRANSFORMED[g_mode_id];
        [flatten] if (transformed)
        {
            q[0][1] -= q[0][0];
            q[1][0] -= q[0][0];
            q[1][1] -= q[0][0];
        }
        int bad;
        finish_quantize2(bad, q, MODE_BITS[g_mode_id], MODE_TRANSFORMED[g_mode_id]);
        start_unquantize2(q, MODE_BITS[g_mode_id], MODE_TRANSFORMED[g_mode_id]);
        unquantize(q[0], prec.x);
        unquantize(q[1], prec.x);

        float error = 0.0f;
        [loop] for (uint j = 0; j < 16; j++)
        {
            // "& 31" changes nothing, but the original code has it
            uint3 pixel_rh;
            if ((bits >> j) & 1)
            {
                float d = dot(span[1], shared_temp[threadBase + (j & 31)].pixel_ph - e[1][0]);
                uint i = (span2[1] <= 0.0f || d <= 0.0f) ? 0
                       : (d < span2[1] ? STEP8[(uint)(d * 63.49999f / span2[1])] : STEP8[63]);
                pixel_rh = palette8(q[1][0], q[1][1], i);
            }
            else
            {
                float d = dot(span[0], shared_temp[threadBase + (j & 31)].pixel_ph - e[0][0]);
                uint i = (span2[0] <= 0.0f || d <= 0.0f) ? 0
                       : (d < span2[0] ? STEP8[(uint)(d * 63.49999f / span2[0])] : STEP8[63]);
                pixel_rh = palette8(q[0][0], q[0][1], i);
            }
            float3 difference = half2float(pixel_rh);
            difference -= shared_temp[threadBase + (j & 31)].pixel_hr;
            error += dot(difference, difference);
        }
        if (bad)
            error = 1e20f;
        shared_temp[index].error = error;
        shared_temp[index].best_mode = g_mode_id + 1;
        shared_temp[index].best_partition = threadInBlock;
    }
    if (threadInBlock < 16)
    {
        if (shared_temp[index].error > shared_temp[index + 16].error)
        {
            shared_temp[index].error = shared_temp[index + 16].error;
            shared_temp[index].best_mode = shared_temp[index + 16].best_mode;
            shared_temp[index].best_partition = shared_temp[index + 16].best_partition;
        }
    }
    if (threadInBlock < 8)
    {
        if (shared_temp[index].error > shared_temp[index + 8].error)
        {
            shared_temp[index].error = shared_temp[index + 8].error;
            shared_temp[index].best_mode = shared_temp[index + 8].best_mode;
            shared_temp[index].best_partition = shared_temp[index + 8].best_partition;
        }
    }
    if (threadInBlock < 4)
    {
        if (shared_temp[index].error > shared_temp[index + 4].error)
        {
            shared_temp[index].error = shared_temp[index + 4].error;
            shared_temp[index].best_mode = shared_temp[index + 4].best_mode;
            shared_temp[index].best_partition = shared_temp[index + 4].best_partition;
        }
    }
    if (threadInBlock < 2)
    {
        if (shared_temp[index].error > shared_temp[index + 2].error)
        {
            shared_temp[index].error = shared_temp[index + 2].error;
            shared_temp[index].best_mode = shared_temp[index + 2].best_mode;
            shared_temp[index].best_partition = shared_temp[index + 2].best_partition;
        }
    }
    if (threadInBlock < 1)
    {
        if (shared_temp[index].error > shared_temp[index + 1].error)
        {
            shared_temp[index].error = shared_temp[index + 1].error;
            shared_temp[index].best_mode = shared_temp[index + 1].best_mode;
            shared_temp[index].best_partition = shared_temp[index + 1].best_partition;
        }
        if (asfloat(g_InBuff[blockID].x) > shared_temp[index].error)
            g_OutBuff[blockID] = uint4(asuint(shared_temp[index].error), shared_temp[index].best_mode, shared_temp[index].best_partition, 0);
        else
            g_OutBuff[blockID] = g_InBuff[blockID];
    }
}

// ---- compresses the block with the best mode
[numthreads(64, 1, 1)]
void cs_encode(uint index : SV_GroupIndex, uint3 groupId : SV_GroupID)
{
    uint blockInGroup = index / 32;
    uint blockID = g_start_block_id + groupId.x * 2 + blockInGroup;
    uint threadBase = blockInGroup * 32;
    uint threadInBlock = index - threadBase;
    if (blockID >= g_num_total_blocks)
        return;
    uint block_y = blockID / g_num_block_x;
    uint block_x = blockID - block_y * g_num_block_x;
    uint base_x = block_x * 4;
    uint base_y = block_y * 4;

    if (threadInBlock < 16)
    {
        float3 pixel = g_Input.Load(int3(base_x + threadInBlock % 4, base_y + threadInBlock / 4, 0)).xyz;
        shared_temp[index].pixel_lum = dot(pixel, RGB2LUM);
        shared_temp[index].pixel_ph = start_quantize(float2half(pixel));
    }
    uint mode = g_InBuff[blockID].y;
    uint partition = g_InBuff[blockID].z;
    uint4 block = 0;

    // threads 0 to 15: end points of the first part, 16 to 31: second part
    if (threadInBlock < 32)
    {
        int3 pixel_ph = shared_temp[threadBase + (threadInBlock & 15)].pixel_ph;
        float pixel_lum = shared_temp[threadBase + (threadInBlock & 15)].pixel_lum;
        int3 low, high;
        float lum_low, lum_high;
        if (threadInBlock < 16)
        {
            if (mode > 10)
            {
                low = pixel_ph;
                high = pixel_ph;
                lum_low = pixel_lum;
                lum_high = pixel_lum;
            }
            else
            {
                uint bit = (PARTITION[partition] >> threadInBlock) & 1;
                [flatten] if (bit)
                {
                    low = MAX_INT;
                    high = MIN_INT;
                    lum_low = MAX_FLOAT;
                    lum_high = MIN_FLOAT;
                }
                else
                {
                    low = pixel_ph;
                    high = pixel_ph;
                    lum_low = pixel_lum;
                    lum_high = pixel_lum;
                }
            }
        }
        else
        {
            if (mode <= 10)
            {
                uint bit = (PARTITION[partition] >> (threadInBlock & 15)) & 1;
                [flatten] if (bit == 1)
                {
                    low = pixel_ph;
                    high = pixel_ph;
                    lum_low = pixel_lum;
                    lum_high = pixel_lum;
                }
                else
                {
                    low = MAX_INT;
                    high = MIN_INT;
                    lum_low = MAX_FLOAT;
                    lum_high = MIN_FLOAT;
                }
            }
            else
            {
                low = MAX_INT;
                high = MIN_INT;
                lum_low = MAX_FLOAT;
                lum_high = MIN_FLOAT;
            }
        }
        shared_temp[index].endPoint_low = low;
        shared_temp[index].endPoint_high = high;
        shared_temp[index].endPoint_lum_low = lum_low;
        shared_temp[index].endPoint_lum_high = lum_high;
    }
    uint threadInPart = threadInBlock & 15;
    if (threadInPart < 8)
        reduce_endpoints(index, 8);
    if (threadInPart < 4)
        reduce_endpoints(index, 4);
    if (threadInPart < 2)
        reduce_endpoints(index, 2);
    if (threadInPart < 1)
        reduce_endpoints(index, 1);

    // the index of one pixel per part has one bit less, so it must be in the first half
    if (threadInBlock < 2)
    {
        int3 low = shared_temp[threadBase + threadInBlock * 16].endPoint_low;
        int3 high = shared_temp[threadBase + threadInBlock * 16].endPoint_high;
        uint fixup = 0;
        if (threadInBlock == 1 && mode <= 10)
            fixup = FIXUP[partition];
        float3 span = high - low;
        float span2 = dot(span, span);
        float d = dot(span, shared_temp[threadBase + fixup].pixel_ph - low);
        if (span2 > 0.0f && d >= 0.0f && (uint)(d * 63.49999f / span2) > 32)
            swap(low, high);
        shared_temp[index].endPoint_low = low;
        shared_temp[index].endPoint_high = high;
    }

    // one index per pixel
    if (threadInBlock < 16)
    {
        uint bits;
        if (mode > 10)
            bits = 0;
        else
            bits = PARTITION[partition];
        float3 span;
        float d;
        if ((bits >> threadInBlock) & 1)
        {
            span = shared_temp[threadBase + 1].endPoint_high - shared_temp[threadBase + 1].endPoint_low;
            d = dot(span, shared_temp[index].pixel_ph - shared_temp[threadBase + 1].endPoint_low);
        }
        else
        {
            span = shared_temp[threadBase + 0].endPoint_high - shared_temp[threadBase + 0].endPoint_low;
            d = dot(span, shared_temp[index].pixel_ph - shared_temp[threadBase + 0].endPoint_low);
        }
        float span2 = dot(span, span);
        if (mode > 10)
        {
            uint i = (span2 <= 0.0f || d <= 0.0f) ? 0
                   : (d < span2 ? STEP16[(uint)(d * 63.49999f / span2)] : STEP16[63]);
            if (threadInBlock == 0)
                block.z = i << 1;
            else if (threadInBlock < 8)
                block.z = i << (threadInBlock * 4);
            else
                block.w = i << ((threadInBlock - 8) * 4);
        }
        else
        {
            uint i = (span2 <= 0.0f || d <= 0.0f) ? 0
                   : (d < span2 ? STEP8[(uint)(d * 63.49999f / span2)] : STEP8[63]);
            uint fixup = FIXUP[partition];
            int2 offset = int2(fixup != 2, fixup == 15);
            if (threadInBlock == 0)
                block.z = i << 18;
            else if (threadInBlock < 3)
                block.z = i << (20 + (threadInBlock - 1) * 3);
            else [branch] if (threadInBlock < 5)
                block.z = i << (25 + (threadInBlock - 3) * 3 + offset.x);
            else if (threadInBlock == 5)
            {
                block.w = i >> !offset.x;
                if (!offset.x)
                    block.z = i << 31;
            }
            else if (threadInBlock < 9)
                block.w = i << (2 + (threadInBlock - 6) * 3 + offset.x);
            else
                block.w = i << (11 + (threadInBlock - 9) * 3 + offset.y);
        }
        shared_temp[index].pixel_hr.xy = asfloat(block.zw);
    }
    if (threadInBlock < 8)
        shared_temp[index].pixel_hr.xy = asfloat(asuint(shared_temp[index].pixel_hr.xy) | asuint(shared_temp[index + 8].pixel_hr.xy));
    if (threadInBlock < 4)
        shared_temp[index].pixel_hr.xy = asfloat(asuint(shared_temp[index].pixel_hr.xy) | asuint(shared_temp[index + 4].pixel_hr.xy));
    if (threadInBlock < 2)
        shared_temp[index].pixel_hr.xy = asfloat(asuint(shared_temp[index].pixel_hr.xy) | asuint(shared_temp[index + 2].pixel_hr.xy));
    if (threadInBlock < 1)
        block.zw = asuint(shared_temp[index].pixel_hr.xy) | asuint(shared_temp[index + 1].pixel_hr.xy);

    // thread 2: first part, thread 3: second part
    bool transformed = MODE_TRANSFORMED[mode - 1];
    uint4 prec = MODE_BITS[mode - 1];
    if (threadInBlock == 2)
    {
        int2x3 q;
        q[0] = shared_temp[threadBase + 0].endPoint_low;
        q[1] = shared_temp[threadBase + 0].endPoint_high;
        quantize(q, prec.x);
        if (transformed)
            q[1] -= q[0];
        shared_temp[index].endPoint_low = q[0];
        shared_temp[index].endPoint_high = q[1];
    }
    if (threadInBlock == 3)
    {
        int3 first = shared_temp[threadBase + 2].endPoint_low;
        int2x3 q;
        q[0] = shared_temp[threadBase + 1].endPoint_low;
        q[1] = shared_temp[threadBase + 1].endPoint_high;
        if (mode <= 10)
        {
            quantize(q, prec.x);
            if (transformed)
            {
                q[0] -= first;
                q[1] -= first;
            }
            shared_temp[index].endPoint_low = q[0];
            shared_temp[index].endPoint_high = q[1];
        }
    }

    if (threadInBlock < 2)
    {
        int2x3 q;
        q[0] = shared_temp[index + 2].endPoint_low;
        q[1] = shared_temp[index + 2].endPoint_high;
        if (threadInBlock == 0)
        {
            int bad;
            if (mode > 10)
                finish_quantize(bad, q, prec, transformed);
            else
                finish_first(q, prec, transformed);
        }
        else
        {
            if (mode <= 10)
                finish_second(q, prec, transformed);
        }
        shared_temp[index].endPoint_low = q[0];
        shared_temp[index].endPoint_high = q[1];
    }

    if (threadInBlock == 0)
    {
        int2x3 q[2];
        q[0][0] = shared_temp[threadBase + 0].endPoint_low;
        q[0][1] = shared_temp[threadBase + 0].endPoint_high;
        q[1][0] = shared_temp[threadBase + 1].endPoint_low;
        q[1][1] = shared_temp[threadBase + 1].endPoint_high;
        if (mode > 10)
            pack_block(block, q[0], mode);
        else
            pack_block2(block, q, mode, partition);
        uint width = g_tex_width / 4;
        g_OutTex[uint2(blockID % width, blockID / width)] = block;
    }
}

technique TryModeG10
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_try_mode_11_14();
    }
}

technique TryModeLE10
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_try_mode_1_10();
    }
}

technique Encode
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_encode();
    }
}
