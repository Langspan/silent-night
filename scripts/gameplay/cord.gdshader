shader_type spatial;
varying float y;
void vertex(){y=VERTEX.y*length(MODEL_MATRIX[1].xyz);}
void fragment(){
	float twill = cos(6.283185*(UV.x*9.+y*114.))*sin(6.283185*(UV.x*9.-y*114.));
	float stitch=smoothstep(.48,.5,abs(fract(UV.x*3.+y*11.)-.5));
	ALBEDO=mix(vec3(.044,.029,.018),vec3(.39,.159,.024),stitch)*(.84+.16*twill);
	ROUGHNESS=.73;
	RIM=.16;
}
