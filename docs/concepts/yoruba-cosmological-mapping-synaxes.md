# Yoruba Cosmological Mapping for SynAxes: Interpretive Research Note & A/B Testing Protocol

> **Status:** Research documentation only — no code changes, no UI label changes, and no implementation of proposed operational changes.  
> **Scope:** Interpretive and comparative lens for Ayodele Arigbabu's doctoral artistic research (*Forward Remembrance: Exploring Latent Utopias*, NTNU, 2023–2027), anchored against `synes-bot/Synesyn_Testlab` PR #19 (`cursor/synaxes-weight-axis-slice-01f7`).  
> **Architectural boundary:** In keeping with `docs/concepts/closure-map.md` (§12) and ADRs 0033, 0035, and 0038, STFX and SynAxes remain domain-neutral. Every Yoruba term in this document functions strictly as an **interpretive and comparative frame**, never as a technical identifier or replacement for standard SynAxes terminology.

---

## 1. Purpose and Framing

SynAxes organises sensemaking closures across four navigable axes — **T (Time)**, **Y (Depth)**, **W (Weight)**, and **Z (Scale)** — rendered through swappable planar projections (`axis_projection.gd`) and multiplane dolly zoom (`multiplane_camera_rig.gd`). Standard spatial interfaces inherit Cartesian assumptions: orthogonal independent axes, linear past-to-future timelines, atomic one-to-many zoom, and scalar ranking.

This note documents a systematic Yoruba cosmological mapping across all four SynAxes axes. Rather than substituting Yoruba words for English UI labels, the mapping is used to ask two disciplined questions:

1. **Where does Yoruba cosmological logic produce concrete structural predictions** about how SynAxes geometry, navigation, or corpus graphs behave?
2. **Where does it serve better as an interpretive frame** — and which tempting operational ideas fail a strict UX-first test of legibility, cognitive load, and researcher agency?

---

## 2. Axis-by-Axis Mapping Process

### 2.1 T Axis (Time): *Ìtàn* ↔ *Ọjọ́ Iwájú* through the Fourth Stage

- **Standard SynAxes poles:** `Past` (`T < 0`) ↔ `Now` (`T = 0`, Window of Overton) ↔ `Future` (`T > 0`) (`axis_projection.gd`, `t_axis_timeline.gd`).
- **Yoruba interpretive mapping:**
  - **`Ìtàn` (`T < 0`, Past as spreading web):** Literally "that which spreads out" — not a sealed archive behind the observer, but an ongoing, interconnected web of lineage, citation, and precedent that remains active in the present.
  - **`Ọjọ́ Iwájú` (`T > 0`, Future as unborn horizon):** The days ahead / the unborn, oriented forward yet continually shaped by ancestral precedent.
  - **Fourth Stage / `Àkókò` (`T = 0`, Permeable threshold):** Following Wole Soyinka's *Fourth Stage*, the worlds of the ancestors, the living, and the unborn are interpenetrating domains separated by permeable thresholds rather than hard chronological walls. At `T = 0`, **`àkókò`** marks *event-time* (the decisive occasion or qualitative moment), distinguished within Yoruba temporal vocabulary from **`ìgbà`** (epoch/period), **`àsìkò`** (season/era), and **`ìgbà ìwáṣẹ̀`** (primordial origin time).
- **Philosophical grounding:** Sophie B. Oluwole refutes John S. Mbiti's well-known claim that African time is two-dimensional (`Sasa` and `Zamani` with no distant future), demonstrating instead a **labyrinthine, multidimensional temporality** captured in Yoruba proverbs such as *ayé ò lọ bí ọ̀pá ìbọn* ("the world does not run straight like a gun barrel") and *àkókò ò dúró de ẹnìkan* ("event-time waits for no one"). Henry John Drewal and Margaret Thompson Drewal's work on *Egúngún* masquerade similarly illustrates how ancestral presence enters the living present specifically to re-orient the unborn future — the core movement of *Forward Remembrance*.

### 2.2 Y Axis (Depth): *Ayé* (Deep) ↔ *Ọ̀run* (Distal) through the *Wẹ̀jú* Aperture

- **Standard SynAxes poles:** `Deep` (`Y < 0`, established/grounded reality, Quadrants C/D) ↔ `Horizon` (`Y = 0`) ↔ `Distal` (`Y > 0`, possibility/speculative realm, Quadrants A/B) (`y_axis_stratifier.gd`, ADR 0038).
- **Yoruba interpretive mapping:**
  - **`Ayé` (`Y < 0`, Deep):** The visible, lived, established world — in SynAxes, closures anchored by lineage depth (`lineage_steps` in `y_axis_stratifier.gd`) and grounded provenance.
  - **`Ọ̀run` (`Y > 0`, Distal):** The invisible realm of ancestors, spirits, and unborn possibilities — in SynAxes, distal hypotheses, emergent patterns, and speculative futures.
  - **`Wẹ̀jú` (Aperture / perceptual clearing at `Y = 0`):** The liminal threshold/aperture mediating between `Ayé` and `Ọ̀run`, allowing the researcher to peer across strata without collapsing them into a flat plane.
- **Note on existing alignment:** ADR 0038 and `docs/concepts/closure-map.md` already align `Deep (Y < 0) = Ayé` and `Distal (Y > 0) = Ọ̀run`.

### 2.3 Weight Axis (W): *Orí* as Vessel, *Àṣẹ* as Charge Density (*Àṣẹ Fẹ́lẹ́* ↔ *Àṣẹ Kíkí*)

- **Standard SynAxes poles:** `Minimum` (`0.0`) ↔ `Maximum` (`1.0`), composed from `provenance` (`w_p`), `admissibility` (`w_a`), and `relational` (`w_r`), with human `weight_override` ascriptions (`weight_vector_engine.gd`).
- **Yoruba interpretive mapping:**
  - **`Orí` (`orí inú`) as vessel:** Following Babatunde Lawal (1985), Rowland Abiodun (1994), and Drewal, Pemberton & Abiodun, `orí` is the personal vessel and locus of Olódùmarè's `àṣẹ` within the individual (materialised in the conical `ibọrí` shrine with `àṣẹ` seated at its apex). Segun Gbadegesin (2004) further shows that Olódùmarè's active `àṣẹ` stands above static predetermination (`àyànmọ́`), allowing destiny to be re-energised through agency.
  - **`Àṣẹ` as charge with graded density:** Attested Yoruba evaluates `àṣẹ` performatively by efficacy (*àṣẹ tó lágbára*, *àṣẹ ní kíkún*, *àṣẹ púpọ̀* / *díẹ̀*) rather than via a fixed technical density scale. For comparative clarity in this research note, we coin the descriptive pair **`Àṣẹ Fẹ́lẹ́`** (thin, diffuse charge) and **`Àṣẹ Kíkí`** (condensed, dense charge).
  - **Composite, not binary poles:** Weight is therefore understood not as a simple single-axis polarity ("weak vs. strong"), but as a **two-part composite**: structural vessel constitution (**`orí`**: provenance and admissibility) carrying dynamic active charge (**`àṣẹ`**: relational pull and human ascription).

### 2.4 Z Axis (Scale): *Ẹyọ* (Singular) ↔ *Ìhun* (Woven Multiplicity)

- **Standard SynAxes poles:** `Singular` (`Z = 0.0`) ↔ `Manifold` (`Z = 1.0`), implemented via multiplane dolly zoom (`multiplane_camera_rig.gd`) and CDCP four-entity chunking (`chunk_aggregator.gd`, ADR 0036).
- **Yoruba interpretive mapping:**
  - **`Ẹyọ` (`Z = 0.0`, Singular):** A single unit or grain — one closure inspected in detail.
  - **`Ìhun` (`Z = 1.0`, Woven multiplicity):** Derived from *hun* ("to weave"), denoting an interlaced, woven structure rather than a loose pile or anonymous aggregate. (`Ìhun` was selected over candidates such as *irin*, *apẹ̀tẹ̀*, *ẹ̀gbẹ́*, and *ìdà* specifically because it preserves internal relational structure.)
  - **Ifá recursion & whole-to-parts logic:** In Ifá divination, the 16 principal *Ojú Odù* recursively combine into 256 *Ọmọ Odù* contained within the cosmological calabash (*Ìgbá Ìwà*) — a recursive scaling pattern Ron Eglash analyses in *African Fractals*. Crucially, Helen Verran (*Science and an African Logic*) demonstrates that Yoruba quantification operates **whole-to-parts** (partitioning a living whole into qualitative modes) rather than Western **one-to-many** (assembling detached atoms into a set). Dollying from `Ìhun` to `Ẹyọ` therefore should not sever a closure from its parent whole.

### 2.5 Relationality Across Axes

A central finding of the mapping exercise is that the four axes are **relational rather than independent**:

- **T and Y share an ancestral substrate:** Both `Ìtàn` (`T < 0`) and `Ọ̀run` (`Y > 0`) draw on ancestral precedent and latent possibility.
- **`Ìhun` echoes `Ìtàn`:** Woven multiplicity on `Z` shares the same interlaced web topology as ongoing historical narrative on `T`.
- **Whole-to-parts logic governs navigation:** Verran's logic applies wherever a researcher isolates a singular closure (`Ẹyọ`), weighs it (`Orí`/`Àṣẹ`), or traces its threads across time (`Ìtàn`).

---

## 3. Structural Predictions vs. Interpretive Frames

Not every cosmological correspondence plays the same analytical role. Separating **structural predictions** from **interpretive frames** prevents over-engineering:

| Axis | Yoruba Frame | Role | Why |
| :--- | :--- | :--- | :--- |
| **Y (Depth)** | `Ayé` ↔ `Ọ̀run` via `Wẹ̀jú` | **Structural prediction** | Directly predicts a two-stratum ontology separated by a liminal horizon, where `Ayé` (`Y < 0`) deepens via lineage (`lineage_steps`) and `Ọ̀run` (`Y > 0`) holds distal possibility without fake negative depth. Already reflected in `y_axis_stratifier.gd` and ADR 0038. |
| **Z (Scale)** | `Ẹyọ` ↔ `Ìhun` (Verran / Ifá) | **Structural prediction** | Directly predicts how multiplane zoom should handle figure–ground continuity: if quantification is whole-to-parts, fading coarser parent planes to `0.0` opacity on zoom breaks spatial orientation. |
| **T (Time)** | `Ìtàn` ↔ `Ọjọ́ Iwájú` / Fourth Stage | **Interpretive frame** (with graph-level hypotheses) | Illuminates why past closures should remain connectable into `T = 0` and `T > 0` as a web rather than a dead archive, without requiring non-linear distortion of the `T` coordinate axis itself. |
| **W (Weight)** | `Orí` vessel + `Àṣẹ` charge (`Fẹ́lẹ́` ↔ `Kíkí`) | **Interpretive frame** (with scoring/UX hypotheses) | Clarifies the tension between structural provenance (`w_p`, `w_a`) and live researcher agency (`w_r`, human overrides), and exposes the binary `0.80` salience cliff as a UX artefact rather than a sensemaking truth. |

---

## 4. Proposed Operational Hypotheses (For Future A/B Testing Only)

None of the following changes are implemented here. They are documented strictly as candidate treatments evaluated through a **UX-first filter** (legibility, cognitive load, discoverability vs. hidden magic, and researcher agency over cause and effect).

### 4.1 Candidates Surviving the UX-First Cut

1. **Parent-Whole Opacity Floor & First-Class Parent Context (UX Rank #1 — Unconditional Candidate)**
   - *PR #19 baseline:* `MultiplaneCameraRig.plane_opacity()` fades planes at `dist >= 1.5` to `0.0`, and `ChunkAggregator.aggregate_focus_frame()` replaces chunks with standalone closures as `z → 0`.
   - *Proposed A/B treatment:* Make `plane_opacity()` asymmetric so coarser parent planes (`plane_idx < focal`) hold a non-zero floor (e.g. `0.22–0.30`), and carry a `parent_whole` shell with peripheral siblings into `Ẹyọ` views.
   - *UX rationale:* Directly reduces 3D zoom disorientation with transparent spatial cause-and-effect and zero hidden magic.

2. **`Ìtàn` Warp vs. Weft Thread Split (UX Rank #2 — Restrained Candidate)**
   - *PR #19 baseline:* `SandboxEdgeThreads.spawn_focus_threads()` renders only directed `outbound`/`inbound` links with uniform arc styling and ignores `shared_source_closure_ids` (even though `closure_peer_ids()` already collects them).
   - *Proposed A/B treatment:* Render `shared_source_closure_ids` alongside directed edges on focus using two crisp visual registers — longitudinal temporal/lineage threads (warp) vs. shared-source/co-occurrence threads (weft) — without aggressive force-bundling that obscures individual links.
   - *UX rationale:* Lets the researcher read *why* two closures connect at a glance without opening the Inspector.

3. **Continuous `Àṣẹ` Salience Bleed Curve (Candidate)**
   - *PR #19 baseline:* `MultiplaneCameraRig.should_salience_bleed()` enforces a binary step at `effective_magnitude >= 0.80` (`±1` plane). Because `w_p + w_a` caps at `0.70` in `weight_vector_engine.gd`, verified closures cannot cross `0.80` without relational degree or manual override.
   - *Proposed A/B treatment:* Replace the binary `0.80` cliff with a smooth continuous salience-bleed curve across `Z` strata.
   - *UX rationale:* Removes the artificial incentive to push overrides past `0.80` solely to maintain cross-plane visibility.

4. **`Orí` Vessel vs. `Àṣẹ` Charge Split (Candidate)**
   - *PR #19 baseline:* `WeightVectorEngine._apply_ascription()` collapses provisional provenance/admissibility and human override into one scalar `effective_magnitude`, and `ChunkAggregator._summary_chunk()` summarises chunks by `max(magnitude)`.
   - *Proposed A/B treatment:* Expose structural integrity (`w_p`, `w_a`) and active charge (`w_r` + human override) as inspectable paired dimensions, and distinguish concentrated vs. diffuse chunk weight.
   - *UX rationale:* Makes clear *why* a closure has high weight (archival grounding vs. active researcher/relational charge), especially for speculative `Ọ̀run` closures.

### 4.2 Candidates Flagged CUT Under UX-First Review

5. **`T–Y` Projection Curvature Term (`axis_projection.gd`) — FLAGGED CUT**
   - *Idea considered:* Adding a lineage-weighted non-linear curvature term coupling `T` and `Y` in `AxisProjection.project()` so `Ìtàn` (`T < 0`) and `Ọ̀run` (`Y > 0`) bend toward a shared ancestral horizon.
   - *Reason for cut:* Violates coordinate legibility and introduces hidden magic. On a planar projection, researchers must be able to read straight axes unambiguously — bending `T` into `Y` makes it impossible to tell whether a closure sits high because it is distal (`Ọ̀run`) or because it is old (`Ìtàn`). Any shared ancestral substrate should be shown via explicit threads or quiet region cues, never by warping the coordinate grid.

6. **Sympathetic `Àṣẹ` Charge Propagating to Neighbour Weights (`weight_vector_engine.gd`) — FLAGGED CUT**
   - *Idea considered:* Allowing a human `weight_override` on one closure to radiate a damped charge delta (`Δw_peer`) onto 1-hop neighbours.
   - *Reason for cut:* Violates direct manipulation and erodes researcher trust/authorship ("did I accidentally alter neighbouring closures too?"). Overrides must remain strictly local to the targeted closure; at most, a transient visual pulse along connected edges during a drag may preview downstream links without mutating neighbour magnitudes.

---

## 5. Testable Corpus Hypotheses & A/B Testing Frame

### 5.1 Falsifiable Hypotheses on the Hub Corpus (`stfx.closure_signals.v1`)

Before any UI or engine change is built, the existing Hub corpus and `weight_override` logs can be audited against four testable predictions:

- **H1 (`Ìtàn`-as-web clustering):** The combined `outbound/inbound + shared_source_closure_ids` graph exhibits significantly higher local clustering and triangle closure than a chronological chain baseline (`C ≈ 0`), with a substantial fraction of real corpus connectivity currently hidden inside unrendered `shared_source_closure_ids`.
- **H2 (Non-monotonic temporal recurrence):** Shared-source closure pairs span broad `ΔT` intervals (early archival closures re-entering present/future synthesis) rather than decaying monotonically with timestamp distance — testing whether `t_axis_timeline.gd`'s `|t_val - t_offset| > 0.45` dimming hides active ancestral anchors.
- **H3 (`Orí` vs. `Àṣẹ` factor inversion across `Y`):** Grounded `Ayé` closures (`Y < 0`, Quadrants C/D) are predominantly `provenance`/`admissibility`-driven, whereas distal `Ọ̀run` closures (`Y > 0`, Quadrants A/B) exhibit systematically larger positive human `override_delta` values because archival hash chains under-weight unborn possibilities.
- **H4 (`0.80` salience-cliff distortion):** Under the current binary `0.80` bleed threshold, human `weight_override` values cluster artificially just above `0.80`; under a continuous bleed curve, overrides distribute smoothly across the `0.3–0.8` mid-band.

### 5.2 A/B Testing Frame

- **Control (Arm A):** Unmodified PR #19 baseline (`multiplane_camera_rig.gd`, `chunk_aggregator.gd`, `sandbox_edge_threads.gd`, `weight_vector_engine.gd`).
- **Isolated Treatment Arms (Arms B1–B4):** Test each surviving candidate one variable at a time on identical corpus snapshots and sensemaking tasks:
  - **B1:** Parent-whole opacity floor + enclosing context shell in `Ẹyọ`.
  - **B2:** Two-register warp/weft focus threads including `shared_source_closure_ids`.
  - **B3:** Continuous `Àṣẹ` salience bleed curve replacing the `0.80` cliff.
  - **B4:** Paired vessel/charge readout in the Inspector and chunk summary.
- **Evaluation Metrics:**
  1. *Spatial orientation accuracy:* Time and error rate to identify a singular closure's parent chunk after dollying to `Z < 0.2`.
  2. *Relational legibility:* Accuracy and time to distinguish direct causal/lineage links from shared-source webs without opening the Inspector.
  3. *Override calibration:* Distribution of `weight_override` magnitudes (checking for artificial `> 0.80` bunching) and qualitative clarity of override rationales.
  4. *Perceived agency & trust:* Post-task researcher rating on whether cause-and-effect remained transparent and free of unexpected system behaviour.
- **Graduation rule:** A treatment moves from prototype to production only if it improves at least one task metric **without** increasing perceived cognitive load or reducing researcher trust in direct manipulation.

---

## 6. Bibliography

- **Abiodun, Rowland (1994).** "Understanding Yoruba Art and Aesthetics: The Concept of *Ase*." *African Arts*, 27(3), 68–78, 102–103.
- **Drewal, Henry John, & Drewal, Margaret Thompson (1983).** *Gẹlẹdẹ: Art and Female Power among the Yoruba*. Bloomington: Indiana University Press. (See also Drewal, H. J., Pemberton III, J., & Abiodun, R., 1989, *Yoruba: Nine Centuries of African Art and Thought*, New York: Center for African Art / Harry N. Abrams.)
- **Eglash, Ron (1999).** *African Fractals: Modern Computing and Indigenous Design*. New Brunswick, NJ: Rutgers University Press.
- **Gbadegesin, Segun (2004).** "Toward a Theory of Destiny." In Kwasi Wiredu (Ed.), *A Companion to African Philosophy* (pp. 313–323). Oxford: Blackwell.
- **Lawal, Babatunde (1985).** "Orí: The Significance of the Head in Yoruba Sculpture." *Journal of Anthropological Research*, 41(1), 91–103.
- **Mbiti, John S. (1969).** *African Religions and Philosophy*. London: Heinemann.
- **Oluwole, Sophie B. (1998).** *Philosophy and Oral Tradition*. Lagos: ARK Publications; see also Oluwole's treatment of Yoruba concepts of time in Brill's African philosophy scholarship (1998) refuting Mbiti's two-dimensional time thesis.
- **Soyinka, Wole (1976).** "The Fourth Stage: Through the Mysteries of Ogun to the Origin of Yoruba Tragedy." In *Myth, Literature and the African World* (pp. 140–160). Cambridge: Cambridge University Press.
- **Verran, Helen (2001 / 2023).** *Science and an African Logic*. Chicago: University of Chicago Press (2001); see also Verran's whole-to-parts comparative logic scholarship (Brill, 2023).
