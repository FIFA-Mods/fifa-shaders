// lynxRibbon.fx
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
    float4 previous : TEXCOORD0;         // xyz = position of the previous particle, w = time of birth
    float4 next : TEXCOORD1;             // xyz = position of the next particle, w = index
    float4 uv : TEXCOORD2;               // z = side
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

// four sizes, vSizeRampTimes = their times
float size_ramp(float age)
{
    float size = lerp(vSizeRamp.z, vSizeRamp.w, (age - vSizeRampTimes.z) / (vSizeRampTimes.w - vSizeRampTimes.z));
    if (age < vSizeRampTimes.z)
        size = lerp(vSizeRamp.y, vSizeRamp.z, (age - vSizeRampTimes.y) / (vSizeRampTimes.z - vSizeRampTimes.y));
    if (age < vSizeRampTimes.y)
        size = lerp(vSizeRamp.x, vSizeRamp.y, (age - vSizeRampTimes.x) / (vSizeRampTimes.y - vSizeRampTimes.x));
    return size;
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    int sideSign = IN.uv.z;
    float4 color = bUseColorMult ? vColorMult : 1.0f;
    float age;
    [branch] if (ageMax > 0.00001f)
    {
        age = pow(abs((timeNow - IN.previous.w) / ageMax), fAgeWarp);
        if (bUseColorRamp)
            color *= color_ramp(age).zyxw;
    }
    else
        age = 0.0f;
    float4 rnd = random4(IN.previous.w);
    if (bUseColorMult)
        color += vColorMultSpread * rnd;
    OUT.color = color;

    // without tiling the texture is stretched over the whole ribbon
    OUT.uv.xzw = float3(IN.uv.xz, 1.0f);
    OUT.uv.y = iTile < 0.00001f ? IN.next.w / (numParticles - 1) : IN.uv.y;

    // wide along the average normal of the two neighbouring segments, turned to the camera
    float3 worldPos = mul(float4(IN.position.xyz, 1.0f), gWorldXform).xyz;
    float3 toCamera = normalize(cameraPosition - worldPos);
    float3 segment = worldPos - mul(float4(IN.previous.xyz, 1.0f), gWorldXform).xyz;
    float3 side = cross(toCamera, segment);
    segment = mul(float4(IN.next.xyz, 1.0f), gWorldXform).xyz - worldPos;
    side = normalize(side + cross(toCamera, segment));
    float size = IN.position.w;
    if (bUseSizeRamp)
        size *= size_ramp(age);
    worldPos += sideSign * side * size;

    float4 pos4 = float4(mul(float4(worldPos, 1.0f), gViewXform).xyz, 1.0f);
    OUT.worldPos = mul(pos4, gViewInverse).xyz;
    OUT.position = mul(pos4, gProjectionXform);
    OUT.position.z -= fZBias;
    OUT.viewPos = pos4;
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
