// normalspass.fx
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

float4 normalPassParams = { 1.0f, 0.0f, 0.0f, 0.0f };
float4x4 WorldViewProjection : WorldViewProjection;
float4x4 World : World;

cbuffer Skinning < string UNMANAGED = "true"; >
{
    float4 Joint[1176];
};

struct VS_INPUT
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
};

struct VS_INPUT_SKINNED
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    int4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float3 normal : TEXCOORD0;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(IN.position, WorldViewProjection);
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    return OUT;
}

// Joint has three rows per bone
float4x3 skin_matrix(int4 index, float4 weight)
{
    float3x4 m = 0.0f;
    for (int i = 0; i < 4; i++)
    {
        m[0] += Joint[index[i] * 3] * weight[i];
        m[1] += Joint[index[i] * 3 + 1] * weight[i];
        m[2] += Joint[index[i] * 3 + 2] * weight[i];
    }
    return transpose(m);
}

VS_OUTPUT vs_skinned(VS_INPUT_SKINNED IN)
{
    VS_OUTPUT OUT;
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight);
    float3 position = mul(float4(IN.position.xyz, 1.0f), m);
    float3 normal = mul(IN.normal.xyz, (float3x3)m);
    OUT.position = mul(float4(position, 1.0f), WorldViewProjection);
    OUT.normal = normalize(mul(normal, (float3x3)World));
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    return float4(IN.normal * 0.5f + 0.5f, normalPassParams.x);
}

technique NonSkinned
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique Skinned
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_skinned();
        PixelShader = compile ps_5_0 ps_main();
    }
}
