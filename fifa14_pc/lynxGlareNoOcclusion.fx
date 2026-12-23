// lynxGlareNoOcclusion.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float3 cameraPosition : PARTICLE;
float fZBias : PARTICLE;
float4 vPivotShift : PARTICLE;
int iScreenSpace : PARTICLE;
float fRenderSimpleAlpha : PARTICLE;
int ageMax : PARTICLE;
int timeNow : PARTICLE;
float fTimeSpeed : PARTICLE;
float fAgeWarp : PARTICLE;
float3 stretch : PARTICLE;
bool bStretchPerParticle : PARTICLE;
bool bModuloPosition : PARTICLE;
float3 dimensions : PARTICLE;
int iNoFadeFar : PARTICLE;
float fCameraPush : PARTICLE;
float fFadeDistance : PARTICLE;
int iAlign : PARTICLE;
bool bUseAnimTexture : PARTICLE;
int iAnimTextureMode : PARTICLE;
int iAnimTextureCount : PARTICLE;
int iAnimTextureRows : PARTICLE;
float fAnimTextureSpeed : PARTICLE;
int iAnimTextureRandomStart : PARTICLE;
bool bUseColorMult : PARTICLE;
float4 vColorMult : PARTICLE;
float4 vColorMultSpread : PARTICLE;
bool bUseColorRamp : PARTICLE;
float4 vColorRamp[4] : PARTICLE;
float4 vColorRampTimes : PARTICLE;
bool bUseSizeMult : PARTICLE;
float fSizeMultX : PARTICLE;
float fSizeMultY : PARTICLE;
bool bUseSizeRamp : PARTICLE;
float4 vSizeRamp : PARTICLE;
float4 vSizeRampTimes : PARTICLE;
float fGlareSizeMultSpread : PARTICLE;
float fGlareBloomScale : PARTICLE;
float fGlareBloomSpread : PARTICLE;
float fGlareSensitivityCenter : PARTICLE;
float fGlareSensitivityEdge : PARTICLE;
float fGlareSensitivityPower : PARTICLE;
float fGlareRotationRate : PARTICLE;
float fGlareDirCenterPower : PARTICLE;
float fGlareDirEdgePower : PARTICLE;
float fGlareDirOrientation : PARTICLE;
float fGlareDirSeed : PARTICLE;
bool bUseGlareSeed : PARTICLE;
float fFlareOffsetScale : PARTICLE;
float fFlareEndScale : PARTICLE;
float fFlareMovementRate : PARTICLE;
bool bUseLighting : PARTICLE;
float4 vLightPosition : PARTICLE;
float4 vLightColor : PARTICLE;
float fLightRadius : PARTICLE;
float fLightFalloff : PARTICLE;
bool bUseTeamColor : PARTICLE;
float4 vTeamColorPresence : PARTICLE;
float4 vTeamColor1 : PARTICLE;
float4 vTeamColor2 : PARTICLE;
float4 vTeamColor3 : PARTICLE;
float fSunDarken : PARTICLE;
float fSunPower : PARTICLE;
float4x4 gWorldXform : WORLD;
float4x4 gViewXform : VIEW;
float4x4 gProjectionXform : PROJECTION;
float4x4 gWorldViewXform : WORLDVIEW;
float4x4 gWorldViewProjectionXform : WORLDVIEWPROJECTION;
float4x4 gWorldITXform : WORLDIT;
float4x4 gViewITXform : VIEWIT;
float4x4 gProjectionInverse : PROJECTIONINV;
float4x4 gViewInverse : VIEWINVERSE;
string MatrixOrder = "gl";

texture texture0 : PARTICLE < string name = "white.dds"; >;
sampler textureSampler : PARTICLE < string Texture = "texture0"; string name = "white.dds"; > = sampler_state
{
    AddressU = Wrap;
    AddressV = Wrap;
    BorderColor = 0;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    MipMapLodBias = -1.0f;
    MaxMipLevel = 0;
    MaxAnisotropy = 1;
    AddressW = Wrap;
    Texture = <texture0>;
};

struct VS_INPUT
{
    float4 position : POSITION; // w = size
    float4 params : TEXCOORD0; // x = angle, y = position on the flare line, z = seed
    float4 uv : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD1;
    float4 color : TEXCOORD3;
};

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

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = float4(IN.uv.xyz, 1.0f);
    float3 params = IN.params.xyz * (1.0f - bStretchPerParticle);
    float4 rnd = random4(params.z);
    OUT.color = vColorMultSpread * rnd + vColorMult;

    float size = fGlareSizeMultSpread * rnd.y + 1.0f;

    float3 worldPos = mul(gWorldXform, float4(IN.position.xyz, 1.0f)).xyz;
    float3 dir = cameraPosition - worldPos;
    float dist = length(dir);
    dir = normalize(dir);
    float3 forward = gViewXform[2].xyz;
    forward.x += rnd.x * fGlareBloomSpread;
    forward = normalize(forward);

    // how central the light is in the view: in 3D and only horizontally
    float power = 1.0f + fGlareSensitivityPower;
    float center = dot(forward, dir);
    float flatCenter = dot(normalize(float3(forward.x, 0.0f, forward.z)), normalize(float3(dir.x, 0.0f, dir.z)));
    float amount = max(pow(abs(center), power), pow(abs(flatCenter), power));
    float bloom = saturate((fGlareSensitivityCenter - (1.0f - amount)) / max(0.00001f, fGlareSensitivityCenter));
    bloom += saturate((fGlareSensitivityEdge - amount) / max(0.00001f, fGlareSensitivityEdge));

    size += bloom * fGlareBloomScale;
    size += fFlareEndScale * params.y;
    size *= IN.position.w;

    // flares move on the line through the middle of the screen
    float3 viewPos = mul(gViewXform, float4(worldPos, 1.0f)).xyz;
    float shift = params.y * fFlareOffsetScale * dist * 0.01f;
    shift *= abs(viewPos.x) * fFlareMovementRate * 0.01f + 1.0f;
    viewPos.xy -= shift * viewPos.xy;

    // turns with the horizontal view angle
    float angle = params.x + fGlareDirOrientation + fGlareRotationRate * acos(dot(gViewXform[0].xyz, dir));
    float s, c;
    sincos(angle, s, c);
    float2 corner;
    corner.x = (vPivotShift.x + IN.uv.x - 0.5f) * fSizeMultX;
    corner.y = (vPivotShift.y - IN.uv.y + 0.5f) * fSizeMultY;
    viewPos.xy += size * float2(corner.x * c - corner.y * s, -corner.x * s - corner.y * c);

    OUT.position = mul(gProjectionXform, float4(viewPos, 1.0f));
    OUT.position.z -= fZBias;
    return OUT;
}

float4 ps_alpha(VS_OUTPUT IN) : COLOR
{
    return tex2D(textureSampler, IN.uv.xy) * IN.color;
}

// alpha = largest channel
float4 ps_additive(VS_OUTPUT IN) : COLOR
{
    float4 color = tex2D(textureSampler, IN.uv.xy) * IN.color;
    color.xyz *= color.w;
    color.w = max(color.x, max(color.y, color.z));
    return color;
}

technique AlphaBlend
{
    pass Pass0
    {
        AlphaTestEnable = true;
        AlphaRef = 1;
        AlphaFunc = Greater;
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        CullMode = None;
        ZEnable = true;
        ZWriteEnable = false;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_alpha();
    }
}
technique AdditiveBlend
{
    pass Pass0
    {
        AlphaTestEnable = true;
        AlphaRef = 1;
        AlphaFunc = Greater;
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        CullMode = None;
        ZEnable = true;
        ZWriteEnable = false;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_additive();
    }
}
