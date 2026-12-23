// character_motionblur.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

SamplerState Sampler_LinearWrap = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_AnisoWrap = sampler_state
{
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

SamplerState Sampler_LinearBorder = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

SamplerState Sampler_LinearClamp = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState Sampler_PointWrap = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_PointClamp = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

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

cbuffer GlobalBuffer
{
    float4x4 mb_WorldViewProjPrev;
    float4x4 mb_TransformMat;
    float4x4 mb_TransformMatPrev;
    float mb_velocity_factor;
    float mb_clampVelocity;
};

Texture2D SkinningTexturePrev;
Texture2D SkinningTexture;

struct VS_INPUT
{
    float3 position : POSITION0;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
};

struct VS_INPUT_NBONES
{
    float3 position : POSITION0;
    uint4 blendIndices : BLENDINDICES0;
    uint4 blendIndices1 : BLENDINDICES1;
    float4 blendWeight : BLENDWEIGHT0;
    float4 blendWeight1 : BLENDWEIGHT1;
};

struct VS_INPUT_UNSKINNED
{
    float3 position : POSITION0;
};

struct VS_INPUT_BLENDED
{
    float3 position : POSITION0;
    float3 prevPosition : POSITION1;
};

struct VS_OUTPUT
{
    float2 velocity : TEXCOORD0;         // 0..1 (not used)
    float3 screenPos : TEXCOORD1;
    float3 prevScreenPos : TEXCOORD2;    // the same in the previous frame
    float4 position : SV_POSITION;
};

// the texture has one line per player and three texels per bone
float4x3 bone_matrix(Texture2D skinning, uint bone)
{
    float3x4 m;
    m[0] = skinning.Load(int3(bone * 3, playerIndex, 0));
    m[1] = skinning.Load(int3(bone * 3 + 1, playerIndex, 0));
    m[2] = skinning.Load(int3(bone * 3 + 2, playerIndex, 0));
    return transpose(m);
}

float4x3 skin_matrix(Texture2D skinning, uint4 index, float4 weight)
{
    float4x3 m = bone_matrix(skinning, index.x) * weight.x + bone_matrix(skinning, index.y) * weight.y
               + bone_matrix(skinning, index.z) * weight.z + bone_matrix(skinning, index.w) * weight.w;
    return m / (weight.x + weight.y + weight.z + weight.w);
}

float4x3 skin_matrix(Texture2D skinning, uint4 index, float4 weight, uint4 index2, float4 weight2)
{
    return bone_matrix(skinning, index.x) * weight.x + bone_matrix(skinning, index.y) * weight.y
         + bone_matrix(skinning, index.z) * weight.z + bone_matrix(skinning, index.w) * weight.w
         + bone_matrix(skinning, index2.x) * weight2.x + bone_matrix(skinning, index2.y) * weight2.y;
}

VS_OUTPUT velocity_output(float4 pos, float4 prev)
{
    VS_OUTPUT OUT;
    float2 velocity = (pos.xy / pos.w - prev.xy / prev.w) * mb_velocity_factor;
    OUT.velocity = velocity * float2(-0.5f, 0.5f) + 0.5f;
    OUT.screenPos = pos.xyz / pos.w;
    OUT.prevScreenPos = prev.xyz / prev.w;
    OUT.position = pos;
    return OUT;
}

VS_OUTPUT vs_skinned(VS_INPUT IN)
{
    float4 p = float4(IN.position, 1.0f);
    float4x3 prevM = skin_matrix(SkinningTexturePrev, IN.blendIndices, IN.blendWeight);
    float4x3 m = skin_matrix(SkinningTexture, IN.blendIndices, IN.blendWeight);
    float4 prev = mul(float4(mul(p, prevM), 1.0f), mb_WorldViewProjPrev);
    float4 pos = mul(float4(mul(p, m), 1.0f), WorldViewProjection);
    return velocity_output(pos, prev);
}

VS_OUTPUT vs_skinned_nbones(VS_INPUT_NBONES IN)
{
    float4 p = float4(IN.position, 1.0f);
    float4x3 prevM = skin_matrix(SkinningTexturePrev, IN.blendIndices, IN.blendWeight, IN.blendIndices1, IN.blendWeight1);
    float4x3 m = skin_matrix(SkinningTexture, IN.blendIndices, IN.blendWeight, IN.blendIndices1, IN.blendWeight1);
    float4 prev = mul(float4(mul(p, prevM), 1.0f), mb_WorldViewProjPrev);
    float4 pos = mul(float4(mul(p, m), 1.0f), WorldViewProjection);
    return velocity_output(pos, prev);
}

VS_OUTPUT vs_unskinned(VS_INPUT_UNSKINNED IN)
{
    float4 p = float4(IN.position, 1.0f);
    float4 prev = mul(mul(p, mb_TransformMatPrev), mb_WorldViewProjPrev);
    float4 pos = mul(mul(p, mb_TransformMat), WorldViewProjection);
    return velocity_output(pos, prev);
}

// the mesh contains the position of the previous frame
VS_OUTPUT vs_blended(VS_INPUT_BLENDED IN)
{
    float4 prev = mul(float4(IN.prevPosition, 1.0f), mb_WorldViewProjPrev);
    float4 pos = mul(float4(IN.position, 1.0f), WorldViewProjection);
    return velocity_output(pos, prev);
}

// movement on the screen, not longer than mb_clampVelocity
float4 ps_velocity(VS_OUTPUT IN) : SV_TARGET
{
    float2 velocity = (IN.screenPos.xy - IN.prevScreenPos.xy) * mb_velocity_factor * float2(0.5f, -0.5f);
    return float4(normalize(velocity) * min(length(velocity), mb_clampVelocity), 0.0f, 0.0f);
}

technique charactervelocity
{
    pass LightPass0
    {
        AlphaBlendEnable = false;
        DestBlend = One;
        BlendOp = Max;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_skinned();
        PixelShader = compile ps_5_0 ps_velocity();
    }
}

technique charactervelocity_nbones
{
    pass LightPass0
    {
        AlphaBlendEnable = false;
        DestBlend = One;
        BlendOp = Max;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_skinned_nbones();
        PixelShader = compile ps_5_0 ps_velocity();
    }
}

technique charactervelocityunskinned
{
    pass LightPass0
    {
        AlphaBlendEnable = false;
        DestBlend = One;
        BlendOp = Max;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_unskinned();
        PixelShader = compile ps_5_0 ps_velocity();
    }
}

technique blendedmeshvelocity
{
    pass p0
    {
        AlphaBlendEnable = false;
        DestBlend = One;
        BlendOp = Max;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_blended();
        PixelShader = compile ps_5_0 ps_velocity();
    }
}
