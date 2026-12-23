// lynxStreamers.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float3 cameraPosition : PARTICLE;
float fZBias : PARTICLE;
float4 vPivotShift : PARTICLE;
int iScreenSpace : PARTICLE;
float fRenderSimpleAlpha : PARTICLE;
int timeNow : PARTICLE;
bool bModuloPosition : PARTICLE;
float3 dimensions : PARTICLE;
int iNoFadeFar : PARTICLE;
float fCameraPush : PARTICLE;
bool bUseColorMult : PARTICLE;
float4 vColorMult : PARTICLE;
float4 vColorMultSpread : PARTICLE;
bool bUseColorRamp : PARTICLE;
float4 vColorRamp[4] : PARTICLE;
float4 vColorRampTimes : PARTICLE;
int numParticles : PARTICLE;
int iTile : PARTICLE;
int pclsPerStreamer : PARTICLE;
float4 vStreamerFreqMean : PARTICLE;
float4 vStreamerFreqSpread : PARTICLE;
float4 vStreamerAmplitudeMean : PARTICLE;
float4 vStreamerAmplitudeSpread : PARTICLE;
float fStreamerTimeMod : PARTICLE;
float fStreamerLengthMod : PARTICLE;
float4 vStreamerSpeed : PARTICLE;
bool bUseTeamColor : PARTICLE;
float4 vTeamColorPresence : PARTICLE;
float4 vTeamColor1 : PARTICLE;
float4 vTeamColor2 : PARTICLE;
float4 vTeamColor3 : PARTICLE;
float fSunDarken : PARTICLE;
float fSunPower : PARTICLE;
float fStreamerLightMin : PARTICLE;
float fStreamerLightMult : PARTICLE;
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
    float4 position : POSITION;
    float4 seed : TEXCOORD0; // w = seed of the random numbers
    float4 uv : TEXCOORD1; // w = index in the streamer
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

// one of the three team colours
float4 team_color(float r)
{
    r += 0.00001f;
    return r < 0.333f ? vTeamColor1 : (r < 0.666f ? vTeamColor2 : vTeamColor3);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float seed = IN.seed.w;
    float4 color = 1.0f;
    if (bUseColorMult)
        color = vColorMult;

    // sum of four waves
    float4 rnd = random4(seed);
    float4 teamColor = team_color(rnd.x + 0.5f);
    if (bUseTeamColor)
        color *= teamColor;
    float r = random4(seed).x;
    float4 frequency = vStreamerFreqMean + r * vStreamerFreqSpread;
    float4 amplitude = vStreamerAmplitudeMean + r * vStreamerAmplitudeSpread;
    float t = IN.uv.w / (pclsPerStreamer - 1.0f);
    amplitude *= pow(abs(t), fStreamerLengthMod);
    float4 phase = -timeNow * vStreamerSpeed + frequency * t;
    float4 wave = amplitude * sin(phase);
    float m = 1.0f - fStreamerTimeMod;
    float shift = wave.x * m + wave.y * m + wave.z * m + wave.w * m;
    float light = fStreamerLightMin + fStreamerLightMult * abs(shift);

    // in a random direction; the untransformed position is added to the world position
    float3 pos = IN.position.xyz + shift * normalize(rnd.xyz);

    color.xyz *= light;
    float3 worldPos = mul(gWorldXform, float4(IN.position.xyz, 1.0f)).xyz + pos;

    // fades out far away
    float dist = length(cameraPosition - worldPos);
    float fade = 1.0f - pow(saturate((dist - dimensions.x * 2.0f) / (dimensions.x * 2.0f)), 10.0f);
    if (iNoFadeFar == 0 && bModuloPosition)
        color.w *= fade;
    OUT.color = color;

    OUT.uv.xzw = float3(IN.uv.xz, 1.0f);
    OUT.uv.y = iTile < 0.00001f ? t : IN.uv.y;
    float3 viewPos = mul(gViewXform, float4(worldPos, 1.0f)).xyz;
    OUT.position = mul(gProjectionXform, float4(viewPos, 1.0f));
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
