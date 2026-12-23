// zpass_skinlowdef.fx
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
shared float4 Joint[81] : Skinning < bool unmanaged = 1; string aliasSemantic = "Skinning"; >;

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

VS_OUTPUT vs_skinned_orientation(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4x3 m = skin_matrix(IN.blendWeight, IN.blendIndices);
    float4 pos = float4(mul(float4(IN.position.xyz, 1.0f), m), 1.0f);
    OUT.position = mul(mul(pos, ORIENTATION_MATRIX[0]), WORLD_VIEW_PROJECTION_MATRIX);
    OUT.depth = OUT.position;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return float4(IN.depth.z / IN.depth.w, 0.0f, 0.0f, 1.0f);
}

technique SkinnedLowDef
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
technique SkinnedLowDefOrientationMatrix
{
    pass p0
    {
        CullMode = CW;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = true;
        VertexShader = compile vs_3_0 vs_skinned_orientation();
        PixelShader = compile ps_3_0 ps_main();
    }
}
