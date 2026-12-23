// zpass_skinlowdef.fx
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
float4x4 ORIENTATION_MATRIX : global;

cbuffer Skinning < string UNMANAGED = "true"; >
{
    float4 Joint[93];
};

struct VS_INPUT
{
    float4 position : POSITION0;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
    float2 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 depth : TEXCOORD0;
    float4 position : SV_POSITION;
};

// Joint has three rows per bone
float4x3 skin_matrix(uint4 index, float4 weight)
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

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 position = mul(float4(IN.position.xyz, 1.0f), skin_matrix(IN.blendIndices, IN.blendWeight));
    OUT.position = mul(float4(position, 1.0f), WorldViewProjection);
    OUT.depth = OUT.position;
    return OUT;
}

VS_OUTPUT vs_orientation(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 position = mul(float4(IN.position.xyz, 1.0f), skin_matrix(IN.blendIndices, IN.blendWeight));
    OUT.position = mul(mul(float4(position, 1.0f), ORIENTATION_MATRIX), WorldViewProjection);
    OUT.depth = OUT.position;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    return float4(IN.depth.z / IN.depth.w, 0.0f, 0.0f, 1.0f);
}

technique SkinnedLowDef
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique SkinnedLowDefOrientationMatrix
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_orientation();
        PixelShader = compile ps_5_0 ps_main();
    }
}
