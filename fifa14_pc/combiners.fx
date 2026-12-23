// combiners.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 screen_info : pfx_common;
float4 camera_info : pfx_common;

texture depthmap_texture : textures < string scope = "material"; >;
sampler2D depthmap_sampler : textures < string Texture = "depthmap_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <depthmap_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture depthmap_point_texture : textures < string scope = "material"; >;
sampler2D depthmap_pointsampler : textures < string Texture = "depthmap_point_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <depthmap_point_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Point;
    MagFilter = Point;
};

texture frame_buffer_texture : textures < string scope = "material"; >;
sampler2D frame_buffer_sampler : textures < string Texture = "frame_buffer_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <frame_buffer_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture frame_buffer_pointtexture : textures < string scope = "material"; >;
sampler2D frame_buffer_pointsampler : textures < string Texture = "frame_buffer_pointtexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <frame_buffer_pointtexture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Point;
    MagFilter = Point;
};

float postfx_blendfactor : pfx_common;
float4 LUMINANCE_VECTOR : pfx_common = { 0.2125f, 0.7154f, 0.0721f, 0.0f };

texture exposure_texture : textures < string scope = "material"; >;
sampler2D exposure_sampler : textures < string Texture = "exposure_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <exposure_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Point;
    MagFilter = Point;
};

float bloom_weight : pfx_bloom = 1.0f;
float4 bloom_merge_weight : pfx_bloom = { 1.0f, 1.0f, 1.0f, 1.0f };

texture bloom_map_texture : textures < string scope = "material"; >;
sampler2D bloom_map_sampler : textures < string Texture = "bloom_map_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <bloom_map_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture raindrop_texture : textures < string scope = "material"; >;
sampler2D raindrop_sampler : textures < string Texture = "raindrop_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <raindrop_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

float raindrops_intensity : pfx_raindrops = 0.33f;
float rectdist_distort : pfx_rectdist;
float rectdist_inv_zoom : pfx_rectdist;
float4 vignettecolor : pfx_vignette;
float4 vignetteparams1 : pfx_vignette;
float4 vignetteparams2 : pfx_vignette;

texture colourcube_texture_from_file : textures < string scope = "material"; >;
sampler3D colourcube_sampler_from_file : textures < string Texture = "colourcube_texture_from_file"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <colourcube_texture_from_file>;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture colourcube_texture_from_file2 : textures < string scope = "material"; >;
sampler3D colourcube_sampler_from_file2 : textures < string Texture = "colourcube_texture_from_file2"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <colourcube_texture_from_file2>;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture colourcube_texture_dynamic : textures < string scope = "material"; >;
sampler3D colourcube_sampler_dynamic : textures < string Texture = "colourcube_texture_dynamic"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <colourcube_texture_dynamic>;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture colourcube_texture_dynamic2 : textures < string scope = "material"; >;
sampler3D colourcube_sampler_dynamic2 : textures < string Texture = "colourcube_texture_dynamic2"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <colourcube_texture_dynamic2>;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
};

// full screen quad: xy = position, zw = uv
VS_OUTPUT vs_main(float4 quad : POSITION)
{
    VS_OUTPUT OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    OUT.uv = quad.zw;
    return OUT;
}

// radial distortion: the scale depends on the distance from the centre
float2 distort(float2 uv)
{
    float2 p = uv * 2.0f - 1.0f;
    float2 square = p * p;
    float radius = sqrt(square.x + square.y);
    p = p * ((1.0f - rectdist_distort) * rectdist_inv_zoom) + p * radius * rectdist_distort;
    return p * 0.5f + 0.5f;
}

// colour grading: blends between two pairs of colour cubes, the second pair is only used with postfx_blendfactor > 0
float3 colour_cube(float3 color)
{
    float3 a = postfx_blendfactor < 1.0f ? tex3D(colourcube_sampler_dynamic, color).xyz : 0.0f;
    float3 b = postfx_blendfactor > 0.0f ? tex3D(colourcube_sampler_dynamic2, color).xyz : 0.0f;
    color = lerp(a, b, postfx_blendfactor);

    float3 uvw = float3(color.y, 1.0f - color.x, color.z);
    a = postfx_blendfactor < 1.0f ? tex3D(colourcube_sampler_from_file, uvw).xyz : 0.0f;
    b = postfx_blendfactor > 0.0f ? tex3D(colourcube_sampler_from_file2, uvw).xyz : 0.0f;
    return lerp(a, b, postfx_blendfactor);
}

// fades to vignettecolor towards the border
// vignetteparams1: x = shape exponent, y = start, z = end; vignetteparams2: strength at the top (x) and bottom (y), z = exponent
float3 vignette(float3 color, float2 uv)
{
    float2 d = pow(abs((uv - 0.5f) * 2.0f), vignetteparams1.x);
    float amount = (d.x + d.y) * pow(lerp(vignetteparams2.x, vignetteparams2.y, uv.y), vignetteparams2.z);
    float3 bright = float3(1.0f, 1.0f, 1.0f) - smoothstep(vignetteparams1.y, vignetteparams1.z, amount);
    return lerp(lerp(color, vignettecolor.xyz, vignettecolor.w), color, bright);
}

// all effects of the final image in one pass, every combination has its own technique
float4 ps_combine(VS_OUTPUT IN, uniform bool useDistortion, uniform bool useExposure, uniform bool useBloom, uniform bool useColourCube, uniform bool useRaindrops, uniform bool useVignette) : COLOR
{
    float2 uv = IN.uv;
    if (useDistortion)
        uv = distort(uv);

    float3 color = tex2D(frame_buffer_sampler, uv).xyz;
    if (useExposure)
        color *= tex2D(exposure_sampler, float2(0.0f, 0.0f)).x;
    if (useBloom)
        color += tex2D(bloom_map_sampler, uv).xyz * bloom_weight;
    if (useColourCube)
        color = colour_cube(color);
    if (useRaindrops)
        color += tex2D(raindrop_sampler, uv).xyz * raindrops_intensity;
    if (useVignette)
        color = vignette(color, uv);
    return float4(color, 1.0f);
}

#define PASS_STATES ColorWriteEnable = 7; CullMode = None; AlphaTestEnable = false; AlphaBlendEnable = false; ZEnable = false; ZWriteEnable = false; ZFunc = LessEqual;

// one technique for every combination of the six effects
#define COMBINER(name, distortion, exposure, bloom, cube, raindrops, dark) \
    technique name { pass P0 { PASS_STATES \
        VertexShader = compile vs_3_0 vs_main(); \
        PixelShader = compile ps_3_0 ps_combine(distortion, exposure, bloom, cube, raindrops, dark); } }

//       name         distort exposure bloom cube rain vignette
COMBINER(TECH_000000, false, false, false, false, false, false)
COMBINER(TECH_000001, false, false, false, false, false, true)
COMBINER(TECH_000010, false, false, false, false, true,  false)
COMBINER(TECH_000011, false, false, false, false, true,  true)
COMBINER(TECH_000100, false, false, false, true,  false, false)
COMBINER(TECH_000101, false, false, false, true,  false, true)
COMBINER(TECH_000110, false, false, false, true,  true,  false)
COMBINER(TECH_000111, false, false, false, true,  true,  true)
COMBINER(TECH_001000, false, false, true,  false, false, false)
COMBINER(TECH_001001, false, false, true,  false, false, true)
COMBINER(TECH_001010, false, false, true,  false, true,  false)
COMBINER(TECH_001011, false, false, true,  false, true,  true)
COMBINER(TECH_001100, false, false, true,  true,  false, false)
COMBINER(TECH_001101, false, false, true,  true,  false, true)
COMBINER(TECH_001110, false, false, true,  true,  true,  false)
COMBINER(TECH_001111, false, false, true,  true,  true,  true)
COMBINER(TECH_010000, false, true,  false, false, false, false)
COMBINER(TECH_010001, false, true,  false, false, false, true)
COMBINER(TECH_010010, false, true,  false, false, true,  false)
COMBINER(TECH_010011, false, true,  false, false, true,  true)
COMBINER(TECH_010100, false, true,  false, true,  false, false)
COMBINER(TECH_010101, false, true,  false, true,  false, true)
COMBINER(TECH_010110, false, true,  false, true,  true,  false)
COMBINER(TECH_010111, false, true,  false, true,  true,  true)
COMBINER(TECH_011000, false, true,  true,  false, false, false)
COMBINER(TECH_011001, false, true,  true,  false, false, true)
COMBINER(TECH_011010, false, true,  true,  false, true,  false)
COMBINER(TECH_011011, false, true,  true,  false, true,  true)
COMBINER(TECH_011100, false, true,  true,  true,  false, false)
COMBINER(TECH_011101, false, true,  true,  true,  false, true)
COMBINER(TECH_011110, false, true,  true,  true,  true,  false)
COMBINER(TECH_011111, false, true,  true,  true,  true,  true)
COMBINER(TECH_100000, true,  false, false, false, false, false)
COMBINER(TECH_100001, true,  false, false, false, false, true)
COMBINER(TECH_100010, true,  false, false, false, true,  false)
COMBINER(TECH_100011, true,  false, false, false, true,  true)
COMBINER(TECH_100100, true,  false, false, true,  false, false)
COMBINER(TECH_100101, true,  false, false, true,  false, true)
COMBINER(TECH_100110, true,  false, false, true,  true,  false)
COMBINER(TECH_100111, true,  false, false, true,  true,  true)
COMBINER(TECH_101000, true,  false, true,  false, false, false)
COMBINER(TECH_101001, true,  false, true,  false, false, true)
COMBINER(TECH_101010, true,  false, true,  false, true,  false)
COMBINER(TECH_101011, true,  false, true,  false, true,  true)
COMBINER(TECH_101100, true,  false, true,  true,  false, false)
COMBINER(TECH_101101, true,  false, true,  true,  false, true)
COMBINER(TECH_101110, true,  false, true,  true,  true,  false)
COMBINER(TECH_101111, true,  false, true,  true,  true,  true)
COMBINER(TECH_110000, true,  true,  false, false, false, false)
COMBINER(TECH_110001, true,  true,  false, false, false, true)
COMBINER(TECH_110010, true,  true,  false, false, true,  false)
COMBINER(TECH_110011, true,  true,  false, false, true,  true)
COMBINER(TECH_110100, true,  true,  false, true,  false, false)
COMBINER(TECH_110101, true,  true,  false, true,  false, true)
COMBINER(TECH_110110, true,  true,  false, true,  true,  false)
COMBINER(TECH_110111, true,  true,  false, true,  true,  true)
COMBINER(TECH_111000, true,  true,  true,  false, false, false)
COMBINER(TECH_111001, true,  true,  true,  false, false, true)
COMBINER(TECH_111010, true,  true,  true,  false, true,  false)
COMBINER(TECH_111011, true,  true,  true,  false, true,  true)
COMBINER(TECH_111100, true,  true,  true,  true,  false, false)
COMBINER(TECH_111101, true,  true,  true,  true,  false, true)
COMBINER(TECH_111110, true,  true,  true,  true,  true,  false)
COMBINER(TECH_111111, true,  true,  true,  true,  true,  true)
