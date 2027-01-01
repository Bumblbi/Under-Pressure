shader_type spatial;
varying vec2 p;
void vertex(){p = VERTEX.xy;}
void fragment(){
	ALBEDO = mix(vec3(.016,.022,.021),vec3(.86,.43,.045),step(.5,fract((p.x+p.y*.86)*3.8)));
	ROUGHNESS=.57;
}
