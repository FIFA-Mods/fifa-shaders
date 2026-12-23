// missingblue.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4x4 WorldViewProjection : WorldViewProjection;
float4x4 ViewProjection : ViewProjection;
float4x4 World : World;
float Time : global;
shared float4 Joint[192] : Skinning < bool unmanaged = 1; string aliasSemantic = "Skinning"; >;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 normal : NORMAL;
};

struct VS_INPUT_SKINNED
{
    float4 position : POSITION;
    float4 normal : NORMAL;
    float4 blendWeight : BLENDWEIGHT;
    float4 blendIndices : BLENDINDICES;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 normal : TEXCOORD0;
    float4 color : TEXCOORD1;
};

float4x3 skin_matrix(float4 weight, float4 index)
{
    int4 i = index * 3.0f;
    float3x4 m;
    m[0] = Joint[i.x] * weight.x + Joint[i.y] * weight.y + Joint[i.z] * weight.z + Joint[i.w] * weight.w;
    m[1] = Joint[i.x + 1] * weight.x + Joint[i.y + 1] * weight.y + Joint[i.z + 1] * weight.z + Joint[i.w + 1] * weight.w;
    m[2] = Joint[i.x + 2] * weight.x + Joint[i.y + 2] * weight.y + Joint[i.z + 2] * weight.z + Joint[i.w + 2] * weight.w;
    return transpose(m);
}

// colour that changes all the time
float4 warning_color()
{
    int time = Time;
    float a = time * 0.002f;
    float b = time * 0.0015f;
    return float4((float3(sin(a), sin(b), cos(a)) + 1.2f) * 0.5f, 0.0f);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), ViewProjection);
    OUT.normal = mul(IN.normal.xyz, (float3x4)World);
    OUT.color = warning_color();
    return OUT;
}

VS_OUTPUT vs_skinned(VS_INPUT_SKINNED IN)
{
    VS_OUTPUT OUT;
    float4x3 m = skin_matrix(IN.blendWeight, IN.blendIndices);
    OUT.position = mul(float4(mul(float4(IN.position.xyz, 1.0f), m), 1.0f), WorldViewProjection);
    OUT.normal = mul(mul(IN.normal.xyz, (float3x3)m), (float3x4)World);
    OUT.color = warning_color();
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float light = saturate((dot(normalize(IN.normal.xyz), 1.0f) + 1.3f) * 0.5f);
    return float4(light * IN.color.xyz, 1.0f);
}

technique unskinned
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = CW;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
technique skinned
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = CW;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_skinned();
        PixelShader = compile ps_3_0 ps_main();
    }
}
