// pole.fx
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

float4x4 ViewProjection : ViewProjection;
float4x4 ViewInverse : ViewInverse;
float3 EyePt : EyePt;
float FrameTime : global;
float4x4 MatrixWorld : global;
float4 lightPos1 : global;
float4 colour : global;
float4 shadingCol : global;
float RotationSpeed : global = 0.6f;
float WidthInRadians : global = 1.0f;
float MotionLength : global = 100.0f;
float Height : global = 100.0f;
float GravityU : global = 0.9f;
float GravityV : global = 0.7f;
float PoleStrength : global = 0.3f;
float PoleWidth : global = 15.0f;
float PoleHeight : global = 400.0f;
float ColourConstant : global = 0.3f;
float ColourMultiplier : global = 0.7f;

struct VS_INPUT
{
    float2 position : POSITION0;         // x = side, y = position along the pole (0 = top)
};

struct VS_OUTPUT
{
    float4 color : COLOR0;
    float4 position : SV_POSITION;
};

// same shape as in flag.fx; u = distance from the pole, y = height (0..1)
float3 flag_position(float u, float y)
{
    float angle = fmod(FrameTime * RotationSpeed, 12.56637f) - u * WidthInRadians;
    float3 pos;
    pos.y = (2.0f - u) * 1.5f * (y - 0.5f) - GravityU * u - y * GravityV * abs(sin(angle));
    pos.x = sin(angle) * 1.5f;
    pos.z = sin(2.0f * angle) * 1.5f;
    pos += -pos * (1.0f - u) * (1.0f - y) * PoleStrength;
    pos *= float3(MotionLength, Height, MotionLength * 0.5f);
    return pos;
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 bottom = flag_position(0.0f, 0.0f);
    float3 top = flag_position(0.0f, 1.0f);
    float3 dir = normalize(bottom - top);
    float3 p = top + dir * PoleHeight * (1.0f - IN.position.y);

    // flat strip that is widened along the x axis of the camera
    float4 pos = mul(float4(p, 1.0f), MatrixWorld);
    pos += PoleWidth * IN.position.x * ViewInverse[0];
    OUT.position = mul(pos, ViewProjection);

    float3 V = normalize(EyePt - pos.xyz);
    float3 N = normalize(cross(dir, V));
    N = N * sign(dot(N, V));
    float4 L = normalize(lightPos1 - pos);
    OUT.color = max(dot(N, L.xyz), 0.0f) * colour * ColourMultiplier + ColourConstant;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    return float4(shadingCol.xyz * IN.color.xyz, 0.0f);
}

technique textured
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
