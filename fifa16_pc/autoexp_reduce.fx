// autoexp_reduce.fx
// build: tools/fxtool.py build (D3DCompiler_47) - output is byte-identical to the FIFA 16 .fxo

Texture2D tex;

// x = sum of the weighted log luminance, y = sum of the weights
RWStructuredBuffer<float2> buff;

cbuffer CenterWeightParams
{
    uint centerWeighted = 0;
    float centerDist = 0.5f;
    float centerWeight = 1.0f;
    float2 centerTarget = { 0.0f, 0.0f };
};

cbuffer Data
{
    uint texWidth;
    uint texHeight;
};

cbuffer PerPass
{
    uint numElements;
};

groupshared float2 values[512];

// adds up all values of the group, the result is in values[0]
void reduce_group(uint index)
{
    GroupMemoryBarrierWithGroupSync();
    for (uint step = 256; step > 0; step >>= 1)
    {
        if (index < step)
            values[index] += values[index + step];
        GroupMemoryBarrierWithGroupSync();
    }
}

// the luminance is in the alpha channel
float log_luminance(uint2 pos)
{
    return log(tex.Load(int3(pos, 0)).w + 0.00002f);
}

// 1 at centerTarget, falls to 0 at the distance centerDist
float center_weight(float2 uv, float2 aspect)
{
    float2 p = (uv * 2.0f - 1.0f - centerTarget) * aspect;
    float w = cos(saturate(length(p) / centerDist) * 3.14159265f) * 0.5f + 0.5f;
    return max(saturate(w * centerWeight), 0.00001f);
}

// every thread reads two pixels
[numthreads(512, 1, 1)]
void cs_first(uint index : SV_GroupIndex, uint3 groupId : SV_GroupID)
{
    uint first = groupId.x * 1024 + index;
    uint second = first + 512;
    uint2 pos1 = uint2(first % texWidth, first / texWidth);
    uint2 pos2 = uint2(second % texWidth, second / texWidth);

    float a = log_luminance(pos1);
    float b = log_luminance(pos2);
    float weight = 2.0f;
    if (centerWeighted)
    {
        float2 size = float2(texWidth, texHeight);
        float2 uv1 = pos1 / size;
        float2 uv2 = pos2 / size;
        float2 aspect = float2(size.x / size.y, 1.0f);
        float w1 = center_weight(uv1, aspect);
        float w2 = center_weight(uv2, aspect);
        a *= w1;
        b *= w2;
        weight = w1 + w2;
    }
    values[index] = float2(a + b, weight);

    reduce_group(index);
    if (index == 0)
        buff[groupId.x] = values[0];
}

// every thread reads two results of the previous pass
[numthreads(512, 1, 1)]
void cs_second(uint index : SV_GroupIndex, uint3 groupId : SV_GroupID)
{
    uint first = groupId.x * 1024 + index;
    uint second = first + 512;
    float2 a = first < numElements ? buff[first] : 0.0f;
    float2 b = second < numElements ? buff[second] : 0.0f;
    values[index] = a + b;

    reduce_group(index);
    if (index == 0)
        buff[groupId.x] = values[0];
}

technique AUTOEXP_FIRSTREDUCE
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_first();
    }
}

technique AUTOEXP_SECONDREDUCE
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_second();
    }
}
