// lynxRibbon.fx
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
int numParticles : PARTICLE;
int iTile : PARTICLE;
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
    float4 previous : TEXCOORD0; // xyz = position of the previous particle, w = time of birth
    float4 next : TEXCOORD1; // xyz = position of the next particle, w = index
    float4 uv : TEXCOORD2; // z = side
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
    float4 color = 1.0f;
    if (bUseColorMult)
        color = vColorMult;
    float age;
    [branch] if (ageMax > 0.00001f)
    {
        age = pow(abs((timeNow - IN.previous.w) / ageMax), fAgeWarp);
        if (bUseColorRamp)
            color *= color_ramp(age);
    }
    else
        age = 0.0f;
    color += bUseColorMult ? random4(IN.previous.w) * vColorMultSpread : 0.0f;
    OUT.color = color;

    // without tiling the texture is stretched over the whole ribbon
    OUT.uv.xzw = float3(IN.uv.xz, 1.0f);
    OUT.uv.y = iTile < 0.00001f ? IN.next.w / (numParticles - 1.0f) : IN.uv.y;

    // wide along the average normal of the two neighbouring segments, turned to the camera
    float3 worldPos = mul(gWorldXform, float4(IN.position.xyz, 1.0f)).xyz;
    float3 toCamera = normalize(cameraPosition - worldPos);
    float3 segment = worldPos - mul(gWorldXform, float4(IN.previous.xyz, 1.0f)).xyz;
    float3 side = cross(toCamera, segment);
    segment = mul(gWorldXform, float4(IN.next.xyz, 1.0f)).xyz - worldPos;
    side = normalize(side + cross(toCamera, segment));
    float size = IN.position.w;
    if (bUseSizeRamp)
        size *= size_ramp(age);
    worldPos += sideSign * side * size;

    float3 viewPos = mul(gViewXform, float4(worldPos, 1.0f)).xyz;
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
