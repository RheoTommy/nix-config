# Serves /bin and /usr/bin for programs that expect a conventional layout.
{ ... }:

{
  # Scripts and tools written for other distributions call programs by fixed
  # paths such as /bin/bash or /usr/bin/bwrap. envfs serves /bin and /usr/bin
  # by looking each name up in the calling process's PATH.
  services.envfs.enable = true;
}
