// crowd_chair.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 PixelOutputConstants : crowd_offscreen;
shared float4 layout_positions_uvs[64] : crowd_offscreen < bool unmanaged = 1; string aliasSemantic = "crowd_offscreen"; >;
shared float4 layout_colors[64] : crowd_offscreen < bool unmanaged = 1; string aliasSemantic = "crowd_offscreen"; >;
shared float4 layout_scale[1] : crowd_offscreen < bool unmanaged = 1; string aliasSemantic = "crowd_offscreen"; >;
shared float4x4 wvproj[1] : crowd_offscreen < bool unmanaged = 1; string aliasSemantic = "crowd_offscreen"; >;
float4 crowd_ambient_shading : crowd_offscreen = { 1.0f, 0.2f, 0.5f, 0.0f };
float4 crowd_ambient_gradient : crowd_offscreen = { 1.0f, 0.2f, 0.5f, 0.5f };
float4 layout_index : crowd_offscreen;
float2 UVPAGE[4] = { 0.0f, 0.0f, 0.5f, 0.0f, 0.0f, 0.5f, 0.5f, 0.5f };

texture diffuseTexture : textures < string scope = "material"; >;
sampler2D diffuseTextureSampler : textures < string Texture = "diffuseTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <diffuseTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Wrap;
    AddressV = Wrap;
    AddressW = Wrap;
    MipMapLodBias = -5.0f;
};

texture detailTexture : textures < string scope = "material"; >;
sampler2D detailTextureSampler : textures < string Texture = "detailTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <detailTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Wrap;
    AddressV = Wrap;
    AddressW = Wrap;
    MipMapLodBias = -5.0f;
};

struct VS_INPUT
{
    float4 position : POSITION;
    float4 normal : NORMAL;
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 normal : TEXCOORD0; // w = height
    float2 uv : TEXCOORD1;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = IN.position;
    OUT.normal.xyz = IN.normal.xyz;
    float4 p = mul(pos, wvproj[0]);
    OUT.position.zw = float2(p.z, 1.0f);
    OUT.normal.w = pos.y / 150.0f;

    // layout_positions_uvs: xy = cell in the imposter texture, z = scale, w = uv page
    float4 layout = layout_positions_uvs[(int)layout_index.x];
    OUT.position.xy = p.xy * float2(layout.z, layout.z * 2.0f) + layout.xy;
    OUT.uv = IN.uv.xy;
    return OUT;
}

// ambient light: darker where the normal points down and towards the feet
// crowd_ambient_shading, crowd_ambient_gradient: x = light level, y = dark level, z = strength
float ambient_shade(float4 normal)
{
    float up = 1.0f - lerp(crowd_ambient_shading.y, crowd_ambient_shading.x, (normal.y / length(normal.xyz) + 1.0f) * 0.5f);
    float height = 1.0f - lerp(crowd_ambient_gradient.y, crowd_ambient_gradient.x, smoothstep(0.0f, crowd_ambient_gradient.w, normal.w));
    up = up >= 0.0f ? up * crowd_ambient_shading.z : 0.0f;
    height = height >= 0.0f ? height * crowd_ambient_gradient.z : 0.0f;
    return 1.0f - (up + height);
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float3 color = tex2D(diffuseTextureSampler, IN.uv).xyz;

    float shade = ambient_shade(IN.normal);
    // crowd_ambient_shading.w = blend towards the plain ambient light
    color = lerp(color * shade, shade, crowd_ambient_shading.w);
    return float4(color, 1.0f);
}

technique textured
{
    pass P0
    {
        ColorWriteEnable = 15;
        CullMode = CW;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
