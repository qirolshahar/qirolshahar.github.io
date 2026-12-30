uniform float near_r = 0.0;                            // metres: nearer than this a tree is its real shape, further off its picture;
                                                       // over the last seventh of the way the one is woven into the other, point by point
float woven(vec2 at) { return fract(52.9829189 * fract(dot(floor(at), vec2(0.06711056, 0.00583715)))); }
