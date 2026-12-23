// cs_faceskin.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

Texture2D SkinningTexture : register(t2);

// face in its original pose, six bones per vertex
// the original only tells the size of an element: 72 bytes
struct BIND_VERTEX
{
    float3 position;
    float3 tangent;
    float4 weight;
    uint4 index;
    float2 weight2;
    uint2 index2;
};
StructuredBuffer<BIND_VERTEX> bindvb : register(t0);
StructuredBuffer<uint4> playeridxbuffer : register(t1);     // x = line of the player in SkinningTexture

// the original only tells the size of an element: 24 bytes
struct VERTEX
{
    float3 position;
    float3 tangent;
};
RWStructuredBuffer<VERTEX> outVerts;

// SkinningTexture has one line per player and three texels per bone
float4x3 bone_matrix(uint texel, uint playerIndex)
{
    float3x4 m;
    m[0] = SkinningTexture.Load(int3(texel, playerIndex, 0));
    m[1] = SkinningTexture.Load(int3(texel + 1, playerIndex, 0));
    m[2] = SkinningTexture.Load(int3(texel + 2, playerIndex, 0));
    return transpose(m);
}

[numthreads(64, 1, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    uint playerIndex = playeridxbuffer[0].x;
    BIND_VERTEX v = bindvb[id.x];
    uint4 texel = v.index * 3;
    uint2 texel2 = v.index2 * 3;
    float4x3 m = bone_matrix(texel.x, playerIndex) * v.weight.x + bone_matrix(texel.y, playerIndex) * v.weight.y
               + bone_matrix(texel.z, playerIndex) * v.weight.z + bone_matrix(texel.w, playerIndex) * v.weight.w
               + bone_matrix(texel2.x, playerIndex) * v.weight2.x + bone_matrix(texel2.y, playerIndex) * v.weight2.y;
    VERTEX o;
    o.position = mul(float4(v.position, 1.0f), m);
    o.tangent = mul(v.tangent, (float3x3)m);
    outVerts[id.x] = o;
}

technique SIMPLECLOTH_SKINNING
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
