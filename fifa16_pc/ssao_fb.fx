// ssao_fb.fx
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

Texture2D ssao_texture;

SamplerState ssao_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D ssao_scenenormal;

SamplerState ssao_scenenormal_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D ssao_randnormal;

SamplerState ssao_randnormal_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D ssao_blur_texture;

SamplerState ssao_blur_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

cbuffer SsaoData
{
    float2 FocalLen;
    float2 InvFocalLen;
    float2 InvResolution;
    float2 Resolution;
    float2 CameraInfo;
    float4 Params1;
    float4 Params2;
    float4 Params3;
};

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = uv
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float2 uv : TEXCOORD0;
};

struct VS_OUTPUT_BLUR
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    OUT.uv = IN.position.zw;
    return OUT;
}

VS_OUTPUT_BLUR vs_blur(VS_INPUT IN)
{
    VS_OUTPUT_BLUR OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// Horizon based ambient occlusion (Bavoil and Sainz, NVIDIA)
// Params1: x = largest number of steps, z = radius, w = 1 / radius
// Params2: x = square of the radius, z = bias, w = strength of the falloff
// Params3: x = strength, y = largest radius on the screen, w = radius where the alpha of the normals is 0
static const float DIRECTIONS = 6.0f;

float view_depth(float2 uv)
{
    return -(CameraInfo.x / (-depthmap_point_texture.SampleLevel(depthmap_pointsampler, uv, 0.0f).x - CameraInfo.y));
}

float3 view_position(float2 uv, float z)
{
    return float3((uv * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f)) * InvFocalLen * z, z);
}

float3 fetch_position(float2 uv) { return view_position(uv, view_depth(uv)); }

float length2(float3 v) { return dot(v, v); }
float inv_length(float2 v) { return 1.0f / (length(v) + 0.0000001f); }

// the shorter one of the two differences
float3 min_diff(float3 p, float3 next, float3 previous)
{
    float3 a = next - p;
    float3 b = p - previous;
    return length2(a) < length2(b) ? a : b;
}

float tan_to_sin(float x) { return x / sqrt(x * x + 1.0f); }

// tangent of the angle of the surface in a direction
float surface_tangent(float2 offset, float3 dPdu, float3 dPdv)
{
    float3 t = offset.x * dPdu + offset.y * dPdv;
    return -t.z * inv_length(t.xy) + Params2.z;
}

float horizon_occlusion(float2 uv0, float2 dir, float2 stepUV, float steps, float random, float3 pos, float3 dPdu, float3 dPdv, float invRadius2)
{
    float2 start = random * (dir * stepUV);
    float2 uv = start + (dir * InvResolution + uv0);
    float tanH = surface_tangent(round((uv - uv0) * Resolution) * InvResolution, dPdu, dPdv);
    float occlusion = 0.0f;
    float last = 0.0f;
    [loop] for (float i = 0.0f; i < steps; i += 1.0f)
    {
        // centre of the pixel
        float2 pixelUV = uv - (frac(uv * Resolution) - 0.5f) * InvResolution;
        float3 s = fetch_position(pixelUV);
        uv += dir * stepUV;
        float dist2 = length2(s - pos);
        [branch] if (dist2 < Params2.x)
        {
            float tanS = (pos.z - s.z) * inv_length(s.xy - pos.xy);
            [branch] if (tanS > tanH)
            {
                // the horizon got higher
                float tanT = surface_tangent(pixelUV - uv0, dPdu, dPdv);
                float sinS = tan_to_sin(tanS);
                float sinT = tan_to_sin(tanT);
                float ratio = dist2 * invRadius2;
                float ao = sinS - sinT;
                occlusion += (1.0f - Params2.w * ratio) * (ao - last);
                tanH = tanS;
                last = ao;
            }
        }
    }
    return occlusion;
}

float4 ps_generate(VS_OUTPUT IN) : SV_Target
{
    float z = view_depth(IN.uv);
    float alpha = ssao_scenenormal.Sample(ssao_scenenormal_sampler, IN.uv).w;
    float3 random = ssao_randnormal.Sample(ssao_randnormal_sampler, IN.uv * Resolution / 64.0f).xyz;
    float radius = lerp(Params3.w, Params1.z, alpha) * FocalLen.x * 0.5f / z * Resolution.x;     // in pixels
    [branch] if (radius < 1.0f)
        return float4(1.0f, 1.0f, 1.0f, 0.0f);
    float3 pos = view_position(IN.uv, z);
    random = random * 2.0f - 1.0f;

    // number and size of the steps
    float steps = min(radius, Params1.x);
    float stepSize = radius / (steps + 1.0f);
    float largest = Resolution.x * Params3.y;
    float maxSteps = largest / stepSize;
    [flatten] if (maxSteps < steps)
    {
        steps = max(floor(maxSteps + random.z), 1.0f);
        stepSize = largest / steps;
    }
    float2 stepUV = stepSize * InvResolution;

    float3 right = fetch_position(IN.uv + float2(InvResolution.x, 0.0f));
    float3 left = fetch_position(IN.uv + float2(-InvResolution.x, 0.0f));
    float3 top = fetch_position(IN.uv + float2(0.0f, InvResolution.y));
    float3 bottom = fetch_position(IN.uv + float2(0.0f, -InvResolution.y));
    float3 dPdu = min_diff(pos, right, left);
    float3 dPdv = min_diff(pos, top, bottom) * (Resolution.y * InvResolution.x);

    float invRadius2 = Params1.w * Params1.w;
    float occlusion = 0.0f;
    [loop] for (float d = 0.0f; d < DIRECTIONS; d += 1.0f)
    {
        float s, c;
        sincos(d * (2.0f * 3.14159265f / DIRECTIONS), s, c);
        float2 dir = float2(c * random.x - s * random.y, c * random.y + s * random.x);
        occlusion += horizon_occlusion(IN.uv, dir, stepUV, steps, random.z, pos, dPdu, dPdv, invRadius2);
    }
    return float4(1.0f - occlusion * Params3.x / DIRECTIONS, z, 0.0f, 1.0f);
}

// one side of the blur; samples at another depth count less; x = occlusion, y = depth
void blur_side(float2 uv0, float2 step, float depth, inout float sum, inout float total)
{
    float r = 1.0f;
    [loop] for (; r <= 2.5f; r += 1.0f)
    {
        float2 s = ssao_blur_texture.Sample(ssao_blur_sampler, r * step + uv0).xy;
        float dz = depth - s.y;
        float weight = exp2(-r * r * (1.0f / 18.0f) - dz * dz);
        sum += weight * s.x;
        total += weight;
    }
    // the rest with one sample for two pixels
    [loop] for (; r <= 5.0f; r += 2.0f)
    {
        float2 s = ssao_blur_texture.Sample(ssao_blur_sampler, (r + 0.5f) * step + uv0).xy;
        float dz = depth - s.y;
        float weight = exp2(-r * r * (1.0f / 18.0f) - dz * dz);
        sum += weight * s.x;
        total += weight;
    }
}

float2 blur(float2 uv, float2 step)
{
    float2 centre = ssao_blur_texture.Sample(ssao_blur_sampler, uv).xy;
    float sum = centre.x;
    float total = 1.0f;
    blur_side(uv, step, centre.y, sum, total);
    blur_side(uv, -step, centre.y, sum, total);
    return float2(sum / total, centre.y);
}

float4 ps_blur_x(VS_OUTPUT_BLUR IN) : SV_Target
{
    return float4(blur(IN.uv, float2(InvResolution.x, 0.0f)), 0.0f, 1.0f);
}

float4 ps_blur_y(VS_OUTPUT_BLUR IN) : SV_Target
{
    return float4(blur(IN.uv, float2(0.0f, InvResolution.y)).xxx, 1.0f);
}

technique SSAO_GENERATE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_generate();
    }
}

technique SSAO_BLUR_X
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_blur();
        PixelShader = compile ps_5_0 ps_blur_x();
    }
}

technique SSAO_BLUR_Y
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_blur();
        PixelShader = compile ps_5_0 ps_blur_y();
    }
}
