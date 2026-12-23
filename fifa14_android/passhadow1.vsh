uniform mat4 u_proj;
uniform mat4 u_bonePallette[51];

attribute vec3 a_position;
attribute vec2 a_boneIndices;
attribute vec2 a_boneWeights;

void main()
{	
	mat4 mv = u_bonePallette[int(a_boneIndices.x)] * a_boneWeights.x + u_bonePallette[int(a_boneIndices.y)] * a_boneWeights.y;// + u_bonePallette[int(a_boneIndices.z)] * a_boneWeights.z;	
	vec4 pos = mv * vec4(a_position, 1);	
	gl_Position = u_proj * pos;
}

