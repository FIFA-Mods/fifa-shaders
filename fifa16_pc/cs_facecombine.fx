// cs_facecombine.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

// puts position and tangent (same layout as the output of cs_faceskin.fx) and the normal into one vertex buffer
// the original only tells the size of an element: 24 bytes
struct VERTEX
{
    float3 position;
    float3 tangent;
};
StructuredBuffer<VERTEX> postan;
StructuredBuffer<float3> inNormal;
RWByteAddressBuffer outputvb;

// size of an output vertex: position at 0, normal at 12, tangent at 24
static const uint STRIDE = 36;

[numthreads(64, 1, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    VERTEX v = postan[id.x];
    outputvb.Store3(id.x * STRIDE, asuint(v.position));
    outputvb.Store3(id.x * STRIDE + 12, asuint(normalize(inNormal[id.x])));
    outputvb.Store3(id.x * STRIDE + 24, asuint(v.tangent));
}

technique SIMPLECLOTH_SKINNING
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
