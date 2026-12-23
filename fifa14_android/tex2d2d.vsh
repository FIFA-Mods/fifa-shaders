uniform mat4 u_mvpMatrix;
uniform mat4 u_textureMatrix;

attribute vec2 a_position;
varying   vec2 v_texCoord; 

void main()
{
	gl_Position = u_mvpMatrix * vec4(a_position, 0.0,1.0);	
	v_texCoord  = vec2(u_textureMatrix * vec4(a_position, 0.0,1.0));
}