// lynxConfetti.fx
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
    float4 rotation : TEXCOORD0;         // xyz = angles or direction, w = time of birth, also the seed of the random numbers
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

// pseudo random number 0..1
float random(float seed)
{
    float sum = frac(seed);
    sum += frac(seed * 0.017671635f);
    sum += frac(seed * 0.12389707f);
    sum += frac(seed * 1.32098743f);
    sum += frac(seed * 11.0798402f);
    sum += frac(seed * 125.019386f);
    return frac(sum);
}

// one of the three custom colours
float4 custom_color(float r)
{
    r += 0.00001f;
    return r < 0.333f ? vCustomColor1 : (r < 0.666f ? vCustomColor2 : vCustomColor3);
}

// keeps the particles in a box in front of the camera
float3 wrap_position(float3 pos)
{
    float3 axis = gWorldViewXform[2].xyz;
    float3 shift = (-fCameraPush - 1.0f) * dimensions * float3(-axis.x, -axis.y, axis.z);
    float3 front = axis * float3(1.0f, -1.0f, -1.0f);
    shift += front * view_depth(0.0f);
    pos -= cameraPosition;
    pos = fmod(pos - shift, dimensions);
    pos -= (pos >= dimensions * 0.5f) * dimensions;
    return shift + pos;
}

// corner of a quad that is rotated by three angles
float3 rotated_corner(float2 uv, float3 angles)
{
    float3 s, c;
    sincos(angles, s, c);
    float2 corner = vPivotShift.xy + uv - 0.5f;
    float3 right = float3(c.x * c.y, s.x * c.y, s.y);
    float3 up = float3(c.x * s.y * s.z - s.x * c.z, s.x * s.y * s.z + c.x * c.z, c.y * s.z);
    return float3(corner.x, -corner.x, -corner.x) * right + float3(corner.y, -corner.y, corner.y) * up;
}

// 1 - darkening by the vertical part of the quad direction
float sun_light(float3 angles)
{
    float3 s, c;
    sincos(angles, s, c);
    float3 right = normalize(float3(c.x * c.y, -s.x * c.y, -s.y));
    return 1.0f - fSunDarken * abs(dot(right, float3(0.0f, -1.0f, 0.0f)));
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = float4(IN.uv.xyz, 1.0f);
    float4 color = bUseColorMult ? vColorMult : 1.0f;
    if (iUseCustomColor)
        color *= custom_color(random(IN.rotation.w));
    float3 offset = rotated_corner(IN.uv.xy, IN.rotation.xyz);
    color.xyz *= sun_light(IN.rotation.xyz);
    OUT.color = color;
    offset *= color.w <= 0.00001f ? 0.0f : 1.0f;

    float3 pos = IN.position.xyz;
    if (bModuloPosition)
        pos = wrap_position(pos);
    float3 worldPos = mul(float4(pos, 1.0f), gWorldXform).xyz;
    float3 viewPos = (1 - iScreenSpace) * mul(float4(worldPos, 1.0f), gViewXform).xyz + iScreenSpace * worldPos;
    float scale = length(gWorldXform[0].xyz) * IN.position.w;
    viewPos += scale * offset;

    float4 pos4 = float4(viewPos, 1.0f);
    OUT.worldPos = mul(pos4, gViewInverse).xyz;
    OUT.viewPos = pos4;
    OUT.position = mul(pos4, gProjectionXform);
    OUT.position.z -= fZBias;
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

// colour with the light that passes through the particle
float4 light_color(float4 color, float4 particleColor, float3 viewPos)
{
    float density = dot(color.xyz * color.w * particleColor.w, float3(0.299f, 0.587f, 0.114f));
    float dist = length(mul(float4(vLightPosition.xyz, 1.0f), gViewXform).xyz - viewPos);
    float size = max(vLightParams.x, 0.00001f);
    float light = saturate((density * size + dist) / (2.0f * size) * (density * size / size));
    float3 worldPos = mul(float4(viewPos, 1.0f), gViewInverse).xyz;
    light = pow(max(1.0f - length(worldPos - vLightPosition.xyz) / fLightRadius, 0.0f), fLightFalloff) * light;
    return bUseLighting ? vLightColor * light + particleColor : particleColor;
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
    color *= light_color(color, IN.color, IN.viewPos.xyz);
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

technique AlphaBlendNoZ
{
    pass Pass0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = false;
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

technique DepthOnly
{
    pass Pass0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 0;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_depth();
    }
}
