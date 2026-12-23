// cs_vertexnormal.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

// normal of a vertex = sum of the normals of its faces
// the original only tells the size of an element: 64 bytes
struct ADJACENCY
{
    uint count;
    uint faces[15];
};
StructuredBuffer<ADJACENCY> adjInfo;
StructuredBuffer<float3> faceNormals;
RWStructuredBuffer<float3> outNormals;

[numthreads(64, 1, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    ADJACENCY adjacency = adjInfo[id.x];
    float3 normal = 0.0f;
    for (uint i = 0; i < adjacency.count; i++)
        normal += faceNormals[adjacency.faces[i]];
    outNormals[id.x] = normalize(normal);
}

technique SIMPLECLOTH_SKINNING
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
