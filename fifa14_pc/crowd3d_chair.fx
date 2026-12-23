// crowd3d_chair.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4x4 WorldViewProjection : WorldViewProjection;
float4x4 World : World;
float4 PixelOutputConstants : global;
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
    float4 offset : TEXCOORD1;
    float4 instance : TEXCOORD2; // x = rotation, z = brightness
    float4 color : TEXCOORD3;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
    float3 light : TEXCOORD1;
};

// layout_rotations_uvs: xy = cosine and sine of the rotation around the y axis, zw = uv offset
float3 rotate_y(float3 p, float2 rotation)
{
    return float3(dot(p, float3(rotation.y, 0.0f, rotation.x)), p.y, dot(p, float3(-rotation.x, 0.0f, rotation.y)));
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    int index = floor(IN.instance.x);
    float3 pos = rotate_y(IN.position.xyz, layout_rotations_uvs[index].xy) + IN.offset.xyz;
    OUT.position = mul(float4(pos, 1.0f), WorldViewProjection);
    OUT.light = PixelOutputConstants.x * IN.instance.z * IN.color.xyz;
    OUT.uv = IN.uv.xy;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return float4(tex2D(diffuseTextureSampler, IN.uv).xyz * IN.light, 1.0f);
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
