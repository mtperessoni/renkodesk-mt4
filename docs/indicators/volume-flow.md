# VolumeFlow indicator

`VolumeFlow` is the Volume Flow Indicator (VFI) by Markos Katsanos (2004), with the defaults of
LazyBear's TradingView version. It works on any chart: time bars and renko offline charts.

## Reading it

- **VFI (blue)** above zero: more capped volume on rising bars than on falling ones over the
  window. Below zero: the reverse.
- **Signal (orange)**: a 5-bar EMA of the VFI. The histogram is VFI minus signal: green when
  the flow is turning up, red when it is turning down.
- **Divergence**: price makes a new extreme while the VFI does not.

On renko the same volume can mean pressure or absorption, and the VFI mostly agrees with moving
averages. Read [../research/volume-on-renko.md](../research/volume-on-renko.md) before relying
on it.

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `VfiLength` | 130 | Bars summed, and bars in the average volume |
| `Coef` | 0.2 | A bar counts only when its typical-price change exceeds this share of volatility |
| `VolumeCutoff` | 2.5 | Each bar's volume is capped at this multiple of the average volume |
| `VolatilityLength` | 30 | Bars in the volatility behind the cutoff |
| `SignalLength` | 5 | Signal EMA length |
| `Smooth` | false | Smooth the VFI with a 3-bar SMA |
| `ShowHistogram` | true | Show VFI minus signal |

## Formula

Per bar, with `tp = (high + low + close) / 3`:

```
cutoff = Coef × stdev(log(tp) − log(tp[1]), VolatilityLength) × close     (population stdev)
vave   = SMA(volume, VfiLength), ending at the previous bar
flow   = +min(volume, vave × VolumeCutoff)  if tp − tp[1] >  cutoff
         −min(volume, vave × VolumeCutoff)  if tp − tp[1] < −cutoff
         0                                   otherwise
VFI    = sum(flow, VfiLength) / vave
```

The first value appears after `max(VfiLength, VolatilityLength) + VfiLength − 1` bars, 259 with
the defaults. On renko, raise the builder's `MaxBricks` (to 3000, for example) to get more
VFI history.

## Volume on renko

The indicator reads the chart's tick volume. On a renko chart that is the builder's
`VolumeMode` ([../settings.md](../settings.md)): `VOL_PER_MINUTE` reads intensity, `VOL_TICKS`
mixes it with the brick's duration.

## Check

Attach `VolumeFlow` to the charts to check, run the `VolumeFlowDump` script, then compare the
terminal's values with an independent JS computation:

```bash
node tools/vfi-check.js "<data folder>/MQL4/Files/VolumeFlow_EURUSD_15.csv"
```
