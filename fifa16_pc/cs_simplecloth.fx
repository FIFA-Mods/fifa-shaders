// cs_simplecloth.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

// the original only tells the size of an element: 80 bytes
struct BIND_VERTEX
{
    float4 position;    // w is not used, the same for normal and tangent
    float4 normal;
    float4 tangent;
    float4 weight;
    uint4 index;
};
StructuredBuffer<BIND_VERTEX> bindvb;

// the original only tells the size of an element: 48 bytes, read as four times three numbers (three axes and the position)
struct BONE
{
    float3x4 transform;
};
StructuredBuffer<BONE> boneTransforms;
RWByteAddressBuffer outputvb;

// size of an output vertex: position at 0, normal at 12, tangent at 24
static const uint STRIDE = 44;

[numthreads(64, 1, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    BIND_VERTEX v = bindvb[id.x];
    float4x3 m = transpose(boneTransforms[v.index.x].transform * v.weight.x + boneTransforms[v.index.y].transform * v.weight.y
                         + boneTransforms[v.index.z].transform * v.weight.z + boneTransforms[v.index.w].transform * v.weight.w);
    outputvb.Store3(id.x * STRIDE, asuint(mul(float4(v.position.xyz, 1.0f), m)));
    outputvb.Store3(id.x * STRIDE + 12, asuint(mul(v.normal.xyz, (float3x3)m)));
    outputvb.Store3(id.x * STRIDE + 24, asuint(mul(v.tangent.xyz, (float3x3)m)));
}

technique SIMPLECLOTH_SKINNING
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
