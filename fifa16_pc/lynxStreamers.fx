// lynxStreamers.fx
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
    float4 position : POSITION0;
    float4 seed : TEXCOORD0;             // w = seed of the random numbers
    float4 uv : TEXCOORD1;               // w = index in the streamer
};

struct VS_OUTPUT
{
    float4 uv : TEXCOORD0;
    float4 color : TEXCOORD1;
    float3 worldPos : TEXCOORD2;
    float4 viewPos : TEXCOORD5;
    float4 position : SV_POSITION;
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

// one of the three custom colours
float4 custom_color(float r)
{
    r += 0.00001f;
    return r < 0.333f ? vCustomColor1 : (r < 0.666f ? vCustomColor2 : vCustomColor3);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float t = IN.uv.w / (pclsPerStreamer - 1);
    OUT.uv.xzw = float3(IN.uv.xz, 1.0f);
    OUT.uv.y = iTile < 0.00001f ? t : IN.uv.y;

    float seed = IN.seed.w;
    float4 rnd = random4(seed);
    float4 color = bUseColorMult ? vColorMult : 1.0f;
    if (iUseCustomColor)
        color *= custom_color(rnd.x + 0.5f);

    // sum of four waves
    float r = random4(seed).x;
    float4 frequency = vStreamerFreqMean + r * vStreamerFreqSpread;
    float4 amplitude = vStreamerAmplitudeMean + r * vStreamerAmplitudeSpread;
    amplitude *= pow(abs(t), fStreamerLengthMod);
    float4 phase = -timeNow * vStreamerSpeed + frequency * t;
    float m = 1.0f - fStreamerTimeMod;
    float shift = amplitude.x * sin(phase.x) * m + amplitude.y * sin(phase.y) * m + amplitude.z * sin(phase.z) * m + amplitude.w * sin(phase.w) * m;

    // in a random direction; the untransformed position is added to the world position
    float3 pos = IN.position.xyz + shift * normalize(rnd.xyz);
    float light = fStreamerLightMin + fStreamerLightMult * abs(shift);
    float3 worldPos = mul(float4(IN.position.xyz, 1.0f), gWorldXform).xyz + pos;

    // fades out far away
    float dist = length(cameraPosition - worldPos);
    float fade = 1.0f - pow(saturate((dist - dimensions.x * 2.0f) / (dimensions.x * 2.0f)), 10.0f);
    if (bModuloPosition && iNoFadeFar == 0)
        color.w *= fade;
    color.xyz *= light;
    OUT.color = color;

    float4 pos4 = float4(mul(float4(worldPos, 1.0f), gViewXform).xyz, 1.0f);
    OUT.worldPos = mul(pos4, gViewInverse).xyz;
    OUT.viewPos = pos4;
    OUT.position = mul(pos4, gProjectionXform);
    return OUT;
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
    return min(pow(max(coc - 0.08f, 0.0f) / 0.3f, 0.2f), 1.0f);
}

// 0 = near plane, 1 = far plane
float linear_depth(float depth)
{
    float z = view_depth(depth);
    float near = view_depth(0.0f);
    float far = view_depth(1.0f);
    return (z - near) / (far - near);
}

// distance from the camera (negative) of the object behind the particle
float scene_depth(float2 pixel)
{
    float depth = depthTexture.Load(int3(pixel, 0), int2(0, 0)).x;
    depth = bNonLinearDepth ? linear_depth(depth) : depth;
    float near = view_depth(0.0f);
    float far = view_depth(1.0f);
    return depth * (far - near) + near;
}

float4 particle_color(VS_OUTPUT IN)
{
    float blur = blur_amount(IN.position.z);
    float mip = blur * 2.999f;
    float alpha = lerp(1.0f, 0.2f, blur);
    float4 color = texture0.SampleBias(Sampler_LinearClamp, IN.uv.xy, mip);
    clip(color.w - 1.0f / 255.0f);
    color *= color;
    float scene = scene_depth(IN.position.xy);
    clip(scene - view_depth(IN.position.z));
    color.w *= alpha;
    color *= IN.color;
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
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_additive();
    }
}
