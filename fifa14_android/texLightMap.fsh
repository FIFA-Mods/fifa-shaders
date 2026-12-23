uniform lowp sampler2D s_texture;
uniform lowp sampler2D s_lightMap;
uniform lowp vec4      u_offsetColor;

varying lowp vec2 v_texCoord;
varying lowp vec2 v_lightMapCoord;

void main()
{
    lowp vec4  t = texture2D(s_texture, v_texCoord);
    lowp vec4  s = texture2D(s_lightMap, v_lightMapCoord);
    gl_FragColor =  s * t * u_offsetColor;
}