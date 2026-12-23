// missingblue.fx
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

float4x4 WorldViewProjection : WorldViewProjection;
float4x4 ViewProjection : ViewProjection;
float4x4 World : World;
float Time : global;

cbuffer Skinning < string UNMANAGED = "true"; >
{
    float4 Joint[1176];
};

struct VS_INPUT
{
    float4 position : POSITION0;
};

struct VS_INPUT_SKINNED
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    float4 blendWeight : BLENDWEIGHT0;
    uint4 blendIndices : BLENDINDICES0;
};

struct VS_OUTPUT
{
    float4 color : TEXCOORD0;
    float4 position : SV_Position;
};

struct VS_OUTPUT_SKINNED
{
    float4 normal : TEXCOORD0;
    float4 color : TEXCOORD1;
    float4 position : SV_Position;
};

// Joint has three rows per bone
float4x3 bone_matrix(uint bone)
{
    float3x4 m;
    m[0] = Joint[bone * 3];
    m[1] = Joint[bone * 3 + 1];
    m[2] = Joint[bone * 3 + 2];
    return transpose(m);
}

float4x3 skin_matrix(uint4 index, float4 weight)
{
    return bone_matrix(index.x) * weight.x + bone_matrix(index.y) * weight.y + bone_matrix(index.z) * weight.z + bone_matrix(index.w) * weight.w;
}

// colour that changes all the time
float4 warning_color()
{
    float time = trunc(Time);
    float s, c;
    sincos(time * 0.002f, s, c);
    return float4((float3(s, sin(time * 0.0015f), c) + 1.2f) * 0.5f, 0.0f);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.color = warning_color();
    OUT.position = mul(float4(IN.position.xyz, 1.0f), ViewProjection);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    return float4(IN.color.xyz, 1.0f);
}

VS_OUTPUT_SKINNED vs_skinned(VS_INPUT_SKINNED IN)
{
    VS_OUTPUT_SKINNED OUT;
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight);
    OUT.normal = mul(mul(IN.normal.xyz, (float3x3)m), (float3x4)World);
    OUT.color = warning_color();
    OUT.position = mul(float4(mul(float4(IN.position.xyz, 1.0f), m), 1.0f), WorldViewProjection);
    return OUT;
}

float4 ps_skinned(VS_OUTPUT_SKINNED IN) : SV_Target
{
    float light = saturate((dot(normalize(IN.normal.xyz), 1.0f) + 1.3f) * 0.5f);
    return float4(light * IN.color.xyz, 1.0f);
}

technique unskinned
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique skinned
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_skinned();
        PixelShader = compile ps_5_0 ps_skinned();
    }
}
