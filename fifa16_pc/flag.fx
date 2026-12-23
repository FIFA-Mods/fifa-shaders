// flag.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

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

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

cbuffer GenericLightingCB_SHARED : register(b3)
{
    float4x4 shadowMapLightViewProj;
    float4 sun_direction;
    float4 sun_color;
    float4 back_light_color;
    float benchplayerShadowAO;
    int hasRadiosity;
    int debug;
};

TextureCube envDiffuseTexture;
TextureCube cubicEnvMap;

float4x4 ViewProjection : ViewProjection;
float3 eyePosition : EyePt;
float FrameTime : global;
float4x4 MatrixWorld : global;
float4 lightPos1 : global = { 0.0f, 0.0f, 0.0f, 1.0f };
float4 lightPos2 : global = { 0.0f, 0.0f, 0.0f, 1.0f };
float4 lightPos3 : global = { 0.0f, 0.0f, 0.0f, 1.0f };
float4 shadingCol : global = { 0.5f, 0.5f, 0.5f, 1.0f };
float RippleSpeed : global = 0.5f;
float RippleStrength : global = 0.9f;
float RippleOffsetU : global = 1.75f;
float RippleOffsetV : global = 0.8f;
float RotationSpeed : global = 0.6f;
float WidthInRadians : global = 1.0f;
float MotionLength : global = 100.0f;
float Height : global = 100.0f;
float GravityU : global = 0.9f;
float GravityV : global = 0.7f;
float PoleStrength : global = 0.3f;
float ColourMultiplier : global = 0.35f;
float4 mtl_coeffs : global = { 20.0f, 0.4f, 1.0f, 0.0f };
float4 envLgt_handles : global = { 4.0f, 0.0f, 0.5f, 2.0f };
float4 keyLgt_dir : global = { -0.2f, -0.5f, 0.2f, 1.0f };
float4 keyLgt_diffuseColor : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float2 fresnelCore_KeyEnv : global = { 1.0f, 0.01f };
float4 envLgt_desatFalloff : global = { 0.7f, 0.0f, 0.0f, 500.0f };
float4 keyLgt_specularColor : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float ambientMin = 0.15f;
float4 customColorPri : global = { 1.0f, 0.0f, 0.0f, 1.0f };
float4 customColorSec : global = { 0.0f, 1.0f, 0.0f, 1.0f };

Texture2D DiffuseTexture;

SamplerState DiffuseTextureSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float2 position : POSITION0;         // position on the flag 0..1
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float3 color : COLOR0;
    float3 tangent : TANGENT0;
    float4 uv : TEXCOORD0;               // zw = normal.yz
    float4 worldPos : POSITION0;         // w = normal.x
    float4 light : COLOR1;
};

struct PS_INPUT
{
    float4 position : SV_POSITION;
    float3 color : COLOR0;
    float3 tangent : TANGENT0;
    float4 uv : TEXCOORD0;               // zw = normal.yz
    float4 worldPos : POSITION0;         // w = normal.x
    float4 light : COLOR1;
    bool isFrontFace : SV_ISFRONTFACE;
};

// world position of a point on the flag; u = distance from the pole, y = height (0..1)
float4 flag_position(float u, float y)
{
    float time = fmod(FrameTime * RotationSpeed, 12.56637f);
    float angle = time - u * WidthInRadians;

    // shape: swings on a figure of eight, half as high at the free end and hanging down there
    float3 pos;
    pos.x = sin(angle) * 1.5f;
    pos.z = sin(2.0f * angle) * 1.5f;
    float size = 2.0f - u;
    float nearPole = 1.0f - u;
    pos.y = 1.5f * size * (y - 0.5f) - GravityU * u - y * GravityV * abs(sin(angle));

    // ripples along the normal, none at the pole
    float3 tangent = float3(cos(angle), y, cos(2.0f * angle));
    float strengthU = (1.0f - y) * (u * y) * RippleOffsetU;
    float3 normal = normalize(cross(tangent, float3(0.0f, 1.0f, 0.0f)));
    float ripple = sin(FrameTime * RippleSpeed * 10.0f - RippleStrength * u * 6.28f);
    float strengthV = (u - 0.5f) * (1.0f - y) * (u * y) * RippleOffsetV;
    float3 rippled = pos + strengthU * ripple * normal;
    rippled += strengthV * -ripple * normal;
    if (u != 0.0f)
        pos = rippled;

    // pulled towards the origin, strongest at the lower corner next to the pole
    pos += -pos * nearPole * (1.0f - y) * PoleStrength;

    pos *= float3(MotionLength, Height, MotionLength * 0.5f);
    return mul(float4(pos, 1.0f), MatrixWorld);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float u = IN.position.x;
    float y = IN.position.y;
    float4 pos = flag_position(u, y);
    OUT.position = mul(pos, ViewProjection);
    OUT.color = shadingCol.xyz * shadingCol.xyz;
    OUT.light = float4(shadingCol.xyz * shadingCol.xyz, shadingCol.w);

    // normal from two neighbours
    float4 d2 = normalize(flag_position(u - 0.1f, y) - pos);
    float4 d1 = normalize(flag_position(u, y + 0.1f) - pos);
    float3 normal = cross(d1.xyz, d2.xyz);
    OUT.tangent = d2.xyz;
    OUT.worldPos = float4(pos.xyz, normal.x);
    OUT.uv = float4(u, 1.0f - y, normal.yz);
    return OUT;
}

float luminance(float3 c) { return dot(c, float3(0.299f, 0.587f, 0.114f)); }

// lighting in the style of FIFA 14
float4 ps_main(PS_INPUT IN) : SV_TARGET
{
    float3 v = normalize(eyePosition - IN.worldPos.xyz);
    float3 n = float3(IN.worldPos.w, IN.uv.zw);
    n = normalize(IN.isFrontFace ? n : -n);

    // reflection of the environment, blurred at the edges
    float3 r = reflect(-v, n);
    float NdotV = abs(dot(n, v));
    float2 weight = float2(1.0f - NdotV, NdotV);
    weight *= weight;
    weight *= weight;
    float edge = weight.x;
    float lod = edge + saturate(1.01f - mtl_coeffs.x * 0.002f);
    float4 envTexture = envDiffuseTexture.SampleLevel(Sampler_LinearClamp, lerp(r, n, edge), lod);
    float3 envSpecular = envTexture.xyz / envTexture.w;
    envSpecular *= saturate((1.0f - envLgt_handles.y) * (edge + weight.y * fresnelCore_KeyEnv.y) + envLgt_handles.y);

    float2 envScale = envLgt_handles.wx * mtl_coeffs.z;
    envSpecular *= envScale.y;
    // less light on the side that looks away from the middle of the pitch
    float facing = saturate(dot(normalize(-IN.worldPos.xyz), n));
    float3 ambient = max(facing, ambientMin) * IN.light.xyz;
    envSpecular *= ambient;

    float3 l = normalize(-keyLgt_dir.xyz);
    float3 h = normalize(l + v);
    // half of the light shines through the cloth
    float NdotL = saturate(max(dot(-n, l) * 0.5f, saturate(dot(n, l))));
    float amount = IN.light.w * IN.light.w;
    NdotL = lerp(0.15f, 1.0f, NdotL) * amount * mtl_coeffs.z;
    float NdotH = saturate(dot(h, n));
    envTexture = envDiffuseTexture.SampleLevel(Sampler_LinearClamp, n, 5.0f);
    float3 envDiffuse = envTexture.xyz / envTexture.w;
    envDiffuse = lerp(envDiffuse, luminance(envDiffuse), envLgt_desatFalloff.x) * envScale.x;
    float highlight = min(pow(NdotH, mtl_coeffs.x), 1.0f) * amount;
    float3 keySpecular = keyLgt_specularColor.xyz * keyLgt_specularColor.w * highlight;
    float spec = mtl_coeffs.y * 0.05f;
    float3 keyDiffuse = keyLgt_diffuseColor.xyz * keyLgt_diffuseColor.xyz * keyLgt_diffuseColor.w * NdotL;

    float3 albedo = DiffuseTexture.Sample(DiffuseTextureSampler, IN.uv.xy).xyz;
    albedo *= albedo;
    float3 result = (keyDiffuse + (envDiffuse * ambient + envLgt_desatFalloff.y)) * albedo + (keySpecular + envSpecular) * spec;

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        float3 diffusePart = 0.0f;
        float3 specularPart = 0.0f;
        if (debug & 4) diffusePart += keyDiffuse;
        if (debug & 16) diffusePart += envDiffuse * ambient;
        if (debug & 8) specularPart += spec * keySpecular;
        if (debug & 32) specularPart += spec * envSpecular;
        if (debug & 2) diffusePart *= albedo;
        result = diffusePart + specularPart;
        if (debug == 3)
            result = albedo;
    }
    return float4(result, 1.0f);
}

technique textured
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
