// glare_envmap.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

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

string MatrixOrder = "gl";

float4x4 Projection : Projection;
float4x4 View : View;
float4x4 ViewProjection : ViewProjection;
float4 EyePt : EyePt;

cbuffer ViewportData
{
    float ViewportX;
    float ViewportY;
    float ViewportWidth;
    float ViewportHeight;
    float GlareScale;
};

cbuffer GlareData
{
    float4 PositionSize;
    float4 ColorMult;
};

Texture2D diffuseTexture;

SamplerState diffuseSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D depthTexture;

SamplerState depthSampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float2 position : POSITION0;         // corner of the quad
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float2 uv : TEXCOORD0;
};

// quad that faces the camera, its size is 0 if the light is behind something; PositionSize: w = size
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    // axes of the quad
    float3 above = EyePt.xyz + float3(0.0f, 100.0f, 0.0f);
    float3 view = normalize(EyePt.xyz - PositionSize.xyz);
    above = normalize(above - PositionSize.xyz);
    float3 right = cross(view, above);
    float3 up = normalize(cross(view, right));
    right = normalize(right);

    // point 100 units in front of the light, compared with the depth buffer
    float4 pos = mul(float4(view * 100.0f + PositionSize.xyz, 1.0f), ViewProjection);
    pos.xyz /= pos.w;
    float2 uv = pos.xy * 0.5f + 0.5f;
    uv.y = 1.0f - uv.y;
    int2 pixel = (int2)(uv * float2(ViewportWidth, ViewportHeight)) + int2(ViewportX, ViewportY);
    float depth = depthTexture.Load(int3(pixel, 0), int2(0, 0)).x;
    float size = (depth >= pos.z ? PositionSize.w : 0.0f) * GlareScale;
    float3 worldPos = PositionSize.xyz + right * IN.position.x * size + up * IN.position.y * size;
    OUT.position = mul(mul(float4(worldPos, 1.0f), View), Projection);
    OUT.uv = saturate(IN.position);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float4 color = diffuseTexture.Sample(diffuseSampler, IN.uv);
    clip(color.w * ColorMult.w - 1.0f / 256.0f);
    color *= ColorMult;
    color.xyz *= color.w;
    return float4(color.xyz * color.xyz, 1.0f);
}

technique T0
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = false;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
