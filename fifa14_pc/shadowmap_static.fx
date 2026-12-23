// shadowmap_static.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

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

float4x4 LightViewProj : global;
float shadowMapSize : global;
float4 shadowAlpha_params : global;
float map_bias : global;
float4x4 WorldViewProjection : WorldViewProjection;
float4x4 World : World;
float3 EyePt : EyePt;

texture specAlphaMap : textures < string scope = "material"; >;
sampler2D specAlphaMapSampler : textures < string Texture = "specAlphaMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <specAlphaMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

struct VS_INPUT
{
    float4 position : POSITION;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float depth : TEXCOORD0;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(mul(IN.position, (float4x3)World), 1.0f);
    OUT.position = mul(pos, LightViewProj);
    OUT.depth = OUT.position.z;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return float4(1.0f - IN.depth, 0.0f, 0.0f, 1.0f);
}

struct VS_OUTPUT_DEPTH
{
    float4 position : POSITION;
    float4 depth : TEXCOORD0; // copy of the position
};

VS_OUTPUT_DEPTH vs_depth(VS_INPUT IN)
{
    VS_OUTPUT_DEPTH OUT;
    float4 pos = float4(mul(IN.position, (float4x3)World), 1.0f);
    OUT.position = mul(pos, LightViewProj);
    OUT.depth = OUT.position;
    return OUT;
}

float4 ps_depth(VS_OUTPUT_DEPTH IN) : COLOR
{
    return float4(IN.depth.z / IN.depth.w + map_bias, 0.0f, 0.0f, 1.0f);
}

struct VS_INPUT_HAIR
{
    float4 position : POSITION;
    float4 uv1 : TEXCOORD1;
};

struct VS_OUTPUT_HAIR
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0; // z = checkerboard coordinate
    float4 depth : TEXCOORD1; // copy of the position
};

VS_OUTPUT_HAIR vs_hair(VS_INPUT_HAIR IN)
{
    VS_OUTPUT_HAIR OUT;
    float4 pos = float4(mul(IN.position, (float4x3)World), 1.0f);
    float4 lightPos = mul(pos, LightViewProj);
    float2 texel = (lightPos.xy * 0.5f + 0.5f) * shadowMapSize;
    OUT.uv = float4(IN.uv1.xy, (texel.x + texel.y) * 0.5f, 0.0f);
    lightPos.z += map_bias * lightPos.w;
    OUT.position = lightPos;
    OUT.depth = lightPos;
    return OUT;
}

float4 ps_hair(VS_OUTPUT_HAIR IN) : COLOR
{
    // shadowAlpha_params: solid above x, checkerboard between x and y, nothing below y
    float checker = abs(frac(IN.uv.z) - 0.5f) - 0.1f >= 0.0f ? -0.5f : 0.5f;
    float alpha = tex2D(specAlphaMapSampler, IN.uv.xy).z;
    clip(shadowAlpha_params.x - alpha >= 0.0f ? (shadowAlpha_params.y - alpha >= 0.0f ? -0.5f : checker) : 0.5f);
    return float4(IN.depth.z / IN.depth.w, 0.0f, 0.0f, 1.0f);
}

technique shadowmap
{
    pass p0
    {
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        AlphaRef = 0;
        AlphaFunc = GreaterEqual;
        ZEnable = true;
        ZFunc = Less;
        ZWriteEnable = true;
        CullMode = CCW;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
technique newshadowmap
{
    pass p0
    {
        CullMode = CW;
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaTestEnable = false;
        AlphaRef = 0;
        AlphaFunc = GreaterEqual;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_depth();
        PixelShader = compile ps_3_0 ps_depth();
    }
}
technique newshadowmaphair
{
    pass p0
    {
        CullMode = CW;
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaTestEnable = true;
        AlphaRef = 80;
        AlphaFunc = GreaterEqual;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_hair();
        PixelShader = compile ps_3_0 ps_hair();
    }
}
technique newshadowmap_nocull
{
    pass p0
    {
        CullMode = None;
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaTestEnable = false;
        AlphaRef = 0;
        AlphaFunc = GreaterEqual;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_depth();
        PixelShader = compile ps_3_0 ps_depth();
    }
}
technique newshadowmapalpha_nocull
{
    pass p0
    {
        CullMode = None;
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaTestEnable = true;
        AlphaRef = 196;
        AlphaFunc = Greater;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_depth();
        PixelShader = compile ps_3_0 ps_depth();
    }
}
