// SDL2 classic uses reciprocal getter/setter scale semantics. sdl2-compat
// reports logical presentation scale as well, but its setter accepts raw scale.
// Calibrate at unit scale on the current target instead of applying it twice.
template<class Api, class Renderer>
bool restore_effective_scale(Api& api, Renderer* renderer, float x, float y) {
    if (api.set_scale(renderer,1,1)!=0) return false;
    float unit_x=0,unit_y=0;
    api.get_scale(renderer,&unit_x,&unit_y);
    if (!(unit_x>0) || !(unit_y>0) || !std::isfinite(unit_x) || !std::isfinite(unit_y)) return false;
    return api.set_scale(renderer,x/unit_x,y/unit_y)==0;
}
