// lightmapgen_point.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4 PixelOutputConstants : global;
float4x4 World : World;
float4 pointLightPositions[16] : lmgen;
float4 pointLightColors[16] : lmgen;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 normal : NORMAL;
    float4 uvLightmap : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float3 normal : TEXCOORD0;
    float3 worldPos : TEXCOORD1;
};

// draws into the light map: the position is the light map uv
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    OUT.worldPos = mul(IN.position, World).xyz;
    OUT.position = float4(IN.uvLightmap.xy * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), 0.5f, 1.0f);
    return OUT;
}

// the light map stores half of the light
half4 ps_main(VS_OUTPUT IN) : COLOR
{
    // w of the position = 1 / radius ^ 2
    float3 light = 0.0f;
    for (int i = 0; i < 16; i++)
    {
        float3 dir = pointLightPositions[i].xyz - IN.worldPos;
        float falloff = saturate(1.0f - dot(dir, dir) * pointLightPositions[i].w);
        light += saturate(dot(normalize(dir), IN.normal)) * falloff * pointLightColors[i].xyz;
    }
    return half4(light * 0.5f, 1.0f);
}

technique pointlight
{
    pass P0
    {
        CullMode = None;
        AlphaTestEnable = false;
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
