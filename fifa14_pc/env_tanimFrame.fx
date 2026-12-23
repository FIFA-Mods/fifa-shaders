// env_tanimFrame.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 env_mix_aux : global = { 0.5f, 2.2f, 0.0f, 0.1f };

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

float4 lgtmap_param_1 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lgtMap_shadowColour : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lgtMap_highlightColour : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lgtMap_blendParams : global = { 0.2f, 1.0f, 1.0f, 1.0f };
float2 lgtMap_colourParams : global = { 0.5f, 0.0f };
float lgtMap_useDynamicEncoding : global = 1.0f;

texture ambientTexture : textures < string scope = "material"; >;
sampler2D ambientTextureSampler : textures < string Texture = "ambientTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <ambientTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture ambientDynamicTexture : textures < string scope = "material"; >;
sampler2D ambientDynamicTextureSampler : textures < string Texture = "ambientDynamicTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <ambientDynamicTexture>;
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

float4 PixelOutputConstants : global;
float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float Time : global;
float4 tanim_param : global = { 8.0f, 8.0f, 0.001f, 1.0f };

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv0      : TEXCOORD0;
    float4 uv1      : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position   : POSITION;
    float2 uv         : TEXCOORD0;
    float2 uvLightmap : TEXCOORD6;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), WorldViewProjection);
    // whole time units, modulo 960000
    float time = ((int)Time % 960000) * tanim_param.z;

    // tanim_param.xy = number of frames in the texture
    float2 frames = max(1.0f, tanim_param.xy);
    int frame = time / max(frames.x, frames.y);
    float2 offset;
    offset.x = frame * (1.0f / frames.x);
    offset.y = frame * (1.0f / frames.y);
    OUT.uv = IN.uv0.xy + offset;
    OUT.uvLightmap = IN.uv1.xy;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // light map: RGB * (A * 2) with the dynamic encoding, RGB / A otherwise; gamma 2.0
    float4 lightmap = tex2D(ambientDynamicTextureSampler, IN.uvLightmap);
    float3 light = lightmap.xyz * (lgtMap_useDynamicEncoding > 0.0f ? lightmap.w * 2.0f : 1.0f / lightmap.w);
    light *= light;

    float4 base = tex2D(diffuseTextureSampler, IN.uv);
    base.xyz *= base.xyz;
    return float4(sqrt(light * base.xyz * PixelOutputConstants.x), base.w);
}

technique textured
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = CW;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaBlendEnable = true;
        AlphaTestEnable = true;
        AlphaRef = 16;
        AlphaFunc = Greater;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
