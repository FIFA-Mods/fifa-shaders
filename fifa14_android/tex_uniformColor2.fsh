precision lowp float;

varying vec2 v_texCoord;

uniform sampler2D s_texture;
uniform vec4 u_color;

void main(){
	
	//vec2 coord	= vec2(v_texCoord.x, v_texCoord.y);

	// combine the alpha from texture with the one from color and take rgb only from color
	gl_FragColor = vec4(u_color.xyz, texture2D( s_texture, v_texCoord ).w * u_color.w);

}
