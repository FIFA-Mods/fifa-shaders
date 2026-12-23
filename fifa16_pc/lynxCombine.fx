// lynxCombine.fx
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

Texture2D particles_texture;

SamplerState particles_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D particles_depth_texture;

SamplerState particles_depth_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 UpsampleOffsets;
float4 CameraInfo;

Texture2D depth_point_texture;

SamplerState depth_point_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D depth_texture;

SamplerState depth_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = texture coordinates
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

float view_depth(float depth)
{
    return CameraInfo.z - CameraInfo.x / (-depth - CameraInfo.y);
}

// 0 = near plane, 1 = far plane
float linear_depth(float depth)
{
    float near = view_depth(0.0f);
    float far = view_depth(1.0f);
    float z = view_depth(depth);
    return (z - near) / (far - near);
}

// largest of four pixels
float4 ps_downsample(VS_OUTPUT IN) : SV_Target
{
    float4 depth = depth_texture.Gather(depth_sampler, IN.uv, int2(0, 0));
    return float4(linear_depth(max(depth.x, max(depth.y, max(depth.z, depth.w)))), 0.0f, 0.0f, 0.0f);
}

// adds the particles (smaller texture) to the picture: four texels, weighted by how close their depth is
float4 ps_combine(VS_OUTPUT IN) : SV_Target
{
    float depth = linear_depth(depth_point_texture.Sample(depth_point_sampler, IN.uv).x);
    float2 texel[4] = { IN.uv + UpsampleOffsets.xz, IN.uv + UpsampleOffsets.xw, IN.uv + UpsampleOffsets.yz, IN.uv + UpsampleOffsets.yw };
    float4 sum = 0.0f;
    float weights = 0.0f;
    for (int i = 0; i < 4; i++)
    {
        float weight = 1.0f / (abs(depth - particles_depth_texture.Sample(particles_sampler, texel[i]).x) + 0.00001f);
        sum += particles_texture.Sample(particles_sampler, texel[i]) * weight;
        weights += weight;
    }
    sum /= weights;
    return float4(sqrt(sum.xyz * sum.w), 0.0f);
}

technique DepthDownsample
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 1;
        ZEnable = true;
        ZWriteEnable = false;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_downsample();
    }
}

technique Combine
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = false;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_combine();
    }
}
