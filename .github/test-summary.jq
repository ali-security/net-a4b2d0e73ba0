# Reads the slurped `go test -json` event stream and prints, as the last
# output of the test step: the full output of every failed test, one line per
# skipped test with the reason it logged, and a pass/fail/skip count summary.
def key: .Package + " " + .Test;
def tidy: map(select(test("^\\s*(=== |--- )") | not))
          | map(gsub("^\\s+|\\s+$"; ""))
          | map(select(length > 0));

(map(select(.Test != null and .Action == "output"))
 | group_by(key)
 | map({key: (.[0] | key), value: [.[].Output]})
 | from_entries) as $out
| map(select(.Test != null and (.Action == "pass" or .Action == "fail" or .Action == "skip"))) as $res
| ($res | map(select(.Action == "pass")) | length) as $pass
| ($res | map(select(.Action == "fail"))) as $fail
| ($res | map(select(.Action == "skip"))) as $skip
| (map(select(.Test == null and .Action == "pass")) | length) as $pkgok
| (map(select(.Test == null and .Action == "fail")) | length) as $pkgfail
| (map(select(.Test == null and .Action == "skip")) | map(.Package)) as $notests
| (if ($fail | length) > 0 then
     ["=== FAILED TESTS ==="]
     + ($fail | map("FAIL \(.Package) \(.Test)\n" + (($out[key] // []) | join(""))))
   else [] end)
  + ["=== SKIPPED TESTS (package test: reason) ==="]
  + ($skip | map("SKIP \(.Package) \(.Test): " + ((($out[key] // []) | tidy | join(" | "))[0:200])))
  + ["=== PACKAGES WITHOUT TEST FILES: \($notests | join(" "))"]
  + ["=== TEST SUMMARY: \($pass) passed, \($fail | length) failed, \($skip | length) skipped (tests and subtests); packages: \($pkgok) ok, \($pkgfail) failed, \($notests | length) without test files ==="]
| .[]
