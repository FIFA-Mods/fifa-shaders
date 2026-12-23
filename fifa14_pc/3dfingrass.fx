// 3dfingrass.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 PixelOutputConstants : global;
float4 EyePt : EyePt;
float ColorNoiseTileFactor : grass;
float4 GrassColor : grass;
float4 GrassColor2 : grass;
float4 SunColor : grass;
float4 ShadowColor : grass;
float4 PitchLineColor : grass;
float4 GrassExposure_ShadowIntensity : grass;
float4 UVTopLeft_CoordsUV_WorldXZ : grass;
float2 UVXZRangeFactor : grass;
float pitch_bumpiness : grass = 0.5f;
float CrossFadeFactor : grass;
float2 PosOffsetXZ : grass;
float4 RotationOffsets[3] : grass;
float4x4 ViewProjection : ViewProjection;
float4 fade_range : grass = { 1.0f, 0.0f, 0.0f, 0.0f };
float4 FlipFactorsXZ : grass = { 0.0f, 0.0f, 1.0f, 1.0f };

texture tgrass : textures < string scope = "material"; >;
sampler2D tgrassSampler : textures < string Texture = "tgrass"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <tgrass>;
    AddressU = Wrap;
    AddressV = Wrap;
    MipFilter = Linear;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture tbase : textures < string scope = "material"; >;
sampler2D tbaseSampler : textures < string Texture = "tbase"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <tbase>;
    AddressU = Wrap;
    AddressV = Wrap;
    MipFilter = Linear;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture tlightmap : textures < string scope = "material"; >;
sampler2D tlightmapSampler : textures < string Texture = "tlightmap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <tlightmap>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = Linear;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture tpitchlines : textures < string scope = "material"; >;
sampler2D tpitchlinesSampler : textures < string Texture = "tpitchlines"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <tpitchlines>;
    AddressU = Mirror;
    AddressV = Mirror;
    MipFilter = Linear;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture PitchFlatShadow : textures < string scope = "material"; >;
sampler2D PitchFlatShadowSampler : textures < string Texture = "PitchFlatShadow"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <PitchFlatShadow>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture twear : textures < string scope = "material"; >;
sampler2D twearSampler : textures < string Texture = "twear"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <twear>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = Linear;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture tmow : textures < string scope = "material"; >;
sampler2D tmowSampler : textures < string Texture = "tmow"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <tmow>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = Linear;
    MinFilter = Linear;
    MagFilter = Linear;
};

struct VS_INPUT
{
    float4 position : POSITION; // xy = position on the pitch, z = index of the corner offset
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0; // xy = grass texture, zw = colour noise
    float4 uvPitch : TEXCOORD1; // xy = pitch, zw = light map
    float4 screenPos : TEXCOORD2; // xy / w = screen uv, z = fade
    float4 view : TEXCOORD3; // xyz = direction to the camera in tangent space, w = shadow strength
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float2 ground = FlipFactorsXZ.zw * (PosOffsetXZ + IN.position.xy) + FlipFactorsXZ.xy;
    float4 root = float4(ground.x, 0.0f, ground.y, 1.0f);

    // the corners of a blade: offset from its root
    int corner = floor(IN.position.z);
    float3 pos = root.xyz + RotationOffsets[corner].xyz;
    OUT.uvPitch.zw = (ground.yx + 7000.0f) * (1.0f / 14000.0f);
    OUT.position = mul(float4(pos, 1.0f), ViewProjection);

    float2 uv = (ground.yx - UVTopLeft_CoordsUV_WorldXZ.wz) * UVXZRangeFactor + UVTopLeft_CoordsUV_WorldXZ.xy;
    OUT.uv.zw = uv * ColorNoiseTileFactor;
    OUT.uvPitch.xy = uv;

    // everything below uses the root of the blade
    float4 rootPos = mul(root, ViewProjection);
    OUT.screenPos.xy = float2(rootPos.x, -rootPos.y) + rootPos.w;
    OUT.screenPos.w = rootPos.w + rootPos.w;
    OUT.screenPos.z = rootPos.w * fade_range.y + fade_range.x;

    // shadow strength: 1 on the ground, GrassExposure_ShadowIntensity.w above it
    OUT.view.w = lerp(1.0f, GrassExposure_ShadowIntensity.w, pos.y > 0.0f);
    OUT.view.xyz = normalize(EyePt.zxy - root.zxy);
    OUT.uv.xy = IN.uv.xy;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // blend the two grass colours by the mowing pattern and the view direction
    float3 n;
    n.xy = tex2D(tmowSampler, IN.uvPitch.xy).yx * 2.0f - 1.0f;
    float3 V = normalize(IN.view.xyz + float3(0.0f, 0.4f, 0.0f));
    n.z = 0.5f;
    float3 color = lerp(GrassColor2.xyz, GrassColor.xyz, dot(n, V) * pitch_bumpiness);
    float4 grass = tex2D(tgrassSampler, IN.uv.xy);
    float noise = grass.x + tex2D(tbaseSampler, IN.uv.zw).y;
    color = noise * color * 0.5f + tex2D(tpitchlinesSampler, IN.uvPitch.xy * 2.0f).y * PitchLineColor.xyz;

    float3 screen = IN.screenPos.xyz / IN.screenPos.w;
    float visible = 1.0f - saturate(screen.z * 2.0f);
    float shadow = dot(0.25f, tex2D(PitchFlatShadowSampler, screen.xy)) * IN.view.w;

    // no grass where it is worn down
    float height = tex2D(twearSampler, IN.uvPitch.xy).y - 0.5f >= 0.0f ? grass.x : 0.0f;
    float4 result;
    result.w = height * visible * CrossFadeFactor;

    float light = saturate(tex2D(tlightmapSampler, IN.uvPitch.zw).x * GrassExposure_ShadowIntensity.y + GrassExposure_ShadowIntensity.z);
    color *= 1.0f - shadow * light;
    color *= lerp(ShadowColor.xyz, SunColor.xyz, light);
    result.xyz = color * GrassExposure_ShadowIntensity.x;
    return result;
}

technique T0
{
    pass P0
    {
        AlphaTestEnable = true;
        AlphaRef = 40;
        AlphaFunc = Greater;
        AlphaBlendEnable = true;
        ZEnable = true;
        ZWriteEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        CullMode = None;
        ColorWriteEnable = 7;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
