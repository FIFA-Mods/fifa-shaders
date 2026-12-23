// cs_simplecloth_anchor.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

// like cs_simplecloth.fx, but parts of the cloth can be fixed to the body
Texture2D SkinningTexture : register(t3);

// the original only tells the size of an element: 80 bytes
struct BIND_VERTEX
{
    float4 position;    // w is not used, the same for normal and tangent
    float4 normal;
    float4 tangent;
    float4 weight;
    uint4 index;
};
StructuredBuffer<BIND_VERTEX> bindvb : register(t0);

// the original only tells the size of an element: 48 bytes, read as four times three numbers (three axes and the position)
struct BONE
{
    float3x4 transform;
};
StructuredBuffer<BONE> boneTransforms : register(t1);

// the original only tells the size of an element: 12 bytes
struct BODY_WEIGHTS
{
    uint index01;       // two bones, 16 bits each
    uint index23;
    uint weight;        // four weights, 8 bits each
};
StructuredBuffer<BODY_WEIGHTS> defaultWeights : register(t2);
RWByteAddressBuffer outputvb;

cbuffer ConstantsBuffer
{
    uint skinningIndex;
};

// size of an output vertex: position at 0, normal at 12, tangent at 24, at 40: 0 = follows the cloth, 1 = follows the body
static const uint STRIDE = 44;

// SkinningTexture has one line per player and three texels per bone
void add_bone(inout float3x4 m, inout float total, uint texel, float weight)
{
    [unroll] for (uint row = 0; row < 3; row++)
        m[row] += SkinningTexture.Load(int3(texel + row, skinningIndex, 0)) * weight;
    total += weight;
}

[numthreads(64, 1, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    BIND_VERTEX v = bindvb[id.x];
    float amount = asfloat(outputvb.Load(id.x * STRIDE + 40));

    // moved by the cloth
    float3x4 a = boneTransforms[v.index.x].transform;
    float3x4 b = boneTransforms[v.index.y].transform;
    float3x4 c = boneTransforms[v.index.z].transform;
    float3x4 d = boneTransforms[v.index.w].transform;
    float3x4 m = a * v.weight.x + b * v.weight.y + c * v.weight.z + d * v.weight.w;

    // moved by the body
    if (amount > 0.0f)
    {
        BODY_WEIGHTS w = defaultWeights[id.x];
        uint4 index = uint4(w.index01 & 0xffff, w.index01 >> 16, w.index23 & 0xffff, w.index23 >> 16);
        float4 weight = uint4(w.weight & 0xff, (w.weight >> 8) & 0xff, (w.weight >> 16) & 0xff, w.weight >> 24) / 255.0f;
        uint4 texel = index * 3;
        float3x4 body = 0.0f;
        float total = 0.0f;
        add_bone(body, total, texel.x, weight.x);
        add_bone(body, total, texel.y, weight.y);
        add_bone(body, total, texel.z, weight.z);
        add_bone(body, total, texel.w, weight.w);
        body /= total;
        [unroll] for (int i = 0; i < 3; i++)
            m[i] = lerp(m[i], body[i], amount);
    }

    float4x3 world = transpose(m);
    float3 position = mul(float4(v.position.xyz, 1.0f), world);
    float3 normal = mul(float4(v.normal.xyz, 0.0f), world);
    float3 tangent = mul(float4(v.tangent.xyz, 0.0f), world);
    outputvb.Store3(id.x * STRIDE, asuint(position));
    outputvb.Store3(id.x * STRIDE + 12, asuint(normal));
    outputvb.Store3(id.x * STRIDE + 24, asuint(tangent));
}

technique SIMPLECLOTH_SKINNING
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
