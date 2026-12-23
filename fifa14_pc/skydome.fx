// skydome.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 PixelOutputConstants : global;
float ballExposureModifier : global = 1.0f;
float auto_exposure_sky : global = 1.0f;
float4x4 ViewProjection : ViewProjection;
float4 EyePt : EyePt;

texture skyTexture : textures < string scope = "material"; >;
sampler2D skySampler : textures < string Texture = "skyTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <skyTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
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
};

// the sky dome moves with the camera
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(EyePt.xyz + IN.position.xyz, 1.0f), ViewProjection);
    OUT.uv = IN.uv.xy;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // RGB / A encoded
    float4 sky = tex2D(skySampler, IN.uv);
    return float4(sky.xyz / sky.w, 0.25f) * (float4(0.25f, 0.25f, 0.25f, 1.0f) * PixelOutputConstants.x);
}

float4 vs_untextured(float4 position : POSITION) : POSITION
{
    return mul(float4(EyePt.xyz + position.xyz, 1.0f), ViewProjection);
}

float4 ps_untextured() : COLOR
{
    return 1.0f;
}

technique textured
{
    pass P0
    {
        ColorWriteEnable = 15;
        CullMode = CW;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = false;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
technique untextured
{
    pass P0
    {
        ColorWriteEnable = 15;
        CullMode = CW;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = false;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_untextured();
        PixelShader = compile ps_3_0 ps_untextured();
    }
}
