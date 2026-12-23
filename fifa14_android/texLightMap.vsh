uniform   mat4 u_mvpMatrix;

attribute vec4 a_position;
attribute vec2 a_texCoord;
attribute vec2 a_lightMapCoord;

varying vec2 v_texCoord;
varying vec2 v_lightMapCoord; 

void main()
{
	gl_Position	= u_mvpMatrix * a_position;
	v_texCoord	= a_texCoord;
	v_lightMapCoord = a_lightMapCoord;
}