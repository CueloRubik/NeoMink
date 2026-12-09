{.compile: "publication_linux.c".}

proc publishDirectory*(staged, destination: cstring): cint
  {.importc: "neomink_publish_directory", cdecl.}
