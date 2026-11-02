# Public comment on DICOM Supplement 253 (Waveform Compression)

**Draft — not yet submitted.** Tracks
[dandi/compression-comparisons-t261-study#1](https://github.com/dandi/compression-comparisons-t261-study/issues/1).
Due 2026-11-04, 23:59 US Eastern, to Shayna Knazik <sknazik@dicomstandard.org>.

> **Before submitting (delete this block):**
>
> * Confirm both repositories are public; add co-signers.
>
> Resolved since the first draft: the 600 s waveform evaluation now covers
> **all 17 arms** and its per-arm data are committed
> (`.specify/specs/rung0-data/fig14-600s-all.json`); the 100 s / 600 s
> verdict for QP 5.0 is reconciled -- the 600 s failure is confirmed by two
> independent runs; and joint-channel coding has been run to completion at
> 600 s, which changes Comment 1.

* **Document:** Supplement 253: Waveform Compression, Version 09, 2026-09-18,
  Public Comment (`sup253_pc_WaveformCompressions.pdf`)
* **Commenter:** Yaroslav O. Halchenko, Dartmouth College; DANDI Archive
  (<yaroslav.o.halchenko@dartmouth.edu>)
* **Co-signers:** _TBD_

Line numbers are those printed in the PDF margin; page numbers are the
document's own ("Page N" in the header). The Open and Closed Issues pages
carry no line numbers, so those are cited by issue number.

## Summary

We run the DANDI Archive, the NIH BRAIN Initiative archive for
neurophysiology. It holds a large and growing volume of extracellular
microelectrode recordings. These are sampled at ~30 kHz on hundreds of
channels per probe, which puts them at the far end of the envelope the
Supplement describes: a single Neuropixels probe produces 23 MB/s, or
~83 GB per hour, uncompressed. Microelectrode recordings are also clinical
data: intraoperative microelectrode recording (MER) during deep brain
stimulation surgery, and intracortical brain-computer interface trials.

We welcome a standardized, lossless-capable waveform codec in DICOM, and we
benchmarked T.261 independently on this class of data. The comparison set
and protocol follow Buccino et al. 2023 (J Neural Eng,
[10.1088/1741-2552/acf5a4](https://doi.org/10.1088/1741-2552/acf5a4)). As a
check, we reproduced that paper's lossless results: 11 codecs on eight
Neuropixels 1.0 recordings, paired per recording, with a median deviation
of 0.017 % (287 of 288 cells within 5 %) and the paper's codec ranking
reproduced 11/11. The main findings that bear on the Supplement:

1. **T.261 compresses these recordings well, and joint-channel coding is
   usable after all.** Independent-channel lossless reaches a median CR of
   3.56, tying WavPack (3.56) and ~42 % ahead of the best general-purpose
   codec (`blosc-zstd`, 2.52). The joint-channel configuration, the only one
   Closed Issue #10 admits, **also runs**: our earlier 30-minute timeout was
   caused by a different encoder option (block-level cross-channel
   prediction), not by the grouping itself. With that option off it encodes
   600 s at ~1.2x the independent-channel cost and gains **3.5 % CR**.
   We measured that most of that gain is per-channel signalling overhead
   rather than correlation between channels (Comment 1).
2. **The reference software runs 5–50x slower than real time.** Decoding
   alone took ~5 s of wall-clock time per second of recording,
   single-threaded, for lossless and lossy alike. We also found defects in
   the reference encoder that affect lossy fidelity.
3. **Compression ratio alone does not describe lossy fidelity.** For T.261,
   the quantizer step fixes the error, and CR follows from the data. The
   same recording, stored at two scalings, gave CR 3.1 and 12.1 at the same
   step.
4. **The waveform criterion and spike detection disagree, and that is our
   most useful finding.** All arms are now evaluated over the full 600 s. On
   the waveform tolerance, T.261 passes through QP 4.5 (CR 7.80) and fails
   at QP 5.0 (CR 8.58); its best passing point therefore *exceeds*
   WavPack's (CR 7.10) at lower waveform error.
   On spike detection the ordering *reverses*: holding sorting accuracy at
   the lossless level, T.261 reaches CR 6.0 where WavPack reaches CR 7.1,
   and at matched compression T.261 yields six to seven times the spurious
   units (+30 against +5). **Waveform-feature error did not predict
   spike-detection outcome on this data**, so a lossy setting cannot be
   qualified on waveform fidelity alone.

Details, evidence and caveats follow the comments.

## Comments

### Comment 1 (technical, major): the lossless Transfer Syntax should not exclude independent-channel coding

**Where:** Closed Issue #10 (p. 8); A.X.1, lines 540–550.

**Comment.** Closed Issue #10 settles on a single lossless Transfer Syntax
using "joint channels". It dismisses "individual channels" because it "is
expected to result in little compression ratio". On 384-channel, 30 kHz
microelectrode recordings, our experience was the reverse:

* Independent-channel lossless T.261
  (`combinedPresetEEG_IndepChannel_lossless`) reached a median CR of 3.56 on
  six inputs (four recordings, see Evidence). That ties WavPack (3.56) and
  beats every general-purpose codec we tested (`blosc-zstd` 2.52, `lzma`
  2.48, `zstd` 2.35).
* Joint-channel T.261 **does run**, and we have now measured it. Our
  earlier report that it "did not finish encoding a 10 s excerpt within
  30 minutes" was correct as observed but wrongly attributed: the cost came
  from `UseLinearModel`, the block-level cross-channel reference search,
  which spans up to 255 previous channels at 384-channel grouping. With that
  option off, joint-channel coding encodes a full 600 s recording at ~1.2x
  the independent-channel cost and **gains 3.5 % CR** (8.876 against 8.575
  at the same quantizer step).
* Most of that gain is **not** cross-channel redundancy. At
  independent-channel grouping the encoder emits one header packet set per
  channel per chunk -- 384 of them -- and these collapse to one when the
  channels share a group; entropy-coder contexts also adapt across all
  channels' data rather than one channel's. Restricting the cross-channel
  predictor to a single tap costs about a seventh of the gain, so prediction
  contributes materially less than the container change on this hardware,
  consistent with the sampling-skew limitation below.
* Neuropixels probes, like many high-channel-count devices, multiplex their
  ADCs. On Neuropixels 1.0, channels fall into 12 staggered sampling
  offsets spanning most of a sample period, although not every pair of
  adjacent channels differs. DICOM can already record this per channel, as
  Channel Time Skew (003A,0130).
* The reference encoder's cross-channel predictor, however, reads the
  neighbouring channel at the same sample index. Its only sub-sample
  option is a single half-sample prediction filter, which cannot match 12
  distinct offsets.
* The effect of a fractional-sample skew grows with frequency, so it is
  largest in the spike band. Joint coding therefore has a structural
  handicap on this class of hardware, in addition to its cost.

If the Transfer Syntax, or conformance to it, required joint-channel
coding, the cost for high-channel-count microelectrode data would be ~1.2x
the encode time for a 3.5 % ratio gain that is mostly signalling overhead --
a poor trade, and one producers should be free to decline. We understand that the channel-group configuration is
signalled in the bitstream (CGP_SPT, a required stream packet, line 557),
so any conformant decoder handles either grouping. Excluding
independent-channel coding therefore buys no decoder simplicity; it only
removes the encoder configuration that works for this modality.

**Proposed solution.** A clarification, not a reopen. A.X.1 (lines 540-550)
defines both Transfer Syntaxes by their coding tools and does not mention
channel groups at all; the terms "joint channels" and "individual channels"
appear only inside Closed Issue #10's own text. The Scope (line 310) lists
T.261's "independent channel decoding" among its features, and lines 561-562
already require each Multiplex Group to be encoded separately. We read the
normative text as not constraining the grouping, and ask that A.X.1 state
explicitly that the lossless and lossy Transfer Syntaxes do not constrain the
channel-group configuration. Joint, independent, or any partition of a
Multiplex Group's channels into channel groups should be permitted, as
signalled by the CGP_SPT stream packets. If WG-06 prefers a single
recommended default, put it in an informative note, not in the Transfer
Syntax definition.

### Comment 2 (technical): computational cost at high channel count and sampling rate

**Where:** Closed Issue #1 (p. 7); Closed Issue #2 (p. 7).

**Comment.** Closed Issue #1 frames suitability only in terms of the
compression achieved. For microelectrode data, throughput matters as much.
We measured the reference software (`vceg-sw/bwc`, which Closed Issue #2
points implementers to) on 384-channel, 30 kHz data. Figures are
wall-clock, single-threaded:

| codec (mode)          | encode, x real time | decode, x real time |
| --------------------- | ------------------: | ------------------: |
| T.261 lossless        |               0.080 |                0.21 |
| T.261 lossy           |               0.019 |                0.20 |
| WavPack lossless      |                2.97 |                3.34 |
| WavPack hybrid lossy  |                1.38 |                2.49 |
| FLAC lossless         |                3.99 |                5.93 |
| blosc-zstd (level 9)  |                0.32 |               25.64 |

Values below 1 are slower than real time. Each is a median over the cells
of that arm (n = 6 lossless, 29-30 lossy). At 0.21x decode, simply reading
back one hour of one probe takes ~5 hours. Viewers, analysis software, and
any archive that serves decompressed data all pay this cost.

These figures carry caveats (see Caveats). The encoder was driven through
files, on a host shared with other jobs, so the ratios between codecs are
more trustworthy than the absolute values. Even so, T.261 is ~12–70x
slower than WavPack, which compresses this data equally well, and its
decoder runs at a fifth of real time.

Encoder presets also matter. Changing a single rate-distortion search
parameter (`BMNumCandsFullRD` 2 → 1) cut lossy encode time by ~39 % at
every QP from 1.0 to 8.0, with CR unchanged to within 0.005 %. The decoded
samples are not bit-identical, however (3 % differ). In our sorting test
the change shifted the false-positive count by 15 units, which is within
the noise described in Comment 5.
Faster encoding therefore seems achievable, but it does not change
decoding, which is what every reader pays.

**Proposed solution.** We ask WG-32 to publish throughput figures for the
reference software at high channel counts and sampling rates. We also ask
that the Supplement state that T.261 decode cost scales with channel count
× sampling rate, so implementers of archives and viewers can plan for it.
If parallel decoding by channel group is what makes this practical, that
argues again for Comment 1.

### Comment 3 (technical): 1024-channel limit in Table 8.3.1-1

**Where:** Section 8.3.1, Table 8.3.1-1, lines 436–439; Closed Issue #16
(pp. 8–9).

**Comment.** Table 8.3.1-1 caps Number of Channels at 1024 for every sample
interpretation. It is not stated whether this is a limit of T.261 or a
DICOM choice; the Scope (lines 107–108) says T.261 supports "large numbers
of channels".

Single recording devices already exceed 1024 channels digitized
synchronously at one sampling rate, i.e. a single Multiplex Group. One
example is CMOS high-density microelectrode arrays with 4096 simultaneously
sampled electrodes. Implantable brain-computer interfaces are approaching
and reaching this scale.

Closed Issue #16 records that "WG-32 is not aware of any use cases for EEG
nor ECG which require more than one Multiplex Group". High-density
microelectrode recording would be such a use case if the cap stays, since
its data would have to be split across groups.

**Proposed solution.** State the origin of the 1024 limit. If it is not a
T.261 constraint, raise it (e.g. to 65535, the range of Number of Waveform
Channels (003A,0005), VR US) or remove it. If it is a T.261 constraint, add
a note that larger arrays must be split across Multiplex Groups.

We note Closed Issue #16 already confirms the new Transfer Syntaxes apply to
all existing waveform SOP Classes, so no reopen is needed. The residual cost
of splitting a larger array is not compression -- Comment 1 measures the
grouping difference at 3.5 % -- but metadata and query burden: four Multiplex
Groups means four metadata sets and group-level rather than device-level
timing, which interacts with the query granularity raised in Open Issue
#23.

### Comment 4 (technical, major): convey the quantizer step, not only the compression ratio (answer to Open Issue #21)

**Where:** Open Issue #21 (p. 6); Closed Issue #4 (p. 7); C.10.9.1.X2.2,
lines 219–229; Open Issue #23 (p. 6).

**Comment.** Lossy Waveform Compression Ratio is the only fidelity
indicator the Supplement records. For T.261 it is a poor one. T.261's
quantizer step (`StepSizeForQP`) sets the reconstruction error directly,
in stored sample units. Across all six inputs, the RMSE at a given step
varied by at most ~16 %, and by 1.2 % at QP 8.0 on the four LSB = 1
inputs. The CR is then whatever the data yield.

Across our four recordings (LSB = 1), CR at a fixed step varied by 1.1–1.4x.
The larger effect is sample scaling. Two of the recordings are stored by
their acquisition software on a lattice with 12-count spacing (see
Comment 6). On the same recording, the same step gave:

| input                            | QP 1.5 CR | QP 8.0 CR | RMSE at QP 8.0 (stored units) |
| -------------------------------- | --------: | --------: | ----------------------------: |
| AIND 625749, as stored (~×12)    |      2.06 |      3.07 |                          2.11 |
| AIND 625749, LSB-corrected       |      4.00 |     12.07 |                          2.42 |
| four recordings, LSB = 1 (range) | 4.00–4.40 | 12.1–16.8 |                     2.42–2.44 |

In other words, QP 8.0 on data as stored produced a lower CR (3.1) than
QP 1.5 on the LSB-corrected data (4.0–4.4). Measured in ADC counts, however,
its error was about 12x smaller. The CR alone cannot distinguish these
cases; the quantizer step, read together with Channel Sensitivity, can.

The step also tracked the downstream effect across large steps. In our
spike-sorting evaluation (Comment 5), spurious units rose with QP overall,
from 129 at QP 1.5 to 184 at QP 8.0, though not monotonically: QP 4.5
(CR 7.80) produced more of them than QP 5.0 (CR 8.58) despite compressing
less. Small changes at a
fixed QP can move this count by 15–22 units, so it is an indicator of
trend, not a precise per-setting figure.

Closed Issue #4 decided that parameters used internally by the codec should
not be duplicated into DICOM metadata. We think the quantizer step is
different. It is not an internal detail: it is the fidelity contract of the
lossy encoding, and it is needed for querying (Open Issue #23) without
parsing the bitstream.

**Proposed solution.** Answer Open Issue #21 affirmatively. Add a
multi-valued attribute for the T.261 quantization step size, parallel to
Lossy Waveform Compression Method (ggg1,eee2). If per-block QP variation is
enabled, record the maximum step. Where the encoder enables them, also
record the maximum absolute error (MAE) and SNR quality indicators. Note
that the step is in stored units, so it is interpreted via Channel
Sensitivity (003A,0210). Require Lossy Waveform Compression Ratio to be the
measured value rather than a nominal estimate (lines 226–228), because
T.261 has no nominal CR to supply. For Open Issue #23, make the step
available as a Repository Query key alongside the CR.

### Comment 5 (informative): lossy suitability evidence for extracellular recordings

**Where:** Section 8.3.1, Note, lines 424–428.

**Comment.** We agree that clinical acceptability is out of the Standard's
scope. We offer evidence in case it helps WG-32 or implementers. Setup:
a simulated Neuropixels 1.0 recording (MEArec, 100 ground-truth units,
600 s), sorted with Kilosort 4.

| arm               |     CR | well detected | false positive | waveform p90 err | passes 10 % |
| ----------------- | -----: | ------------: | -------------: | ---------------: | :---------: |
| lossless baseline |  3.721 |            96 |            126 |           0.0000 |     yes     |
| T.261 QP 1.5      |  4.270 |            94 |            129 |           0.0450 |     yes     |
| T.261 QP 2.0      |  4.829 |            98 |            133 |           0.0440 |     yes     |
| WavPack 3.0 bps   |  5.759 |            94 |            128 |           0.0349 |     yes     |
| T.261 QP 3.0      |  5.989 |            98 |            138 |           0.0450 |     yes     |
| WavPack 2.5 bps   |  6.746 |            95 |            135 |           0.0973 |     yes     |
| WavPack 2.25 bps  |  7.101 |            97 |            131 |           0.0720 |     yes     |
| T.261 QP 4.0      |  7.174 |            97 |            156 |           0.0503 |     yes     |
| T.261 QP 4.5      |  7.803 |            97 |            161 |           0.0525 |     yes     |
| T.261 QP 5.0      |  8.575 |            96 |            145 |           0.1199 |     **no**  |
| T.261 QP 8.0      | 14.514 |            99 |            184 |           0.1355 |     **no**  |

Every row is the full 600 s recording. Lossless controls (three unrelated
codecs) all give exactly 0.0000, so the measurement adds no error of its
own; bit truncation, which the source paper rejects, fails progressively up
to 22.5.

"Waveform p90 err" is the 90th percentile, over units, of the relative
error in spike-waveform features. We apply the 10 % tolerance of Buccino et
al. (Fig. 14). It is computed from ground-truth spike times, so no sorter
is involved. Every arm is evaluated over the full 600 s recording.

On the waveform criterion T.261 passes through QP 4.5 (CR 7.80, p90 5.3 %)
and fails at QP 5.0 (CR 8.58, 12.0 %, on peak-to-valley at 60 µm). Its best
passing point therefore exceeds WavPack's (CR 7.10, 7.2 %) at lower waveform
error.

On spike detection the ordering reverses. Holding false positives at the
lossless level, within the ~17-unit bound one run per setting can resolve,
T.261 reaches CR 6.0 (QP 3.0, +12) where WavPack reaches CR 7.1 (2.25 bps,
+5). At matched compression the gap is +30 for T.261 (QP 4.0, CR 7.17)
against +5 for WavPack (CR 7.10) -- 25 units, outside that bound and
therefore reportable, unlike the finer orderings within either ladder.

**The two criteria disagree**: T.261 preserves the average spike waveform
better than WavPack at matched rate while handing the detector several times
as many spurious units. We think this is the most useful thing we can report
to WG-32, and it is why Comment 4 asks for the quantizer step to be
conveyed: a lossy setting cannot be qualified on waveform fidelity alone.

One caution on attributing the false-positive counts. Correcting the
encoder defect of Comment 7 *raised* T.261's count at QP 5.0 from 145 to
167, while *improving* reconstruction error. False positives were not a
monotone function of fidelity anywhere in our sweep, so single-run
differences near the ~17-unit bound should not be read as rankings.

The practical lesson for this modality is to choose the quantizer by its
effect on spike detection, not by CR, which again supports Comment 4.

**Proposed solution.** No normative change. Optionally, add to the Note
that the suitability of a given lossy setting depends on the downstream
analysis and should be established per modality.

### Comment 6 (technical): integer scale factors defeat lossless compression; guidance for producers

**Where:** Section 8.3.1, lines 429–432.

**Comment.** Some acquisition software rescales samples to a fixed physical
unit before storing them. Open Ephys, for example, rescales to
0.195 µV/bit, so Neuropixels 1.0 samples land on a lattice with a spacing
of 12 counts (Buccino et al. 2023, §2.2.1). Each channel's lattice has its
own offset. In the AIND recording we audited, 86 % of samples lie exactly
on their channel's lattice and 99.96 % within ±1, so the low ~3.4 bits
carry almost no information.

Neither T.261 nor WavPack exploits this. T.261's zero-LSB tool
(`cgps_allow_zero_lsb_flag`) made no difference on that recording. It
cannot: because of the per-channel offset and the jitter, the stored values
are not even multiples of 2, so no low-order bit is constant.
On the same two recordings, lossless T.261 reached CR 2.01 / 2.08 as
stored, and 3.53 / 3.65 once each channel was re-expressed with an LSB of 1
(median removed, divided by 12, rounded): ~75 % better. That correction
discards the ±1 jitter, an RMS change of 0.33 % of the signal's standard
deviation, so strictly it is a (tiny) lossy step.

No existing attribute can signal that samples lie on a coarser grid than
their bit depth implies.

**Proposed solution.** Add an informative note recommending that producers
store sample values in native ADC counts (LSB = 1), rather than rescaled
to a fixed physical unit. The physical scaling
belongs in Channel Sensitivity (003A,0210) and Channel Sensitivity
Correction Factor (003A,0212), which already exist for this purpose. We
also suggest to ITU-T that a future T.261 revision detect and signal a
common integer scale factor per channel, in the spirit of FLAC's "wasted
bits" but not limited to powers of two.

### Comment 7 (technical): maturity of the reference software

**Where:** Closed Issue #2 (p. 7).

**Comment.** Closed Issue #2 offers the reference software as something that
"can be tested and re-used in commercial implementations". Working with it
on microelectrode data, we found issues that implementers reusing it would
inherit:

* **Error bursts at the end of each separately encoded segment.** When a
  segment's length is not a multiple of the 1024-sample block, the encoder
  extends the last block by repeating the final sample. This creates a step
  that the transform spreads back onto the real samples. We encoded in 1 s
  segments, following Buccino et al. On 32 kHz data at QP 5.0, the final
  block carried 2.46x the RMS error of the rest, peaking at 3.6x the
  quantizer step, on 54 % of channels; at QP 3.0 the excess was ~8 %. A
  600 s recording encoded this way holds ~600 such bursts. A recording
  encoded as a single stream would have only one. Mirror extension, or
  segment lengths that are multiples of the block size, removes the
  effect.
* **A per-channel encoder control acts globally.** With independent
  channel groups, `ChannelDistortionScaleFactor` looks up the per-channel
  weight by the channel's index within its group. That index is always 0,
  so every channel receives channel 0's weight.
* **Presets.** `combinedPresetEMG_IndepChannel.cfg` is byte-identical to
  the EEG preset. Several configuration keys in the shipped presets have
  no effect in the configurations that set them.

None of these are bitstream issues, and all are fixable in the encoder.
But the first one arises whenever data are encoded in segments of arbitrary
length, as archives commonly chunk data, and it makes the lossy error
non-uniform in time. That is a further reason to carry a
maximum-error indicator (Comment 4).

**Proposed solution.** No change to the Supplement text. We ask WG-32 to
forward these to the reference-software maintainers, and to add an
informative note that encoders should avoid replicate-padding a final
partial block. We can provide the measurements and reproducing scripts.

### Comment 8 (technical): stream sizes exceed 32-bit offsets within minutes

**Where:** A.X, lines 528–535 (Basic Offset Table); Closed Issue #15
(p. 8); Closed Issue #18 (p. 9); Open Issue #22 (p. 6).

**Comment.** Closed Issue #15 itself anticipates "long running recordings
with high resolutions, which would require 64 bit pointers". For
microelectrode data, those recordings are the norm:

* One 384-channel, 30 kHz, 16-bit probe passes 2^32 bytes after ~3 minutes
  uncompressed, and its compressed stream does so after ~11 minutes at
  CR 3.5.
* Recordings of 1–2 hours are routine.

Closed Issue #15 concludes that T.261's internal index makes an offset
table unnecessary. But A.X still permits a non-empty Basic Offset Table of
32-bit offsets, and such a table would overflow on this data.

The same size limit applies to the native format: one probe exceeds what
a single Waveform Data element can hold in the Default Transfer Syntax
after ~3 minutes. So for this modality the waiver in Section 10.1
(lines 452–455) is the norm rather than the exception, and receivers
effectively must support the compressed Transfer Syntax. That makes
Comments 1 and 2 more pressing.

**Proposed solution.**

* Either require the Basic Offset Table to be empty for T.261 Transfer
  Syntaxes, deferring random access to T.261's own index, or define a
  64-bit offset table for waveforms analogous to Extended Offset Table
  (7FE0,0001) for Pixel Data.
* Answer Open Issue #22 affirmatively. A DICOMweb mechanism to retrieve a
  time range of a waveform, analogous to frame retrieval, would be widely
  used for this data.

### Comment 8b (technical, major): Relative Sample Times overflows at 71.6 minutes

**Where:** `Multiplex Group Sample Times Sequence` (ggg2,eee2) and
`Relative Sample Times` (ggg2,eee4).

**Comment.** `Relative Sample Times` has VR **UL** and is defined as times in
microseconds relative to Acquisition DateTime (0008,002A). An unsigned 32-bit
microsecond count saturates at 4 294 967 295 us = **4294.97 s = 71.6
minutes**. Comment 8 notes that recordings of one to two hours are routine in
this modality, so a conformant producer cannot express sample times for a
substantial fraction of the recordings an archive receives. This is the same
defect class as the 32-bit Basic Offset Table in Comment 8, in text this
Supplement introduces.

Two related limits, both specific to high-rate multiplexed devices:

* Integer microseconds quantise timing to ~1/33 of a sample period at
  30 kHz. That is adequate for sample indexing but coarse relative to the
  sub-sample skew the same hardware exhibits.
* The Sequence is per Multiplex Group and permits only a single Item, so it
  cannot express the per-channel staggered ADC offsets discussed in
  Comment 1. `Channel Time Skew` (003A,0130) can, and the relationship
  between the two is not stated.

**Proposed solution.** Use a 64-bit representation, or define the times
relative to a per-Multiplex-Group epoch rather than the acquisition start, or
state the supported range explicitly so producers can detect the limit.
Separately, state how `Multiplex Group Sample Times Sequence` relates to
`Channel Time Skew` (003A,0130) for devices whose channels are not
simultaneously sampled.

### Comment 8c (general): answer to Open Issue #12 -- metadata-first layout helps archives

**Where:** Open Issue #12.

**Comment.** Open Issue #12 asks whether moving the encoded bitstream into an
attribute after the metadata, with sample data of different Multiplex Groups
kept contiguous, "would make it easier or faster to access the data". From an
archive's perspective: **yes**, materially.

With metadata preceding the bulk data, a server can satisfy a metadata query
with a single small range request, without reading or paying egress on tens
of gigabytes of samples. Keeping each Multiplex Group's stream contiguous
also lets a client fetch one group, or one time window within a group, as a
single range read rather than as a scatter-gather across interleaved
metadata. For objects of the size this modality produces -- 83 GB per probe
per hour uncompressed -- that difference determines whether browsing a
collection is practical.

**Proposed solution.** Adopt the layout described in Open Issue #12.

### Comment 9 (general): rationale for excluding other codecs should be scoped to the modalities evaluated

**Where:** Closed Issue #1 (p. 7); Closed Issue #17 (p. 9).

**Comment.** Closed Issue #1 states that standardized audio codecs "did not
produce a sufficient result". On microelectrode data, WavPack, an open
audio codec, matched T.261 lossless (CR 3.56 vs 3.56). It was also about
12–70x faster (Comment 2). It is the codec Buccino et al. identified as
the best-performing for this modality.

FLAC reached only 2.53 here, so we do not argue for FLAC on merit. However,
the stated reason for not evaluating it ("only supports up to 8 channels")
is a per-stream limit. It does not preclude coding a Multiplex Group as
several streams.

**Proposed solution.** Scope the answer to Closed Issue #1 to the
modalities actually evaluated, and publish or cite that evaluation. Revise
the FLAC rationale in Closed Issue #17 accordingly. We do not propose
adding either codec to this Supplement. We only ask that the record not
imply evidence that does not extend to all waveform modalities.

### Comment 10 (general): patent status

**Where:** Open Issue #3 (p. 6).

**Comment.** The reference software's Clear BSD license explicitly grants no
patent rights, and Open Issue #3 records that no patent declarations have
been filed. Open-science archives such as DANDI, and the open-source tools
that read their data, can adopt a format only if implementations can be
freely redistributed.

**Proposed solution.** Before final text, obtain royalty-free declarations
from the T.261 contributors (or confirmation that none are required), and
record the outcome in the Supplement.

### Comment 11 (editorial)

**Where and proposed correction:**

* A.X, lines 501 and 519: "Waveform Data (5400,0010)" → (5400,1010).
* Line 231: "(ggge1,eee2)" → (ggg1,eee2).
* Line 415: "one ore more" → "one or more".
* Table N.5-70 (p. 12, lines 131–133): the lossy row is named "T.261
  Transfer Syntax for Lossless Waveform Compression" and uses the
  placeholder "UID_TS1_lossy" (elsewhere "UID_TS2_lossy").

## Evidence

All numbers above come from an open, reproducible benchmark, except where
marked preliminary:

* Tool: [dandi/compression-comparisons](https://github.com/dandi/compression-comparisons).
  The joint-channel timeout is recorded there, in `DEPLOY.md` ("Known scale
  walls") and `.specify/specs/results-2026-08-19-CSHZAD026.md`.
* Study: [dandi/compression-comparisons-t261-study](https://github.com/dandi/compression-comparisons-t261-study),
  a DataLad dataset with a `datalad run` record for every condition. Reports
  are in `derivatives/reports-2026-08-29/` and, for the full reproduction,
  `derivatives/reports-2026-09-23/full-matrix.md`. Per-condition T.261
  metrics are in `derivatives/compbench-2026-08-25-t261-vs-paper-codecs/`.
* Encoder analyses (segment-end defect, preset search, lattice audit) are in
  the tool repository's `.specify/specs/t261-profile-design-plan.md`, which
  also records the joint-channel measurement, the 600 s waveform table for
  all 17 arms, and every refuted hypothesis with its mechanism.
* Per-arm 600 s waveform data:
  `.specify/specs/rung0-data/fig14-600s-all.json`. Joint-channel and
  QP 4.0/4.5 sorting metrics are alongside it in the same directory.

**Data.**

* Real recordings: four Neuropixels 1.0 recordings from the Buccino et al.
  benchmark set (two IBL/SpikeGLX, two AIND/Open Ephys). 384 channels,
  30 kHz, int16, 300 s each, compressed in 10 s chunks.
* The two Open Ephys recordings were evaluated both as stored (on a
  12-count lattice) and LSB-corrected, giving six inputs.
* Sorting and waveform fidelity used one simulated recording with ground
  truth (MEArec, Neuropixels 1.0 geometry, 32 kHz, 100 units, 600 s).

**T.261.** ITU-T reference software `vceg-sw/bwc`, `BWC-6.0-2-g34c2a2a`,
stock EEG presets:

* Lossless: `combinedPresetEEG_IndepChannel_lossless`.
* Lossy: `combinedPresetEEG_IndepChannel` with `StepSizeForQP` ∈
  {1.5, 2, 3, 4, 4.5, 5, 8}. QP 4.0 and 4.5 carry the conclusion that T.261
  passes the waveform tolerance above WavPack's rate; their waveform data are
  in `.specify/specs/rung0-data/t261-qp-gap-fig14.json` and their sorting
  metrics beside it.
* Joint-channel: `ChannelGroupSize: 0` with `UseLinearModel: 0`
  (`configs/bwc-cfg/r2-joint.cfg`). The shipped `combinedPresetEEG_lossless`
  leaves `UseLinearModel` on, which is what timed out.
* WavPack: `wavpack-numcodecs` 0.2.3. At a given bitrate its hybrid-mode
  CR differs by up to 7.8 % from the published values Buccino et al.
  obtained with 0.1.3. At matched CR the two versions are
  rate-distortion equivalent (median +1.2 %).

**Lossless compression (median CR over the six inputs).**

| codec      | median CR | range       |
| ---------- | --------: | ----------- |
| T.261      |     3.563 | 2.01 – 3.80 |
| WavPack    |     3.557 | 2.00 – 3.67 |
| FLAC       |     2.534 | 1.91 – 3.44 |
| blosc-zstd |     2.516 | 2.04 – 3.17 |
| lzma       |     2.476 | 2.08 – 2.83 |
| zstd       |     2.346 | 1.92 – 2.80 |

## Caveats

* **Sorting and waveform results rest on one simulated recording, one run
  per setting.** Differences smaller than ~17 false-positive units at
  matched CR cannot be resolved from it, which is why we report the
  +30-against-+5 matched-rate gap (outside that bound) but not the
  finer-grained orderings within either codec's ladder. Two independent
  experiments have since confirmed that bound empirically: changes that were
  rate- and distortion-neutral, or that *improved* fidelity, moved the
  false-positive count by 15 to 22 units. Sorting on real recordings is not
  yet done.
* **All T.261 results include the segment-end defect of Comment 7.**
  Removing it changes CR by −0.1 %; its effect on the sorting results is
  described in Comment 5.
* **The 600 s waveform verdicts are final, and they supersede our 100 s
  ones.** All 17 arms are evaluated over the full 600 s; QP 5.0's failure is
  confirmed by two independent runs. Where a 100 s figure differs, the 600 s
  one is correct: 6 of 10 arms moved enough to matter, and QP 5.0 crossed
  the tolerance. Per-arm data are committed (see Evidence).
* **MEArec is probably a favourable substrate for lossy codecs.** We
  expect more of its power to lie above 6 kHz than in real Neuropixels data,
  which would make real-recording sorting less forgiving, but we have not
  measured the two spectra here and do not rely on the claim.
* **Throughput figures are wall-clock and untuned.** T.261 ran as a
  subprocess round-tripping through files, single-threaded, on a host
  shared with other benchmark jobs. The general-purpose codecs ran at high
  levels (`zstd` 22, `lzma` 9), which is why they are slow too. An
  in-process build would be faster, but we do not expect it to close a
  12–70x gap to WavPack.
* **Joint-channel coding has now been run to completion** on a full 600 s
  384-channel recording, at ~1.2x the independent-channel cost, once the
  block-level cross-channel search was disabled. That measurement is on the
  simulated recording, not a real one, and we have not characterised how
  either configuration scales with channel count below 384.
* **We used the reference encoder's stock EEG presets.** Presets tuned for
  30 kHz microelectrode data might do better, and we would welcome
  guidance.
