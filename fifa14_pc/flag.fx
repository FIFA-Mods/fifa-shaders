// flag.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4x4 ViewProjection : ViewProjection;
float3 EyePt : EyePt;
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
float MotionLength : global = 1e+02f;
float Height : global = 1e+02f;
float GravityU : global = 0.9f;
float GravityV : global = 0.7f;
float PoleStrength : global = 0.3f;
float ColourMultiplier : global = 0.35f;
float4 customColorPri : global = { 1.0f, 0.0f, 0.0f, 1.0f };
float4 customColorSec : global = { 0.0f, 1.0f, 0.0f, 1.0f };

texture DiffuseTexture : textures < string scope = "material"; >;
sampler2D DiffuseTextureSampler : textures < string Texture = "DiffuseTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <DiffuseTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float4 position : POSITION; // xy = position on the flag 0..1
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
    float3 light : TEXCOORD1;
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
    pos.y = 1.5f * size * (y - 0.5f) - GravityU * u - y * GravityV * abs(sin(angle));

    // ripples along the normal, none at the pole
    float3 tangent = float3(cos(angle), y, cos(2.0f * angle));
    float strengthU = (1.0f - y) * (y * u) * RippleOffsetU;
    float3 normal = normalize(cross(tangent, float3(0.0f, 1.0f, 0.0f)));
    float ripple = sin(FrameTime * RippleSpeed * 10.0f - RippleStrength * u * 6.28f);
    float strengthV = (u - 0.5f) * (1.0f - y) * (y * u) * RippleOffsetV;
    float3 rippled = pos + strengthU * ripple * normal;
    rippled += strengthV * -ripple * normal;
    pos = lerp(pos, rippled, u != 0.0f);

    // pulled towards the origin, strongest at the lower corner next to the pole
    pos += -pos * (1.0f - u) * (1.0f - y) * PoleStrength;

    pos *= float3(MotionLength, Height, MotionLength * 0.5f);
    return mul(float4(pos, 1.0f), MatrixWorld);
}

float light_amount(float3 N, float3 L)
{
    float NdotL = dot(N, L);
    return NdotL * max(NdotL, 0.0f);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float u = IN.position.x;
    float y = 1.0f - IN.position.y;
    float4 pos = flag_position(u, y);
    OUT.position = mul(pos, ViewProjection);

    // normal from two neighbours, turned towards the camera
    float4 d1 = normalize(flag_position(u, y + 0.1f) - pos);
    float4 d2 = normalize(flag_position(u - 0.1f, y) - pos);
    float3 N = normalize(cross(d1.xyz, d2.xyz));
    float3 V = normalize(EyePt - pos.xyz);
    N = N * sign(dot(N, V));

    float light = light_amount(N, normalize(lightPos1.xyz - pos.xyz));
    light += light_amount(N, normalize(lightPos2.xyz - pos.xyz));
    light += light_amount(N, normalize(lightPos3.xyz - pos.xyz));
    OUT.light = light * ColourMultiplier * shadingCol.xyz;
    OUT.uv = IN.position.xy;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // texture: red = primary colour, green = secondary colour, blue stays blue
    float3 mask = tex2D(DiffuseTextureSampler, IN.uv).xyz * IN.light;
    return float4(mul(mask, float3x3(customColorPri.xyz, customColorSec.xyz, float3(0.0f, 0.0f, 1.0f))), 0.0f);
}

technique textured
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = false;
        AlphaTestEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
