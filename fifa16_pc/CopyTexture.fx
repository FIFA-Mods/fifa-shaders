// CopyTexture.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

Texture2D srcTex;
RWTexture2D<float4> dstTex;

cbuffer Params
{
    uint g_srcOriginX;
    uint g_srcOriginY;
};

// used by copy/P0/ComputeShader
[numthreads(8, 8, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    dstTex[id.xy] = srcTex[id.xy + uint2(g_srcOriginX, g_srcOriginY)];
}

technique copy
{
    pass P0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
