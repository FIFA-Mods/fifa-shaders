// lynxConfetti.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float3 cameraPosition : PARTICLE;
float fZBias : PARTICLE;
float4 vPivotShift : PARTICLE;
int iScreenSpace : PARTICLE;
float fRenderSimpleAlpha : PARTICLE;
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

// one of the three team colours
float4 team_color(float r)
{
    r += 0.00001f;
    return r < 0.333f ? vTeamColor1 : (r < 0.666f ? vTeamColor2 : vTeamColor3);
}

// keeps the particles in a box that lies one box size away from the camera on the view axis
float3 wrap_position(float3 pos)
{
    pos -= cameraPosition;
    float3 shift = -gWorldViewXform[2].xyz * dimensions;
    pos += shift;
    pos = fmod(pos, dimensions);
    float3 jump = sign(pos) * dimensions;
    pos = lerp(pos, pos - jump, abs(pos) >= dimensions * 0.5f);
    return pos - shift;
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
    float4 color = 1.0f;
    if (bUseColorMult)
        color = vColorMult;
    if (bUseTeamColor)
        color *= team_color(random(IN.rotation.w));

    float3 pos = IN.position.xyz;
    if (bModuloPosition)
        pos = wrap_position(pos);
    float3 worldPos = mul(gWorldXform, float4(pos, 1.0f)).xyz;

    float3 viewPos;
    viewPos = lerp(mul(gViewXform, float4(worldPos, 1.0f)).xyz, worldPos, iScreenSpace);
    float3 offset = rotated_corner(IN.uv.xy, IN.rotation.xyz);
    color.xyz *= sun_light(IN.rotation.xyz);
    float scale = length(gWorldXform[0].xyz) * IN.position.w;
    viewPos += scale * offset;

    OUT.position = mul(gProjectionXform, float4(viewPos, 1.0f));
    OUT.position.z -= fZBias;
    [branch] if (bUseLighting)
        color += vLightColor * pow(max(1.0f - length(worldPos - vLightPosition.xyz) / fLightRadius, 0.0f), fLightFalloff);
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
