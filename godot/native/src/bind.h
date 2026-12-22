#pragma once
#include "crash.h"
namespace crash {
struct Refined { std::vector<V3> pos; std::vector<int> index, from; int base = 0; std::vector<float> tie; void split(const std::vector<V3> &p0, const int *idx, int ni, float limit); };
struct Binder {
	static constexpr float C = 0.12f, REACH = 0.6f; const Model *M = nullptr; V3 lo; int nx = 0, ny = 0, nz = 0; std::vector<std::vector<int>> cells, frame; std::vector<int> stiff, nearSkin; float edge = 0.1f;
	void build(const Model &m); struct Seen { std::vector<int> at; int mark = 0; }; void vertex(V3 p, int kind, float out[4], Seen &s) const; void all(const std::vector<V3> &p, int kind, float *out) const;
};
}
