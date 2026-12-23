// glare_occlusion.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

float4x4 Projection : PROJECTION;
float4x4 View : VIEW;
float4x4 ViewProjection : VIEWPROJECTION;
float4 GlareParams : global;

cbuffer GlarePositionBuffer
{
    float4 GlarePosition;
};

struct VS_INPUT
{
    float2 position : POSITION0;         // corner of the quad
};

struct PS_INPUT
{
    float4 position : SV_POSITION;
};

// quad that faces the camera; GlareParams: x = size, y = distance the depth is moved towards the origin, w = other size beyond the distance z
float4 vs_main(VS_INPUT IN) : SV_POSITION
{
    float4 pos = mul(float4(GlarePosition.xyz, 1.0f), View);
    float scale = -pos.z > GlareParams.z ? GlareParams.w : 1.0f;
    pos += float4(IN.position * GlareParams.x * scale, 0.0f, 0.0f);
    float4 result = mul(pos, Projection);

    // depth of a point nearer to the origin
    float4 p = float4(GlarePosition.xyz - normalize(GlarePosition.xyz) * GlareParams.y, 1.0f);
    float2 depth = mul(p, ViewProjection).zw;
    if (depth.y > 0.0f)
        result.z = result.w * depth.x / depth.y;
    return result;
}

// black (from the file name probably drawn for an occlusion query)
float4 ps_main(PS_INPUT IN) : SV_TARGET
{
    return 0.0f;
}

technique T0
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 0;
        ZEnable = true;
        ZWriteEnable = false;
        ZFunc = Less;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
