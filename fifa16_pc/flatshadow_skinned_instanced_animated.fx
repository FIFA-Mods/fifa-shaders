// flatshadow_skinned_instanced_animated.fx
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

float4x4 LightWorldViewProjection[4];
float4x4 IndirectLightWorldViewProjection;
float4x4 RealWorld : global;
float4 shadowCasterMinMaxHeight[4] : global;
float2 shadowIndirectCasterMinMaxHeight : global;
float flatindirectshadow_power : global = 1.0f;

cbuffer PerShadowParam
{
    float4 lightChooserVal;
    float4 ContactShadowAmount;
};

cbuffer CardTransforms
{
    float4x4 CardVPTransforms[64];
};

Texture2D SkinningTexture;

struct VS_INPUT
{
    float3 position : POSITION0;
    float3 normal : NORMAL0;
    float4 blendWeight : BLENDWEIGHT0;
    uint4 blendIndices : BLENDINDICES0;
    float4 offset : TEXCOORD1;          // w = line of SkinningTexture
    uint4 instance : TEXCOORD2;         // z = card, w = light
    float4 rotation : TEXCOORD3;
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float3 shadow : TEXCOORD0;      // x = shadow strength, z = height, y is never written
    uint card : TEXCOORD1;
};

// The render target contains 8 x 8 cards. This is the centre of a card in clip space.
float2 card_center(uint card)
{
    int x = (int)card % 8 - 4;
    int y = 4 - (int)card / 8;
    return float2(x, y) * 0.25f + float2(0.125f, -0.125f);
}

// SkinningTexture has one line per pose and three texels per bone
float4x3 bone_matrix(uint bone, uint pose)
{
    float3x4 m;
    m[0] = SkinningTexture.Load(int3(bone * 3, pose, 0));
    m[1] = SkinningTexture.Load(int3(bone * 3 + 1, pose, 0));
    m[2] = SkinningTexture.Load(int3(bone * 3 + 2, pose, 0));
    return transpose(m);
}

// around the vertical axis, x = sine, y = cosine
float3 rotate(float3 p, float2 rotation)
{
    return float3(dot(p.zx, rotation), p.y, dot(float2(p.z, -p.x), rotation.yx));
}

// shadow of one of the four lights
VS_OUTPUT vs_light(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 p = rotate(mul(float4(IN.position, 1.0f), bone_matrix(IN.blendIndices.x, (uint)IN.offset.w)), IN.rotation.xy) + IN.offset.xyz;
    uint light = IN.instance.w;
    uint card = IN.instance.z;

    float4 worldPos = float4(p, 1.0f);
    float4 pos = mul(mul(worldPos, LightWorldViewProjection[light]), CardVPTransforms[card]);
    float height = mul(worldPos, RealWorld).y;
    float2 center = card_center(card);
    pos /= pos.w;
    pos.xy = pos.xy * 0.125f + center;

    // x = lowest height, y = greatest height, z = strength at the lowest height
    float3 range = shadowCasterMinMaxHeight[light].xyz;
    float size = range.y - range.x;
    float strength;
    [branch] if (abs(size) < 0.01f)
        strength = range.z;
    else
    {
        float scale = 1.0f / size;
        strength = (1.0f - (clamp(height, range.x, range.y) - range.x) * scale) * range.z;
    }

    OUT.position = pos;
    OUT.shadow.x = strength;
    OUT.shadow.z = height;
    OUT.card = card;
    return OUT;
}

// shadow of the indirect light
VS_OUTPUT vs_indirect(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    uint card = IN.instance.z;
    float2 center = card_center(card);

    float4x3 m = bone_matrix(IN.blendIndices.x, (uint)IN.offset.w);
    float3 p = rotate(mul(float4(IN.position, 1.0f), m), IN.rotation.xy) + IN.offset.xyz;
    // moves the surface outwards, the distance depends on the scale of the card (128 pixels)
    float grow = abs(1.0f / CardVPTransforms[card]._m12 / 128.0f);
    p += grow * rotate(mul(IN.normal, (float3x3)m), IN.rotation.xy);

    // parts slightly below the ground are moved up to it
    if (p.y > -10.0f)
        p.y = max(p.y, 0.0f);

    float4 worldPos = float4(p, 1.0f);
    float4 pos = mul(mul(worldPos, IndirectLightWorldViewProjection), CardVPTransforms[card]);
    float height = mul(worldPos, RealWorld).y;
    pos /= pos.w;
    pos.xy = pos.xy * 0.125f + center;
    pos.z = 0.5f;

    float2 range = shadowIndirectCasterMinMaxHeight;
    float strength = 1.0f - (clamp(height, range.x, range.y) - range.x) * (1.0f / (range.y - range.x));

    OUT.position = pos;
    OUT.shadow.x = pow(strength, flatindirectshadow_power);
    OUT.shadow.z = height;
    OUT.card = card;
    return OUT;
}

// size: width of a card in pixels. Nothing is drawn outside of the own card.
float4 ps_card(VS_OUTPUT IN, uniform float size) : SV_TARGET
{
    float left = (IN.card % 8) * size;
    float top = (IN.card / 8) * size;
    float2 center = float2(left, top) + size * 0.5f;
    float2 d = abs(IN.position.xy - center);
    if (d.x > size * 0.5f - 0.5f || d.y > size * 0.5f - 0.5f)
        discard;

    // no shadow of parts below the ground
    clip(IN.shadow.z);
    return IN.shadow.x;
}

technique charactershadow_cards
{
    pass LightPass0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        BlendOp = Max;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_light();
        PixelShader = compile ps_5_0 ps_card(512.0f);
    }
}

technique characterindirectshadow_cards
{
    pass LightPass0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        BlendOp = Max;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_indirect();
        PixelShader = compile ps_5_0 ps_card(128.0f);
    }
}
