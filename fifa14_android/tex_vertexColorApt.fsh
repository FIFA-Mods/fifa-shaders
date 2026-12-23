uniform lowp sampler2D s_texture;

varying lowp vec2 v_texCoord;
varying lowp vec4 v_color; 

uniform lowp vec4 u_color_scale;
uniform lowp vec4 u_color_translate;

void main()
{
	gl_FragColor = vec4(v_color.xyz, texture2D( s_texture, v_texCoord ).w * v_color.w) * u_color_scale + u_color_translate;
}

