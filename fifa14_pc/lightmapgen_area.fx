// lightmapgen_area.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4 PixelOutputConstants : global;
float4x4 World : World;
float4 areaLightCorners[16] : lmgen;
float4 areaLightColors[4] : lmgen;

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

// one edge of the polygon in Lambert's formula: angle between the directions * cosine between surface and edge plane
float edge(float3 a, float3 b, float3 N)
{
    return acos(clamp(dot(a, b), -1.0f, 1.0f)) * dot(N, normalize(cross(a, b)));
}

// the light map stores half of the light
half4 ps_main(VS_OUTPUT IN) : COLOR
{
    float3 N = IN.normal;
    float3 light = 0.0f;
    for (int i = 0; i < 4; i++)
    {
        float3 p0 = areaLightCorners[i * 4].xyz;
        float3 p1 = areaLightCorners[i * 4 + 1].xyz;
        float3 p2 = areaLightCorners[i * 4 + 2].xyz;
        float3 p3 = areaLightCorners[i * 4 + 3].xyz;

        float3 a = normalize(p0 - IN.worldPos);
        float3 b = normalize(p1 - IN.worldPos);
        float3 c = normalize(p2 - IN.worldPos);
        float3 d = normalize(p3 - IN.worldPos);
        float sum = edge(a, b, N) + edge(b, c, N) + edge(c, d, N) + edge(d, a, N);

        // only on the front side of the light
        sum *= dot(IN.worldPos - p0, cross(p3 - p0, p1 - p0)) > 0.0f;
        light += max(sum, 0.0f) * 0.5f * areaLightColors[i].xyz;
    }
    return half4(light * 0.5f, 1.0f);
}

technique arealight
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
