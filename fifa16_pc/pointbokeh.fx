// pointbokeh.fx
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

Texture2DMS<float4> frame_buffer_pointtexture_ms;
Texture2DMS<float4> depthmap_point_texture_ms;
Texture2D frame_buffer_coc;
Texture2D blurTex0;
Texture2D fullResTex;
Texture2D minmax;

int useMS = 0;

SamplerState Linear_Sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState Point_Sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

cbuffer DofParams
{
    float4 screenInfo;
    float4 dof_coeff_phy;
    float4 dof_coeff;
    float4 dof_coc;
    float dof_mode;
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

struct PS_OUTPUT
{
    float3 color : SV_TARGET;
    float coc : SV_TARGET1;            // size of the blur (circle of confusion)
};

// dof_mode 0: physical camera (dof_coeff_phy), otherwise two ramps by distance (dof_coeff)
float blur_size(float depth)
{
    float size;
    [flatten] if (dof_mode == 0.0f)
        size = min(max(abs(dof_coeff_phy.x - dof_coeff_phy.y * depth) + dof_coeff_phy.z - 0.02f, 0.000001f), dof_coeff_phy.w);
    else
    {
        float dist = camera_info.x / (depth - camera_info.y);
        float2 ramps = saturate(dist * dof_coeff.xy + dof_coeff.zw) * dof_coc.xy;
        size = ramps.x + ramps.y;
    }
    return size;
}

// half size: average of the pixels at the nearest depth, or at the farthest one if there are less than three of them
PS_OUTPUT ps_downsample(VS_OUTPUT IN)
{
    PS_OUTPUT OUT;
    float4 red, blue, green, depth;
    [branch] if (!useMS)
    {
        red = frame_buffer_pointtexture.GatherRed(Linear_Sampler, IN.uv);
        blue = frame_buffer_pointtexture.GatherBlue(Linear_Sampler, IN.uv);
        green = frame_buffer_pointtexture.GatherGreen(Linear_Sampler, IN.uv);
        depth = depthmap_point_texture.GatherRed(Linear_Sampler, IN.uv);
    }
    else
    {
        int2 pixel = (int2)floor(IN.position.xy) * 2;
        float3 c0 = frame_buffer_pointtexture_ms.Load(pixel, 0).xyz;
        float3 c1 = frame_buffer_pointtexture_ms.Load(pixel + int2(1, 0), 0).xyz;
        float3 c2 = frame_buffer_pointtexture_ms.Load(pixel + int2(0, 1), 0).xyz;
        float3 c3 = frame_buffer_pointtexture_ms.Load(pixel + int2(1, 1), 0).xyz;
        depth.x = depthmap_point_texture_ms.Load(pixel, 0).x;
        depth.y = depthmap_point_texture_ms.Load(pixel + int2(1, 0), 0).x;
        depth.z = depthmap_point_texture_ms.Load(pixel + int2(0, 1), 0).x;
        depth.w = depthmap_point_texture_ms.Load(pixel + int2(1, 1), 0).x;
        red = float4(c0.x, c1.x, c2.x, c3.x);
        blue = float4(c0.z, c1.z, c2.z, c3.z);
        green = float4(c0.y, c1.y, c2.y, c3.y);
    }
    float d = min(depth.x, min(depth.y, min(depth.z, depth.w)));
    float4 mask = abs(depth - d) < 0.00005f;
    float count = dot(mask, 1.0f);
    [flatten] if (count < 2.9f)
    {
        d = max(depth.x, max(depth.y, max(depth.z, depth.w)));
        mask = abs(d - depth) < 0.00005f;
        count = dot(mask, 1.0f);
    }
    OUT.color = float3(dot(red, mask), dot(green, mask), dot(blue, mask)) / count;
    OUT.coc = blur_size(d);
    return OUT;
}

PS_OUTPUT ps_coc(VS_OUTPUT IN)
{
    PS_OUTPUT OUT;
    OUT.color = frame_buffer_pointtexture.Sample(Point_Sampler, IN.uv).xyz;
    OUT.coc = blur_size(depthmap_point_texture.Sample(Point_Sampler, IN.uv).x);
    return OUT;
}

// 7 x 7 samples inside of a circle, sharper pixels do not count
PS_OUTPUT ps_blur(VS_OUTPUT IN)
{
    PS_OUTPUT OUT;
    float coc = frame_buffer_coc.Sample(Point_Sampler, IN.uv).x;
    float radius = coc * 6.0f;
    float radius2 = radius * radius;
    float spread = coc > 0.5f ? radius / 3.0f : 1.0f;
    float limit = radius - 1.0f;
    float total = 0.0f;
    float3 color = 0.0f;
    float cocs = 0.0f;
    [loop] for (int y = -3; y <= 3; y++)
        [loop] for (int x = -3; x <= 3; x++)
        {
            float2 offset = float2(x, y) * spread;
            [branch] if (dot(offset, offset) > radius2)
                continue;
            float2 uv = offset * screenInfo.xy + IN.uv;
            float3 c = frame_buffer_pointtexture.SampleLevel(Point_Sampler, uv, 0.0f).xyz;
            float size = frame_buffer_coc.SampleLevel(Point_Sampler, uv, 0.0f).x;
            float weight = size * 6.0f < limit ? 0.0f : 1.0f;
            color += c * weight;
            cocs += size * weight;
            total += weight;
        }
    OUT.color = color / total;
    OUT.coc = cocs / total;
    return OUT;
}

// the blurred picture on top of the sharp one
float4 ps_upsample(VS_OUTPUT IN) : SV_TARGET
{
    float coc = blur_size(depthmap_point_texture.Sample(Point_Sampler, IN.uv).x);
    float amount = smoothstep(0.0f, 1.0f / 12.0f, coc);
    float3 blurred = blurTex0.Sample(Linear_Sampler, IN.uv).xyz;
    float3 sharp = fullResTex.Sample(Point_Sampler, IN.uv).xyz;
    return float4(lerp(sharp, blurred, amount), 1.0f);
}

// largest colour of the blurred neighbours
float3 ps_flood_fill(VS_OUTPUT IN) : SV_TARGET
{
    float3 color = frame_buffer_pointtexture.Sample(Point_Sampler, IN.uv).xyz;
    float coc = frame_buffer_coc.Sample(Point_Sampler, IN.uv).x;
    [branch] if (coc < 1.0f / 3.0f)
        return color;
    [loop] for (int y = -1; y <= 1; y++)
        [loop] for (int x = -1; x <= 1; x++)
        {
            float2 uv = float2(x, y) * screenInfo.xy + IN.uv;
            float3 c = frame_buffer_pointtexture.SampleLevel(Point_Sampler, uv, 0.0f).xyz;
            if (frame_buffer_coc.SampleLevel(Point_Sampler, uv, 0.0f).x >= 0.5f)
                color = max(color, c);
        }
    return color;
}

technique Downsample
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_downsample();
    }
}

technique CoC
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_coc();
    }
}

technique Blur
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_blur();
    }
}

technique Upsample
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_upsample();
    }
}

technique FloodFill
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_flood_fill();
    }
}
