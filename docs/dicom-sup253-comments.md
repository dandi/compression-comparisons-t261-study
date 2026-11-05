# Public comment on DICOM Supplement 253 (Waveform Compression)

* **Document:** Supplement 253: Waveform Compression, Version 09,
  2026-09-18, Public Comment
  ([`sup253_pc_WaveformCompressions.pdf`](https://www.dicomstandard.org/docs/librariesprovider2/default-document-library/sup253_pc_waveformcompressions_pdf.pdf))
* **Commenter:** Yaroslav O. Halchenko, Dartmouth College; DANDI Archive
  (<yaroslav.o.halchenko@dartmouth.edu>)
* **Archived at:** [10.5281/zenodo.23968879](https://doi.org/10.5281/zenodo.23968879) -- this DOI
  resolves to the current version of this comment.

Line numbers are those printed in the PDF margin; page numbers are the
document's own ("Page N" in the header). The Open and Closed Issues pages
carry no line numbers, so those are cited by issue number.

## Summary

I am a Co-PI of the [DANDI Archive](https://dandiarchive.org/), the NIH BRAIN
Initiative archive for neurophysiology. It holds a large and growing volume
of extracellular microelectrode recordings (e.g., from Neuropixels probes).
These are sampled at ~30 kHz on hundreds of channels, which produces 23 MB/s
or ~83 GB/hour from a single probe. Current catalogue probes reach 1,536
channels at ~333 GB/hour (Comment 3). Such recordings sit at the far end of
the range of data this Supplement describes. They are also clinical data:
microelectrode recordings are made during deep brain stimulation surgery and
in intracortical brain-computer interface trials. The same modality is
being formalized in the Brain Imaging Data Structure as BEP032,
"Microelectrode electrophysiology" [BEP032]; alignment between that effort
and this Supplement would help producers who must satisfy both.

I welcome a standardized waveform codec in DICOM. The lossy case matters most
at our volumes: lossless compression shrinks this data about 3.5x, while a
lossy setting reaches 7-8x on a simulated recording with ground truth.
Because so much depends on lossy compression, the way a lossy setting is
qualified and described deserves care, and my most consequential comments
address that question. I have benchmarked T.261
[T.261] on the class of data we carry in DANDI, following the comparison
set and protocol of Buccino et al. 2023
([10.1088/1741-2552/acf5a4](https://doi.org/10.1088/1741-2552/acf5a4))
[Buccino 2023], whose lossless results we reproduced first as a check (see
Evidence). All external software and hardware referenced here is listed with
a resolvable DOI or URL under References.

### What we ask WG-32 to do

1. State in A.X.1 that the Transfer Syntaxes do not constrain channel
   grouping. We believe the normative text already permits both joint-channel
   and independent-channel coding; only Closed Issue #10 suggests otherwise
   (Comment 1).
2. Convey the T.261 quantizer step, not only a compression ratio.
   Compression ratio does not describe lossy fidelity for this codec
   (Comment 4; answers Open Issue #21).
3. Use a 64-bit Basic Offset Table for these Transfer Syntaxes, or require an
   empty one. 32-bit offsets overflow after ~11 minutes of compressed data
   from one 384-channel probe (Comment 8; Closed Issues #15 and #18, and
   answers Open Issue #22 on retrieving a time range).
4. Widen `Relative Sample Times` (ggg2,eee4). As VR UL it saturates at
   **71.6 minutes**, and 1-2 hour recordings are routine here (Comment 9).
5. Adopt the metadata-first layout of Open Issue #12. It is the difference
   between serving a metadata query with one small range request and reading
   tens of gigabytes (Comment 10).
6. State the origin of the 1024-channel limit in Table 8.3.1-1, and raise or
   remove it if it is not a T.261 constraint (Comment 3).
7. Publish throughput figures for the reference software at high channel
   counts and sampling rates, and state that T.261 decode cost scales with
   channel count x sampling rate. We measured decoding at 0.21x real time at
   384 channels and 30 kHz, so reading back one hour from one probe takes
   ~5 hours (Comment 2).
8. Obtain royalty-free declarations from the T.261 contributors, or
   confirmation that none are required, and record the outcome in the final
   text (Comment 11; Open Issue #3).

### Our most useful finding: two fidelity criteria disagree

All results in this section come from the full 600 s of one simulated
Neuropixels recording (MEArec; see Evidence and Caveats). The simulation
provides ground truth, which is what lets us count spurious units: units that
the spike sorter reports but that match no simulated neuron. Below, CR is the
compression ratio and QP is the T.261 quantizer step (`StepSizeForQP`).

On the waveform-feature tolerance of Buccino et al. (10 %), T.261 stays within
tolerance up to QP 4.5 (CR 7.8) and fails at QP 5.0 (CR 8.6). Its best passing
setting therefore compresses more than WavPack Hybrid's (CR 7.1), and with
lower waveform error. On **spike detection** the ordering reverses. At matched
compression (CR ~7.1), T.261 yields 30 more spurious units than the lossless
baseline of 126, while WavPack yields 5 more.

**Waveform-feature error did not predict spike-detection outcome on this
recording.** A lossy setting therefore cannot be qualified on waveform fidelity
alone. Anyone judging a setting for a given analysis must know which setting
was used, and a compression ratio does not show that. This is why we ask for
the quantizer step to be conveyed (ask 2).

### Supporting results

T.261 compresses this data well losslessly: its median CR of 3.56 ties WavPack
and is ~41 % ahead of the best general-purpose codec (`blosc-zstd`, 2.52).
Joint-channel coding, the only configuration Closed Issue #10 admits, does
run. It gains 3.5 %, which we attribute mainly to per-channel signalling
overhead rather than to cross-channel correlation, though we have not
isolated the split (Comment 1). The reference
software runs 5-53x slower than real time. Single-threaded decoding runs at
~0.2x real time for lossless and lossy alike (Comment 2). CR at a fixed
quantizer step depends on how the producer scaled the samples: one recording
stored at two scalings gave CR 3.1 and 12.1 at the same step (Comments 4, 6).
We also found defects in the reference software that implementers reusing it
would inherit (Comment 7).

Details, evidence and caveats follow.

## Comments

### Comment 1 (technical): the Transfer Syntaxes should not be read as requiring joint-channel coding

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
* Joint-channel T.261 **does run**, and we have measured it. With the shipped
  preset it did not finish encoding a 10 s excerpt within 30 minutes, but
  joint-channel coding itself was not the cause. The cost came from
  `UseLinearModel`, the block-level cross-channel reference search, which
  spans up to 255 previous channels at 384-channel grouping. With that option
  off, joint-channel coding encodes a full 600 s simulated recording at ~1.2x
  the independent-channel cost and **gains 3.5 % CR** (8.88 against 8.58 at
  the same quantizer step). Note that this is a *lossy* comparison, at
  QP 5.0, whereas Closed Issue #10 settles on a lossless Transfer Syntax; we
  have not measured the grouping difference in lossless mode, and offer the
  lossy figure as the best indication we have of its size.
* A substantial part of that gain is container overhead rather than
  cross-channel redundancy. At
  independent-channel grouping the encoder emits one set of header packets
  per channel per chunk, so 384 sets. When the channels share a group, these
  collapse to one set. Entropy-coder contexts also adapt across all channels'
  data rather than one channel's. We have not isolated how much of the gain
  comes from prediction rather than container overhead. The collapse of the
  header packets is the part we can attribute, and the sampling-skew
  limitation below gives a reason to expect cross-channel prediction to help
  little here.
* Neuropixels probes multiplex their ADCs, so channels are not sampled at the
  same instant. On Neuropixels 1.0 the channels fall into 12 staggered
  sampling offsets that span most of a sample period. DICOM already records
  such offsets per channel as `Channel Time Skew` (003A,0130). The reference
  encoder's cross-channel predictor reads the neighbouring channel at the same
  sample index and offers one half-sample prediction filter, which cannot
  match 12 distinct offsets. The resulting mismatch grows with frequency, so
  it is largest in the spike band.

If the Transfer Syntax, or conformance to it, required joint-channel
coding, high-channel-count microelectrode data would cost ~1.2x the encode
time for a 3.5 % ratio gain that we attribute largely to signalling
overhead. That is a poor
trade, and producers should be free to decline it. We understand that the
channel-group configuration is signalled in the bitstream (CGP_SPT, a required
stream packet, line 557), so any conformant decoder handles either grouping.
Excluding independent-channel coding therefore does not make decoders simpler.
It only removes the encoder configuration that works for this modality.

**Proposed solution.** We ask for a clarification, not for Closed Issue #10 to
be reopened. A.X.1 (lines 540-550) defines both Transfer Syntaxes by their
coding tools. The only mention of channel groups in A.X.1 is the CGP_SPT
stream packet at line 557, which carries no grouping requirement. The terms
"joint channels" and "individual channels" appear only inside
Closed Issue #10's own text. The Scope (line 110) lists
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

**Where:** Closed Issue #1 (p. 7); Closed Issue #2 (p. 7);
Closed Issue #17 (p. 9).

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
| WavPack hybrid lossy  |                1.38 |                2.50 |
| FLAC lossless         |                3.99 |                5.93 |
| blosc-zstd (level 9)  |                0.32 |               25.64 |

Values below 1 are slower than real time. Each value is the median over that
row's measurements (n = 6 for lossless rows, 29-30 for lossy rows). At 0.21x
decode, simply reading back one hour of one probe takes ~5 hours. Viewers,
analysis software, and
any archive that serves decompressed data all pay this cost.

These figures carry caveats (see Caveats).

Encoder presets also matter. We changed the rate-distortion search parameters
`BMNumCandsFullRD` (2 → 1) and `LMNumCandsFullRD`; the second gates a path
that
is disabled at independent-channel grouping. This cut lossy encode time by
~39 % at the quantizer step we ran in both configurations, with CR unchanged
to four decimal places. The decoded samples are not bit-identical, however.
Faster encoding therefore seems achievable, but it does not change decoding,
and decoding is the cost that every reader pays.

**Proposed solution.** We ask WG-32 to publish throughput figures for the
reference software at high channel counts and sampling rates. We also ask
that the Supplement state that T.261 decode cost scales with channel count
× sampling rate, so implementers of archives and viewers can plan for it.
We would also ask that the rationales of Closed Issues #1 and #17 be limited
to the modalities actually evaluated. Closed Issue #17 gives three reasons for
excluding FLAC (a channel limit, lossless-only operation, and uncertain
upstream maintenance) and already allows that FLAC "could be considered in
future". On our data, WavPack matched T.261's lossless ratio (3.56 against
3.56) at 16-37x the speed on the medians above. We do not propose adding
either codec to this Supplement. We ask only that the stated rationale not
read as a general finding about waveform codecs when it rests on ECG and EEG
evaluation.

### Comment 3 (technical): 1024-channel limit in Table 8.3.1-1

**Where:** Section 8.3.1, Table 8.3.1-1, lines 436–439 (p. 25);
Closed Issue #16
(pp. 8–9).

**Comment.** Table 8.3.1-1 caps Number of Channels at 1024 for every sample
interpretation. It is not stated whether this is a limit of T.261 or a
DICOM choice; the Scope (lines 107–108) says T.261 supports "large numbers
of channels".

Single recording devices already exceed 1024 channels digitized
synchronously at one sampling rate, i.e. a single Multiplex Group. The
Neuropixels 2.0 Quad Base probe (NP2020) records **1,536 channels**
simultaneously, wideband at 30 kHz [QuadBase] -- one probe, one rate,
**50 % over the cap**. A 2026 preprint reports 3,072 channels from two such
probes [QuadBase2026].

| device (one sampling rate)      |  channels | rate               | MB/s | GB/h |
| ------------------------------- | --------: | ------------------ | ---: | ---: |
| Neuropixels 1.0 / NHP / Ultra   |  384+384  | 30 kHz AP, 2.5 kHz | 25.0 |   90 |
| Neuropixels 2.0, 1- or 4-shank  |       384 | 30 kHz wideband    | 23.1 |   83 |
| **Neuropixels 2.0 Quad Base**   | **1,536** | 30 kHz wideband    | 92.4 |  333 |
| 4 x Quad Base, one PXIe card    |     6,144 | 30 kHz             |  370 | 1330 |
| SpikeGLX, reported in testing   |   ~12,000 | 30 kHz             | ~720 | 2590 |
| Blackrock Gemini NSP + 2 hubs   |       512 | 30 kHz             | 30.7 |  111 |

Data rates are for int16 samples on disk, including the per-probe sync word
that SpikeGLX writes [SpikeGLX]. The first row is two Multiplex Groups, because
its action-potential (AP) and lower-frequency bands are digitized at different
rates. The last three rows are several devices on a shared clock rather than
one probe. The Quad Base row is a single device.

The precedent is not new: CMOS high-density arrays have read out a 64 x 64
grid -- 4096 microelectrodes -- as a whole array since 2009, at 7.8 kHz per
electrode [HD-MEA]. What has changed is that a catalogue probe now exceeds
1024 channels at 30 kHz, a sampling rate representative of the microelectrode
recordings we benchmarked.

Closed Issue #16 records that "WG-32 is not aware of any use cases for EEG
nor ECG which require more than one Multiplex Group". High-density
microelectrode recording would be such a use case if the cap stays, since
its data would have to be split across groups.

**Proposed solution.** State the origin of the 1024 limit. If it is not a
T.261 constraint, raise it (e.g. to 65535, the range of Number of Waveform
Channels (003A,0005), VR US) or remove it. If it is a T.261 constraint, add
a note that larger arrays must be split across Multiplex Groups.

Closed Issue #16 already confirms that the new Transfer Syntaxes apply to all
existing waveform SOP Classes, so it does not need to be reopened. Splitting a
larger array would cost little in compression: Comment 1 measures the grouping
difference at 3.5 %. The remaining cost is in metadata and queries. Four
Multiplex Groups mean four sets of metadata, and timing recorded per group
rather than per device. That interacts with the query granularity raised in
Open Issue #23.

### Comment 4 (technical, major): convey the quantizer step, not only the compression ratio (answer to Open Issue #21)

**Where:** Open Issue #21 (p. 6); Closed Issue #4 (p. 7); C.10.9.1.X2.2,
lines 219–231 (p. 19); Open Issue #23 (p. 6).

**Comment.** Lossy Waveform Compression Ratio is the only fidelity
indicator the Supplement records. For T.261 it is a poor one. T.261's
quantizer step (`StepSizeForQP`, written QP below) sets the reconstruction
error directly, in stored sample units. Across all six inputs (see Evidence),
the RMSE at a given step varied by at most ~16 %. At QP 8.0 it varied by 1.2 %
on the four inputs with LSB = 1, meaning that one stored count equals one ADC
count. The CR then depends on the data.

Across our four recordings at LSB = 1, CR at a fixed step varied by 1.1–1.4x.
The larger effect is sample scaling. Two of the recordings are stored by
their acquisition software on a lattice with 12-count spacing (see
Comment 6). On the same recording, the same step gave:

| input                            | QP 1.5 CR | QP 8.0 CR | RMSE at QP 8.0 (stored units) |
| -------------------------------- | --------: | --------: | ----------------------------: |
| AIND 625749, as stored (~×12)    |      2.06 |      3.07 |                          2.11 |
| AIND 625749, LSB-corrected       |      4.00 |     12.07 |                          2.42 |
| four recordings, LSB = 1 (range) | 4.00–4.40 | 12.1–16.8 |                     2.42–2.44 |

In other words, QP 8.0 on the data as stored produced a lower CR (3.1) than
QP 1.5 on the LSB-corrected data (4.0–4.4). Measured in ADC counts, however,
the error of QP 8.0 on the data as stored was ~14x smaller than the error of
QP 8.0 on the LSB-corrected data (0.18 against 2.42 ADC counts). The CR alone
cannot distinguish these cases; the quantizer step, read together with Channel
Sensitivity, can.

Across large changes in step, the step also tracked the effect on spike
sorting. In our evaluation (Comment 5), spurious units rose with QP overall,
from 129 at QP 1.5 to 184 at QP 8.0, though not monotonically: QP 4.5
(CR 7.80) produced more of them than QP 5.0 (CR 8.58) despite compressing
less. Small changes to the encoding at a fixed QP can move this count by
15-22 units, so the count indicates a trend, not a precise per-setting figure.

Closed Issue #4 decided that parameters used internally by the codec should
not be duplicated into DICOM metadata. We think the quantizer step is
different. It is not an internal detail, because it sets the reconstruction
error of the lossy encoding and so tells a reader what fidelity to expect.
Queries (Open Issue #23) also need it, and they should not have to parse the
bitstream to get it.

**Proposed solution.** Answer Open Issue #21 affirmatively. Add a
multi-valued attribute for the T.261 quantization step size, parallel to
Lossy Waveform Compression Method (ggg1,eee2). If per-block QP variation is
enabled, record the maximum step. Where the encoder enables them, also
record the maximum allowed quantization error (MAE) and SNR, the other
two indicators Open Issue #21 itself names. Note that the step is in stored
units, so it is interpreted via Channel Sensitivity (003A,0210). Require
Lossy Waveform Compression Ratio to be the
measured value rather than a nominal estimate (lines 226–228), because
T.261 has no nominal CR to supply. For Open Issue #23, make the step
available as a Repository Query key alongside the CR.

### Comment 5 (technical): lossy suitability evidence, and why a ratio is not enough

**Where:** Section 8.3.1, Note, lines 424–428.

**Comment.** We agree that clinical acceptability is out of the Standard's
scope. We offer evidence in case it helps WG-32 or implementers. Setup:
a simulated Neuropixels 1.0 recording (MEArec, 100 ground-truth units,
600 s), sorted with the spike sorter Kilosort 4 [Kilosort4]. Each table row,
or arm, is one codec setting.

| arm               |     CR | false positive | waveform p90 err | passes 10 % |
| ----------------- | -----: | -------------: | ---------------: | :---------: |
| lossless baseline |   3.72 |            126 |            0.0 % |     yes     |
| T.261 QP 1.5      |   4.27 |            129 |            4.5 % |     yes     |
| T.261 QP 2.0      |   4.83 |            133 |            4.4 % |     yes     |
| WavPack 4.0 bps   |   4.45 |            143 |            4.2 % |     yes     |
| WavPack 3.0 bps   |   5.76 |            128 |            3.5 % |     yes     |
| T.261 QP 3.0      |   5.99 |            138 |            4.5 % |     yes     |
| WavPack 2.5 bps   |   6.75 |            135 |            9.7 % |     yes     |
| WavPack 2.25 bps  |   7.10 |            131 |            7.2 % |     yes     |
| T.261 QP 4.0      |   7.17 |            156 |            5.0 % |     yes     |
| T.261 QP 4.5      |   7.80 |            161 |            5.3 % |     yes     |
| T.261 QP 5.0      |   8.58 |            145 |       **12.0 %** |   **no**    |
| T.261 QP 8.0      |  14.51 |            184 |       **13.5 %** |   **no**    |

Every row is the full 600 s recording. "False positive" counts the spurious
units defined in the Summary. "Waveform p90 err" is the 90th percentile over
units of the relative error in spike-waveform features, taken for the worst of
six feature-and-distance combinations. It is computed from ground-truth spike
times, so no sorter is involved. "Passes 10 %" compares it with the 10 %
tolerance of Buccino et al. (Fig. 14). SpikeInterface [SpikeInterface]
provided both the ground-truth comparison and the waveform features. We omit
the count of well-detected units: it ranged 94-99 across the twelve arms
above, including lossless, and separated none of them.

Three unrelated lossless codecs all give a waveform error of exactly 0.0 %, so
the measurement adds no error of its own. The waveform error is not monotone
in rate within WavPack's series of bitrate settings either (9.7 % at CR 6.75
against 7.2 % at CR 7.10), so values within a point or two of the tolerance
should be read as near the line rather than as verdicts. Bit truncation, which
the source paper rejects, fails progressively, reaching 220x the tolerance at
7-bit truncation.

**The two criteria disagree, and that is our central finding.** On the
waveform tolerance, T.261 stays within tolerance up to QP 4.5 (CR 7.80) and
fails at QP 5.0 (CR 8.58, where the failing combination is peak-to-valley at
60 um). Its best passing setting therefore compresses more than WavPack's
(CR 7.10), and with lower waveform error. On spike detection the ordering
reverses. At matched compression, the excess over lossless is +30 for T.261
(QP 4.0, CR 7.17) against +5 for WavPack (CR 7.10). That 25-unit difference
exceeds the ~20-unit resolution limit explained below and under Caveats. This
pair is the closest matched-rate comparison between the two codecs in our
sweep. Requiring *both* that detection stay within that limit of the
lossless baseline and that the setting pass the waveform tolerance, T.261
reaches CR 6.0 (QP 3.0, +12, 4.5 %) where WavPack reaches CR 7.1 (+5,
7.2 %). The detection criterion alone would admit T.261 QP 5.0 (+19) at
CR 8.58 -- it is the waveform tolerance that excludes it, which is the
disagreement this comment is about.

So at matched rate, T.261 preserves the average spike waveform better than
WavPack, yet the sorter reports 25 more spurious units from T.261's output:
156 against 131, which is six times the excess over the lossless baseline
of 126. A lossy setting cannot be qualified on waveform fidelity alone, and
that is the basis of Comment 4's ask.

One caution on attributing false-positive counts: they were not a monotone
function of fidelity anywhere in our sweep. The table above is non-monotonic
in QP, and separate changes that left the rate alone or *improved*
reconstruction error moved the count by 15 to 22 units. Differences near the
~20-unit resolution limit should not be read as rankings.

This is a limited exploration: one simulated recording, one sorter, one run
per setting, and a single probe geometry. We would not generalize from it
further than the disagreement itself, which is qualitative and large. A
wider study -- real recordings as well as simulated, several sorters,
several probe types, and repeated runs -- would say much more about how
lossy compression affects spike sorting, which is the operation most
downstream analysis of this modality depends on. We would be glad to
contribute our benchmark and data to such an effort, or to run agreed
settings on request.

**Proposed solution.** Add to the Note that the suitability of a lossy
setting depends on the downstream analysis and should be established per
modality. We propose no other normative change here; the normative ask this
evidence supports is Comment 4's.

### Comment 6 (technical): integer scale factors defeat lossless compression; guidance for producers

**Where:** Section 8.3.1, lines 429–432.

**Comment.** Some acquisition software rescales samples to a fixed physical
unit before storing them. Open Ephys, for example, rescales to
0.195 µV/bit, so Neuropixels 1.0 samples land on a lattice with a spacing
of 12 counts (Buccino et al. 2023, §2.2.1). Each channel's lattice has its
own offset. In the AIND recording we audited, 86 % of samples lie exactly
on their channel's lattice and 99.96 % within ±1, so the low ~3.4 bits
carry almost no information.

Neither T.261 nor WavPack exploits this lattice. T.261's zero-LSB tool
(`cgps_allow_zero_lsb_flag`) made no difference on that recording. It
cannot help: because of the per-channel offset and the ±1 jitter around the
lattice, the stored values are not all multiples of 2, so no low-order bit is
constant.

On the two Open Ephys recordings, lossless T.261 reached CR 2.01 / 2.08 as
stored, and 3.53 / 3.65 once each channel was re-expressed with an LSB of 1
(median removed, divided by 12, rounded). That is a ~75 % higher ratio. The
correction discards the ±1 jitter, an RMS change of 0.33 % of the signal's
standard deviation, so strictly it is a (tiny) lossy step.

No existing attribute can signal that samples lie on a coarser grid than
their bit depth implies.

**Proposed solution.** Add an informative note recommending that producers
store sample values in native ADC counts (LSB = 1), rather than rescaled
to a fixed physical unit. The physical scaling belongs in Channel Sensitivity
(003A,0210) and Channel Sensitivity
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

* `ChannelDistortionScaleFactor` is mis-indexed: the per-channel scales are
  computed over all channels, but looked up with the group-local channel
  index, so with one channel per group every channel receives channel 0's
  value and the setting cannot act per channel.
* `combinedPresetEMG_IndepChannel.cfg` is byte-identical to the EEG preset,
  as is `combinedPresetEMG.cfg` to `combinedPresetEEG.cfg`, so the shipped
  EMG presets do not differ from the EEG ones.

Details and reproducing scripts are in the tool repository (see Evidence).

**Proposed solution.** No change to the Supplement text. We ask WG-32 to
forward these to the reference-software maintainers.

### Comment 8 (technical, major): stream sizes exceed 32-bit offsets within minutes

**Where:** A.X, lines 528–535 (Basic Offset Table); Closed Issue #15
(p. 8); Closed Issue #18 (p. 9); Open Issue #22 (p. 6).

**Comment.** Closed Issue #15 itself anticipates "long running recordings
with high resolutions, which would require 64 bit pointers". For
microelectrode data, those recordings are the norm:

* One 384-channel, 30 kHz, 16-bit probe passes 2^32 bytes after ~3 minutes
  uncompressed, and its compressed stream does so after ~11 minutes at
  CR 3.5. On a 1,536-channel Quad Base probe (Comment 3) those times are
  ~47 seconds and **~2.7 minutes**.
* Recordings of 1–2 hours are routine.

Closed Issue #15 concludes that T.261's internal index makes an offset
table unnecessary. But A.X still permits a non-empty Basic Offset Table of
32-bit offsets, and such a table would overflow on this data.

The same size limit applies to the native format: one probe exceeds what
a single Waveform Data element can hold in the Default Transfer Syntax
after ~3 minutes. Section 10.1 (lines 452–455) waives the Default Transfer
Syntax requirements when a sending Application has the Waveform Data only in
a lossy compressed form, or in a lossless compressed form too long to encode
in that syntax. For this modality that waiver is the norm rather than the
exception, so receivers effectively must support the compressed Transfer
Syntax. That makes Comments 1 and 2 more pressing.

**Proposed solution.**

* Either require the Basic Offset Table to be empty for T.261 Transfer
  Syntaxes, deferring random access to T.261's own index, or define a
  64-bit offset table for waveforms analogous to Extended Offset Table
  (7FE0,0001) for Pixel Data.
* Answer Open Issue #22 affirmatively. A DICOMweb mechanism to retrieve a
  time range of a waveform, analogous to frame retrieval, would be widely
  used for this data.

### Comment 9 (technical, major): Relative Sample Times overflows at 71.6 minutes

**Where:** `Multiplex Group Sample Times Sequence` (ggg2,eee2) and
`Relative Sample Times` (ggg2,eee4) -- Table C.10-9 (pp. 16-17); Table 6-1
(p. 29, line 589). Both sit in table text, which carries no margin numbers.

**Comment.** `Relative Sample Times` has VR **UL** and is defined as times in
microseconds relative to Acquisition DateTime (0008,002A). An unsigned 32-bit
microsecond count saturates at 4 294 967 295 us = **4294.97 s = 71.6
minutes**. Comment 8 notes that recordings of one to two hours are routine in
this modality, so a conformant producer cannot express sample times for a
substantial fraction of the recordings an archive receives. This is the same
kind of defect as the 32-bit Basic Offset Table in Comment 8, and it is in
text that this Supplement introduces.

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

### Comment 10 (general): answer to Open Issue #12 -- metadata-first layout helps archives

**Where:** Open Issue #12 (p. 6).

**Comment.** Open Issue #12 asks whether moving the encoded bitstream into an
attribute after the metadata, with sample data of different Multiplex Groups
kept contiguous, would "make it easier or faster to access the data". From
an archive's perspective: **yes**, materially. Open Issue #12 records that
"WG-06 is in favor of having a separate, new attribute"; we support that
position, and offer the following as evidence for it.

With metadata preceding the bulk data, a server can satisfy a metadata query
with a single small range request, without reading or paying egress on tens
of gigabytes of samples. Keeping each Multiplex Group's stream contiguous
also lets a client fetch one group, or one time window within a group, as a
single range read rather than as a scatter-gather across interleaved
metadata. For objects of the size this modality produces -- 83 GB per probe
per hour uncompressed -- that difference determines whether browsing a
collection is practical.

**Proposed solution.** Adopt the layout described in Open Issue #12.

### Comment 11 (general): patent status

**Where:** Open Issue #3 (p. 6).

**Comment.** The reference software's Clear BSD license explicitly grants no
patent rights, and Open Issue #3 records that the three currently
contributing companies (Dolby, Fraunhofer HHI, Philips) have "filed no
formal declarations about their patent rights yet", with "WG-06 will
continue to check this with ITU at every milestone". Open-science archives
such as DANDI, and the open-source tools
that read their data, can adopt a format only if implementations can be
freely redistributed.

**Proposed solution.** Before final text, obtain royalty-free declarations
from the T.261 contributors (or confirmation that none are required), and
record the outcome in the Supplement.

### Comment 12 (editorial)

**Where and proposed correction:**

* A.X, line 501: "Waveform Data (5400,0010)", and line 519: "the Data
  Element (5400,0010)" → (5400,1010) in both.
* Line 231: "(ggge1,eee2)" → (ggg1,eee2).
* Line 415: "one ore more" → "one or more".
* Line 359: "Waveform Data (5400.1010)" → (5400,1010) -- a period for a
  comma.
* Table N.5-70 (table body on p. 12; introduced at lines 132–133, p. 11):
  the lossy row is named "T.261
  Transfer Syntax for Lossless Waveform Compression" and uses the
  placeholder "UID_TS1_lossy" (elsewhere "UID_TS2_lossy").

## Evidence

All benchmark results above come from an open, reproducible benchmark:

* Tool: [dandi/compression-comparisons](https://github.com/dandi/compression-comparisons) -- the benchmark, the
  encoder analyses, and every refuted hypothesis with its mechanism.
* Study: [dandi/compression-comparisons-t261-study](https://github.com/dandi/compression-comparisons-t261-study) -- a DataLad
  dataset with a `datalad run` record for every condition, the per-condition
  metrics, and the reports behind the tables above.
* Archive: [10.5281/zenodo.23968879](https://doi.org/10.5281/zenodo.23968879) -- this comment,
  deposited on Zenodo under CC BY 4.0.

Permanent links to the results behind the key claims, each pinned to the
commit that produced it:

| claim                                   | artefact                                                                                                                                                                                       |
| --------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Buccino et al. lossless reproduction    | [`reports-2026-09-23/full-matrix.md`](https://github.com/dandi/compression-comparisons-t261-study/blob/99608191befa4bb5208548f7256476cf1bfe9bed/derivatives/reports-2026-09-23/full-matrix.md) |
| 600 s waveform + sorting, all arms      | [`.specify/specs/rung0-data/`](https://github.com/dandi/compression-comparisons/tree/28aefdaa60304dbfb8953f7f7353cfc8e65031b3/.specify/specs/rung0-data)                                       |
| Fig. 14 p90 at QP 4.0 / 4.5 (Comment 5) | [`t261-qp-gap-fig14.json`](https://github.com/dandi/compression-comparisons/blob/28aefdaa60304dbfb8953f7f7353cfc8e65031b3/.specify/specs/rung0-data/t261-qp-gap-fig14.json)                    |
| joint-channel configuration (Comment 1) | [`configs/bwc-cfg/r2-joint.cfg`](https://github.com/dandi/compression-comparisons/blob/e56093f08ce7515111683d2615401516ead6e97b/configs/bwc-cfg/r2-joint.cfg)                                  |

**Data.**

* Real recordings: four Neuropixels 1.0 recordings from the Buccino et al.
  benchmark set (two IBL/SpikeGLX, two AIND/Open Ephys). 384 channels,
  30 kHz, int16, 300 s each, compressed in 10 s chunks.
* The two Open Ephys recordings were evaluated both as stored (on a
  12-count lattice) and LSB-corrected, giving six inputs.
* Sorting and waveform fidelity used one simulated recording with ground
  truth (MEArec [MEArec], Neuropixels 1.0 geometry [Neuropixels], 32 kHz,
  100 units, 600 s). It
  sits on an exact 12-count lattice, so re-expressing it at LSB = 1 is
  lossless here, and it was compressed in 1 s chunks.

**T.261.** ITU-T reference software `vceg-sw/bwc` [BWC],
`BWC-6.0-2-g34c2a2a`, stock EEG presets:

* Lossless: `combinedPresetEEG_IndepChannel_lossless`.
* Lossy: `combinedPresetEEG_IndepChannel` with `StepSizeForQP` ∈
  {1.5, 2, 3, 5, 8} on the real recordings, plus 4 and 4.5 on the simulated
  one. The conclusion that T.261 passes the waveform tolerance at a higher CR
  than WavPack rests on QP 4.0 and 4.5. Their waveform data are in
  `.specify/specs/rung0-data/t261-qp-gap-fig14.json`, and their sorting
  metrics are beside it.
* Joint-channel: `ChannelGroupSize: 0` with `UseLinearModel: 0`
  (`configs/bwc-cfg/r2-joint.cfg`). The shipped `combinedPresetEEG_lossless`
  leaves `UseLinearModel` on, which is what timed out.

**Other codecs.** WavPack [WavPack] via `wavpack-numcodecs` 0.2.3; FLAC
[FLAC] via `flac-numcodecs`; `blosc-zstd`, `zstd` and `lzma` via numcodecs
[Blosc]. At a given bitrate, the hybrid-mode CR of `wavpack-numcodecs` 0.2.3
differs by up to 7.8 % from the published values that Buccino et al. obtained
with 0.1.3. At matched CR the two versions are rate-distortion equivalent
(median +1.2 %).

**Lossless compression (median CR over the six inputs).** We use one lossless
measurement per input. The study's committed table reports 3.595 for WavPack
because it includes a second bit-exact measurement for one input.

| codec      | median CR | range       |
| ---------- | --------: | ----------- |
| T.261      |      3.56 | 2.01 – 3.80 |
| WavPack    |      3.56 | 2.00 – 3.67 |
| FLAC       |      2.53 | 1.91 – 3.44 |
| blosc-zstd |      2.52 | 2.04 – 3.17 |
| lzma       |      2.48 | 2.08 – 2.83 |
| zstd       |      2.35 | 1.92 – 2.80 |

## Caveats

* **Sorting and waveform results rest on one simulated recording, one run
  per setting.** The honest resolution limit is ~20 false-positive units.
  WavPack's own counts span 126-143 across its bitrate settings, and a change
  to our chunking moved the count by 22 even though it *improved*
  reconstruction error and left CR within 0.1 %. The sorter is
  deterministic on identical input (all four lossless arms give exactly
  126), so this is sensitivity to the input, not run-to-run noise. We
  therefore report the +30-against-+5 matched-rate gap, whose 25-unit
  difference exceeds that limit, and not the finer-grained orderings within
  either codec's series of settings. Sorting on real recordings is not yet
  done.
* **The sorting and waveform arms were encoded in 1 s segments**, following
  Buccino et al.; the real-recording compression results used 10 s chunks,
  identically for every codec.
  A segment boundary is a coding discontinuity, so a single continuous
  stream -- which is how DICOM would carry this data -- is not exactly the
  condition we measured. Aligning segments to the 1024-sample block changed
  CR by −0.1 % and did not reduce false positives.
* **All waveform and sorting verdicts are measured over the full 600 s.**
  QP 5.0's compression was reproduced independently, agreeing to five
  significant figures, but its waveform-tolerance failure rests on one
  600 s computation. Per-arm data are committed (see Evidence).
* **MEArec is probably a favourable test case for lossy codecs.** We
  expect more of its power to lie above 6 kHz than in real Neuropixels data,
  which would make real-recording sorting less forgiving, but we have not
  measured the two spectra here and do not rely on the claim.
* **Throughput figures are wall-clock and untuned.** T.261 ran as a
  subprocess round-tripping through files, single-threaded, on a host
  shared with other benchmark jobs. The general-purpose codecs ran at high
  levels (`zstd` 22, `lzma` 9), which is why they are slow too. An
  in-process build would be faster, but we do not expect it to close a
  16-37x gap to WavPack.
* **Joint-channel coding has been run to completion** on a full 600 s
  384-channel recording, at ~1.2x the independent-channel cost, once the
  block-level cross-channel search was disabled. That measurement is on the
  simulated recording, not a real one, and we have not characterised how
  either configuration scales with channel count below 384.
* **We used the reference encoder's stock EEG presets.** Presets tuned for
  30 kHz microelectrode data might do better, and we would welcome
  guidance.

## References

* **[Buccino 2023]** Buccino AP, Garcia S, Yger P. Compression strategies
  for large-scale electrophysiology data. *J Neural Eng* 20(5) 2023.
  [10.1088/1741-2552/acf5a4](https://doi.org/10.1088/1741-2552/acf5a4) --
  the comparison set, protocol and Fig. 14 tolerance this work follows.
* **[MEArec]** Buccino AP, Einevoll GT. MEArec: A Fast and Customizable
  Testbench Simulator for Ground-truth Extracellular Spiking Activity.
  *Neuroinformatics* 19(1):185-204, 2020.
  [10.1007/s12021-020-09467-7](https://doi.org/10.1007/s12021-020-09467-7)
  -- the simulated recording carrying the sorting and waveform results.
* **[Kilosort4]** Pachitariu M, Sridhar S, Pennington J, Stringer C. Spike
  sorting with Kilosort4. *Nat Methods* 21(5):914-921, 2024.
  [10.1038/s41592-024-02232-7](https://doi.org/10.1038/s41592-024-02232-7)
  -- the sorter whose false-positive counts are reported here (v4.1.7).
* **[SpikeInterface]** Buccino AP, Hurwitz CL, Garcia S, et al.
  SpikeInterface, a unified framework for spike sorting. *eLife* 9, 2020.
  [10.7554/eLife.61834](https://doi.org/10.7554/eLife.61834) -- the
  ground-truth comparison and waveform-feature extraction.
* **[Neuropixels]** Jun JJ, Steinmetz NA, Siegle JH, et al. Fully
  integrated silicon probes for high-density recording of neural activity.
  *Nature* 551(7679):232-236, 2017.
  [10.1038/nature24636](https://doi.org/10.1038/nature24636) -- the probe
  geometry and channel count used throughout.
* **[HD-MEA]** Berdondini L, Imfeld K, Maccione A, et al. Active pixel
  sensor array for high spatio-temporal resolution electrophysiological
  recordings from single cell to large scale neuronal networks. *Lab Chip*
  9(18):2644-51, 2009.
  [10.1039/b907394a](https://doi.org/10.1039/b907394a) -- the 64 x 64,
  4096-microelectrode array of Comment 3.
* **[NP2.0]** Steinmetz NA, Aydin C, Lebedeva A, et al. Neuropixels 2.0: A
  miniaturized high-density probe for stable, long-term brain recordings.
  *Science* 372(6539):eabf4588, 2021.
  [10.1126/science.abf4588](https://doi.org/10.1126/science.abf4588).
* **[QuadBase]** imec/Neuropixels 2.0 Quad Base (NP2020) product
  documentation,
  [neuropixels.org](https://www.neuropixels.org/probe2-0-qb-multi-shank){: .bare }
  -- 1,536 simultaneously recorded channels over 5,120 sites on four shanks.
* **[QuadBase2026]** Neuropixels 1536 Channel Quad Base probe reveals
  brain-wide communication underlying flexible sensorimotor sequences,
  preprint, 2026.
  [PMC13483804](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC13483804/){: .bare }
* **[SpikeGLX]** SpikeGLX acquisition software,
  [billkarsh.github.io/SpikeGLX](https://billkarsh.github.io/SpikeGLX/){: .bare }
  -- sync-word layout, per-probe sample-rate calibration, and the
  multi-probe channel counts reported in testing.
* **[BEP032]** BIDS Extension Proposal 032, "Microelectrode
  electrophysiology",
  [bids.neuroimaging.io/extensions/beps/bep_032.html](https://bids.neuroimaging.io/extensions/beps/bep_032.html){: .bare }
  -- the community effort to formalize this modality in BIDS.
* **[T.261]** ITU-T Recommendation T.261,
  [https://www.itu.int/rec/T-REC-T.261](https://www.itu.int/rec/T-REC-T.261){: .bare }.
* **[BWC]** T.261 reference software, `vceg-sw/bwc`,
  [https://vcgit.hhi.fraunhofer.de/vceg-sw/bwc](https://vcgit.hhi.fraunhofer.de/vceg-sw/bwc){: .bare } -- the implementation
  Closed Issue #2 points implementers to; we used `BWC-6.0-2-g34c2a2a`.
* **[WavPack]** [https://www.wavpack.com/](https://www.wavpack.com/){: .bare }, via `wavpack-numcodecs` 0.2.3,
  [https://github.com/AllenNeuralDynamics/wavpack-numcodecs](https://github.com/AllenNeuralDynamics/wavpack-numcodecs){: .bare }.
* **[FLAC]** [https://xiph.org/flac/](https://xiph.org/flac/){: .bare }.
* **[Blosc]** [https://www.blosc.org/](https://www.blosc.org/){: .bare } (`blosc-zstd`, `zstd`, `lzma` were
  run through numcodecs).

## AI assistance and attribution

The benchmark tooling, the analysis scripts, the drafting of this comment
and its review were produced with the assistance of Claude Code (Anthropic),
under the commenter's direction and review. Models used, as recorded in the
per-commit `Co-Authored-By` trailers of both repositories, at the time of
submission:

| model           | commits | dates                    |
| --------------- | ------: | ------------------------ |
| Claude Opus 4.7 |      29 | 2026-08-17 to 2026-08-20 |
| Claude Opus 5   |     127 | 2026-08-20 to 2026-11-04 |
| Claude Opus 5.5 |       5 | 2026-09-30 to 2026-11-04 |

161 of the 200 authored commits across the two repositories carry such a
trailer, counting the 1224 `datalad run` records in the study dataset as
machine-generated rather than authored. Claude Code versions appear in the
commit bodies as 2.1.234, 2.1.239 and 2.1.318.

**Review.** This document was also checked with the same tooling, in
independent passes that each saw the document fresh: citations against the
Supplement PDF, every quantitative claim against the committed measurement
file behind it, consistency between this report and its cover email, and a
page-by-page inspection of the rendered PDF. A separate pass revised the
wording for readers who are not specialists in extracellular recording.
Those passes found substantive errors, which are corrected here -- among
them a section citation off by 200 lines, a claim for which no committed
measurement existed, a resolution bound quoted at two different values, and
a conclusion contradicted by the table printed directly above it. Review by
models of the same family is not independent verification, and is not
offered as such: the commenter has reviewed the claims made here to the best
of his abilities and is responsible for them.

Every benchmark result in this comment derives from recorded computation
rather than from model output; device specifications come from the cited
sources. Each measurement cell carries its own `datalad run` record naming
the tool commit, input checksums and command line -- 1224 such records in
the study dataset, 1209 of them one per measurement cell -- and each sweep
is re-runnable from the pinned tool commit.
