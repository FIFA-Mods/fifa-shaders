// cs_facenormal.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

// one normal per face
// the original only tells the size of an element: 24 bytes
struct VERTEX
{
    float3 position;
    float3 tangent;
};
StructuredBuffer<uint4> faceIndex;      // four corners
StructuredBuffer<VERTEX> vertices;
RWStructuredBuffer<float3> outNormals;

[numthreads(64, 1, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    uint4 face = faceIndex[id.x];
    float3 a = vertices[face.x].position;
    float3 b = vertices[face.y].position;
    float3 d = vertices[face.w].position;
    outNormals[id.x] = cross(normalize(b - a), normalize(d - a));
}

technique SIMPLECLOTH_SKINNING
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
