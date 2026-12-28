# Additional checks

Checks beyond the regression tests: tie restrictions, forces in softened branches, the W1 inactiveFactor calibration, grid spacing, line widths, residuals and panel member counts.

- Baseline: the original v1.0.0 of 2026-11-12 (commit `1159950`, tag `archive/v1.0.0-20261112`).
- Environment: MATLAB 26.1.0.3251617 (R2026a) Update 2, PCWIN64, Windows 11.
- `src/Engine.m` is unchanged. In J, Z, volumes, areas, forces, residuals and counts, the eleven rerun cases are identical to the archived v1.0.0 results (every difference is 0).

## Run of 2026-12-28

This folder and `results/` were regenerated with the commands under [Reproduce](#reproduce), and `example_tie_restriction` was run. All tests and all eleven cases passed, and the additional checks gave 70 passed and 0 failed. A separate run on a copy of the repository gave identical values apart from run times and dates.

## W1: filter start and inactiveFactor

The published W1 layout is obtained with `inactiveFactor = 1e-3` together with the default `Nfilter = 350`. With `Nfilter = 200`, 1e-3 gives the default layout (`W1_comparison/W1_filter_start_probe.csv`).

| inactiveFactor | Nfilter | J (kN mm) | Iterations | Active bars | Layout |
|---:|---:|---:|---:|---:|---|
| 1e-6 | 200 | 460.6396 | 259 | 25 | default |
| 1e-6 | 350 | 460.6400 | 303 | 655 | default |
| 1e-3 | 200 | 460.6396 | 260 | 25 | default |
| 1e-3 | 350 | 458.0094 | 570 | 33 | published |

The default run converges at iteration 303, before the filter starts.

## Zhao et al. (2023) comparison

Manuscript Table 2 lists published Z/(PH) of 7.73, 7.88, 8.08, 8.60 and 7.88 from Fig. 3(l), (h), (d), (c) and (i) of the source. The layouts of its Fig. 1(d), (f), (h), (j) and (l) match those panels geometrically, in that order. The source states no such pairing and reports no J values; the pairing is by layout geometry.

## Status

| Topic | Work | Status |
|---|---|---|
| Tie restrictions | Tie-region and tie-angle regressions, runnable example | Executed and passed |
| Softened-branch forces | Force diagnostics of the softened branches | Executed and passed |
| W1 inactiveFactor | W1 default against calibrated | Executed and passed |
| Grid spacing | Three grid spacings | First run failed on one grid, then passed with a larger iteration cap |
| Width legend | Area legends | Executed; figures inspected |
| Residuals, member counts | Residual and member counts | Executed and passed |
| Table 2 sources | Check against the source | Pairing by layout geometry (see above) |

The final run has 70 checks passed, 0 failed, 26 recorded values.

## Details

### Tie restrictions

`tests/checkTieRestriction.m` rebuilds eligibility from the bar end coordinates. It checks every bar with nonzero tie area, whether drawn or not.

| | Region, y <= H/2 | Angle, 0/90 deg |
|---|---:|---:|
| Candidate bars / forbidden to ties | 2196 / 1426 | 2196 / 2048 |
| Active ties / violations | 24 / 0 | 28 / 0 |
| Largest forbidden tie area | 0 | 0 |
| Nearest forbidden bar to the limit | 3.75 in | 3.58 deg |
| Z/(PH) baseline | 7.85119047621204 | 8.59999999997644 |
| Relative Z difference | 0 | 4.1e-16 |
| Equilibrium residual, reassembled | 5.8e-11 | 1.5e-10 |

Tolerances: 1e-9 in on y and 1e-6 deg on angle (the solver's own), forbidden area exactly zero, Z 1e-6 relative, equilibrium and volume 1e-8 relative. The nearest forbidden bars are far outside the geometric tolerances, so the classification does not depend on them. The test also confirms that the checker catches a forbidden tie of 1e-12 in^2, a 1e-5 relative change in Z, and wrong handling of supplementary angles.

The checks run inside `run_all_verification` on cases it has already solved. Example: `examples/example_tie_restriction.m`.

### What the inactive branches carry

A softened branch is a layer with area whose strain has the opposite sign. Gray background lines show the full candidate ground structure, including bars with nonzero area; a bar with zero area in every layer carries no force.

| Case | Softened layers | Largest softened force | Softened / layerwise load path | Net load path |
|---|---:|---:|---:|---:|
| W1, 1e-6 | 2 | 4e-295 kN | 8e-298 | 447,619 kN mm |
| W1, 1e-3 | 0 | 0 | 0 | 445,714 kN mm |
| Region case (Ex3) | 0 | 0 | 0 | 117.768 kip in |
| Angle case (Ex4) | 0 | 0 | 0 | 129.000 kip in |

- In the final designs the softened branches carry no force in practice. The other two-material cases also have none.
- `inactiveFactor` can still influence the path the optimizer takes to that design.
- Layer forces reproduce `S.Fe` within 2.8e-11 of the largest force (limit 1e-9).
- Ineligible pairs, zero-area entries and bars hidden only from plots are counted separately in `inactive_force_diagnostics.csv`. The one-material panel is excluded because it has no softened branch.

### W1 layouts

The default run reuses the calibrated run's effective inputs; only `inactiveFactor`, title and folder differ.

| | 1e-6 (default) | 1e-3 (calibrated) |
|---|---:|---:|
| J (kN mm) | 460.640 | 458.009 |
| Z/(PH) | 3.7302 | 3.7143 |
| Volume per material (mm^3) | 4,197,366 | 4,197,366 |
| Residual | 5.7e-13 | 7.6e-13 |
| Iterations, converged | 303, yes | 570, yes |
| Active / shown / displayed | 655 / 25 / 17 | 33 / 33 / 17 |

- Ten displayed members are common to both. Two of them change force by 4.76 kN: the top strut (-52.38 to -57.14) and the bottom tie (47.62 to 42.86).
- Seven members appear only in each layout. In the default, four inclined struts (-15.06 kN) meet the middle tie at x = 800 and 1000 mm, and that tie drops to 4.76 kN between them. In the calibrated layout, vertical struts at x = 600 and 1200 mm (-14.29 kN) cross a constant 14.29 kN tie.
- The default J is 0.57% higher. **This difference combines changed constitutive parameters and changed optimized layouts.** It does not rank the layouts.
- Figure: `W1_comparison/W1_layout_comparison.png` (same axes, one area scale). Members: `W1_comparison/W1_member_changes.csv`.

### Irregular spacing

Same beam, load, supports, materials, full connectivity and prescribed budget (493.338 in^3 per material). Symmetry averaging is off in all three.

| Grid | Cell size (in) | Nodes | Bars | J (kip in) | Z/(PH) | Active / displayed | Iterations | Residual |
|---|---|---:|---:|---:|---:|---|---:|---:|
| Square | 3.75 x 3.75 | 85 | 2196 | 1.08741e-3 | 7.7293 | 44 / 31 | 716 | 9.9e-11 |
| Rectangular | 3.75 x 5 | 68 | 1411 | 1.09574e-3 | 7.7619 | 42 / 29 | 450 | 1.1e-10 |
| Nonuniform | 3 to 5 x 3 to 4.5 | 85 | 2732 | 1.09820e-3 | 7.7715 | 50 / 31 | 10,303 | 1.3e-10 |

- **First run failed:** the nonuniform grid reached the default 10,000 iterations unconverged, with an area change of 1.05e-5 against a limit of 9.71e-6. A few nearly redundant struts were still fading slowly. The grid and tolerance were kept and `maxIter`, only a safeguard, was raised to 20,000 for all three grids.
- The square grid reproduces the archived Ex1 objective within 2.6e-12.
- J is up to 1.0% and Z up to 0.55% above the square grid. The available nodes and bar directions differ, so the optimizer selects different members.
- One beam on three grids does not show mesh independence, a global optimum or general robustness.

### Line widths

Width is `0.5 + w (A/Amax)^g` pt, where A is the bar's cross-sectional area (the larger of its two layers). It is not force, nor the physical width of a strut. The five deep beams share Amax = 9.775 in^2 with w = 8 and g = 0.5; the other cases use w = 5 and g = 1.

Equal widths with different forces are expected, because ties and struts work at different forces per unit area. In W1 this is 0.0245 kN/mm^2 for ties and 0.0817 kN/mm^2 for struts, so a strut carries 3.3 times the force of a tie of equal area. All cases: `width_law_by_case.csv`. Figures: `figures/`.

### Residuals

- Newton and the final check use the **same unregularized residual and normalization**. Newton: `src/Engine.m:661-663`. Final: `src/Engine.m:640`. Reference force: `src/Engine.m:414`. Both values are identical in all eleven cases.
- Tikhonov regularization enters only the tangent matrix of the Newton step (`src/Engine.m:667`; size set at line 500). It is never added to the residual.
- Newton stops the run unless it reaches 1e-8. The 1e-3 flag (`src/Engine.m:796`) is therefore a loose check on the returned result, not a second accuracy target.
- **Largest final residual: 6.98e-10**, in Zhang Fig. 8(d), `run_panel_2mat_2vol`.

### Panel member counts

| Case | Active bars | Shown before merging | Displayed after merging (ties + struts) | Published |
|---|---:|---:|---:|---:|
| One material | 103 | 63 | 48 (27 + 21) | 48 |
| Shared budget | 139 | 63 | 48 (27 + 21) | 44 (25 + 19) |
| Separate budgets | 123 | 104 | 70 (40 + 30) | 75 (42 + 33) |

- *Active*: geometric bars with nonzero area in any layer. *Shown*: area at least 2% of the largest. *Displayed*: after merging collinear pass-through segments of the same kind.
- A bar with both materials would count once. No bar in these cases has both.
- Zhang et al. (2018), Table 4, lists elements per material. The text says aligned nodes are removed by merging two collinear members, and floating members are removed. The text gives no area threshold for display.
- Merging without the 2% threshold gives 78, 103 and 83 members. The threshold alone therefore changes the count by more than the published differences of 4 and 5.

## Files added or changed since the original v1.0.0

| File | Change |
|---|---|
| `src/Results.m` | New opt-in `widthLegend`; the width formula moved unchanged into a helper shared with `plot` |
| `examples/run_all_verification.m` | Runs the restriction regression on solved cases |
| `tests/checkTieRestriction.m`, `tests/selftest_restrictions.m` | New |
| `examples/example_tie_restriction.m` | New runnable example |
| `tests/inactiveForceDiagnostics.m` | New |
| `examples/run_irregular_spacing.m` | New |
| `examples/run_additional_checks.m` | New; produces this folder |
| `docs/parameter_guide.md`, `docs/examples.md`, `docs/reproducibility.md` | Targeted additions |

## Reproduce

From the repository root in MATLAB:

```matlab
addpath('examples','tests');
outRoot = fullfile(pwd,'results','additional_checks');
run_all_verification(fullfile(outRoot,'verification'));   % component tests and eleven cases
run_additional_checks(outRoot);                           % everything else in this folder
selftest_restrictions;                                    % optional: restriction test alone
example_tie_restriction;                                  % optional: documentation example
```

`Execution_log.txt` is the console output of the first two calls. Every check is in `Additional_checks_results.csv`, and the comparison with v1.0.0 is in `archive_comparison.csv`. The `verification/` folder written by the first call is not shipped: its results are identical to `results/` (see `archive_comparison.csv`) and are regenerated by the commands above.
