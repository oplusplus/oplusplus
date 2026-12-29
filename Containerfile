# Clang and GCC for building O++ and the reference Lua. `blood` itself is mounted from ~/.blood.
FROM registry.fedoraproject.org/fedora:45
RUN dnf -y install --setopt=install_weak_deps=False clang compiler-rt llvm lld gcc make git diffutils perf python3 && dnf clean all
# Blood asks clang for this triple; Fedora names the directory differently.
RUN d=$(echo /usr/lib/clang/*/lib) && m=$(uname -m) && ln -s $m-redhat-linux-gnu $d/$m-unknown-linux-gnu
