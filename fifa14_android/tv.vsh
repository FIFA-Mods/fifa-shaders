attribute vec4 a_position;

varying lowp vec2 v_texCoord;

void main()
{ 
	gl_Position = a_position;
  	v_texCoord = a_position.xy;
}