// skyfireworks_sparkletrail.fx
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
float3 dimensions : PARTICLE;
float fCameraPush : PARTICLE;
float fFadeDistance : PARTICLE;
int iAnimTextureMode : PARTICLE;
int iAnimTextureCount : PARTICLE;
int iAnimTextureRows : PARTICLE;
float fAnimTextureSpeed : PARTICLE;
int iAnimTextureRandomStart : PARTICLE;
float4 vColorMult : PARTICLE;
float4 vColorMultSpread : PARTICLE;
float4 vColorRamp[4] : PARTICLE;
float4 vColorRampTimes : PARTICLE;
float fSizeMultX : PARTICLE;
float fSizeMultY : PARTICLE;
float4 vSizeRamp : PARTICLE;
float4 vSizeRampTimes : PARTICLE;
float4 vLightPosition : PARTICLE;
float4 vLightColor : PARTICLE;
float fLightRadius : PARTICLE;
float fLightFalloff : PARTICLE;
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
    float4 rotation : TEXCOORD0; // xyz = angles or direction, w = time of birth, also the seed of the random numbers
    float4 uv : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD1;
    float4 color : TEXCOORD3;
};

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

// age 0..1; without ageMax all particles share a repeating time
float particle_age(float birth)
{
    float age;
    if (ageMax > 0.00001f)
        age = (timeNow - birth) / ageMax;
    else
        age = fmod(timeNow * fTimeSpeed, 1.0f);
    return pow(abs(age), fAgeWarp);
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

// corner of a quad with the given size that is rotated by three angles
float3 rotated_corner(float2 uv, float size, float3 angles)
{
    float3 s, c;
    sincos(angles, s, c);
    float2 corner = (vPivotShift.xy + uv - 0.5f) * size;
    float3 right = float3(c.x * c.y, s.x * c.y, s.y);
    float3 up = float3(c.x * s.y * s.z - s.x * c.z, s.x * s.y * s.z + c.x * c.z, c.y * s.z);
    return float3(corner.x, -corner.x, -corner.x) * right + float3(corner.y, -corner.y, corner.y) * up;
}

// animated texture: iAnimTextureCount frames in iAnimTextureRows rows
float2 anim_uv(float2 uv, float frame)
{
    float columns = ceil((float)iAnimTextureCount / iAnimTextureRows);
    float2 frameSize = float2(1.0f / columns, 1.0f / iAnimTextureRows);
    frame = fmod(max(frame - 1.0f, 0.0f), iAnimTextureCount);
    float column = floor(fmod(frame, columns));
    float row = floor(frame / columns);
    uv.x = frameSize.x * (column + uv.x);
    uv.y = frameSize.y * (row + uv.y);
    return uv;
}

// iAnimTextureMode: 1 = frames follow the age, 0 = frames follow the time
float anim_frame(float age, float seed)
{
    float start = random(seed) * iAnimTextureRandomStart;
    return lerp(timeNow * fAnimTextureSpeed * 0.06f + start, age * iAnimTextureCount * fAnimTextureSpeed + start, iAnimTextureMode);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float age = particle_age(IN.rotation.w);
    float4 color = color_ramp(age);

    float3 worldPos = mul(gWorldXform, float4(IN.position.xyz, 1.0f)).xyz;

    // fades out close to the camera
    float3 toCamera = cameraPosition - worldPos;
    float dist = length(toCamera);
    float fade = saturate((dist - fFadeDistance) / fFadeDistance);
    color.w *= fade;

    float3 viewPos;
    viewPos = lerp(mul(gViewXform, float4(worldPos, 1.0f)).xyz, worldPos, iScreenSpace);
    float3 offset = rotated_corner(IN.uv.xy, size_ramp(age), IN.rotation.xyz) * fade;
    float scale = length(gWorldXform[0].xyz) * IN.position.w;
    viewPos += scale * offset;

    OUT.position = mul(gProjectionXform, float4(viewPos, 1.0f));
    OUT.position.z -= fZBias;
    float2 uv = IN.uv.xy;
    uv = anim_uv(uv, anim_frame(age, IN.rotation.w));
    OUT.uv = float4(uv, IN.uv.z, 1.0f);
    OUT.color = color;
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
