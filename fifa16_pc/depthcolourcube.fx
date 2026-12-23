// depthcolourcube.fx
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

float4 screen_info : pfx_common;
float4 camera_info : pfx_common;
int msaa_numSamples : pfx_common;

Texture2D depthmap_texture;

SamplerState depthmap_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D depthmap_point_texture;

SamplerState depthmap_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D frame_buffer_texture;

SamplerState frame_buffer_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D frame_buffer_pointtexture;

SamplerState frame_buffer_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 depthcolorcube_params : pfx_depthcolorcube = { -1.0f, -1.0f, -1.0f, -1.0f };
float depthcolorcube_weight : pfx_depthcolorcube = 1.0f;
float depthcolorcube_exposure : pfx_depthcolorcube = 1.0f;
float4x4 ProjectionInverse : xform;
float4 depthcolorcube_invview1 : pfx_depthcolorcube;
float4 depthcolorcube_heightparms : pfx_depthcolorcube;

Texture3D depth_colourcube_texture;

SamplerState depth_colourcube_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

cbuffer DepthColourCubeParams
{
    float4 tintColour;
    uint tintEnabled;
};

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = uv
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float depth = depthmap_point_texture.Load(int3(IN.position.xy, 0)).x;
    float dist = camera_info.x / (depth - camera_info.y) - camera_info.z;

    // position in view space
    float4 pos = mul(float4(IN.uv * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), depth, 1.0f), ProjectionInverse);
    pos /= pos.w;

    // fades out with the height
    float height = max(dot(depthcolorcube_invview1, pos) - depthcolorcube_heightparms.x, 0.0f) * depthcolorcube_heightparms.z;
    height = 1.0f - min(height, 1.0f);

    // full effect nearer than x and farther than w, none between y and z
    float amount = 0.0f;
    if (dist < depthcolorcube_params.y)
        amount = saturate((depthcolorcube_params.y - dist) / (depthcolorcube_params.y - depthcolorcube_params.x));
    else if (dist > depthcolorcube_params.z)
        amount = saturate((dist - depthcolorcube_params.z) / (depthcolorcube_params.w - depthcolorcube_params.z));
    amount = height * amount * depthcolorcube_weight;

    float4 color = frame_buffer_texture.Sample(frame_buffer_sampler, IN.uv);
    float3 tinted = tintEnabled ? lerp(color.xyz, tintColour.xyz * depthcolorcube_exposure, tintColour.w) : color.xyz;
    return float4(lerp(color.xyz, tinted, amount), color.w);
}

technique DEPTHCOLOURCUBE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
