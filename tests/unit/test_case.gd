class_name TestCase
extends RefCounted
## Base for unit tests. Methods named test_* are run by run_all.gd.

var failures: PackedStringArray = []
var current := ""


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append("%s: %s" % [current, msg])


func check_eq(got: Variant, want: Variant, msg: String = "") -> void:
	if typeof(got) != typeof(want) or got != want:
		failures.append("%s: %s expected %s, got %s" % [current, msg, var_to_str(want), var_to_str(got)])


func check_near(got: float, want: float, eps: float, msg: String = "") -> void:
	if absf(got - want) > eps:
		failures.append("%s: %s expected %f, got %f" % [current, msg, want, got])


## A "quicker than the old way" check that a busy machine can't flake: `new_us` and `old_us` are a
## first timing of each (the caller usually keeps their results to compare). While the new way
## isn't quicker, both are run again, turn about, up to `rounds` timings each, and each keeps its
## best. A real slowdown stays slower every round and still fails; a box that was busy for one
## run (another process, worker threads still finishing an earlier test's work) gets another go.
##
## `slack` is for a new way that is quicker only because it spreads over the worker threads:
## on a box whose cores are busy (CI's 4-core runners, the threads still on an earlier test's
## work) it can't be quicker, only no slower than one thread. With slack 1.25 it passes at up to
## a quarter slower than the old way, which still fails a real slowdown.
func check_quicker(new_us: int, old_us: int, run_new: Callable, run_old: Callable, msg: String, rounds := 3, slack := 1.0) -> void:
	var tries := 1
	while new_us >= old_us and tries < rounds:
		old_us = mini(old_us, time_us(run_old))
		new_us = mini(new_us, time_us(run_new))
		tries += 1
	check(float(new_us) < float(old_us) * slack, "%s (%d ms, was %d ms, best of %d%s)" % [msg, new_us / 1000,
		old_us / 1000, tries, "" if slack == 1.0 else ", %d%% slack for busy cores" % roundi((slack - 1.0) * 100.0)])


## How long `run` takes, in microseconds.
func time_us(run: Callable) -> int:
	var t0 := Time.get_ticks_usec()
	run.call()
	return Time.get_ticks_usec() - t0


## Tests that need Postgres call this and return early when it is false.
func has_db() -> bool:
	return OS.get_environment("DATABASE_URL") != ""


## Call before doing something that is meant to log an engine ERROR (e.g. a push_error on
## bad input). The runner then accepts error lines containing `part`, and fails the test if
## no such error was logged. Unexpected errors still fail the test.
func expect_error(part: String) -> void:
	print("[unit] expect-error " + part)
