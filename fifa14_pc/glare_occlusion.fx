// glare_occlusion.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4x4 Projection : PROJECTION;
float4x4 View : VIEW;
float4x4 ViewProjection : VIEWPROJECTION;
float4 GlareParams : global;
shared float4 GlarePosition[1] : global < bool unmanaged = 1; string aliasSemantic = "global"; >;

// camera facing quad at the light; GlareParams: x = size, y = distance the depth is moved towards the origin, zw = other size beyond view depth z
float4 vs_main(float4 position : POSITION) : POSITION
{
    float4 pos = mul(float4(GlarePosition[0].xyz, 1.0f), View);
    float scale = lerp(1.0f, GlareParams.w, pos.z > GlareParams.z);
    pos += float4(GlareParams.x * position.xy * scale, 0.0f, 0.0f);
    float4 result = mul(pos, Projection);

    // depth of a point nearer to the origin
    float4 p = float4(GlarePosition[0].xyz - normalize(GlarePosition[0].xyz) * GlareParams.y, 1.0f);
    float2 depth = mul(p, ViewProjection).zw;
    if (depth.y > 0.0f)
        result.z = result.w * depth.x / depth.y;
    return result;
}

// black with additive blending: does not change the image (from the file name probably drawn for an occlusion query)
float4 ps_main() : COLOR
{
    return 0.0f;
}

technique T0
{
    pass P0
    {
        ColorWriteEnable = 15;
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = true;
        ZWriteEnable = false;
        ZFunc = Less;
        CullMode = None;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
