# Performance and test runs

Define the outcome to improve and which clock measures it. For product performance, use the elapsed time seen by the caller under a representative workload. For test runs, measure from the suite's start through required teardown and reporting. Report both when a change affects both. Record the source revision, commands, runtime and dependency versions, runner resources, cache state and inputs. Compare multiple runs under the same conditions, including cold or warm runs as relevant.

## Locate the delay

- Record wall-clock time by phase. Include build or compilation, fixture setup and service readiness, application or dependency work, deliberate waits and retries, assertions, teardown and reporting.
- Find the critical path using phase start and finish times. Parallel phases overlap, so their elapsed times cannot be added to get the total. Label time spent by the product, time spent preparing the test environment, and waits that are part of the scenario.
- Profile the slow phase and report relevant resource evidence such as CPU, peak memory, disk or network I/O, and service contention. Use the project's existing timing and diagnostic tools. For Go, profiles can explain resource use and structured test events can show individual test durations. [Go diagnostics](https://go.dev/doc/diagnostics) · [Go test event format](https://pkg.go.dev/cmd/test2json)

## Compare a candidate under the same checks

Use a focused before-and-after run to test the timing hypothesis. Keep identical inputs, assertions, case coverage and expected outputs for that comparison. If repeated builds are on the critical path, consider building once and reusing the artifact only across cases with matching build inputs. If fixtures are independent, try running them concurrently with isolated data and resources. Compose project names can isolate project-scoped resources. Verify isolation separately for host ports and external services. [Docker Compose project names](https://docs.docker.com/compose/how-tos/project-name/)

Keep the required checks and actual product deadlines intact. For a final or end-to-end speed claim, compare passing full strict runs under comparable conditions and confirm the same case coverage and required outputs. Reuse a recorded baseline when the source, relevant inputs, measurements and environment still support the comparison. Report elapsed-time savings, variance and resource cost.
