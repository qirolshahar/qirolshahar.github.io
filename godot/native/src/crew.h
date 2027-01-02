// A few helper threads that share the cars of one world. They sleep between frames and spin between the short steps.
#pragma once
#include <atomic>
#include <condition_variable>
#include <mutex>
#include <thread>
#include <vector>
#include <xmmintrin.h>
struct Crew {
	std::vector<std::thread> men; std::atomic<uint64_t> ticket{~0ull >> 32}; std::atomic<int> left{0}; std::atomic<bool> up{false}, quit{false}; int n = 0; uint32_t round = 0; void (*job)(void *, int) = nullptr; void *arg = nullptr; std::mutex m; std::condition_variable cv;
	bool take(uint64_t t) { if (!ticket.compare_exchange_weak(t, t + 1, std::memory_order_acq_rel)) return false; job(arg, (int)(t & 0xffffffffu)); left.fetch_sub(1, std::memory_order_release); return true; }
	void loop() { for (;;) { if (!up.load(std::memory_order_acquire)) { std::unique_lock<std::mutex> l(m); cv.wait(l, [&] { return up.load() || quit.load(); }); if (quit) return; } uint64_t t = ticket.load(std::memory_order_acquire); if ((int64_t)(t & 0xffffffffu) < n) take(t); else for (int k = 0; k < 16; k++) _mm_pause(); if (quit) return; } }
	void start(int k) { while ((int)men.size() < k) men.emplace_back([this] { loop(); }); }
	void wake() { { std::lock_guard<std::mutex> l(m); up = true; } cv.notify_all(); }
	void rest() { up = false; }
	void run(int count, void (*f)(void *, int), void *a) { if (men.empty() || count < 2 || !up) { for (int i = 0; i < count; i++) f(a, i); return; } ticket.store(((uint64_t)++round << 32) | 0xffffffffu, std::memory_order_release); job = f; arg = a; n = count; left.store(count, std::memory_order_relaxed); ticket.store((uint64_t)++round << 32, std::memory_order_release); for (;;) { uint64_t t = ticket.load(std::memory_order_acquire); if ((int64_t)(t & 0xffffffffu) >= count) break; take(t); } for (int k = 0; left.load(std::memory_order_acquire) > 0;) { _mm_pause(); if (++k > 4000) { k = 0; std::this_thread::yield(); } } }
	~Crew() { { std::lock_guard<std::mutex> l(m); quit = true; } cv.notify_all(); for (auto &t : men) t.join(); }
};
