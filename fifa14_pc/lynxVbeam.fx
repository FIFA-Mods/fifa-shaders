// lynxVbeam.fx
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
float fFadeDistance : PARTICLE;
int iAlign : PARTICLE;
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
float fVbeamAngle : PARTICLE;
float fVbeamAngleSpread : PARTICLE;
float fVbeamLength : PARTICLE;
float fVbeamLengthSpread : PARTICLE;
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
    float4 direction : TEXCOORD0; // w = seed of the random numbers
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

// four colours, vColorRampTimes = their times
float4 color_ramp(float age)
{
    int i = 2;
    float t = (age - vColorRampTimes.z) / (vColorRampTimes.w - vColorRampTimes.z);
    if (age < vColorRampTimes.z)
    {
        i = 1;
        t = (age - vColorRampTimes.y) / (vColorRampTimes.z - vColorRampTimes.y);
    }
    if (age < vColorRampTimes.y)
    {
        i = 0;
        t = (age - vColorRampTimes.x) / (vColorRampTimes.y - vColorRampTimes.x);
    }
    return lerp(vColorRamp[i], vColorRamp[i + 1], t);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 worldPos = mul(gWorldXform, float4(IN.position.xyz, 1.0f)).xyz;
    float3 toCamera = normalize(cameraPosition - worldPos);
    float4 rnd = random4(IN.direction.w);

    float4 color = 1.0f;
    if (bUseColorRamp)
        color = color_ramp(fmod(timeNow * fTimeSpeed, 1.0f));
    if (bUseColorMult)
        color = color * vColorMult + rnd * vColorMultSpread;

    // gets wider along its length
    float3 dir = normalize(mul(gWorldXform, float4(IN.direction.xyz, 1.0f)).xyz);
    float beamLength = fVbeamLength + rnd.w * fVbeamLengthSpread;
    float angle = fVbeamAngle + rnd.y * fVbeamAngleSpread;
    float width = 1.0f + beamLength * tan(angle * 0.5f);
    float3 side = normalize(cross(dir, toCamera));

    // invisible when seen from the end
    color.w *= 1.0f - pow(abs(dot(dir, toCamera)), 16.0f);

    width = IN.uv.y * width + (1.0f - IN.uv.y);
    worldPos -= (IN.uv.x - 0.5f) * side * width * IN.position.w + dir * IN.uv.y * beamLength;
    float3 viewPos = mul(gViewXform, float4(worldPos, 1.0f)).xyz;
    OUT.position = mul(gProjectionXform, float4(viewPos, 1.0f));
    OUT.position.z -= fZBias;
    // w: perspective correction of the wider end
    OUT.uv = float4(width * IN.uv.x, 1.0f - IN.uv.y, IN.uv.z, abs(width));
    OUT.color = color;
    return OUT;
}

float4 ps_alpha(VS_OUTPUT IN) : COLOR
{
    return tex2D(textureSampler, float2(IN.uv.x / IN.uv.w, IN.uv.y)) * IN.color;
}

// alpha = largest channel
float4 ps_additive(VS_OUTPUT IN) : COLOR
{
    float4 color = tex2D(textureSampler, float2(IN.uv.x / IN.uv.w, IN.uv.y)) * IN.color;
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
