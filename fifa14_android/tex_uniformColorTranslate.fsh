precision mediump float;

uniform sampler2D s_texture;
uniform lowp vec4 u_color;
uniform lowp vec4 u_color_translate;

varying vec2 v_texCoord;

void main()
{
	gl_FragColor = (texture2D( s_texture, v_texCoord ) * u_color) + u_color_translate;
}
