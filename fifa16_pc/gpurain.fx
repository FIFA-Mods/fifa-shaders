// gpurain.fx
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

float4x4 View : View;
float4x4 Projection : Projection;
float4x4 ViewProjection : ViewProjection;

cbuffer RainParams
{
    float WeatherBlend;
    uint TilesX = 5;
    uint TilesY = 4;
    float2 FovScale = { 1.0f, 1.0f };
    float4 EyePt;
    float2 WindSpeed;
    float GlareTextureRatio = 0.5f;
    float Exposure = 1.0f;
};

Texture2D DiffuseTexture;
Texture2D GlareTexture;
Texture2D WeatherMap;

// two kinds of rain, WeatherBlend is between them (the original only tells the size: 60 bytes, not all parts are used)
struct RAIN_PARAMS
{
    float2 unknown0;
    float2 size;            // half size of a drop
    float2 fallSpeed;       // slowest and fastest
    float2 unknown1;
    float3 distance;        // x = where the fade ends, y and z = scale near and far
    float4 color;
};
StructuredBuffer<RAIN_PARAMS> params;

struct VS_INPUT
{
    float3 corner : POSITION0;           // xy = -1..1
    float4 position : POSITION1;         // w = speed
    uint vertexId : SV_VertexID;
};

struct VS_OUTPUT
{
    float4 position : SV_Position;
    float4 color : COLOR0;
    float4 uv : TEXCOORD0;               // z = fade with the distance, w = 1 where it rains
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    // long quad in the direction of the fall, turned to the camera
    float3 view = normalize(IN.position.xyz - EyePt.xyz);
    float3 up = normalize(float3(-WindSpeed.x, -IN.position.w, -WindSpeed.y));
    float3 right = normalize(cross(view, up));
    float2 size = lerp(params[0].size, params[1].size, WeatherBlend);

    float4 pos = mul(float4(IN.position.xyz, 1.0f), ViewProjection);
    float depth = Projection._43 / (-(pos.z / pos.w) - Projection._33);
    float3 range = lerp(params[0].distance, params[1].distance, WeatherBlend);
    float fade = saturate(-depth / range.x);
    size *= lerp(range.y, range.z, fade);
    OUT.uv.z = 1.0f - (1.0f - fade) * (1.0f - fade);
    size *= FovScale;
    size *= IN.corner.xy;
    float3 worldPos = IN.position.xyz + right * size.x + up * size.y;
    float3 viewPos = mul(float4(worldPos, 1.0f), View).xyz;
    OUT.position = mul(float4(viewPos, 1.0f), Projection);
    OUT.color = lerp(params[0].color, params[1].color, WeatherBlend);

    // every quad (six vertices) shows one of the drops in the texture
    uint tile = IN.vertexId / 6 % (TilesX * TilesY);
    uint column = tile % TilesX;
    uint row = tile / TilesX;
    OUT.uv.xy = float2((float)column / TilesX, (float)row / TilesY) + (IN.corner.xy * 0.5f + 0.5f) * (1.0f / float2(TilesX, TilesY));

    // WeatherMap: height above which it rains, -300..20100 units, the map is 30000 units wide
    float height = WeatherMap.SampleLevel(Sampler_LinearClamp, IN.position.zx / 30000.0f + 0.5f, 0.0f).x * 20400.0f - 300.0f;
    OUT.uv.w = step(height, IN.position.y);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float4 drop = sqrt(DiffuseTexture.Sample(Sampler_LinearClamp, IN.uv.xy));
    float4 color = drop * IN.color;
    color.w *= IN.uv.w;
    clip(color.w - 1.0f / 256.0f);

    // light of the glares on the drop
    float4 glare = sqrt(GlareTexture.Load(int3(IN.position.xy * GlareTextureRatio, 0), int2(0, 0)));
    glare.xyz *= glare.w;
    color.xyz += glare.xyz;
    color.w += dot(glare.xyz, float3(0.299f, 0.587f, 0.114f)) * drop.w;
    color.w *= lerp(1.0f, 0.1f, IN.uv.z);
    color.w *= Exposure;
    return float4(color.xyz * color.w, saturate(color.w));
}

technique basic
{
    pass Pass0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
