// crowd_lightgrab.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4x4 ViewProjection : crowd;
float2 LightLayerBounds : crowd;

texture lightmapTexture : textures < string scope = "material"; >;
sampler2D lightmapSampler : textures < string Texture = "lightmapTexture"; > = sampler_state
{
    BorderColor = 0;
    MinFilter = Linear;
    MipMapLodBias = 0.0f;
    MaxMipLevel = 0;
    MaxAnisotropy = 1;
    Texture = <lightmapTexture>;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float4 position : POSITION;
    float4 worldPos : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float3 uv : TEXCOORD0; // z = inside the layer
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = float4(IN.position.xy * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), 0.0f, 1.0f);
    float4 pos = mul(float4(IN.worldPos.xyz, 1.0f), ViewProjection);
    OUT.uv.xy = pos.xy * float2(0.5f, -0.5f) + 0.5f;
    OUT.uv.z = (IN.worldPos.y >= LightLayerBounds.x) * (IN.worldPos.y < LightLayerBounds.y);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return float4(tex2D(lightmapSampler, IN.uv.xy).yyy, IN.uv.z);
}

technique lightgrab
{
    pass p0
    {
        CullMode = None;
        AlphaBlendEnable = false;
        AlphaTestEnable = true;
        AlphaRef = 128;
        AlphaFunc = Greater;
        ZEnable = false;
        ZWriteEnable = false;
        ZFunc = Less;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
