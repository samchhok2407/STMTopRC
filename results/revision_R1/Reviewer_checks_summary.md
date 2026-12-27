# Reviewer checks, revision R1 (SOFTX-D-26-01630)

Evidence for the manuscript revision.

- Starting point: commit `1159950` (original `v1.0.0`, kept as tag `archive/v1.0.0-20261112`), branch `main`, clean working tree.
- Environment: MATLAB 26.1.0.3251617 (R2026a) Update 2, PCWIN64, Windows 11.
- `src/Engine.m` is unchanged. In J, Z, volumes, areas, forces, residuals and counts, the eleven rerun cases are identical to the archived v1.0.0 results (every difference is 0).

## Status update, 2026-12-25

- **Clean rerun.** The repository was copied to a scratch folder and `run_all_verification`, `example_tie_restriction` and `run_reviewer_checks` were run again from the reproduction commands below. All tests and all eleven cases passed, the reviewer checks gave 70 passed, 0 failed, and all 27 result files (CSV and case summaries) are identical to this folder apart from run times and dates.
- **Decisions 1 to 3 below are resolved** in the revised manuscript (`SOFTX-D-26-01630_Manuscript_R1_Marked_V2.docx`):
  1. Section 3.3 and Section 5 state that W1 depends on both `inactiveFactor` and `Nfilter`; `docs/examples.md` and `CHANGELOG.md` say the same.
  2. The author kept the original `docs/examples.md` sentence. It agrees with the note to manuscript Table 2: "The correspondence was identified by matching the layout geometry; objective values are not reported in [14]." The Fig. 3 values are therefore presented as matched by geometry, not as values the source assigns to the scenarios.
  3. Section 2.2 reports that the nonuniform grid needed 10,303 iterations and that `maxIter` was raised to 20,000.
- **Documentation edits after this package was produced** (no numerical change): the convergence history is manuscript Fig. 7, not Fig. 6, after the new Fig. 4 (`README.md`, `CHANGELOG.md`, `docs/reproducibility.md`, two comments in `examples/run_all_verification.m`); `README.md` describes `selftest_restrictions` and the restriction example; `CHANGELOG.md` lists the revision additions and the `Nfilter` dependence of W1. Version numbers, DOIs and dates are unchanged.

## Needs an author decision (resolved, see status update)

1. **W1 depends on the filter start as well as `inactiveFactor`.** The manuscript and docs attribute the published layout to `inactiveFactor = 1e-3`. That holds only with the default `Nfilter = 350`; with `Nfilter = 200`, 1e-3 gives the *default* layout.

   | inactiveFactor | Nfilter | J (kN mm) | Iterations | Active bars | Layout |
   |---:|---:|---:|---:|---:|---|
   | 1e-6 | 200 | 460.6396 | 259 | 25 | default |
   | 1e-6 | 350 | 460.6400 | 303 | 655 | default |
   | 1e-3 | 200 | 460.6396 | 260 | 25 | default |
   | 1e-3 | 350 | 458.0094 | 570 | 33 | published |

   The default run converges at iteration 303, before the filter starts. Suggested Section 3.3 wording: "The published configuration was obtained with inactiveFactor = 10^-3 and the default filter start N_filter = 350; the layout is sensitive to both settings."

2. **Zhao comparison: `docs/examples.md` and manuscript Table 2 disagree.** The docs say the source "does not report directly corresponding numerical J or Z values". Table 2 lists published Z/(PH) of 7.73, 7.88, 8.08, 8.60 and 7.88, from Zhao Fig. 3(l), (h), (d), (c), (i). The paper was available and checked:
   - Fig. 3 does print those five Z values in those panels.
   - The layouts of Fig. 1(d), (f), (h), (j), (l) look the same as Fig. 3(l), (h), (d), (c), (i), in that order. This is a visual match.
   - I found no statement in the paper that links the Fig. 1 scenarios to the Fig. 3 panels, and no J values.

   Table 2 is therefore supported, and the docs sentence is too strong about Z. It was **not** edited. Proposed replacement: "The source reports no J values. Its Fig. 3 prints Z for layouts that match the five scenarios geometrically; the pairing is ours, not stated in the source."

3. **Spacing demonstration: the default iteration cap was too small for one grid.** See R1-9.

4. **Files in the reviewer folder.** `SOFTX-D-26-01131_Authors_Response_R1.docx` and `..._Manuscript_R1_Marked.docx` belong to a different manuscript number and were not used.

## Status by comment

| Comment | Work | Status |
|---|---|---|
| R2-1 | Tie-region and tie-angle regressions, runnable example | Executed and passed |
| R1-5 | Softened-branch force diagnostics | Executed and passed |
| R1-7, R2-4 | W1 default against calibrated | Executed and passed; decision 1 resolved |
| R1-9 | Three grid spacings | First run failed on one grid, then passed with a larger iteration cap |
| R1-6 | Area legends | Executed; figures inspected |
| R2-2, R2-5 | Residual and member counts | Executed and passed |
| Table 2 sources | Discrepancy check | Decision 2 resolved: original docs sentence kept |
| R1-1 to 4, R1-8, R2-3, R2-6 | Manuscript text only | Not part of this task |

Nothing planned was left unexecuted. The final run has 70 checks passed, 0 failed, 26 recorded values.

## Evidence

### R2-1: tie restrictions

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

### R1-5: what the inactive branches carry

A softened branch is a layer with area whose strain has the opposite sign. Grey background lines are candidate bars, not softened branches.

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

### R1-7 and R2-4: W1 layouts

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

### R1-9: irregular spacing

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

### R1-6: line widths

Width is `0.5 + w (A/Amax)^g` pt, where A is the bar's cross-sectional area (the larger of its two layers). It is not force, nor the physical width of a strut. The five deep beams share Amax = 9.775 in^2 with w = 8 and g = 0.5; the other cases use w = 5 and g = 1.

Equal widths with different forces are expected, because ties and struts work at different forces per unit area. In W1 this is 0.0245 kN/mm^2 for ties and 0.0817 kN/mm^2 for struts, so a strut carries 3.3 times the force of a tie of equal area. All cases: `width_law_by_case.csv`. Figures: `figures/`.

### R2-2: residuals

- Newton and the final check use the **same unregularized residual and normalization**. Newton: `src/Engine.m:632-634`. Final: `src/Engine.m:612`. Reference force: `src/Engine.m:386`. Both values are identical in all eleven cases.
- Tikhonov regularization enters only the tangent matrix of the Newton step (`src/Engine.m:638`; size set at line 472). It is never added to the residual.
- Newton stops the run unless it reaches 1e-8. The 1e-3 flag (`src/Engine.m:767`) is therefore a loose check on the returned result, not a second accuracy target.
- **Largest final residual: 6.98e-10**, in Zhang Fig. 8(d), `run_panel_2mat_2vol`.

### R2-5: panel member counts

| Case | Active bars | Shown before merging | Displayed after merging (ties + struts) | Published |
|---|---:|---:|---:|---:|
| One material | 103 | 63 | 48 (27 + 21) | 48 |
| Shared budget | 139 | 63 | 48 (27 + 21) | 44 (25 + 19) |
| Separate budgets | 123 | 104 | 70 (40 + 30) | 75 (42 + 33) |

- *Active*: geometric bars with nonzero area in any layer. *Shown*: area at least 2% of the largest. *Displayed*: after merging collinear pass-through segments of the same kind.
- A bar with both materials would count once. No bar in these cases has both.
- Zhang et al. (2018), Table 4, lists elements per material. The text says aligned nodes are removed by merging two collinear members, and floating members are removed. I found no area threshold for display in the text.
- Merging without the 2% threshold gives 78, 103 and 83 members. The threshold alone therefore changes the count by more than the published differences of 4 and 5.

## Files changed

| File | Change | Comment |
|---|---|---|
| `src/Results.m` | New opt-in `widthLegend`; the width formula moved unchanged into a helper shared with `plot` | R1-6 |
| `examples/run_all_verification.m` | Runs the restriction regression on solved cases | R2-1 |
| `tests/checkTieRestriction.m`, `tests/selftest_restrictions.m` | New | R2-1 |
| `examples/example_tie_restriction.m` | New runnable example | R2-1 |
| `tests/inactiveForceDiagnostics.m` | New | R1-5 |
| `examples/run_irregular_spacing.m` | New | R1-9 |
| `examples/run_reviewer_checks.m` | New; produces this folder | All |
| `docs/parameter_guide.md`, `docs/examples.md`, `docs/reproducibility.md` | Targeted additions | R1-5, 6, 7, 9; R2-1, 2, 4, 5 |

## Reproduce

From the repository root in MATLAB:

```matlab
addpath('examples','tests');
outRoot = fullfile(pwd,'results','revision_R1');
run_all_verification(fullfile(outRoot,'verification'));   % component tests and eleven cases
run_reviewer_checks(outRoot);                             % everything else in this folder
selftest_restrictions;                                    % optional: restriction test alone
example_tie_restriction;                                  % optional: documentation example
```

`Execution_log.txt` is the console output of the first two calls. Every check is in `Reviewer_checks_results.csv`, and the comparison with v1.0.0 is in `archive_comparison.csv`. The `verification/` folder written by the first call is not shipped: its results are identical to `results/` (see `archive_comparison.csv`) and are regenerated by the commands above.
