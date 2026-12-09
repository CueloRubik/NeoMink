{.compile: "private_file_linux.c".}

proc openNative(path: cstring; lock: cint): cint
  {.importc: "neomink_open_private_file", cdecl.}

proc openPrivateFile*(path: string; lock = false): cint =
  openNative(path.cstring, cint(lock))
