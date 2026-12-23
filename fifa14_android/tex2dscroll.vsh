uniform mat4  u_mvpMatrix;
uniform float u_tranzition;

attribute vec4 a_position;
attribute vec2 a_texCoord;
attribute vec4 a_vertexColor;

varying vec2 v_texCoord; 
varying vec4 v_color; 

void main()
{
	gl_Position   = u_mvpMatrix * a_position;
	v_texCoord    = vec2(a_texCoord.x , a_texCoord.y + u_tranzition);
    v_color   = a_vertexColor; 
}
