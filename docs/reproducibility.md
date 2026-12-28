# Reproducing the manuscript results

`run_all_verification` runs the regression tests and 11 verification cases.
`run_additional_checks` uses the saved outputs to reproduce the additional W1 and
grid-spacing comparisons. No source file is edited. The tested environment is
base MATLAB R2026a Update 2 on 64-bit Windows 11.

## Run

From the repository root:

```matlab
addpath('examples','tests');
outRoot = fullfile(pwd,'rerun');
run_all_verification(fullfile(outRoot,'verification'));
run_additional_checks(outRoot);
```

`run_additional_checks` reads the eleven cases saved under
`rerun/verification`, solves the additional W1 and grid-spacing cases, and
writes tables and figures under `rerun`. With no argument,
`run_all_verification` overwrites the shipped case files that
`run_additional_checks` reads as the comparison baseline. A separate output
directory, as above, preserves those files.

The script runs the regression tests, then the three panel cases, the
five deep-beam cases and the three members with openings, each through its own
runner. It redraws the five deep-beam layouts on one common line-width scale,
as in the manuscript, and writes the case folders, `verification.csv` and
`execution.log` (with the MATLAB version and platform) under its output
directory (here `rerun/verification`).

## Checks

For every case the script checks that

1. the optimization converged (Eq. (8) of the manuscript),
2. the final equilibrium residual is below 1e-3 (Eq. (9)),
3. every volume budget is satisfied,
4. the displayed layout connects the loads to the supports, and
5. the objective agrees with the release-regression baseline to a relative
   1e-6 (`ReleaseBaselineJ`, `BaselineRelDiffJ`).

It also runs `tests/selftest_restrictions.m` on the results of
`run_deepbeam_tie_half_H` (tie region) and `run_deepbeam_tie_0_90` (tie
angle). Tie eligibility is rebuilt from the bar end coordinates, not taken
from `S.elig`, and all bars with nonzero tie area are checked, whether drawn
or not:

| Check | Tolerance |
|---|---|
| Both tie ends in the permitted band | 1e-9 length units |
| Tie angle, modulo 180, with supplementary angles | 1e-6 degrees |
| Tie area of forbidden bars | exactly zero |
| `Z/(PH)` against the v1.0.0 value (7.85119047621204; 8.59999999997644) | 1e-6 relative |
| Equilibrium residual, reassembled from the bar forces | 1e-8 relative |
| Volume budgets | 1e-8 relative |

Run `selftest_restrictions` without arguments to solve and check the two cases
alone, in a temporary folder.

Every state solve inside every run must also converge; otherwise the run
stops. The script stops with an error, after writing `verification.csv`, if
any case fails. The baselines are the objectives recorded by this release:
they show that a rerun reproduces the release, and are distinct from the
published values of the source papers that the manuscript compares with.
These checks do not establish a global optimum, structural stability or RC
design capacity.

The Newton stopping test and the final check use the same residual, without
the Tikhonov term, and the same reference force. Newton must reach 1e-8, so
1e-3 is only a loose flag on the returned result. The largest final residual
of the eleven cases is 6.98e-10 (`run_panel_2mat_2vol`).

## Additional checks

The shipped `results/additional_checks` folder was produced by the commands in
[Run](#run) with `outRoot = fullfile(pwd,'results','additional_checks')`. Use a
folder outside `results/`, such as `rerun`, to rerun them without changing
the shipped files.

## Compare

Compare the new `verification.csv` with the shipped
[results/verification.csv](../results/verification.csv). Objectives, load paths,
member counts and iteration counts should agree; run times (the `Engine`
call, `S.elapsedSeconds`) depend on the computer and on other running programs. The panel cases report `Z` as NaN
because they do not compute the load path.

The script also draws Fig. 7 of the manuscript (`convergence_history.png` and
`.fig`) from the shared-budget panel of the same run.
