// zpass.fx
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

texture diffuseTexture1 : textures < string scope = "material"; >;
sampler2D diffuseTextureSampler1 : textures < string Texture = "diffuseTexture1"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <diffuseTexture1>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

float4 env_mix_aux : global = { 0.5f, 2.2f, 0.0f, 0.1f };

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

float4x4 WORLD_VIEW_PROJECTION_MATRIX : WorldViewProjection;
shared float4x4 ORIENTATION_MATRIX[1] : global < bool unmanaged = 1; string aliasSemantic = "global"; >;
shared float4 Joint[192] : Skinning < bool unmanaged = 1; string aliasSemantic = "Skinning"; >;
float4 hair_param_0 : global = { 1.0f, 0.0f, 0.0f, 0.0f };

struct VS_INPUT
{
    float4 position : POSITION;
    float4 blendIndices : BLENDINDICES;
    float4 blendWeight : BLENDWEIGHT;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 depth : TEXCOORD0; // copy of the position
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

VS_OUTPUT vs_skinned(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4x3 m = skin_matrix(IN.blendWeight, IN.blendIndices);
    float4 pos = float4(mul(float4(IN.position.xyz, 1.0f), m), 1.0f);
    OUT.position = mul(pos, WORLD_VIEW_PROJECTION_MATRIX);
    OUT.depth = OUT.position;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return float4(IN.depth.z / IN.depth.w, 0.0f, 0.0f, 1.0f);
}

struct VS_INPUT_HAIR
{
    float4 position : POSITION;
    float4 blendIndices : BLENDINDICES;
    float4 blendWeight : BLENDWEIGHT;
    float4 uv1 : TEXCOORD1;
};

struct VS_OUTPUT_HAIR
{
    float4 position : POSITION;
    float4 depth : TEXCOORD0; // copy of the position
    float2 uv : TEXCOORD1;
};

VS_OUTPUT_HAIR vs_hair(VS_INPUT_HAIR IN)
{
    VS_OUTPUT_HAIR OUT;
    float4x3 m = skin_matrix(IN.blendWeight, IN.blendIndices);
    float4 pos = float4(mul(float4(IN.position.xyz, 1.0f), m), 1.0f);
    OUT.position = mul(pos, WORLD_VIEW_PROJECTION_MATRIX);
    OUT.depth = OUT.position;
    OUT.uv = IN.uv1.xy;
    return OUT;
}

// hair_param_0.x selects the alpha channel of specAlphaMap
float hair_alpha(float2 uv)
{
    float4 specAlpha = tex2D(specAlphaMapSampler, uv);
    return hair_param_0.x > 0.0f ? specAlpha.z : specAlpha.x;
}

float4 ps_hair(VS_OUTPUT_HAIR IN) : COLOR
{
    float4 result = 0.0f;
    result.x = IN.depth.z / IN.depth.w;
    result.w = hair_alpha(IN.uv);
    clip(result.wwww - 80.0f / 255.0f);
    return result;
}

float4 ps_hair_lowlod(VS_OUTPUT_HAIR IN) : COLOR
{
    float4 result = 0.0f;
    result.x = IN.depth.z / IN.depth.w;
    result.w = hair_alpha(IN.uv);
    clip(result.wwww - 32.0f / 255.0f);
    return result;
}

VS_OUTPUT vs_unskinned(float4 position : POSITION)
{
    VS_OUTPUT OUT;
    OUT.position = mul(position, WORLD_VIEW_PROJECTION_MATRIX);
    OUT.depth = OUT.position;
    return OUT;
}

VS_OUTPUT vs_orientation(float4 position : POSITION)
{
    VS_OUTPUT OUT;
    OUT.position = mul(position, ORIENTATION_MATRIX[0]);
    OUT.depth = OUT.position;
    return OUT;
}

struct VS_INPUT_ALPHA
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT_ALPHA
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
    float4 depth : TEXCOORD1; // copy of the position
};

VS_OUTPUT_ALPHA vs_alpha(VS_INPUT_ALPHA IN)
{
    VS_OUTPUT_ALPHA OUT;
    OUT.position = mul(IN.position, WORLD_VIEW_PROJECTION_MATRIX);
    OUT.depth = OUT.position;
    OUT.uv = IN.uv.xy;
    return OUT;
}

float4 ps_alpha(VS_OUTPUT_ALPHA IN) : COLOR
{
    float depth = IN.depth.z / IN.depth.w;
    float4 result = tex2D(diffuseTextureSampler, IN.uv).w;
    clip(result - 16.0f / 255.0f);
    result *= float4(0.0f, 0.0f, 0.0f, 1.0f);
    result.x = depth;
    return result;
}

float4 ps_alpha2(VS_OUTPUT_ALPHA IN) : COLOR
{
    float4 result = 0.0f;
    result.x = IN.depth.z / IN.depth.w;
    // two textures, blended with env_mix_aux.z
    result.w = lerp(tex2D(diffuseTextureSampler, IN.uv).w, tex2D(diffuseTextureSampler1, IN.uv).w, env_mix_aux.z);
    clip(result.wwww - 16.0f / 255.0f);
    return result;
}

technique Skinned
{
    pass P0
    {
        CullMode = CW;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = true;
        VertexShader = compile vs_3_0 vs_skinned();
        PixelShader = compile ps_3_0 ps_main();
    }
}
technique SkinnedHair
{
    pass P0
    {
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        AlphaRef = 80;
        AlphaFunc = Greater;
        CullMode = None;
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = true;
        VertexShader = compile vs_3_0 vs_hair();
        PixelShader = compile ps_3_0 ps_hair();
    }
}
technique SkinnedHairLowLod
{
    pass P0
    {
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        AlphaRef = 32;
        AlphaFunc = Greater;
        CullMode = None;
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = true;
        VertexShader = compile vs_3_0 vs_hair();
        PixelShader = compile ps_3_0 ps_hair_lowlod();
    }
}
technique NonSkinned
{
    pass p0
    {
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        CullMode = CW;
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = true;
        VertexShader = compile vs_3_0 vs_unskinned();
        PixelShader = compile ps_3_0 ps_main();
    }
}
technique NonSkinnedOrientationMatrix
{
    pass p0
    {
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        CullMode = CW;
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = true;
        VertexShader = compile vs_3_0 vs_orientation();
        PixelShader = compile ps_3_0 ps_main();
    }
}
technique NonSkinnedAlphaTest
{
    pass p0
    {
        AlphaBlendEnable = false;
        AlphaTestEnable = false;
        AlphaRef = 16;
        AlphaFunc = Greater;
        CullMode = CW;
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = true;
        VertexShader = compile vs_3_0 vs_alpha();
        PixelShader = compile ps_3_0 ps_alpha();
    }
}
technique NonSkinnedAlpha2Test
{
    pass p0
    {
        AlphaBlendEnable = false;
        AlphaTestEnable = false;
        AlphaRef = 16;
        AlphaFunc = Greater;
        CullMode = CW;
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = true;
        VertexShader = compile vs_3_0 vs_alpha();
        PixelShader = compile ps_3_0 ps_alpha2();
    }
}
