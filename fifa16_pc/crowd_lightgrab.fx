// crowd_lightgrab.fx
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

float4x4 ViewProjection;
float SEAT_MAP_SIZE;
int DEPTH_MAP_SIZE;
float4 StadiumBoundsMin;
float4 StadiumBoundsDim;

Texture2D lightmapTexture;

SamplerState lightmapSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D seatsdepthTexture;

SamplerState seatsdepthSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float3 position : POSITION0;
    uint vertexId : SV_VertexID;
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float2 uv : TEXCOORD0;
    float2 depth : TEXCOORD1;       // z and w
};

// copies the light of every seat into a map with one pixel per seat
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float row = IN.vertexId / SEAT_MAP_SIZE;
    float2 pixel = float2(frac(row) * SEAT_MAP_SIZE, floor(row));
    OUT.position.xy = ((pixel + 0.5f) / SEAT_MAP_SIZE * 2.0f - 1.0f) * float2(1.0f, -1.0f);
    OUT.position.zw = float2(0.0f, 1.0f);
    float4 seat = mul(float4(IN.position, 1.0f), ViewProjection);
    OUT.uv = seat.xy * float2(0.5f, -0.5f) + 0.5f;
    OUT.depth = seat.zw;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float2 uv = (floor(IN.uv * 1024.0f) + 0.5f) / 1024.0f;
    float depth = seatsdepthTexture.Load(int3(uv * DEPTH_MAP_SIZE, 0)).x;
    float4 light = lightmapTexture.Sample(lightmapSampler, IN.uv);
    light.w = min(light.w + 1.0f / 255.0f, 1.0f);
    // white without sun if the seat is hidden or not in the map
    return (depth < 0.999f && IN.depth.x + 0.01f >= depth) ? light : float4(1.0f, 1.0f, 1.0f, 0.0f);
}

technique lightgrab
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        ZFunc = Less;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
