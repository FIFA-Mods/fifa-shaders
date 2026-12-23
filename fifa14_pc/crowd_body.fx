// crowd_body.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

shared float4 Joint[81] : Skinning < bool unmanaged = 1; string aliasSemantic = "Skinning"; >;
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
    float4 blendIndices : BLENDINDICES;
    float4 blendWeight : BLENDWEIGHT;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 normal : TEXCOORD0; // w = height
    float2 uv : TEXCOORD1;
    float3 color : COLOR0;
};

float4x3 skin_matrix(float4 weight, float4 index)
{
    int4 i = index * 3.0f;
    float3x4 m;
    m[0] = Joint[i.x] * weight.x + Joint[i.y] * weight.y + Joint[i.z] * weight.z + Joint[i.w] * weight.w;
    m[1] = Joint[i.x + 1] * weight.x + Joint[i.y + 1] * weight.y + Joint[i.z + 1] * weight.z + Joint[i.w + 1] * weight.w;
    m[2] = Joint[i.x + 2] * weight.x + Joint[i.y + 2] * weight.y + Joint[i.z + 2] * weight.z + Joint[i.w + 2] * weight.w;
    return transpose(m);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4x3 m = skin_matrix(IN.blendWeight, IN.blendIndices);
    float4 pos = float4(mul(float4(IN.position.xyz, 1.0f), m), 1.0f);
    OUT.normal.xyz = mul(IN.normal.xyz, (float3x3)m);
    float4 p = mul(pos, wvproj[0]);
    OUT.position.zw = float2(p.z, 1.0f);
    OUT.normal.w = pos.y / 150.0f;

    // layout_positions_uvs: xy = cell in the imposter texture, z = scale, w = uv page
    float4 layout = layout_positions_uvs[(int)layout_index.x];
    OUT.position.xy = p.xy * float2(layout.z, layout.z * 2.0f) + layout.xy;
    OUT.color = layout_colors[(int)layout_index.x].xyz;
    OUT.uv = IN.uv.xy + UVPAGE[(int)layout.w];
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
    float4 base = tex2D(diffuseTextureSampler, IN.uv);
    float3 color = base.xyz * lerp(1.0f, IN.color, base.w);

    float shade = ambient_shade(IN.normal);
    // crowd_ambient_shading.w = blend towards the plain ambient light
    color = lerp(color * shade, shade, crowd_ambient_shading.w);
    return float4(color, 0.5f);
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
