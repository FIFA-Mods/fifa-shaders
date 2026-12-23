// goalnet.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 coveragemap_param_0 : global = { 0.0f, 1.0f, 0.0f, 0.0f };
float4 coveragemap_param_1 : global = { 1.0f, 1.0f, 0.0f, 0.0f };

texture coverageMap : textures < string scope = "material"; >;
sampler2D COVERAGEMAP_SAMPLER : textures < string Texture = "coverageMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <coverageMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 PixelOutputConstants : global;

texture NetTexture : textures < string scope = "material"; >;
sampler2D NetTextureSampler : textures < string Texture = "NetTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <NetTexture>;
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MaxAnisotropy = 8;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture NetBorderTexture : textures < string scope = "material"; >;
sampler2D NetBorderTextureSampler : textures < string Texture = "NetBorderTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <NetBorderTexture>;
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MaxAnisotropy = 8;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture BackGroundRopeTexture : textures < string scope = "material"; >;
sampler2D BackGroundRopeTextureSampler : textures < string Texture = "BackGroundRopeTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <BackGroundRopeTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture ColorTexture : textures < string scope = "material"; >;
sampler2D ColorTextureSampler : textures < string Texture = "ColorTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <ColorTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

float4x4 ViewProjection : ViewProjection;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
    float2 uv1 : TEXCOORD1;
    float4 worldPos : TEXCOORD2;
    float4 depth : TEXCOORD3; // copy of the position
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), ViewProjection);
    OUT.worldPos = float4(IN.position.xyz, 1.0f);
    OUT.depth = OUT.position;
    OUT.uv = IN.uv.xy;
    OUT.uv1 = IN.uv1.xy;
    return OUT;
}

// coverage map: light level on the pitch, the position is projected to the ground along coveragemap_param_0
float coverage(float3 worldPos)
{
    float2 pos = worldPos.zx * float2(-1.0f, 1.0f) + (-worldPos.y / coveragemap_param_0.y) * coveragemap_param_0.zx;
    return pow(tex2D(COVERAGEMAP_SAMPLER, pos * (1.0f / 14000.0f) + 0.5f).x, coveragemap_param_1.x);
}

// tiled net with its border on top
float4 net_texture(float2 uv, float2 uv1)
{
    float4 net = tex2D(NetTextureSampler, uv * float2(50.0f, 18.0f));
    float4 border = tex2D(NetBorderTextureSampler, uv1);
    return lerp(net, border, border.w);
}

float4 ps_net(VS_OUTPUT IN) : COLOR
{
    float4 net = net_texture(IN.uv, IN.uv1);
    float3 color = tex2D(ColorTextureSampler, IN.uv).xyz * coverage(IN.worldPos.xyz) * net.xyz;
    return float4(color * PixelOutputConstants.x, net.w);
}

float4 ps_ropes(VS_OUTPUT IN) : COLOR
{
    float4 rope = tex2D(BackGroundRopeTextureSampler, IN.uv);
    float3 color = rope.xyz * coverage(IN.worldPos.xyz);
    return float4(color * PixelOutputConstants.x, rope.w);
}

// the depth pass writes the depth into red
float4 ps_net_zpass(VS_OUTPUT IN) : COLOR
{
    float4 net = net_texture(IN.uv, IN.uv1);
    float3 color = net.xyz * (tex2D(ColorTextureSampler, IN.uv).xyz * coverage(IN.worldPos.xyz));
    clip(net.wwww - 50.0f / 255.0f);
    color.x = IN.depth.z / IN.depth.w;
    return float4(color * PixelOutputConstants.x, net.w);
}

float4 ps_ropes_zpass(VS_OUTPUT IN) : COLOR
{
    float4 rope = tex2D(BackGroundRopeTextureSampler, IN.uv);
    float3 color = rope.xyz * coverage(IN.worldPos.xyz);
    clip(rope.wwww - 50.0f / 255.0f);
    color.x = IN.depth.z / IN.depth.w;
    return float4(color * PixelOutputConstants.x, rope.w);
}

technique animatenet
{
    pass p0
    {
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        AlphaTestEnable = true;
        AlphaRef = 50;
        AlphaFunc = Greater;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_net();
    }
}
technique goalnetropes
{
    pass p0
    {
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        AlphaTestEnable = true;
        AlphaRef = 50;
        AlphaFunc = Greater;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_ropes();
    }
}
technique animatenetzpass
{
    pass p0
    {
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        AlphaTestEnable = false;
        AlphaRef = 50;
        AlphaFunc = Greater;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_net_zpass();
    }
}
technique goalnetropeszpass
{
    pass p0
    {
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        AlphaTestEnable = false;
        AlphaRef = 50;
        AlphaFunc = Greater;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_ropes_zpass();
    }
}
