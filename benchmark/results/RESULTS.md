# Benchmark results

Apple M4 Pro, macOS 27.2.1 (Build 26B131), Flutter 3.50.0 • channel stable. Release (AOT) macOS builds; median time per run, best of 3 runs per library. Lower is better; **bold** is the fastest.

| Scenario | Fluxy | GetX 5 (upstream) | GetX 4.7.3 | Riverpod 3.5 | BLoC 9.2 | Signals 7.1 |
|---|---|---|---|---|---|---|
| Create + dispose | **36 µs** | 66 µs | 122 µs | 1.47 ms | 142 µs | 93 µs |
| Write, 1 listener | **84 µs** | 163 µs | 115 µs | 1.38 ms | 300 µs | 330 µs |
| Fan-out | **222 µs** | 268 µs | 653 µs | 1.55 ms | 2.68 ms | 2.78 ms |
| Subscribe + unsubscribe, shared | **27 µs** | 9.79 ms | 1.31 ms | 877 µs | 78 µs | 85 µs |
| Wide derived | 1.64 ms | 5.06 ms | **1.14 ms** | 2.36 s | 4.97 ms | 12.19 ms |
| Deep chain | **2.59 ms** | 3.90 ms | 3.41 ms | 403.00 ms | 8.67 ms | 3.28 ms |
| Diamond | 90 µs | 119 µs | **70 µs** | 10.83 ms | 4.51 ms | 118 µs |
| Batch update | **103 µs** | 5.34 ms | 1.41 ms | 5.85 ms | 1.23 ms | 184 µs |
| Mount + unmount | 1.13 ms | **1.06 ms** | 1.73 ms | 1.75 ms | 1.14 ms | 1.18 ms |
| Mount + unmount, shared value | **1.08 ms** | 24.23 ms | 3.65 ms | 2.57 ms | 1.10 ms | 1.13 ms |
| Rebuild all | **360 µs** | 427 µs | 383 µs | 585 µs | 434 µs | 455 µs |
| Rebuild one | 243 µs | 242 µs | **226 µs** | 228 µs | 243 µs | 242 µs |

## Correctness

| Library | Diamond: listener calls / write | glitches / write | d recomputes / write | Batch: listener calls / round |
|---|---|---|---|---|
| Fluxy | 1.0 | 0.0 | 1.0 | 1.0 |
| GetX 5 (upstream) | 2.0 | 1.0 | 2.0 | 100.0 |
| GetX 4.7.3 | 2.0 | 1.0 | 2.0 | 100.0 |
| Riverpod 3.5 | 1.0 | 0.0 | 1.0 | 1.0 |
| BLoC 9.2 | 1.0 | 0.0 | 2.0 | 1.0 |
| Signals 7.1 | 1.0 | 0.0 | 1.0 | 1.0 |

## Memory

Growth of the process's resident memory while 200,000 values are created, then while each gets one listener (lowest of the runs; a rough figure).

| Library | Bytes / value | Bytes / listener |
|---|---|---|
| Fluxy | 184.0 | 239.0 |
| GetX 5 (upstream) | 169.0 | 172.0 |
| GetX 4.7.3 | 302.0 | 314.0 |
| Riverpod 3.5 | 1709.0 | 339.0 |
| BLoC 9.2 | 133.0 | 225.0 |
| Signals 7.1 | 365.0 | 415.0 |

Library versions: Fluxy (this repo); GetX 5 (upstream) (get 5.0.0-release-candidate-9.3.3); GetX 4.7.3 (get 4.7.3); Riverpod 3.5 (riverpod 3.5.0, flutter_riverpod 3.5.0); BLoC 9.2 (bloc 9.2.1, flutter_bloc 9.1.1); Signals 7.1 (signals 7.1.0, signals_core 7.0.0, signals_flutter 7.1.0)
