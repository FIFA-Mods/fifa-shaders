// DXTEncode.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

// texture compression: every thread writes one block of 4 x 4 pixels
Texture2D srcTex;
RWTexture2D<uint4> dstTex;

cbuffer Params
{
    uint g_insetEndpoints;
    uint g_endpointSearch;
    uint g_fastSolidColor;
    uint g_testBlockColors;
    uint g_extendSearch_Min;
    uint g_extendSearch_Max;
    uint g_earlyOutError;
    uint g_srcOriginX;
    uint g_srcOriginY;
};

struct COLOR_BLOCK
{
    float3 pixels[16];
    float3 minimum;
    float3 maximum;
    uint colors[16];        // different colours of the block in 565 format
    uint counts[16];        // number of pixels with this colour, only written
    uint numColors;
};

struct CHANNEL_BLOCK
{
    float pixels[16];
    float minimum;
    float maximum;          // not used
};

groupshared COLOR_BLOCK colorBlocks[64];
groupshared CHANNEL_BLOCK channelBlocks[64];

void load_color(uint block, uint2 id, out float3 minimum, out float3 maximum)
{
    minimum = 1.0f;
    maximum = 0.0f;
    uint2 origin = id * 4 + uint2(g_srcOriginX, g_srcOriginY);
    [loop] for (uint y = 0; y < 4; y++)
    {
        [loop] for (uint x = 0; x < 4; x++)
        {
            float3 pixel = srcTex.Load(int3(origin + uint2(x, y), 0)).xyz;
            minimum = min(minimum, pixel.xyz);
            maximum = max(maximum, pixel.xyz);
            colorBlocks[block].pixels[y * 4 + x] = pixel.xyz;
        }
    }
    colorBlocks[block].minimum = minimum;
    colorBlocks[block].maximum = maximum;
}

void load_color_alpha(uint block, uint2 id, out float3 minimum, out float3 maximum, out float minAlpha, out float maxAlpha)
{
    minimum = 1.0f;
    maximum = 0.0f;
    minAlpha = 1.0f;
    maxAlpha = 0.0f;
    uint2 origin = id * 4 + uint2(g_srcOriginX, g_srcOriginY);
    [loop] for (uint y = 0; y < 4; y++)
    {
        [loop] for (uint x = 0; x < 4; x++)
        {
            float4 pixel = srcTex.Load(int3(origin + uint2(x, y), 0));
            float4 low = min(float4(minimum, minAlpha), pixel);
            float4 high = max(float4(maximum, maxAlpha), pixel);
            minimum = low.xyz;
            minAlpha = low.w;
            maximum = high.xyz;
            maxAlpha = high.w;
            colorBlocks[block].pixels[y * 4 + x] = pixel.xyz;
            channelBlocks[block].pixels[y * 4 + x] = pixel.w;
        }
    }
    colorBlocks[block].minimum = minimum;
    colorBlocks[block].maximum = maximum;
    channelBlocks[block].minimum = minAlpha;
}

void load_channel(uint block, uint2 id, uniform uint channel, out float minimum, out float maximum)
{
    minimum = 1.0f;
    maximum = 0.0f;
    uint2 origin = id * 4 + uint2(g_srcOriginX, g_srcOriginY);
    [loop] for (uint y = 0; y < 4; y++)
    {
        [loop] for (uint x = 0; x < 4; x++)
        {
            float pixel = srcTex.Load(int3(origin + uint2(x, y), 0))[channel];
            minimum = min(minimum, pixel);
            maximum = max(maximum, pixel);
            channelBlocks[block].pixels[y * 4 + x] = pixel;
        }
    }
    channelBlocks[block].minimum = minimum;
}

// end colours of a block in 565 format and the sum of the errors of all pixels
struct ENDPOINTS
{
    uint color0;
    uint color1;
    uint error;
};

uint3 unpack_565(uint c)
{
    return uint3((c >> 11) & 31, (c >> 5) & 63, c & 31);
}

float3 to_float(uint c)
{
    return unpack_565(c) / float3(31.0f, 63.0f, 31.0f);
}

uint pack_565(uint3 c)
{
    return (c.x << 11) | (c.y << 5) | c.z;
}

uint color_distance(float3 a, float3 b)
{
    return (uint)(length(a - b) * 65535.0f);
}

uint palette_error(uint block, float3 c0, float3 c1, float3 c2, float3 c3)
{
    uint error = 0;
    [loop] for (uint i = 0; i < 16; i++)
    {
        float3 pixel = colorBlocks[block].pixels[i];
        uint d0 = color_distance(pixel, c0);
        uint d1 = color_distance(pixel, c1);
        uint d2 = color_distance(pixel, c2);
        uint d3 = color_distance(pixel, c3);
        error += min(min(d0, d1), min(d2, d3));
    }
    return error;
}

uint block_error(uint block, uint color0, uint color1)
{
    float3 c0 = to_float(color0);
    float3 c1 = to_float(color1);
    return palette_error(block, c0, c1, (2.0f * c0 + c1) / 3.0f, (c0 + 2.0f * c1) / 3.0f);
}

ENDPOINTS better(ENDPOINTS a, ENDPOINTS b)
{
    if (a.error < b.error)
        b = a;
    return b;
}

// lists the different colours of the block
void find_colors(uint block)
{
    colorBlocks[block].numColors = 0;
    [loop] for (uint i = 0; i < 16; i++)
    {
        uint color = pack_565((uint3)round(colorBlocks[block].pixels[i] * float3(31.0f, 63.0f, 31.0f)));
        uint index = colorBlocks[block].numColors;
        [loop] for (uint j = 0; j < index; j++)
        {
            if (color == colorBlocks[block].colors[j])
            {
                colorBlocks[block].counts[j]++;
                index = j;
                break;
            }
        }
        if (index == colorBlocks[block].numColors)
        {
            colorBlocks[block].colors[index] = color;
            colorBlocks[block].counts[index] = 1;
            colorBlocks[block].numColors++;
        }
    }
}

bool limit_reached(uint tests, inout uint maxTests)
{
    return tests > maxTests;
}

// tries pairs of the colours in the block, returns the error
uint test_block_colors(uint block, uint maxTests, out uint color0, out uint color1)
{
    color0 = 0;
    color1 = 0;
    uint error = 0x7fffffff;
    uint tests = 0;
    uint numColors = colorBlocks[block].numColors;
    [loop] for (uint i = 1; i < numColors; i++)
    {
        uint a = colorBlocks[block].colors[i];
        [loop] for (uint j = 0; j < i; j++)
        {
            uint b = colorBlocks[block].colors[j];
            uint c0 = max(a, b);
            uint c1 = min(a, b);
            uint e = block_error(block, c0, c1);
            if (e < error)
            {
                error = e;
                color0 = c0;
                color1 = c1;
            }
            tests++;
            if (limit_reached(tests, maxTests))
                return error;
        }
    }
    return error;
}

ENDPOINTS find_endpoints(uint block, float3 minimum, float3 maximum)
{
    ENDPOINTS best;
    best.color0 = pack_565((uint3)(maximum * float3(31.0f, 63.0f, 31.0f)));
    best.color1 = pack_565((uint3)(minimum * float3(31.0f, 63.0f, 31.0f)));
    best.error = block_error(block, best.color0, best.color1);

    // range made smaller by 1/16 on both sides
    if (g_insetEndpoints)
    {
        float3 inset = (maximum - minimum) / 16.0f;
        float3 a = ceil((maximum - inset) * 255.0f) / 255.0f;
        float3 b = floor((minimum + inset) * 255.0f) / 255.0f;
        ENDPOINTS e;
        e.color0 = pack_565((uint3)round(a * float3(31.0f, 63.0f, 31.0f)));
        e.color1 = pack_565((uint3)round(b * float3(31.0f, 63.0f, 31.0f)));
        e.error = block_error(block, e.color0, e.color1);
        best = better(e, best);
    }

    if (g_endpointSearch)
    {
        find_colors(block);
        if (g_fastSolidColor)
        {
            if (colorBlocks[block].numColors == 1)
            {
                ENDPOINTS e;
                e.color0 = colorBlocks[block].colors[0];
                e.color1 = e.color0;
                float3 c = to_float(e.color0);
                e.error = palette_error(block, c, c, c, c);
                best = better(e, best);
            }
            if (colorBlocks[block].numColors == 2)
            {
                uint a = colorBlocks[block].colors[0];
                uint b = colorBlocks[block].colors[1];
                ENDPOINTS e;
                e.color0 = max(a, b);
                e.color1 = min(a, b);
                e.error = block_error(block, e.color0, e.color1);
                best = better(e, best);
            }
        }
        if (g_testBlockColors)
        {
            ENDPOINTS e;
            e.error = test_block_colors(block, g_testBlockColors, e.color0, e.color1);
            best = better(e, best);
        }
    }

    // tries larger values for the first colour
    if (g_extendSearch_Max)
    {
        uint3 first = unpack_565(best.color0);
        uint3 last = min(first + g_extendSearch_Max, uint3(31, 63, 31));
        [loop] for (uint r = first.x; r < last.x; r++)
        {
            [loop] for (uint g = first.y; g < last.y; g++)
            {
                [loop] for (uint b = first.z; b < last.z; b++)
                {
                    uint c = pack_565(uint3(r, g, b));
                    if (c > best.color1)
                    {
                        uint error = block_error(block, c, best.color1);
                        if (error < best.error)
                        {
                            best.error = error;
                            best.color0 = c;
                        }
                    }
                }
            }
        }
    }

    // tries smaller values for the second colour
    if (g_extendSearch_Min)
    {
        uint3 last = unpack_565(best.color1);
        uint3 first = max((int3)last - (int)last.x, 0);     // red instead of g_extendSearch_Min
        [loop] for (uint r = first.x; r < last.x; r++)
        {
            [loop] for (uint g = first.y; g < last.y; g++)
            {
                [loop] for (uint b = first.z; b < last.z; b++)
                {
                    uint c = pack_565(uint3(r, g, b));
                    if (c < best.color0)
                    {
                        uint error = block_error(block, best.color0, c);
                        if (error < best.error)
                        {
                            best.error = error;
                            best.color1 = c;
                        }
                    }
                }
            }
        }
    }
    return best;
}

// two bits per pixel: position between the two colours
uint color_indices(uint block, ENDPOINTS e)
{
    float3 pixels[16] = colorBlocks[block].pixels;
    float3 c1 = to_float(e.color1);
    float3 c0 = to_float(e.color0);
    float3 dir = c0 - c1;
    float3 start = c0 + dir / 6.0f;
    dir /= dot(dir, dir);
    uint indices = 0;
    [unroll] for (uint i = 0; i < 16; i++)
        indices += (uint)(saturate(dot(start - pixels[i], dir)) * 3.0f) * (1u << (2 * i));
    // order of the format: 0, 2, 3, 1
    uint high = indices & 0x55555555;
    uint low = (indices >> 1) & 0x55555555;
    high ^= low;
    return (high << 1) + low;
}

uint2 encode_color(uint block, float3 minimum, float3 maximum)
{
    ENDPOINTS e = find_endpoints(block, minimum, maximum);
    return uint2(e.color0 | (e.color1 << 16), color_indices(block, e));
}

// BC4: two values with 8 bits and three bits per pixel
uint2 encode_channel(uint block, float minimum, float maximum)
{
    uint first = (uint)(maximum * 255.0f);
    uint last = (uint)(minimum * 255.0f);
    if (last == 255)
        last = 254;
    if (first == last)
        first = last + 1;
    uint2 result;
    result.x = (last << 8) | (first & 0xff);
    float start = first / 255.0f;
    float scale = 7.0f / (last / 255.0f - start);
    uint bits[2];
    [unroll] for (int k = 0; k < 2; k++)
    {
        bits[k] = 0;
        [loop] for (int i = 0; i < 8; i++)
        {
            uint index = (uint)(round((channelBlocks[block].pixels[k * 8 + i] - start) * scale) + 1.0f);
            if (index == 1)
                index = 0;
            if (index == 8)
                index = 1;
            bits[k] |= index << (i * 3);
        }
    }
    result.x |= bits[0] << 16;
    result.y = (bits[0] >> 16) & 0xff;
    result.y |= bits[1] << 8;
    return result;
}

[numthreads(8, 8, 1)]
void cs_bc1(uint3 inGroup : SV_GroupThreadID, uint3 id : SV_DispatchThreadID)
{
    uint block = inGroup.x * 8 + inGroup.y;
    float3 minimum, maximum;
    load_color(block, id.xy, minimum, maximum);
    uint2 color = encode_color(block, minimum, maximum);
    dstTex[id.xy] = uint4(color.x & 0xffff, color.x >> 16, color.y & 0xffff, color.y >> 16);
}

[numthreads(8, 8, 1)]
void cs_bc2(uint3 inGroup : SV_GroupThreadID, uint3 id : SV_DispatchThreadID)
{
    uint block = inGroup.x * 8 + inGroup.y;
    float3 minimum, maximum;
    float minAlpha, maxAlpha;
    load_color_alpha(block, id.xy, minimum, maximum, minAlpha, maxAlpha);
    uint2 color = encode_color(block, minimum, maximum);
    // four bits alpha per pixel
    uint2 alpha = 0;
    [unroll] for (uint k = 0; k < 2; k++)
        [loop] for (uint i = 0; i < 8; i++)
            alpha[k] |= (uint)round(channelBlocks[block].pixels[k * 8 + i] * 15.0f) << (i * 4);
    dstTex[id.xy] = uint4(alpha, color);
}

[numthreads(8, 8, 1)]
void cs_bc3(uint3 inGroup : SV_GroupThreadID, uint3 id : SV_DispatchThreadID)
{
    uint block = inGroup.x * 8 + inGroup.y;
    float3 minimum, maximum;
    float minAlpha, maxAlpha;
    load_color_alpha(block, id.xy, minimum, maximum, minAlpha, maxAlpha);
    uint2 color = encode_color(block, minimum, maximum);
    uint2 alpha = encode_channel(block, minAlpha, maxAlpha);
    dstTex[id.xy] = uint4(alpha, color);
}

[numthreads(8, 8, 1)]
void cs_bc4(uint3 inGroup : SV_GroupThreadID, uint3 id : SV_DispatchThreadID)
{
    uint block = inGroup.x * 8 + inGroup.y;
    float minimum, maximum;
    load_channel(block, id.xy, 0, minimum, maximum);
    uint2 red = encode_channel(block, minimum, maximum);
    dstTex[id.xy] = uint4(red.x & 0xffff, red.x >> 16, red.y & 0xffff, red.y >> 16);
}

[numthreads(8, 8, 1)]
void cs_bc5(uint3 inGroup : SV_GroupThreadID, uint3 id : SV_DispatchThreadID)
{
    uint block = inGroup.x * 8 + inGroup.y;
    float minimum, maximum;
    load_channel(block, id.xy, 0, minimum, maximum);
    uint2 red = encode_channel(block, minimum, maximum);
    load_channel(block, id.xy, 1, minimum, maximum);
    uint2 green = encode_channel(block, minimum, maximum);
    dstTex[id.xy] = uint4(red, green);
}

technique BC1
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_bc1();
    }
}

technique BC2
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_bc2();
    }
}

technique BC3
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_bc3();
    }
}

technique BC4
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_bc4();
    }
}

technique BC5
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_bc5();
    }
}
