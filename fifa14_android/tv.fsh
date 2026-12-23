varying lowp vec2 v_texCoord;

const lowp float border = 0.75;

 void main()
 {	
	lowp float alpha = length(max(abs(v_texCoord) - vec2(border, border), vec2(0.0, 0.0))) * (0.64 / (1.0 - border));
   
  	gl_FragColor = vec4(.0, .0, .0, alpha);
}