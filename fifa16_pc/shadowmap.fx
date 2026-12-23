// shadowmap.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

cbuffer GenericCB_SHARED : register(b0)
{
    float4x4 ViewProjection;
    float4x4 ViewInverse;
    float4 EyePt;
    float4 Time : Time = { 0.0f, 0.0f, 0.0f, 0.0f };
};

cbuffer GenericPerDrawCallCB_SHARED : register(b1)
{
    float4x4 WorldViewProjection : WorldViewProjection;
    float4x4 World : World;
};

cbuffer CharacterPerFrame
{
    float4x4 LightViewProj1;
    float4 jersey_wrinkle_blend_weights;
    float4 jersey_wrinkle_blend_weight_sub;
    float4 shorts_wrinkle_blend_weights;
    float4 shorts_wrinkle_blend_weight_sub;
    float4 eyeUV;
    float4 head_wrinkle_blend0 = { 0.2f, 0.2f, 0.2f, 0.2f };
    float4 head_wrinkle_blend1 = { 0.2f, 0.2f, 0.2f, 0.2f };
    float4 head_wrinkle_blend2 = { 0.2f, 0.2f, 0.2f, 0.2f };
    float4 FadeColor;
    float4 offsetsize = { 0.0f, 0.0f, 1.0f, 1.0f };
    float4 DirtIntensityBody = { 0.0f, 0.0f, 0.0f, 0.0f };
    float4 DirtIntensityFoot = { 0.0f, 0.0f, 0.0f, 0.0f };
    float4 jerseyPullDisplacement = { 0.0f, 0.0f, 0.0f, 0.0f };
    float3 facePos;
    float Transparency;
    float jersey_wrinkle_map_selector = 3.0f;
    float shorts_wrinkle_map_selector = 3.0f;
    float jerseyPullIndex;
    float WetAmount;
    int selfShadowEnable;
    uint playerIndex;
    int isOnBench = 0;
};

cbuffer PerStadium < string UNMANAGED = "true"; >
{
    int bakingLightprobe = 0;
    int hwLevelOfDetails = 3;
    int pitchSprayEnabled = 1;
};

SamplerState Sampler_LinearWrap = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2DArray jerseyPullMap;
Texture2D specAlphaMap;

cbuffer SelfShadowBuffer
{
    float4x4 LightViewProj;
    float4x4 WorldPos;
    float4 offsets;
    float4 jerseyPullIndexSS;
    float4 jerseyPullDisplacementSS;
    float map_bias = 0.0f;
    float map_slope_bias = 0.0f;
    float shadowMapSize;
    int is_hair_strand = 0;
};

Texture2D SkinningTexture;

struct VS_INPUT
{
    float3 position : POSITION0;
};

struct VS_INPUT_SKINNED
{
    float3 position : POSITION0;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
};

struct VS_INPUT_SKINNED6
{
    float3 position : POSITION0;
    uint4 blendIndices : BLENDINDICES0;
    uint4 blendIndices2 : BLENDINDICES1;
    float4 blendWeight : BLENDWEIGHT0;
    float4 blendWeight2 : BLENDWEIGHT1;
};

struct VS_INPUT_PULL
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
};

struct VS_INPUT_PULL_SKINNED
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
};

struct VS_INPUT_PULL_SKINNED6
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
    uint4 blendIndices : BLENDINDICES0;
    uint4 blendIndices2 : BLENDINDICES1;
    float4 blendWeight : BLENDWEIGHT0;
    float4 blendWeight2 : BLENDWEIGHT1;
};

struct VS_INPUT_HAIR
{
    float3 position : POSITION0;
    float4 uv : TEXCOORD1;
};

struct VS_INPUT_HAIR_SKINNED
{
    float3 position : POSITION0;
    float4 uv : TEXCOORD1;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
};

struct PS_INPUT
{
    float4 position : SV_POSITION;
};

struct PS_INPUT_HAIR
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

// SkinningTexture has one line per player and three texels per bone
float4x3 bone_matrix(uint bone)
{
    float3x4 m;
    m[0] = SkinningTexture.Load(int3(bone * 3, playerIndex, 0));
    m[1] = SkinningTexture.Load(int3(bone * 3 + 1, playerIndex, 0));
    m[2] = SkinningTexture.Load(int3(bone * 3 + 2, playerIndex, 0));
    return transpose(m);
}

// four bones per vertex
float4x3 skin_matrix(uint4 index, float4 weight)
{
    float4x3 m = bone_matrix(index.x) * weight.x + bone_matrix(index.y) * weight.y
               + bone_matrix(index.z) * weight.z + bone_matrix(index.w) * weight.w;
    return m / (weight.x + weight.y + weight.z + weight.w);
}

// six bones per vertex
float4x3 skin_matrix(uint4 index, float4 weight, uint4 index2, float4 weight2)
{
    return bone_matrix(index.x) * weight.x + bone_matrix(index.y) * weight.y
         + bone_matrix(index.z) * weight.z + bone_matrix(index.w) * weight.w
         + bone_matrix(index2.x) * weight2.x + bone_matrix(index2.y) * weight2.y;
}

// offsets: place of this player in the shadow map
float4 shadow_position(float3 p)
{
    float4 pos = mul(float4(p, 1.0f), LightViewProj);
    pos /= pos.w;
    pos.xy = pos.xy * offsets.zw + offsets.xy;
    return pos;
}

// a jersey that somebody pulls at
float3 pull_jersey(float3 p, float2 uv)
{
    return p + jerseyPullMap.SampleLevel(Sampler_LinearWrap, float3(uv, jerseyPullIndexSS.x), 0.0f).x * jerseyPullDisplacementSS.xyz;
}

float4 vs_skinned(VS_INPUT_SKINNED IN) : SV_POSITION
{
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight);
    return shadow_position(mul(float4(IN.position, 1.0f), m));
}

float4 vs_static(VS_INPUT IN) : SV_POSITION
{
    return shadow_position(mul(float4(IN.position, 1.0f), WorldPos).xyz);
}

float4 vs_preskinned(VS_INPUT IN) : SV_POSITION
{
    return shadow_position(IN.position);
}

float4 vs_skinned6(VS_INPUT_SKINNED6 IN) : SV_POSITION
{
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight, IN.blendIndices2, IN.blendWeight2);
    return shadow_position(mul(float4(IN.position, 1.0f), m));
}

float4 vs_pull_skinned(VS_INPUT_PULL_SKINNED IN) : SV_POSITION
{
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight);
    return shadow_position(mul(float4(pull_jersey(IN.position, IN.uv), 1.0f), m));
}

float4 vs_pull_skinned6(VS_INPUT_PULL_SKINNED6 IN) : SV_POSITION
{
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight, IN.blendIndices2, IN.blendWeight2);
    return shadow_position(mul(float4(pull_jersey(IN.position, IN.uv), 1.0f), m));
}

float4 vs_pull_preskinned(VS_INPUT_PULL IN) : SV_POSITION
{
    return shadow_position(pull_jersey(IN.position, IN.uv));
}

PS_INPUT_HAIR vs_hair_skinned(VS_INPUT_HAIR_SKINNED IN)
{
    PS_INPUT_HAIR OUT;
    OUT.uv = IN.uv.xy;
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight);
    OUT.position = shadow_position(mul(float4(IN.position, 1.0f), m));
    return OUT;
}

PS_INPUT_HAIR vs_hair(VS_INPUT_HAIR IN)
{
    PS_INPUT_HAIR OUT;
    OUT.uv = IN.uv.xy;
    OUT.position = shadow_position(IN.position);
    return OUT;
}

// the depth is moved away from the light, more on surfaces that are steep in the shadow map
float4 ps_main(PS_INPUT IN) : SV_Target
{
    float depth = IN.position.z;
    depth += map_slope_bias * abs(ddx(IN.position.z));
    depth += map_slope_bias * abs(ddy(IN.position.z));
    return float4(depth + map_bias, 0.0f, 0.0f, 1.0f);
}

float4 ps_hair(PS_INPUT_HAIR IN) : SV_Target
{
    float4 hair = specAlphaMap.Sample(Sampler_LinearWrap, IN.uv);
    float alpha = is_hair_strand > 0 ? hair.z : hair.x;
    clip(alpha - (is_hair_strand > 0 ? 0.5f : 0.8f));
    return float4(IN.position.z, 0.0f, 0.0f, 1.0f);
}

technique newshadowmap
{
    pass p0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_skinned();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique newshadowmap_static
{
    pass p0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_static();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique newshadowmap_preskinned
{
    pass p0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_preskinned();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique newshadowmap_nbones
{
    pass p0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_skinned6();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique shadow_displace
{
    pass p0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_pull_skinned();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique shadow_displace_nbone
{
    pass p0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_pull_skinned6();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique shadow_displace_preskinned
{
    pass p0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_pull_preskinned();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique newshadowmaphair
{
    pass p0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_hair_skinned();
        PixelShader = compile ps_5_0 ps_hair();
    }
}

technique newshadowmaphair_unskinned
{
    pass p0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_hair();
        PixelShader = compile ps_5_0 ps_hair();
    }
}
