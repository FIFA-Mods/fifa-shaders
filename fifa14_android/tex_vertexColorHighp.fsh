uniform highp  sampler2D s_texture;

varying highp  vec2 v_texCoord;
varying lowp   vec4 v_color; 


void main()
{
	gl_FragColor	= texture2D( s_texture, v_texCoord, -3.5)* v_color;
}