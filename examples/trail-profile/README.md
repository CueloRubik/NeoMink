# Trail Profile

An example of reading a project-specific binary format with `mink.readBytes` and `mink_assets`. Left and Right select a sample. Home and End jump to either end of the route. Escape closes the viewer. The profile is synthetic.

| Field | Encoding |
|---|---|
| Signature | Four ASCII bytes, `NMTR` |
| Version | Unsigned 8-bit integer, currently 1 |
| Distance between samples | Unsigned little-endian 16-bit integer, in metres |
| Number of samples | Unsigned little-endian 16-bit integer |
| Elevation samples | One unsigned little-endian 16-bit integer per sample, in metres |
