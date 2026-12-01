// Host test for loader/src/injector/quiesce.cpp: real threads, real signals.
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <time.h>
#include <unistd.h>

#include <atomic>
#include <thread>
#include <vector>

#include "quiesce.hpp"

static int g_fail = 0;
static void check(bool ok, const char *what) {
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) g_fail++;
}

static int64_t ms() {
    timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
}

struct Spinners {
    std::atomic<bool> stop{false};
    std::atomic<long> ticks{0};
    std::vector<std::thread> th;
    explicit Spinners(int n) {
        for (int i = 0; i < n; i++)
            th.emplace_back([this] {
                while (!stop.load(std::memory_order_relaxed)) ticks.fetch_add(1, std::memory_order_relaxed);
            });
    }
    ~Spinners() {
        stop = true;
        for (auto &t : th) t.join();
    }
};

int main() {
    {
        quiesce::Freeze f(0x1000, 0x2000);
        check(f.held() && f.threads() == 0, "single thread: nothing to hold");
    }
    {
        Spinners s(4);
        usleep(20000);
        quiesce::Freeze f(0x1000, 0x2000);  // no code lives there
        check(f.held() && f.threads() == 4, "four threads held outside the range");
        long a = s.ticks.load();
        usleep(30000);
        long b = s.ticks.load();
        check(a == b, "held threads do not run");
        f.~Freeze();
        new (&f) quiesce::Freeze(0, 0);  // re-construct trivially so the scope exit is balanced
        usleep(20000);
        check(s.ticks.load() > b, "threads run again after release");
    }
    {
        Spinners s(3);
        usleep(20000);
        int64_t t0 = ms();
        quiesce::Freeze f(0, UINTPTR_MAX);  // every PC is "inside"
        check(!f.held() && f.attempts() == quiesce::kAttempts, "a thread inside the range: not held, all attempts used");
        check(ms() - t0 < 500, "giving up is quick");
        long a = s.ticks.load();
        usleep(20000);
        check(s.ticks.load() > a, "threads keep running after giving up");
    }
    {
        std::atomic<bool> unblock{false}, done{false};
        std::thread blocker([&] {
            sigset_t all;
            sigfillset(&all);
            pthread_sigmask(SIG_BLOCK, &all, nullptr);
            while (!unblock) usleep(1000);
            pthread_sigmask(SIG_UNBLOCK, &all, nullptr);  // the pending signal arrives now
            done = true;
        });
        usleep(20000);
        int64_t t0 = ms();
        {
            quiesce::Freeze f(0x1000, 0x2000);
            check(!f.held(), "a thread blocking the signal: not held");
        }
        check(ms() - t0 < 300, "no long wait for a blocked thread");
        unblock = true;
        blocker.join();
        check(done.load(), "late signal handled, process still alive");
    }
    {
        Spinners s(2);
        usleep(20000);
        alignas(quiesce::Freeze) unsigned char buf[sizeof(quiesce::Freeze)];
        auto *f = new (buf) quiesce::Freeze(0x1000, 0x2000);
        check(f->held(), "held for the self-release test");
        long a = s.ticks.load();
        usleep((quiesce::kMaxHoldMs + 300) * 1000);
        check(s.ticks.load() > a, "held threads free themselves after kMaxHoldMs");
        f->~Freeze();
    }
    {
        Spinners s(2);
        std::atomic<int> held{0};
        std::thread a([&] { quiesce::Freeze f(0x1000, 0x2000); if (f.held()) held++; usleep(5000); });
        std::thread b([&] { quiesce::Freeze f(0x1000, 0x2000); if (f.held()) held++; usleep(5000); });
        a.join();
        b.join();
        check(held.load() == 2, "two freezers in turn, no deadlock");
    }
    {
        int x = 0;
        check(!quiesce::is_target(&x), "no target set");
        {
            quiesce::ScopedTarget t(&x);
            check(quiesce::is_target(&x), "target matches");
            check(quiesce::is_target(reinterpret_cast<char *>(&x) + 63), "inside the 64-byte window");
            check(!quiesce::is_target(reinterpret_cast<char *>(&x) + 64), "past the window");
        }
        check(!quiesce::is_target(&x), "target cleared at scope exit");
        quiesce::ScopedTarget thumb(reinterpret_cast<char *>(0x4001));
        check(quiesce::is_target(reinterpret_cast<void *>(0x4000)), "Thumb bit ignored");
        bool other = true;
        std::thread([&] { other = quiesce::is_target(reinterpret_cast<void *>(0x4000)); }).join();
        check(!other, "target is per thread");
    }
    printf("quiesce: %s (%d failure(s))\n", g_fail ? "FAILURES" : "all passed", g_fail);
    return g_fail ? 1 : 0;
}
