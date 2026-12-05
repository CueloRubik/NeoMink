type
  AudioError* = object of CatchableError
  PcmClip* = object
    channels*, frequency*: int
    samples*: string
