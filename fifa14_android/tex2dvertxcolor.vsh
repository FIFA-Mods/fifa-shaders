attribute vec4 a_position;
attribute vec2 a_texCoord;
attribute vec4 a_color;

varying vec2 v_texCoord; 
varying vec4 v_color;

uniform mat4 u_mvpMatrix;
void main()
{
	gl_Position = u_mvpMatrix * a_position;	
	v_texCoord = a_texCoord;
	v_color = a_color * vec4(1.0 / 255.0, 1.0 / 255.0, 1.0 / 255.0, 1.0 / 255.0);
}