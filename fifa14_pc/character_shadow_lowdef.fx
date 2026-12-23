// character_shadow_lowdef.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

shared float4x4 LightWorldViewProjection[4] : global < bool unmanaged = 1; string aliasSemantic = "global"; >;
float4x4 RealWorld : global;
float4 ShadowIntensities : global;
float ContactShadowAmount : global;
float4 contactShadowParms : global;
float4 lightChooserVal : global = { 1.0f, 0.0f, 0.0f, 0.0f };
shared float4 Joint[81] : Skinning < bool unmanaged = 1; string aliasSemantic = "Skinning"; >;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 blendIndices : BLENDINDICES;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float3 shadow : TEXCOORD0; // x = intensity, y = contact shadow, z = height
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    // one bone per vertex
    int bone = IN.blendIndices.x * 3.0f;
    float4 p = float4(IN.position.xyz, 1.0f);
    float4 pos = float4(dot(p, Joint[bone]), dot(p, Joint[bone + 1]), dot(p, Joint[bone + 2]), 1.0f);
    // lightChooserVal is 1 for the current light and 0 for the others
    int light = dot(lightChooserVal, float4(0.0f, 1.0f, 2.0f, 3.0f));
    OUT.position = mul(pos, LightWorldViewProjection[light]);

    float height = mul(pos, RealWorld).y;
    OUT.shadow.x = dot(ShadowIntensities, lightChooserVal);
    // contactShadowParms: xz = fade with the height, yw = strength
    float2 contact = max(1.0f - height * contactShadowParms.xz, 0.0f) * contactShadowParms.yw;
    OUT.shadow.y = min(contact.x + contact.y, 1.0f);
    OUT.shadow.z = height;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    clip(IN.shadow.z);
    return lerp(IN.shadow.x, IN.shadow.y, ContactShadowAmount);
}

technique charactershadow
{
    pass LightPass0
    {
        CullMode = CW;
        AlphaTestEnable = false;
        AlphaBlendEnable = true;
        BlendOp = Max;
        SrcBlend = One;
        DestBlend = One;
        ColorWriteEnable = 15;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
