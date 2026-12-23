// lynx_quad_novfetch.fx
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

struct VS_INPUT
{
    float4 position : POSITION0;         // w = corner index * 1000 + size
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 uv : TEXCOORD1;
    float4 position : SV_POSITION;
};

// corners of the two triangles
static const float2 corners[6] = { float2(0.0f, 1.0f), float2(0.0f, 0.0f), float2(1.0f, 0.0f), float2(1.0f, 0.0f), float2(1.0f, 1.0f), float2(0.0f, 1.0f) };

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    int index = floor(IN.position.w * 0.001f);
    float2 uv = corners[index];
    float size = IN.position.w % 1000.0f;
    OUT.uv = float4(uv, 0.0f, 1.0f);
    float4 worldPos = float4(mul(float4(IN.position.xyz, 1.0f), gWorldXform).xyz, 1.0f);
    float3 viewPos = mul(worldPos, gViewXform).xyz;
    viewPos.xy += size * float2(uv.x - 0.5f, 0.5f - uv.y);
    OUT.position = mul(float4(viewPos, 1.0f), gProjectionXform);
    OUT.position.z -= fZBias;
    return OUT;
}

// red frame and diagonals, the rest is transparent
float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float2 uv = IN.uv.xy;
    float4 color = float4(1.0f, 1.0f, 1.0f, 0.0f);
    if (uv.x < 0.1f || uv.x > 0.9f || uv.y < 0.1f || uv.y > 0.9f || abs(abs(uv.y - 0.5f) - abs(uv.x - 0.5f)) < 0.003f)
        color = float4(1.0f, 0.0f, 0.0f, 1.0f);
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
        PixelShader = compile ps_5_0 ps_main();
    }
}
