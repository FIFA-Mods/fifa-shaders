// lynxZFeather.fx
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
bool bUseLighting : PARTICLE;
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
    float4 rotation : TEXCOORD0; // xyz = angles, w = time of birth, seed of the random numbers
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

    // Keep the last two factors separate for the original constant register layout.
    float highFrequency = 11.0798402f;
    float highestFrequency = 125.019386f;
    sum += frac(s * highFrequency);
    sum += frac(s * highestFrequency);
    return frac(sum) - 0.5f;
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

// keeps the particles in a box around the point that lies one box size in front of the camera
float3 wrap_position(float3 pos)
{
    pos -= cameraPosition;
    float3 center = -gWorldViewXform[2].xyz * dimensions;
    pos += center;
    pos = fmod(pos, dimensions);
    float3 jump = sign(pos) * dimensions;
    pos = lerp(pos, pos - jump, abs(pos) >= dimensions * 0.5f);
    return pos - center;
}

// corner of a quad with the given size that is rotated by three angles
float3 rotated_corner(float2 uv, float2 size, float3 angles)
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
    float width = 1.0f / columns;
    frame = fmod(max(frame - 1.0f, 0.0f), iAnimTextureCount);
    float column = floor(fmod(frame, columns));
    float row = floor(frame / columns);
    uv.x = width * (column + uv.x);
    uv.y = (1.0f / iAnimTextureRows) * (row + uv.y);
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
    float4 color = 1.0f;
    color = bUseColorMult ? color * vColorMult : color;
    float age = particle_age(IN.rotation.w);
    if (bUseColorRamp)
        color *= color_ramp(age);
    float4 rnd = random4(IN.rotation.w);
    if (bUseColorMult)
        color += rnd * vColorMultSpread;

    float3 pos = IN.position.xyz;
    if (bModuloPosition)
        pos = wrap_position(pos);

    OUT.uv = float4(IN.uv.xyz, 1.0f);
    float3 worldPos = mul(gWorldXform, float4(pos, 1.0f)).xyz;
    float3 groundPos = worldPos;
    if (iAlign > 0.5f && iAlign < 1.5f && bModuloPosition)
        groundPos.y = 0.0f;

    // fades out close to the camera and at the far end of the box
    float3 toCamera = cameraPosition - groundPos;
    float dist = length(toCamera);
    float fade = saturate((dist - fFadeDistance) / fFadeDistance);
    color.w *= fade;
    if (iNoFadeFar == 0 && bModuloPosition)
        color.w *= 1.0f - saturate((dist - dimensions.x) / dimensions.x);

    float3 viewPos;
    float3 dir = bStretchPerParticle ? IN.rotation.xyz : stretch;
    float len = length(dir);
    if (len > 0.0f)
    {
        // long quad along the direction, turned to the camera; more transparent the longer it is
        toCamera = normalize(toCamera);
        dir = normalize(dir);
        float quadLength = iAlign > 1.5f ? 1.0f : max(len, 1.0f);
        color.w /= pow(quadLength, 0.25f);
        float3 up, right;
        right = normalize(cross(dir, toCamera));
        up = iAlign > 2.5f ? normalize(cross(dir, right)) : dir;
        right *= fade;
        up *= fade;
        if (bUseSizeMult)
        {
            up *= fSizeMultY;
            right *= fSizeMultX;
        }
        if (bUseSizeRamp)
        {
            float s = size_ramp(age);
            right *= s;
            up *= s;
        }
        float2 corner = vPivotShift.xy + IN.uv.xy - 0.5f;
        pos -= (corner.x * right - corner.y * up * quadLength) * IN.position.w;
        float4x4 view = (1.0f - iScreenSpace) * gWorldViewXform + iScreenSpace * gWorldXform;
        viewPos = mul(view, float4(pos, 1.0f)).xyz;
    }
    else
    {
        [branch] if (iAlign < 0.5f)
            viewPos = lerp(mul(gViewXform, float4(worldPos, 1.0f)).xyz, worldPos, iScreenSpace);
        else
        {
            viewPos = worldPos;
            if (iAlign < 1.5f && bModuloPosition)
                viewPos.y = 0.0f;
        }
        float2 size = 1.0f;
        if (bUseSizeMult)
            size = float2(fSizeMultX, fSizeMultY);
        if (bUseSizeRamp)
            size *= size_ramp(age);
        float3 offset = rotated_corner(IN.uv.xy, size, IN.rotation.xyz);
        float scale = length(gWorldXform[0].xyz) * IN.position.w;
        offset *= fade;
        [branch] if (iAlign < 0.5f)
            viewPos += scale * offset;
        else [branch] if (iAlign < 1.5f)
        {
            // flat on the ground
            viewPos.xz += scale * offset.xy;
            viewPos = lerp(mul(gViewXform, float4(viewPos, 1.0f)).xyz, viewPos, iScreenSpace);
        }
    }

    OUT.position = mul(gProjectionXform, float4(viewPos, 1.0f));
    OUT.position.z -= fZBias;
    if (bUseAnimTexture)
        OUT.uv.xy = anim_uv(IN.uv.xy, anim_frame(age, IN.rotation.w));
    [branch] if (bUseLighting)
        color += vLightColor * pow(max(1.0f - length(groundPos - vLightPosition.xyz) / fLightRadius, 0.0f), fLightFalloff);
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
technique AlphaBlendNoZ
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
        ZEnable = false;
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
