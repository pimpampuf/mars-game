shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Die beschädigte Wandplatte: wie der Innenraum, dazu das Loch mit Ruß, blankem Rand und Haarrissen.
// Nur für diese eine Platte, weil Aussparungen im Shader auf dem iPad Leistung kosten.
#define HOLE
#include "interior.gdshaderinc"
