# Test variants for tools\respell.py on source\LitTexture2Hair_Skin.sh, technique default, PS.
# Expected: exactly one match, "(as written)" (light factor first); the color-first spelling packs the literals
# in the opposite order.
VARIANTS = [
    ('Light1.x * float3(0.933, 0.98, 1.0)', ['float3(0.933, 0.98, 1.0) * Light1.x']),
    ('Light1.y * float3(0.821, 0.821, 0.847)', ['float3(0.821, 0.821, 0.847) * Light1.y']),
]
