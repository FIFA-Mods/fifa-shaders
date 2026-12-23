uniform mat4 u_mvpMatrix;

attribute vec4 a_position;
attribute vec4 a_color;

varying   vec4 v_color;

void main()
{
	gl_Position = u_mvpMatrix * a_position;
	v_color     = a_color * vec4(1.0 / 255.0, 1.0 / 255.0, 1.0 / 255.0, 1.0 / 255.0);
}