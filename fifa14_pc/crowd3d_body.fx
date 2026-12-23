// crowd3d_body.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4x4 WorldViewProjection : WorldViewProjection;
float4x4 World : World;
float4 PixelOutputConstants : global;
shared float4 Joint[81] : Skinning < bool unmanaged = 1; string aliasSemantic = "Skinning"; >;
shared float4 layout_rotations_uvs[64] : crowd3d < bool unmanaged = 1; string aliasSemantic = "_SCOPE"; >;
shared float4 layout_colors[64] : crowd3d < bool unmanaged = 1; string aliasSemantic = "_SCOPE"; >;
float InstanceMaxVert : crowd3d;

texture diffuseTexture : textures < string scope = "material"; >;
sampler2D diffuseTextureSampler : textures < string Texture = "diffuseTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <diffuseTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    AddressW = Wrap;
};

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0;
    float4 blendIndices : BLENDINDICES;
    float4 offset : TEXCOORD1;
    float4 instance : TEXCOORD2; // x = rotation, z = brightness, w = colour and uv
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
    float3 light : TEXCOORD1;
    float3 color : COLOR0;
};

// layout_rotations_uvs: xy = cosine and sine of the rotation around the y axis, zw = uv offset
float3 rotate_y(float3 p, float2 rotation)
{
    return float3(dot(p, float3(rotation.y, 0.0f, rotation.x)), p.y, dot(p, float3(-rotation.x, 0.0f, rotation.y)));
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    // one bone per vertex
    int bone = IN.blendIndices.x * 3.0f;
    float4 p = float4(IN.position.xyz, 1.0f);
    float3 pos = float3(dot(p, Joint[bone]), dot(p, Joint[bone + 1]), dot(p, Joint[bone + 2]));

    int2 index = floor(IN.instance.xw);
    pos = rotate_y(pos, layout_rotations_uvs[index.x].xy) + IN.offset.xyz;
    OUT.position = mul(float4(pos, 1.0f), WorldViewProjection);
    OUT.light = PixelOutputConstants.x * IN.instance.z;
    OUT.uv = IN.uv.xy + layout_rotations_uvs[index.y].zw;
    OUT.color = layout_colors[index.y].xyz;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // texture alpha: where the instance colour applies
    float4 base = tex2D(diffuseTextureSampler, IN.uv);
    float3 color = base.xyz * lerp(1.0f, IN.color, base.w);
    return float4(color * IN.light, 1.0f);
}

technique textured
{
    pass P0
    {
        ColorWriteEnable = 7;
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
