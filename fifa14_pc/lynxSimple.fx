// lynxSimple.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float3 cameraPosition : PARTICLE;
float fZBias : PARTICLE;
float4 vPivotShift : PARTICLE;
int iScreenSpace : PARTICLE;
float fRenderSimpleAlpha : PARTICLE;
float3 stretch : PARTICLE;
bool bStretchPerParticle : PARTICLE;
bool bModuloPosition : PARTICLE;
float3 dimensions : PARTICLE;
int iNoFadeFar : PARTICLE;
float fCameraPush : PARTICLE;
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
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD1;
    float4 color : TEXCOORD3;
};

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

// corner of an unrotated quad
float3 flat_corner(float2 uv, float2 size)
{
    float2 corner = size * (vPivotShift.xy + uv - 0.5f);
    return corner.x * float3(0.0f, 0.0f, -1.0f) + corner.y * float3(0.0f, -1.0f, 0.0f);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 color = 1.0f;
    if (bUseColorMult)
        color = vColorMult;

    float3 pos = IN.position.xyz;
    if (bModuloPosition)
        pos = wrap_position(pos);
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
    float3 dir = bStretchPerParticle ? float3(0.0f, 1.0f, 0.0f) : stretch;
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
        float2 corner = vPivotShift.xy + IN.uv.xy - 0.5f;
        pos -= (corner.x * right - up * corner.y * quadLength) * IN.position.w;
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
        float2 size = bUseSizeMult ? float2(fSizeMultX, fSizeMultY) : 1.0f;
        float3 offset = flat_corner(IN.uv.xy, size);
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
    OUT.uv = float4(IN.uv.xyz, 1.0f);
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
