// jumbotron.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 PixelOutputConstants : global;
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

float4x4 ViewProjection : ViewProjection;
float saturation : global = 0.8f;
float mipmapbias : global = 0.5f;

texture jumbotronMap : textures < string scope = "material"; >;
sampler2D jumbotronMapSampler : textures < string Texture = "jumbotronMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <jumbotronMap>;
    MaxAnisotropy = 8;
    MinFilter = Anisotropic;
    MagFilter = Anisotropic;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

texture LEDTexture : textures < string scope = "material"; >;
sampler2D LEDTextureSampler : textures < string Texture = "LEDTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <LEDTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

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
    float2 uvLightmap : TEXCOORD1;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), ViewProjection);
    OUT.uv = IN.uv0.xy;
    OUT.uvLightmap = IN.uv1.xy;
    return OUT;
}

static const float3 LUMINANCE = float3(0.3f, 0.59f, 0.11f);

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // LED pattern, 256 repeats over the screen
    float3 led = tex2Dbias(LEDTextureSampler, float4(IN.uv * 256.0f, 0.0f, mipmapbias)).xyz;
    float brightness = max(led.x, max(led.y, led.z));

    float3 picture = tex2D(jumbotronMapSampler, IN.uv).xyz;
    picture *= picture;
    float amount = brightness * (1.0f - 1.0f / 0.7f);
    float3 squared = picture * picture;
    float3 color = amount * squared + (1.0f - amount) * picture;
    color = led * color * 10.0f;
    color = lerp(dot(LUMINANCE, color), color, saturation);

    // light map (RGB / A), lgtmap_param_1: x = pivot, y = contrast
    float4 lightmap = tex2D(ambientTextureSampler, IN.uvLightmap);
    float3 light = lgtmap_param_1.y * (lightmap.xyz / lightmap.w - lgtmap_param_1.x) + lgtmap_param_1.x;
    light *= light;
    return float4(sqrt(color * light * PixelOutputConstants.x), 0.0f);
}

technique JumbotronLED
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
