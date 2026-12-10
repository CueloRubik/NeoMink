import mink

const frames = [
  ["00111100", "01111110", "11011011", "11111111", "01111110", "01000010"],
  ["00111100", "01111110", "11111111", "11111111", "01111110", "00100100"],
  ["00111100", "01111110", "11011011", "11111111", "01111110", "00011000"]
]
var time = 0.0

proc update*(dt: float) =
  time += dt

proc draw*() =
  mink.clear(27, 31, 36, 255)
  let frame = int(time * 5) mod frames.len
  # A frame changes the pattern, while the same pixel size aligns every pose.
  for y, row in frames[frame]:
    for x, value in row:
      if value == '1':
        mink.fillRect(312 + float(x * 22), 151 + float(y * 22), 21, 21, 128, 182, 160, 255)
