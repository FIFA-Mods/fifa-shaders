// linflag.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 PixelOutputConstants : global;
float4 coveragemap_param_0 : global = { 0.0f, 1.0f, 0.0f, 0.0f };
float4 coveragemap_param_1 : global = { 1.0f, 1.0f, 0.0f, 0.0f };

texture coverageMap : textures < string scope = "material"; >;
sampler2D coverageMapSampler : textures < string Texture = "coverageMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <coverageMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4x4 ViewProjection : ViewProjection;

texture diffuseTexture : textures < string scope = "material"; >;
sampler2D diffuseTextureSampler : textures < string Texture = "diffuseTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <diffuseTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
    float3 worldPos : TEXCOORD1;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), ViewProjection);
    OUT.uv = IN.uv.xy;
    OUT.worldPos = IN.position.xyz;
    return OUT;
}

// coverage map: light level on the pitch, the position is projected to the ground along coveragemap_param_0
float coverage(float3 worldPos)
{
    float2 pos = (-worldPos.y / coveragemap_param_0.y) * coveragemap_param_0.zx + worldPos.zx;
    return pow(tex2D(coverageMapSampler, pos * (1.0f / 14000.0f) + 0.5f).x, coveragemap_param_1.x);
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float light = coverage(IN.worldPos) * 0.5f + 0.5f;
    return light * tex2D(diffuseTextureSampler, IN.uv);
}

technique textured
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
