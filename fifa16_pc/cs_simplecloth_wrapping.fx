// cs_simplecloth_wrapping.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

// one bone per triangle of the simulated cloth
StructuredBuffer<float4> simPoints;     // xyz = position
StructuredBuffer<uint2> clothTris;      // three points, 16 bits each

// the original only tells the size of an element: 48 bytes
struct BONE
{
    row_major float4x3 transform;
};
StructuredBuffer<BONE> invBindTransforms;
RWStructuredBuffer<BONE> outBones;

[numthreads(64, 1, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    uint2 tri = clothTris[id.x];
    float3 a = simPoints[tri.x & 0xffff].xyz;
    float3 b = simPoints[tri.x >> 16].xyz;
    float3 c = simPoints[tri.y & 0xffff].xyz;

    // the triangle as matrix: two edges, normal and first corner
    float3 x = b - a;
    float3 z = c - a;
    float3 y = normalize(cross(x, z));
    if (any(isnan(y)))      // triangle without area
        y = float3(0.0f, 1.0f, 0.0f);

    float4x3 inv = invBindTransforms[id.x].transform;
    float4x4 bind = float4x4(float4(inv[0], 0.0f), float4(inv[1], 0.0f), float4(inv[2], 0.0f), float4(inv[3], 1.0f));
    outBones[id.x].transform = mul(bind, float4x3(x, y, z, a));
}

technique SIMPLECLOTH_SIM_BONE_TRANSFORMS
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
