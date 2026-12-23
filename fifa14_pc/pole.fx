// pole.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4x4 ViewProjection : ViewProjection;
float4x4 ViewInverse : ViewInverse;
float3 EyePt : EyePt;
float FrameTime : global;
float4x4 MatrixWorld : global;
float4 lightPos1 : global;
float4 colour : global;
float4 shadingCol : global;
float RotationSpeed : global = 0.6f;
float WidthInRadians : global = 1.0f;
float MotionLength : global = 1e+02f;
float Height : global = 1e+02f;
float GravityU : global = 0.9f;
float GravityV : global = 0.7f;
float PoleStrength : global = 0.3f;
float PoleWidth : global = 15.0f;
float PoleHeight : global = 4e+02f;
float ColourConstant : global = 0.3f;
float ColourMultiplier : global = 0.7f;

struct VS_INPUT
{
    float4 position : POSITION; // x = side, y = position along the pole (0 = top)
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 color : COLOR0;
};

// same shape as in flag.fx; u = distance from the pole, y = height (0..1)
float3 flag_position(float u, float y)
{
    float angle = fmod(FrameTime * RotationSpeed, 12.56637f) - u * WidthInRadians;
    float3 pos;
    pos.y = (2.0f - u) * 1.5f * (y - 0.5f) - GravityU * u - y * GravityV * abs(sin(angle));
    pos.x = sin(angle) * 1.5f;
    pos.z = sin(2.0f * angle) * 1.5f;
    pos += -pos * (1.0f - u) * (1.0f - y) * PoleStrength;
    pos *= float3(MotionLength, Height, MotionLength * 0.5f);
    return pos;
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 bottom = flag_position(0.0f, 0.0f);
    float3 top = flag_position(0.0f, 1.0f);
    float3 dir = normalize(bottom - top);
    float3 p = top + dir * PoleHeight * (1.0f - IN.position.y);

    // flat strip that is widened along the x axis of the camera
    float4 pos = mul(float4(p, 1.0f), MatrixWorld);
    pos += PoleWidth * IN.position.x * ViewInverse[0];
    OUT.position = mul(pos, ViewProjection);

    float3 V = normalize(EyePt - pos.xyz);
    float3 N = normalize(cross(dir, V));
    N = N * sign(dot(N, V));
    float4 L = normalize(lightPos1 - pos);
    OUT.color = max(dot(N, L.xyz), 0.0f) * colour * ColourMultiplier + ColourConstant;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return float4(shadingCol.xyz * IN.color.xyz, 0.0f);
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
