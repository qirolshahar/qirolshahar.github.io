shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;
// Blades of grass on the city's lawns and along the edges of its yards (scripts/city_grass.gd): the colour of the ground
// they stand on, its sun and its shade, so that they sink into it with the distance and nobody sees where they end.
// UV: where in its square metre a blade is rooted; UV2: its left or right edge; COLOR: how far up the blade, its rank, its turn, its size.
#include "res://shaders/sam_grass.gdshaderinc"
