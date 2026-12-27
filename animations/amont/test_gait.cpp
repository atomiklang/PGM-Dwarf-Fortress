#include "gait.h"
#include <cassert>
#include <limits>
int main() {
 using pgm_motion::walking;
 for(double p:{-1.,0.,1.,2.,std::numeric_limits<double>::quiet_NaN()}) {
  auto a=walking(p);assert(a.lean_degrees==0 && a.lift_tiles==0);
 }
 assert(walking(.25).lean_degrees>3.9);
 assert(walking(.75).lean_degrees< -3.9);
 assert(walking(.5).lift_tiles>.034);
 assert(walking(.25,true).lean_degrees==0);
 for(int i=0;i<=1000;++i) {
  auto a=walking(i/1000.);assert(std::abs(a.lean_degrees)<=4.000001);
  assert(a.lift_tiles>=0 && a.lift_tiles<=.035001);
 }
 for(int i=-1000;i<=1000;++i) {
  auto a=pgm_motion::working(i/100.);assert(std::abs(a.lean_degrees)<=6.000001);
  assert(a.lift_tiles>=0 && a.lift_tiles<=.024001);
 }
 assert(pgm_motion::working(.25,true).lean_degrees==0);
 assert(pgm_motion::working(std::numeric_limits<double>::quiet_NaN()).lift_tiles==0);
}
