// lynxGlare.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

cbuffer TransformConstants : register(b0)
{
    float4x4 gWorldXform;
    float4x4 gViewXform;
    float4x4 gProjectionXform;
    float4x4 gWorldViewXform;
    float4x4 gWorldViewProjectionXform;
    float4x4 gViewInverse;
    float4x4 gPrevView;
    float4 gCameraInfo;
};

cbuffer ParticleConstants : register(b1)
{
    float3 cameraPosition;
    float fZBias;
    float4 vPivotShift;
    int iScreenSpace;
    float fRenderSimpleAlpha;
    int ageMax;
    int timeNow;
    float fTimeSpeed;
    float fAgeWarp;
    float3 stretch;
    uint bStretchPerParticle;
    float3 dimensions;
    uint bModuloPosition;
    int iNoFadeFar;
    float fCameraPush;
    float fFadeDistance;
    int iAlign;
    int iAnimTextureMode;
    int iAnimTextureCount;
    int iAnimTextureRows;
    uint bUseAnimTexture;
    float fAnimTextureSpeed;
    int iAnimTextureRandomStart;
    uint bUseColorMult;
    float4 vColorMult;
    float4 vColorMultSpread;
    uint bUseColorRamp;
    float4 vColorRamp[4];
    float4 vColorRampTimes;
    uint bUseSizeMult;
    float fSizeMultX;
    float fSizeMultY;
    uint bUseSizeRamp;
    float4 vSizeRamp;
    float4 vSizeRampTimes;
    int numParticles;
    int iTile;
    int pclsPerStreamer;
    float fDepthAlphaClip;
    float4 vStreamerFreqMean;
    float4 vStreamerFreqSpread;
    float4 vStreamerAmplitudeMean;
    float4 vStreamerAmplitudeSpread;
    float4 vStreamerSpeed;
    float fStreamerTimeMod;
    float fStreamerLengthMod;
    float fGlareSizeMultSpread;
    float fGlareBloomScale;
    float fGlareBloomSpread;
    float fGlareSensitivityCenter;
    float fGlareSensitivityEdge;
    float fGlareSensitivityPower;
    float fGlareRotationRate;
    float fGlareDirCenterPower;
    float fGlareDirOrientation;
    float fGlareDirSpeed;
    float fGlareDirEdgePower;
    float fFlareOffsetScale;
    float fFlareEndScale;
    float fFlareMovementRate;
    uint bUseGlareSeed;
    float fVbeamAngle;
    float fVbeamAngleSpread;
    float fVbeamLength;
    float fVbeamLengthSpread;
    float fZFeatherHeight;
    float fZFeatherDist;
    float fZFeatherBoxSize;
    float4 vLightPosition;
    float4 vLightColor;
    float4 vLightParams;
    float fLightRadius;
    float fLightFalloff;
    uint bUseLighting;
    uint iUseCustomColor;
    float4 vCustomColorPresence;
    float4 vCustomColor1;
    float4 vCustomColor2;
    float4 vCustomColor3;
    float fSunDarken;
    float fSunPower;
    float fStreamerLightMin;
    float fStreamerLightMult;
    float fZFeatherRange;
    float fNearFeatherRange;
    float fFarFeatherRange;
    uint iDepthBuffer;
    float4 vFrameBufferScale;
    uint iColorRampMode;
    uint bUseZFeather;
    uint bNonLinearDepth;
};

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

Texture2D texture0;
Texture2D texture1;
Texture2D texture2;
Texture2D texture3;
Texture2D depthTexture;
Texture2D weatherMap;

float Exposure = 1.0f;
float dof_mode = 0.0f;
float4 dof_coeff_phy = { 0.0f, 0.0f, 0.0f, 1.0f };
float2 dof_coc = { 0.3f, 0.3f };

struct VS_INPUT
{
    float4 position : POSITION0;         // w = size
    float4 params : TEXCOORD0;           // x = angle, y = position on the flare line, z = seed, w = visible part of the light
    float4 uv : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 uv : TEXCOORD0;
    float4 color : TEXCOORD1;
    float3 worldPos : TEXCOORD2;
    float4 viewPos : TEXCOORD5;
    float4 position : SV_POSITION;
};

struct PS_OUTPUT
{
    float4 color : SV_Target;
    float depth : SV_Depth;
};

// distance from the camera (negative) of a value in the depth buffer
float view_depth(float depth)
{
    return gCameraInfo.z - gCameraInfo.x / (-depth - gCameraInfo.y);
}

// four pseudo random numbers -0.5..0.5
float4 random4(float seed)
{
    float4 s = seed * float4(1.0f, 2.1902876f, 3.0987134f, 5.9078231f);
    float4 sum = frac(s);
    sum += frac(s * 0.017671635f);
    sum += frac(s * 0.12389707f);
    sum += frac(s * 1.32098743f);
    sum += frac(s * 11.0798402f);
    sum += frac(s * 125.019386f);
    return frac(sum) - 0.5f;
}

// four colours, vColorRampTimes = their times
float4 color_ramp(float age)
{
    float4 times = vColorRampTimes / vColorRampTimes.w;
    int i = 2;
    float t = (age - times.z) / (times.w - times.z);
    if (age < times.z)
    {
        i = 1;
        t = (age - times.y) / (times.z - times.y);
    }
    if (age < vColorRampTimes.y)
    {
        i = 0;
        t = (age - times.x) / (times.y - times.x);
    }
    return lerp(vColorRamp[i], vColorRamp[i + 1], t);
}

// 0 = in focus, 1 = blurred
float blur_amount(float depth)
{
    float coc;
    if (dof_mode == 0.0f)
        coc = clamp(abs(dof_coeff_phy.x - dof_coeff_phy.y * depth) + dof_coeff_phy.z, 0.0f, dof_coeff_phy.w);
    else
    {
        float2 parts = saturate(view_depth(depth) * dof_coeff_phy.xy + dof_coeff_phy.zw) * dof_coc;
        coc = parts.x + parts.y;
    }
    return min(pow(max(coc - 0.08f, 0.0f) / 0.3f, 8.0f), 1.0f);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.position.xyz, 1.0f);
    float3 worldPos = mul(pos, gWorldXform).xyz;
    // bStretchPerParticle switches the values per particle off
    float on = 1 - bStretchPerParticle;
    float3 params = IN.params.xyz * on;
    float angle = on * params.x + fGlareDirOrientation;
    float4 rnd = random4(params.z);
    float size = fGlareSizeMultSpread * rnd.y + 1.0f;
    float3 dir = cameraPosition - worldPos;
    float dist = length(dir);
    dir = normalize(dir);

    // larger in the middle and at the left and right edge of the screen
    float4 screenPos = mul(pos, gWorldViewProjectionXform);
    screenPos.xz /= screenPos.w;
    float edge = min(abs(screenPos.x), 1.0f);
    float center = 1.0f - edge;
    center = saturate(center - (1.0f - fGlareSensitivityCenter)) / max(fGlareSensitivityCenter, 0.00001f);
    edge = saturate(edge - (1.0f - fGlareSensitivityEdge)) / max(fGlareSensitivityEdge, 0.00001f);
    float bloom = smoothstep(0.0f, 1.0f, center) + smoothstep(0.0f, 1.0f, edge);
    size += bloom * fGlareBloomScale;
    size += fFlareEndScale * params.y;
    size *= sqrt(saturate(IN.params.w * 2.0f - 1.0f));

    // flares move on the line through the middle of the screen
    float3 viewPos = mul(float4(worldPos, 1.0f), gViewXform).xyz;
    float shift = params.y * fFlareOffsetScale * dist * 0.01f;
    shift = (abs(viewPos.x) * fFlareMovementRate * 0.01f + 1.0f) * shift;
    viewPos.x -= shift * viewPos.x;
    viewPos.y -= shift * viewPos.y;

    // turns with the horizontal view angle
    angle += fGlareRotationRate * acos(dot(float3(gViewXform[0].xy, -gViewXform[0].z), dir));
    float s, c;
    sincos(angle, s, c);
    float2 corner;
    corner.x = vPivotShift.x + IN.uv.x - 0.5f;
    corner.y = vPivotShift.y - IN.uv.y + 0.5f;
    float2 scale = bUseSizeMult ? float2(fSizeMultX, fSizeMultY) : 1.0f;
    corner *= scale;
    // wide glares get higher when they are out of focus
    float blur = blur_amount(screenPos.z);
    corner += corner * (blur * max(scale.yx / scale.y - 1.0f, 0.0f));
    float2 offset = float2(corner.x * c - corner.y * s, -corner.x * s - corner.y * c);
    size *= IN.position.w;
    viewPos.xy += size * offset;

    float4 pos4 = float4(viewPos, 1.0f);
    OUT.worldPos = mul(pos4, gViewInverse).xyz;
    OUT.position = mul(pos4, gProjectionXform);
    OUT.position.z -= fZBias;

    // iColorRampMode: 1 = colour by the distance from the middle of the screen, otherwise by the time
    float4 color = 1.0f;
    [branch] if (bUseColorRamp)
        color = color_ramp(iColorRampMode == 1 ? length(OUT.position.xy / OUT.position.w) / 1.414214f : fmod(timeNow * fTimeSpeed, 1.0f)).zyxw;
    if (bUseColorMult)
        color = color * vColorMult + rnd * vColorMultSpread;
    OUT.uv = float4(IN.uv.xyz, 1.0f);
    OUT.color = color;
    OUT.viewPos = pos4;
    return OUT;
}

// 0..1, the contrast (exponent) is 1
float soft_edge(float x)
{
    float y = saturate(2.0f * (x > 0.5f ? 1.0f - x : x)) * 0.5f;
    y = x > 0.5f ? 1.0f - y : y;
    return x < 1.0f ? y : 1.0f;
}

float4 particle_color(VS_OUTPUT IN)
{
    float blur = blur_amount(IN.position.z);
    float mip = blur * 2.999f;
    float alpha = lerp(1.0f, 0.2f, blur);
    float4 color = texture0.SampleBias(Sampler_LinearClamp, IN.uv.xy, mip);
    clip(color.w - 1.0f / 255.0f);
    color *= color;
    color.w *= alpha;
    color *= IN.color;
    // softer near the camera
    color.w *= soft_edge(saturate((-view_depth(0.0f) - IN.viewPos.z) / fFadeDistance));
    return color;
}

float4 ps_alpha(VS_OUTPUT IN) : SV_Target
{
    float4 color = particle_color(IN);
    if (color.w == 0.0f)
        clip(-1.0f);
    color.w *= Exposure;
    return color;
}

// alpha = largest channel
float4 ps_additive(VS_OUTPUT IN) : SV_Target
{
    float4 color = particle_color(IN);
    if (color.w == 0.0f)
        clip(-1.0f);
    color.w *= Exposure;
    color.xyz *= color.w;
    color.w = max(color.x, max(color.y, color.z));
    return color;
}

PS_OUTPUT ps_depth(VS_OUTPUT IN)
{
    PS_OUTPUT OUT;
    float4 color = particle_color(IN);
    if (color.w == 0.0f)
        clip(-1.0f);
    color.w *= Exposure;
    clip(color.w - fDepthAlphaClip);
    OUT.color = 0.0f;
    OUT.depth = IN.position.z / IN.position.w;
    return OUT;
}

technique AlphaBlend
{
    pass Pass0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_alpha();
    }
}

technique AdditiveBlend
{
    pass Pass0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_additive();
    }
}

technique DepthOnly
{
    pass Pass0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_depth();
    }
}
