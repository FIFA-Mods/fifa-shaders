// motionblur.fx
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

Texture2D dof_blur0_texture;

SamplerState dof_blur0_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D dof_blur1_texture;

SamplerState dof_blur1_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D dof_blur2_texture;

SamplerState dof_blur2_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D dof_blur3_texture;

SamplerState dof_blur3_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 dof_coeff_phy : pfx_motionblur = { 0.0f, 0.0f, 0.0f, 1.0f };
float4 dof_coeff : pfx_motionblur = { 0.0f, 1.0f, 0.0f, 0.0f };
float dof_cutoff : pfx_motionblur = 0.0f;
float2 dof_coc : pfx_motionblur = { 0.3f, 0.3f };
float4 dof_kernel : pfx_motionblur = { 0.8f, 0.4f, 0.2f, 0.1f };
float dof_edgepower : pfx_motionblur = 0.5f;
int dof_debugswitch : pfx_motionblur = 0;
float4x4 mb_viewProjInv : pfx_motionblur;
float4x4 mb_viewProjPrev : pfx_motionblur;
float4x4 mb_curFrame_to_prevFrame : pfx_motionblur;
float mb_velocity_factor : pfx_motionblur = 0.5f;
float mb_depthCullValue : pfx_motionblur = 0.01f;
float4 mb_screen_info : pfx_motionblur;
int mb_useWeightedSampling : pfx_motionblur = 0;
int mb_clampVelocity : pfx_motionblur = 0;
int mb_numTaps : pfx_motionblur = 0;
int mb_debugmode : pfx_motionblur = 0;

Texture2D mb_low_res_texture;

SamplerState mb_low_res_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D mb_velocity_texture;
Texture2D mb_velocity_tilemax_texture;
Texture2D mb_rand_texture;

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

// position of the pixel on the screen in the previous frame, -1..1
float2 previous_position(float2 uv, float depth)
{
    float3 pos = mul(float4(uv * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), depth, 1.0f), mb_curFrame_to_prevFrame).xyw;
    return clamp(pos.xy / pos.z, -1.5f, 1.5f);
}

// samples nearer to the camera than the pixel do not count
void add_sample(inout float4 sum, inout float total, float2 uv, float depth, float weight)
{
    float4 color = frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, uv);
    float d = depthmap_point_texture.Sample(depthmap_pointsampler, uv).x;
    if (mb_depthCullValue > 0.000001f)
        weight = depth - d > mb_depthCullValue ? 0.0f : weight;
    sum += color * weight;
    total += weight;
}

// nine samples along the way of the pixel
float4 ps_combine(VS_OUTPUT IN) : SV_Target
{
    float depth = depthmap_point_texture.Sample(depthmap_pointsampler, IN.uv).x;
    float2 velocity = (IN.uv * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f) - previous_position(IN.uv, depth)) * 0.5f;
    velocity = -velocity * mb_velocity_factor;
    if (mb_clampVelocity > 0)
        velocity = clamp(velocity, -12.6f, 12.6f);
    float2 step = velocity / 9.0f;

    float weights[9] = { 0.25f, 0.2f, 0.2f, 0.1f, 0.1f, 0.05f, 0.05f, 0.03f, 0.02f };
    float4 sum = 0.0f;
    float total = 1.0f;
    float2 uv = IN.uv;
    for (int i = 0; i < 9; i++)
    {
        add_sample(sum, total, uv, depth, mb_useWeightedSampling > 0 ? weights[i] : 1.0f);
        uv += step;
    }
    return sum / total;
}

// movement of the camera, not longer than mb_clampVelocity
float4 ps_velocity(VS_OUTPUT IN) : SV_TARGET
{
    float depth = depthmap_point_texture.Load(int3(IN.position.xy, 0)).x;
    float2 prev = previous_position(IN.uv, depth);
    float2 velocity = IN.uv * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f) - prev;
    velocity = velocity * mb_velocity_factor * float2(0.1f, -0.1f);
    return float4(normalize(velocity) * min((float)mb_clampVelocity, length(velocity)), 0.0f, 0.0f);
}

// longest velocity of 16 x 16 pixels
float4 ps_tile_max(VS_OUTPUT IN) : SV_Target
{
    int2 pixel = (int2)IN.position.xy * 16;
    float3 longest = 0.0f;      // x = square of the length, yz = velocity
    [loop] for (int y = 0; y < 16; y++)
        [loop] for (int x = 0; x < 16; x++)
        {
            float3 v;
            v.yz = mb_velocity_texture.Load(int3(pixel + int2(x, y), 0)).xy;
            v.x = dot(v.yz, v.yz);
            if (v.x > longest.x)
                longest = v;
        }
    return float4(longest.yz, 0.0f, 0.0f);
}

// longest velocity of a tile and its eight neighbours
float4 ps_neighbor_max(VS_OUTPUT IN) : SV_Target
{
    int2 pixel = (int2)IN.position.xy;
    float3 longest = 0.0f;      // x = square of the length, yz = velocity
    [loop] for (int y = -1; y <= 1; y++)
        [loop] for (int x = -1; x <= 1; x++)
        {
            float3 v;
            v.yz = mb_velocity_tilemax_texture.Load(int3(pixel + int2(x, y), 0)).xy;
            v.x = dot(v.yz, v.yz);
            if (v.x > longest.x)
                longest = v;
        }
    return float4(longest.yz, 0.0f, 0.0f);
}

// x = length of a velocity, y = 1 / length
float2 clamp_speed(float speed)
{
    speed = max(speed, 0.00001f);
    return float2(speed, rcp(speed));
}

// 1 at the start of the way, 0 at its end
float cone(float dist, float2 speed)
{
    return saturate(1.0f - dist * speed.y);
}

// 0 on the way, 1 beyond of 110 % of its length
float beyond(float dist, float2 speed)
{
    return saturate((dist - 0.9f * speed.x) * speed.y * 5.0f);
}

// McGuire et al., "A Reconstruction Filter for Plausible Motion Blur"
float4 ps_reconstruct(VS_OUTPUT IN) : SV_Target
{
    int2 pixel = (int2)IN.position.xy;
    float2 longest = mb_velocity_tilemax_texture.Load(int3(pixel >> 4, 0)).xy;
    float2 way = longest * mb_screen_info.zw * 0.5f;      // in pixels
    float4 color = frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv);
    float taps = length(way);
    [branch] if (taps < 1.0f)
        return color;
    taps = mb_numTaps > 0 ? min(taps, (float)(mb_numTaps + 1)) : taps;
    float part = taps < 0.5f ? 1.0f : 1.0f / taps;

    float2 velocity = mb_velocity_texture.Load(int3(pixel, 0)).xy;
    float2 pixelWay = velocity * mb_screen_info.zw * 0.5f;
    float2 longestStep = longest * part;
    float2 step = way * part;
    int count = (int)taps - 1;
    float depth = depthmap_point_texture.Load(int3(pixel, 0)).x;

    float total = length(velocity) >= length(longest) ? 0.5f / length(pixelWay) : 1.0f;
    float4 sum = color * total;
    float depthScale = 1.0f / mb_depthCullValue;
    float2 position = trunc(IN.position.xy);
    float2 pixelSpeed = clamp_speed(length(velocity));
    float stepLength = length(longestStep);
    float offset;
    offset = 0.0f;
    for (int i = 1; i <= count; i++)
    {
        offset += 1.0f;
        int2 p = (int2)(offset * step + position);
        float4 s = frame_buffer_pointtexture.Load(int3(p, 0));
        float d = depthmap_point_texture.Load(int3(p, 0)).x;
        float2 v = mb_velocity_texture.Load(int3(p, 0)).xy;
        d -= depth;

        // soft comparison of the depth: the sample is in front of the pixel, or behind it
        float front = saturate(1.0f - d * depthScale);
        float behind = saturate(1.0f + d * depthScale);
        float2 speed = clamp_speed(length(v));
        float dist = i * stepLength;
        float a = beyond(dist, speed);
        float b = beyond(dist, pixelSpeed);
        float w = front * cone(dist, speed) + behind * cone(dist, pixelSpeed) + (2.0f - 2.0f * a) * (1.0f - b);
        total += w;
        sum += w * s;
    }
    offset = 0.0f;
    for (int j = 1; j <= count; j++)
    {
        offset -= 1.0f;
        int2 p = (int2)(offset * step + position);
        float4 s = frame_buffer_pointtexture.Load(int3(p, 0));
        float d = depthmap_point_texture.Load(int3(p, 0)).x;
        float2 v = mb_velocity_texture.Load(int3(p, 0)).xy;
        d -= depth;

        // soft comparison of the depth: the sample is in front of the pixel, or behind it
        float front = saturate(1.0f - d * depthScale);
        float behind = saturate(1.0f + d * depthScale);
        float2 speed = clamp_speed(length(v));
        float dist = j * stepLength;
        float a = beyond(dist, speed);
        float b = beyond(dist, pixelSpeed);
        float w = front * cone(dist, speed) + behind * cone(dist, pixelSpeed) + (2.0f - 2.0f * a) * (1.0f - b);
        total += w;
        sum += w * s;
    }
    return sum / total;
}

// the same code, but a separate function in the original
float4 ps_reconstruct_noise(VS_OUTPUT IN) : SV_Target
{
    int2 pixel = (int2)IN.position.xy;
    float2 longest = mb_velocity_tilemax_texture.Load(int3(pixel >> 4, 0)).xy;
    float2 way = longest * mb_screen_info.zw * 0.5f;      // in pixels
    float4 color = frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv);
    float taps = length(way);
    [branch] if (taps < 1.0f)
        return color;
    taps = mb_numTaps > 0 ? min(taps, (float)(mb_numTaps + 1)) : taps;
    float part = taps < 0.5f ? 1.0f : 1.0f / taps;

    float2 velocity = mb_velocity_texture.Load(int3(pixel, 0)).xy;
    float2 pixelWay = velocity * mb_screen_info.zw * 0.5f;
    float2 longestStep = longest * part;
    float2 step = way * part;
    int count = (int)taps - 1;
    float depth = depthmap_point_texture.Load(int3(pixel, 0)).x;

    float total = length(velocity) >= length(longest) ? 0.5f / length(pixelWay) : 1.0f;
    float4 sum = color * total;
    float depthScale = 1.0f / mb_depthCullValue;
    float2 position = trunc(IN.position.xy);
    float2 pixelSpeed = clamp_speed(length(velocity));
    float stepLength = length(longestStep);
    float offset;
    offset = 0.0f;
    for (int i = 1; i <= count; i++)
    {
        offset += 1.0f;
        int2 p = (int2)(offset * step + position);
        float4 s = frame_buffer_pointtexture.Load(int3(p, 0));
        float d = depthmap_point_texture.Load(int3(p, 0)).x;
        float2 v = mb_velocity_texture.Load(int3(p, 0)).xy;
        d -= depth;

        // soft comparison of the depth: the sample is in front of the pixel, or behind it
        float front = saturate(1.0f - d * depthScale);
        float behind = saturate(1.0f + d * depthScale);
        float2 speed = clamp_speed(length(v));
        float dist = i * stepLength;
        float a = beyond(dist, speed);
        float b = beyond(dist, pixelSpeed);
        float w = front * cone(dist, speed) + behind * cone(dist, pixelSpeed) + (2.0f - 2.0f * a) * (1.0f - b);
        total += w;
        sum += w * s;
    }
    offset = 0.0f;
    for (int j = 1; j <= count; j++)
    {
        offset -= 1.0f;
        int2 p = (int2)(offset * step + position);
        float4 s = frame_buffer_pointtexture.Load(int3(p, 0));
        float d = depthmap_point_texture.Load(int3(p, 0)).x;
        float2 v = mb_velocity_texture.Load(int3(p, 0)).xy;
        d -= depth;

        // soft comparison of the depth: the sample is in front of the pixel, or behind it
        float front = saturate(1.0f - d * depthScale);
        float behind = saturate(1.0f + d * depthScale);
        float2 speed = clamp_speed(length(v));
        float dist = j * stepLength;
        float a = beyond(dist, speed);
        float b = beyond(dist, pixelSpeed);
        float w = front * cone(dist, speed) + behind * cone(dist, pixelSpeed) + (2.0f - 2.0f * a) * (1.0f - b);
        total += w;
        sum += w * s;
    }
    return sum / total;
}

technique MB_COMBINE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_combine();
    }
}

technique MB_VELOCITY
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_velocity();
    }
}

technique MB_VELOCITY_TILE_MAX
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_tile_max();
    }
}

technique MB_VELOCITY_NEIGHBOR_MAX
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_neighbor_max();
    }
}

technique MB_VELOCITY_FINAL
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_reconstruct();
    }
}

technique MB_VELOCITY_FINAL_NOISE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_reconstruct_noise();
    }
}
